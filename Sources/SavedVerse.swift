import Foundation

// MARK: - Сохранённый стих
/// Всё, что человек сделал с одним стихом: поставил сердечко, записал мысль, провёл маркером.
/// Раньше сердечко и заметка к тому же стиху стояли в «Избранном» двумя карточками, теперь на один стих одна запись.
struct SavedVerse: Identifiable, Equatable {
    /// «43|3|16». У отрывков, молитв и строк «в духе Нарекаци» номер свой: «d|…»
    let id: String
    /// nil, если такого места в Библии нет
    let place: ScriptureLocation?
    /// Номер стиха в подписи: «16», а у отрывка «4-8»
    let verses: String
    /// Строка «в духе Нарекаци»: открывает экран Нарекаци
    let isNarek: Bool
    let hearts: [FavoriteItem]
    let mark: VerseAnnotation?
    let tags: [VerseTag]
    /// Когда сохранён или отмечен. У сердечек, поставленных до версии 5.0, время неизвестно
    let date: Date?
    /// Длиннее почти любого стиха Библии: целая молитва или большой отрывок
    let isLong: Bool

    // MARK: Что показать

    var note: String {
        mark?.note.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
    }

    var markerHex: String? {
        guard let hex = mark?.colorHex, !hex.isEmpty else { return nil }
        return hex
    }

    /// Краски хорана: у места из Библии те же, что у арки над этой главой в чтении
    var style: ReaderChapterStyle {
        place.map { ReaderChapterStyle(bookId: $0.bookId) } ?? .wisdom
    }

    /// Значок вместо номера главы, когда места в Библии нет
    var symbol: String {
        isNarek ? "scroll" : "hands.sparkles"
    }

    var canOpen: Bool {
        place != nil || isNarek
    }

    /// Заметку и маркер ставят на один стих, у отрывка и молитвы их не бывает
    var canMark: Bool {
        !id.hasPrefix("d|")
    }

    func text(for language: AppLanguage) -> String {
        let text = hearts.first?.text(for: language) ?? mark?.text(for: language) ?? ""
        return Self.withoutTitle(text)
    }

    /// Подпись всегда на языке приложения и с номерами, по которым стих откроется в чтении. Сохранённая подпись
    /// для этого не годится: в прежних версиях она записывалась на том языке, который стоял в ту минуту
    func reference(for language: AppLanguage) -> String {
        if let place, let book = BibleBookNames.name(of: place.bookId, for: language) {
            return verses.isEmpty ? "\(book) \(place.chapter)" : "\(book) \(place.chapter):\(verses)"
        }
        return hearts.first?.reference(for: language) ?? mark?.reference(for: language) ?? ""
    }

    /// Текст для буфера обмена: стих, подпись и своя заметка
    func copyText(for language: AppLanguage) -> String {
        let quote = "\(text(for: language))\n— \(reference(for: language))"
        return note.isEmpty ? quote : quote + "\n\n📝 \(note)"
    }

    /// Стих, как его сохранили: по этому тексту виджет узнаёт, что сердечко уже стоит
    var original: BibleVerse {
        verse { $0 }
    }

    /// Стих для листа заметки и нового сердечка. Текст тот же, что в списке, а не из базы: нумерация там менялась,
    /// и под старым номером может стоять уже другой стих. nil у отрывков и молитв
    var bibleText: BibleVerseText? {
        guard canMark, let place, let number = place.verse else { return nil }
        let saved = original
        return BibleVerseText(
            id: number,
            bookId: place.bookId,
            chapter: place.chapter,
            verseNumber: number,
            textHy: saved.textHy,
            textHyArarat: saved.textHyArarat,
            textRu: saved.textRu,
            textEn: saved.textEn
        )
    }

    /// Стих для открытки и обоев: без пометок базы и надписания псалма
    var card: BibleVerse {
        verse { Self.withoutTitle(VerseTextCleaner.clean($0)) }
    }

    private func verse(_ prepare: (String) -> String) -> BibleVerse {
        var hy = "", ararat = "", ru = "", en = ""
        if let heart = hearts.first {
            (hy, ararat, ru, en) = (heart.textHy, heart.textHyArarat, heart.textRu, heart.textEn)
        } else if let mark {
            (hy, ararat, ru, en) = (mark.textHy, mark.textHyArarat, mark.textRu, mark.textEn)
        }
        return BibleVerse(
            id: hearts.first?.id ?? mark?.id ?? UUID(),
            textHy: prepare(hy),
            textHyArarat: prepare(ararat),
            textRu: prepare(ru),
            textEn: prepare(en),
            refHy: reference(for: .armenian),
            refRu: reference(for: .russian),
            refEn: reference(for: .english)
        )
    }

    /// «[Псалом Давида.] Господь — Пастырь мой»: надписание псалма здесь лишнее, остаётся сам стих
    private static func withoutTitle(_ text: String) -> String {
        guard text.hasPrefix("[") else { return text }
        return ChapterOpening(firstVerse: text)?.body ?? text
    }
}

// MARK: - Названия книг
/// База отдаёт их запросом, а список спрашивает название на каждой строке. Спрашивают только экраны, с главного потока
enum BibleBookNames {
    private static var books: [Int: BibleBook] = [:]

    static func book(_ id: Int) -> BibleBook? {
        if books.isEmpty {
            for book in BibleDatabase.shared.getBooks() {
                books[book.id] = book
            }
        }
        return books[id]
    }

    static func name(of id: Int, for language: AppLanguage) -> String? {
        guard let book = book(id) else { return nil }
        return language.pick(hy: book.nameHy, ru: book.nameRu, en: book.nameEn)
    }
}

// MARK: - Полка
/// Собирает записи из избранного и пометок. Прошлый ответ помнит: экран спрашивает его при каждой перерисовке
final class SavedVerseShelf {
    private struct Place {
        let location: ScriptureLocation?
        let verses: String
        let isNarek: Bool

        /// Место, на которое можно поставить заметку: один стих, а не отрывок
        var key: String? {
            guard let location, let verse = location.verse, verses == "\(verse)" else { return nil }
            return SavedVerseShelf.key(location.bookId, location.chapter, verse)
        }
    }

    private var favorites: [FavoriteItem] = []
    private var marks: [String: VerseAnnotation] = [:]
    private var entries: [SavedVerse] = []
    private var places: [UUID: Place] = [:]
    private var samples: [SavedVerse] = []
    /// Каким стихом сегодня открылся хоран
    private var opening: (day: Int, id: String)?

    private static func key(_ bookId: Int, _ chapter: Int, _ verse: Int) -> String {
        "\(bookId)|\(chapter)|\(verse)"
    }

    /// Все сохранённые стихи, сначала новые
    func verses(favorites: [FavoriteItem], marks: [String: VerseAnnotation]) -> [SavedVerse] {
        if favorites == self.favorites, marks == self.marks { return entries }

        var hearts: [String: [FavoriteItem]] = [:]
        // Какое по счёту сердечко: у старых нет времени, но новое всегда дописывалось в конец
        var turns: [String: Int] = [:]
        var found: [String: Place] = [:]
        for (turn, item) in favorites.enumerated() {
            let place = self.place(of: item)
            let id = place.key ?? "d|\(item.id.uuidString)"
            hearts[id, default: []].append(item)
            turns[id] = turn
            found[id] = place
        }
        var notes: [String: VerseAnnotation] = [:]
        for mark in marks.values where mark.hasContent {
            let id = Self.key(mark.bookId, mark.chapter, mark.verseNumber)
            notes[id] = mark
            if found[id] == nil {
                let location = ScriptureLocation(bookId: mark.bookId, chapter: mark.chapter, verse: mark.verseNumber)
                found[id] = Place(location: location, verses: "\(mark.verseNumber)", isNarek: false)
            }
        }

        entries = found
            .map { id, place in Self.entry(id: id, place: place, hearts: hearts[id] ?? [], mark: notes[id]) }
            .sorted { first, second in
                switch (first.date, second.date) {
                case let (one?, two?): return one == two ? first.id < second.id : one > two
                case (_?, nil): return true
                case (nil, _?): return false
                case (nil, nil): return (turns[first.id] ?? 0) > (turns[second.id] ?? 0)
                }
            }
        self.favorites = favorites
        self.marks = marks
        return entries
    }

    private static func entry(id: String, place: Place, hearts: [FavoriteItem], mark: VerseAnnotation?) -> SavedVerse {
        var dates = hearts.compactMap(\.savedAt)
        if let mark { dates.append(mark.updatedAt) }
        // Темы, которые выбрал сам человек, и подобранные по смыслу стиха
        let guessed = (hearts.first ?? mark.map(Self.item)).map { VerseTag.suggested(for: $0) } ?? []
        let own = mark?.tags ?? []
        let length = hearts.first?.textRu.count ?? mark?.textRu.count ?? 0
        return SavedVerse(
            id: id,
            place: place.location,
            verses: place.verses,
            isNarek: place.isNarek,
            hearts: hearts,
            mark: mark,
            tags: VerseTag.allCases.filter { own.contains($0) || guessed.contains($0) },
            date: dates.max(),
            isLong: length > 320
        )
    }

    /// Стих с заметкой в том виде, в каком хранится сердечко
    private static func item(from mark: VerseAnnotation) -> FavoriteItem {
        FavoriteItem(
            id: mark.id,
            isDailyVerse: false,
            bookId: mark.bookId,
            chapter: mark.chapter,
            verseNumber: mark.verseNumber,
            textHy: mark.textHy,
            textHyArarat: mark.textHyArarat,
            textRu: mark.textRu,
            textEn: mark.textEn,
            refHy: mark.reference(for: .armenian),
            refRu: mark.reference(for: .russian),
            refEn: mark.reference(for: .english)
        )
    }

    // MARK: Место в Библии

    /// У стиха из Библии место записано числами, у стиха дня его приходится искать по подписи
    private func place(of item: FavoriteItem) -> Place {
        if let known = places[item.id] { return known }
        let place: Place
        if let bookId = item.bookId, let chapter = item.chapter {
            place = Place(
                location: ScriptureLocation(bookId: bookId, chapter: chapter, verse: item.verseNumber),
                verses: item.verseNumber.map { "\($0)" } ?? "",
                isNarek: false
            )
        } else {
            let verse = BibleVerse(
                id: item.id, textHy: "", textRu: "", textEn: "", refHy: item.refHy, refRu: item.refRu, refEn: item.refEn
            )
            let location = ScriptureLocator.location(for: verse)
            place = Place(
                location: location,
                verses: location?.verse.map { Self.span(in: item.refEn, from: $0) } ?? "",
                isNarek: ScriptureLocator.isNarekatsi(verse)
            )
        }
        places[item.id] = place
        return place
    }

    /// «4-8» из «1 Corinthians 13:4-8». Если в подписи один стих, это просто его номер
    private static func span(in reference: String, from verse: Int) -> String {
        guard let colon = reference.firstIndex(of: ":") else { return "\(verse)" }
        let tail = reference[reference.index(after: colon)...].prefix(while: { $0.isNumber || "-–:,".contains($0) })
        guard Int(tail.prefix(while: { $0.isNumber })) == verse else { return "\(verse)" }
        return String(tail)
    }

    // MARK: Хоран

    /// Номер сегодняшнего дня по календарю на телефоне
    static var today: Int {
        Calendar.current.ordinality(of: .day, in: .era, for: Date()) ?? 0
    }

    /// Очередь, в которой хоран показывает стихи: каждый день он открывается следующим, пока не пройдёт все.
    /// Длинные молитвы в неё попадают, только если ничего короче нет
    func turn(of verses: [SavedVerse], on day: Int) -> [SavedVerse] {
        let short = verses.filter { !$0.isLong }
        let line = (short.isEmpty ? verses : short)
            .map { (verse: $0, number: Self.shuffled($0.id)) }
            .sorted { $0.number < $1.number }
            .map { $0.verse }
        guard !line.isEmpty else { return [] }
        // Рядом что-то добавили или убрали — сегодняшний стих остаётся на месте
        var start = day % line.count
        if let opening, opening.day == day, let index = line.firstIndex(where: { $0.id == opening.id }) {
            start = index
        }
        opening = (day: day, id: line[start].id)
        return Array(line[start...] + line[..<start])
    }

    /// Число, которое у одной строки всегда одинаковое: обычный `Hasher` при каждом запуске даёт другое
    private static func shuffled(_ text: String) -> UInt64 {
        var number: UInt64 = 0xCBF2_9CE4_8422_2325
        for byte in text.utf8 {
            number = (number ^ UInt64(byte)) &* 0x0000_0100_0000_01B3
        }
        number ^= number >> 33
        number = number &* 0xFF51_AFD7_ED55_8CCD
        return number ^ (number >> 33)
    }

    // MARK: С чего начать

    /// Известные стихи, которые можно сохранить одним нажатием, пока своих почти нет
    func starters(besides saved: [SavedVerse]) -> [SavedVerse] {
        if samples.isEmpty {
            samples = [(20, 3, 5), (43, 14, 27), (23, 26, 3), (43, 3, 16)].compactMap { bookId, chapter, verse in
                BibleDatabase.shared.getVerseText(bookId: bookId, chapter: chapter, verse: verse).map { Self.starter($0) }
            }
        }
        let known = Set(saved.map(\.id))
        return samples.filter { !known.contains($0.id) }
    }

    private static func starter(_ verse: BibleVerseText) -> SavedVerse {
        let location = ScriptureLocation(bookId: verse.bookId, chapter: verse.chapter, verse: verse.verseNumber)
        let item = FavoriteItem(
            id: UUID(),
            isDailyVerse: false,
            bookId: verse.bookId,
            chapter: verse.chapter,
            verseNumber: verse.verseNumber,
            textHy: verse.textHy,
            textHyArarat: verse.textHyArarat,
            textRu: verse.textRu,
            textEn: verse.textEn,
            refHy: "",
            refRu: "",
            refEn: ""
        )
        let place = Place(location: location, verses: "\(verse.verseNumber)", isNarek: false)
        return entry(id: key(verse.bookId, verse.chapter, verse.verseNumber), place: place, hearts: [item], mark: nil)
    }
}

// MARK: - Порядок
enum SavedVerseOrder: String, CaseIterable, Identifiable {
    case recent
    case books

    var id: String { rawValue }

    func title(for language: AppLanguage) -> String {
        switch self {
        case .recent: return language.pick(hy: "Սկզբում՝ նորերը", ru: "Сначала новые", en: "Newest first")
        case .books: return language.pick(hy: "Ըստ Աստվածաշնչի գրքերի", ru: "По книгам Библии", en: "By book of the Bible")
        }
    }
}

/// Стихи одной книги Библии. Молитвы и строки «в духе Нарекаци» собраны в последней группе
struct SavedVerseGroup: Identifiable {
    let id: Int
    let title: String
    let verses: [SavedVerse]

    static func byBook(_ verses: [SavedVerse], language: AppLanguage) -> [SavedVerseGroup] {
        let outside = Int.max
        let books = Dictionary(grouping: verses) { $0.place?.bookId ?? outside }
        return books.keys.sorted().map { bookId in
            SavedVerseGroup(
                id: bookId,
                title: BibleBookNames.name(of: bookId, for: language) ?? "category_prayers".localized(for: language),
                verses: (books[bookId] ?? []).sorted(by: isEarlier)
            )
        }
    }

    /// Какой из двух стихов стоит в книге раньше
    private static func isEarlier(_ first: SavedVerse, _ second: SavedVerse) -> Bool {
        let one = (first.place?.chapter ?? 0, first.place?.verse ?? 0)
        let two = (second.place?.chapter ?? 0, second.place?.verse ?? 0)
        return one == two ? first.id < second.id : one < two
    }
}

// MARK: - Что показать
enum SavedVerseFilter: Hashable {
    case all, notes, markers
    case theme(VerseTag)

    struct Option: Identifiable {
        let filter: SavedVerseFilter
        let count: Int

        var id: SavedVerseFilter { filter }
    }

    func accepts(_ verse: SavedVerse) -> Bool {
        switch self {
        case .all: return true
        case .notes: return !verse.note.isEmpty
        case .markers: return verse.markerHex != nil
        case .theme(let tag): return verse.tags.contains(tag)
        }
    }

    func title(for language: AppLanguage) -> String {
        switch self {
        case .all: return "notes_tab_all".localized(for: language)
        case .notes: return "notes_tab_notes".localized(for: language)
        case .markers: return "notes_tab_highlights".localized(for: language)
        case .theme(let tag): return tag.localizedTitle(for: language)
        }
    }

    /// Только то, что здесь есть и что меньше всего списка: заметки, маркеры, потом темы, которых больше.
    /// Пусто, если стихов мало или выбирать не из чего
    static func options(for verses: [SavedVerse]) -> [Option] {
        guard verses.count >= 4 else { return [] }
        func option(_ filter: SavedVerseFilter) -> Option {
            Option(filter: filter, count: verses.filter(filter.accepts).count)
        }
        let themes = VerseTag.allCases.map { option(.theme($0)) }.enumerated()
            .sorted { $0.element.count == $1.element.count ? $0.offset < $1.offset : $0.element.count > $1.element.count }
            .map { $0.element }
        let parts = ([option(.notes), option(.markers)] + themes).filter { $0.count > 0 && $0.count < verses.count }
        return parts.isEmpty ? [] : [Option(filter: .all, count: verses.count)] + parts
    }
}

// MARK: - Поиск
extension Array where Element == SavedVerse {
    /// Все слова запроса должны найтись в стихе, подписи или заметке
    func matching(_ query: String, language: AppLanguage) -> [SavedVerse] {
        let words = query.split(whereSeparator: \.isWhitespace).map(String.init)
        guard !words.isEmpty else { return self }
        return filter { verse in
            let text = "\(verse.text(for: language)) \(verse.reference(for: language)) \(verse.note)"
            return words.allSatisfy { text.localizedStandardContains($0) }
        }
    }
}
