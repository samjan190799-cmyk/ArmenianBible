import Foundation

// MARK: - Какой стих назвал ИИ
/// ИИ пишет стих по памяти: слова бывают из другого перевода, а псалмы то по русскому счёту, то по английскому.
/// Здесь по названному месту и по самим словам находится настоящий стих офлайн-Библии, и на экран идёт её текст.
/// Без базы и без экранов: тексты даёт `Library`, поэтому тот же код гоняет тест на настоящей bible.db
/// (Tests/ScriptureSearchTests, CI «Scripture Search»).
enum QuotedVerseFinder {
    struct Place: Hashable {
        let bookId: Int
        let chapter: Int
        let verseFrom: Int
        let verseTo: Int
    }

    /// Откуда берутся стихи
    struct Library {
        /// Стих во всех изданиях языка, на котором ответил ИИ; пусто, если такого стиха нет
        let texts: (_ bookId: Int, _ chapter: Int, _ verse: Int) -> [String]
        /// Стихи с этими словами
        let search: (_ words: String) -> [Place]
    }

    /// Больше стихов подряд на карточку не помещается
    static let longestPassage = 4

    private static let psalms = 19
    /// Названное место лучше соседнего, если слова подходят почти одинаково
    private static let namedBonus = 0.15
    private static let sameBookBonus = 0.1
    /// Слова цитаты точно из этого стиха
    private static let sure = 0.6
    /// Похоже на этот стих, только в другом переводе
    private static let likely = 0.3

    // MARK: Поиск

    /// `code` — место по-английски и по счёту английских Библий, как в нашей базе («Psalms 46:1»); `reference` — подпись
    /// на языке ответа. nil: такого стиха в Библии нет, показывать можно только слова самого ИИ
    static func find(quote: String, code: String?, reference: String, in library: Library) -> Place? {
        let coded = code.flatMap { place(in: $0) }
        let spoken = place(in: reference)
        var named: [Place] = []
        for candidate in [coded, spoken].compactMap({ $0 }) where !named.contains(candidate) {
            named.append(candidate)
        }
        let wanted = stems(of: quote)

        var best: Place?
        var top = 0.0
        var isNamed = false
        for candidate in named {
            if let score = likeness(of: candidate, to: wanted, in: library) {
                // Слова совпали почти целиком: соседей можно не смотреть
                if score >= 1 - namedBonus { return existing(candidate, in: library) }
                if best == nil || score + namedBonus > top {
                    best = candidate
                    top = score + namedBonus
                    isNamed = true
                }
            }
            for near in neighbours(of: candidate) {
                if let score = likeness(of: near, to: wanted, in: library), best == nil || score > top {
                    best = near
                    top = score
                    isNamed = false
                }
            }
        }

        if top < sure + (isNamed ? namedBonus : 0) {
            let books = Set(named.map { $0.bookId })
            for hit in hits(for: quote, in: library) {
                guard let score = likeness(of: hit, to: wanted, in: library), score >= sure else { continue }
                let rating = score + (books.contains(hit.bookId) ? sameBookBonus : 0)
                if rating > top + namedBonus {
                    best = hit
                    top = rating
                }
            }
        }

        if let best, top >= likely { return existing(best, in: library) }
        // Слова не узнались: у ИИ другой перевод. Верим месту, но не номеру псалма без английской подписи
        guard let first = named.first, !library.texts(first.bookId, first.chapter, first.verseFrom).isEmpty,
              first.bookId != psalms || coded != nil else { return nil }
        return existing(first, in: library)
    }

    /// Конец отрывка не дальше последнего стиха главы
    private static func existing(_ place: Place, in library: Library) -> Place {
        var last = place.verseTo
        while last > place.verseFrom, library.texts(place.bookId, place.chapter, last).isEmpty {
            last -= 1
        }
        return Place(bookId: place.bookId, chapter: place.chapter, verseFrom: place.verseFrom, verseTo: last)
    }

    /// Соседние стихи. У псалмов ещё и соседние номера: 45:2 по русскому счёту это 46:1 по английскому
    private static func neighbours(of place: Place) -> [Place] {
        let isPsalm = place.bookId == psalms
        let chapters = isPsalm ? [place.chapter + 1, place.chapter - 1, place.chapter] : [place.chapter]
        let shifts = isPsalm ? [0, -1, -2, 1] : [-1, 1, -2, 2]
        var result: [Place] = []
        for chapter in chapters where chapter >= 1 {
            for shift in shifts where chapter != place.chapter || shift != 0 {
                let verse = place.verseFrom + shift
                guard verse >= 1 else { continue }
                result.append(Place(bookId: place.bookId, chapter: chapter, verseFrom: verse, verseTo: place.verseTo + shift))
            }
        }
        return result
    }

    /// Стихи, в которых встречаются куски цитаты по четыре слова
    private static func hits(for quote: String, in library: Library) -> [Place] {
        let all = words(in: quote)
        var found: [Place] = []
        for start in stride(from: 0, to: max(1, all.count - 3), by: 3).prefix(6) {
            let part = all[start..<min(start + 4, all.count)]
            guard part.count >= 3 else { continue }
            for place in library.search(part.joined(separator: " ")).prefix(12) where !found.contains(place) {
                found.append(place)
            }
        }
        return found
    }

    // MARK: Сравнение слов

    /// Какая доля слов общая, от 0 до 1; nil — такого стиха нет
    private static func likeness(of place: Place, to wanted: Set<String>, in library: Library) -> Double? {
        var editions = library.texts(place.bookId, place.chapter, place.verseFrom)
        guard !editions.isEmpty else { return nil }
        for verse in stride(from: place.verseFrom + 1, through: place.verseTo, by: 1) {
            for (index, text) in library.texts(place.bookId, place.chapter, verse).enumerated() where index < editions.count {
                editions[index] += " " + text
            }
        }
        return editions.map { text -> Double in
            let verse = stems(of: text)
            let shorter = max(2.5, min(weight(of: wanted), weight(of: verse)))
            return weight(of: wanted.intersection(verse)) / shorter
        }.max()
    }

    /// Начала слов: так «ապավենը» и «ապավեն» считаются одним словом
    private static func stems(of text: String) -> Set<String> {
        Set(words(in: text).filter { $0.count >= 3 }.map { String($0.prefix(5)) })
    }

    /// Короткие слова («что», «բայց», «the») есть почти в каждом стихе и весят меньше
    private static func weight(of stems: Set<String>) -> Double {
        stems.reduce(0) { $0 + ($1.count >= 5 ? 1 : 0.4) }
    }

    private static func words(in text: String) -> [String] {
        var result: [String] = []
        var word = ""
        for character in text.lowercased() {
            if character.isLetter || character.isNumber {
                word.append(character == "ё" ? "е" : character)
            } else if "՛՜՞".contains(character) {
                // Армянские знаки ударения стоят внутри слова и его не разрывают
                continue
            } else if !word.isEmpty {
                result.append(word)
                word = ""
            }
        }
        if !word.isEmpty { result.append(word) }
        return result
    }

    // MARK: Подпись стиха

    private static let referencePattern = try? NSRegularExpression(
        pattern: #"^(.*?\p{L}.*?)\s*(\d{1,3})\s*[:.,։]\s*(\d{1,3})(?:\s*[-–—]\s*(\d{1,3}))?"#
    )

    /// «1 Коринфянам 13:4–7» → книга 46, глава 13, стихи 4–7. После чисел может стоять что угодно
    static func place(in reference: String) -> Place? {
        guard let match = referencePattern?.firstMatch(in: reference, range: NSRange(reference.startIndex..., in: reference)) else { return nil }
        func group(_ index: Int) -> String? {
            Range(match.range(at: index), in: reference).map { String(reference[$0]) }
        }
        guard let name = group(1), let bookId = book(named: name),
              let chapter = group(2).flatMap({ Int($0) }), let verse = group(3).flatMap({ Int($0) }),
              chapter >= 1, verse >= 1, chapter <= ScriptureQueryParser.chaptersCount(bookId: bookId) ?? 0 else { return nil }
        let end = max(verse, group(4).flatMap { Int($0) } ?? verse)
        return Place(bookId: bookId, chapter: chapter, verseFrom: verse, verseTo: min(end, verse + longestPassage - 1))
    }

    /// Название бывает в падеже («Исаии», «Մատթեոսի»): укорачиваем его, пока книга не узнаётся
    private static func book(named name: String) -> Int? {
        var text = name.trimmingCharacters(in: CharacterSet.alphanumerics.inverted)
        for _ in 0..<5 {
            if let id = ScriptureQueryParser.exactBookId(for: text) { return id }
            if case .books(let ids, _, _) = ScriptureQueryParser.interpret(text), ids.count == 1 { return ids[0] }
            guard text.count > 3 else { return nil }
            text.removeLast()
        }
        return nil
    }
}
