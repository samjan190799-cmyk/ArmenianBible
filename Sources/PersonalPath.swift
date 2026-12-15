import Foundation

// MARK: - «Личный путь»: данные и правила (хранилище в PersonalPathStore.swift, запрос к ИИ в PersonalPathService.swift,
// экран в PersonalPathView.swift)
// Человек выбирает, что у него на сердце, а ИИ составляет путь на семь дней: на каждый день отрывок из Писания,
// короткая мысль и вопрос на вечер. ИИ присылает только ссылки и свои слова. Текст отрывка всегда берётся из офлайн-Библии
// приложения, поэтому выдуманной цитаты не бывает, а несуществующие ссылки отбрасываются (как в ИИ-уровнях игры «Собери стих»).

// MARK: - Тема пути
/// Тема остаётся на телефоне и в аналитику не уходит: это личное (утрата, болезнь)
enum PathTopic: String, CaseIterable, Identifiable, Codable {
    case anxiety
    case grief
    case illness
    case gratitude
    case decision
    case family
    case fasting

    var id: String { rawValue }

    var symbol: String {
        switch self {
        case .anxiety: return "wind"
        case .grief: return "cloud.rain"
        case .illness: return "cross.case"
        case .gratitude: return "sun.max"
        case .decision: return "arrow.triangle.branch"
        case .family: return "person.2"
        case .fasting: return "moon.stars"
        }
    }

    func title(_ language: AppLanguage) -> String {
        switch self {
        case .anxiety: return language.pick(hy: "Անհանգստություն", ru: "Тревога", en: "Anxiety")
        case .grief: return language.pick(hy: "Կորուստ և սուգ", ru: "Утрата и скорбь", en: "Loss and grief")
        case .illness: return language.pick(hy: "Հիվանդություն", ru: "Болезнь", en: "Illness")
        case .gratitude: return language.pick(hy: "Շնորհակալություն", ru: "Благодарность", en: "Gratitude")
        case .decision: return language.pick(hy: "Դժվար որոշում", ru: "Трудное решение", en: "A hard decision")
        case .family: return language.pick(hy: "Ընտանիք", ru: "Семья", en: "Family")
        case .fasting: return language.pick(hy: "Պահք", ru: "Пост", en: "Fasting")
        }
    }

    /// Что сказать ИИ о теме (по-английски: так он понимает точнее)
    var promptHint: String {
        switch self {
        case .anxiety:
            return "anxiety and worry; the person longs for peace and trust in God"
        case .grief:
            return "the loss of a loved one and grief; comfort and the hope of the resurrection, without promising quick relief"
        case .illness:
            return "illness, the person's own or a loved one's; strength, patience and hope. Never promise healing and never suggest that illness is a punishment"
        case .gratitude:
            return "gratitude and praise; noticing God's gifts in ordinary days"
        case .decision:
            return "a hard decision; asking God for wisdom and a clear conscience"
        case .family:
            return "family life: love at home, patience, forgiveness and reconciliation"
        case .fasting:
            return "the season of fasting; repentance, prayer, mercy and humility"
        }
    }
}

// MARK: - Отрывок
/// Отрывок из одного или нескольких стихов подряд одной главы. Номер книги по bible.db (1…66)
struct PathPassage: Codable, Hashable {
    let bookId: Int
    let chapter: Int
    let verseFrom: Int
    let verseTo: Int

    /// «Псалтирь 23:1–4»
    func reference(for language: AppLanguage) -> String {
        guard let book = BibleDatabase.shared.getBook(id: bookId) else { return "" }
        let name: String
        switch language {
        case .armenian: name = book.nameHy
        case .russian: name = book.nameRu
        case .english: name = book.nameEn
        }
        let last = max(verseFrom, verseTo)
        let place = last > verseFrom ? "\(chapter):\(verseFrom)\u{2013}\(last)" : "\(chapter):\(verseFrom)"
        return "\(name) \(place)"
    }

    /// Настоящий текст из офлайн-Библии на языке человека
    func text(for language: AppLanguage) -> String {
        var parts: [String] = []
        for number in stride(from: verseFrom, through: max(verseFrom, verseTo), by: 1) {
            guard let verse = BibleDatabase.shared.getVerseText(bookId: bookId, chapter: chapter, verse: number) else { continue }
            let cleaned = VerseTextCleaner.clean(verse.text(for: language)).trimmingCharacters(in: .whitespacesAndNewlines)
            if !cleaned.isEmpty { parts.append(cleaned) }
        }
        return parts.joined(separator: " ")
    }

    func overlaps(_ other: PathPassage) -> Bool {
        bookId == other.bookId && chapter == other.chapter && verseFrom <= other.verseTo && other.verseFrom <= verseTo
    }
}

// MARK: - День и путь
struct PathDay: Codable, Hashable, Identifiable {
    /// Номер дня в пути, с единицы
    let number: Int
    let passage: PathPassage
    /// Короткая мысль на день (на языке, на котором был составлен путь)
    let thought: String
    /// Вопрос на вечер; может быть пустым
    let question: String

    var id: Int { number }
}

struct PersonalPath: Codable, Equatable, Identifiable {
    let id: UUID
    let topic: PathTopic
    let createdAt: Date
    var days: [PathDay]
    /// Номера дней, отмеченных прочитанными
    var completed: Set<Int>

    /// Все дни пути уже написаны (без подписки пишется только первый день)
    var isFullyWritten: Bool { days.count >= PersonalPathLogic.daysPerPath }

    /// Ближайший непрочитанный день из написанных
    var nextDay: PathDay? {
        days.sorted { $0.number < $1.number }.first { !completed.contains($0.number) }
    }

    /// Путь написан целиком и пройден до конца
    var isFinished: Bool {
        isFullyWritten && days.allSatisfy { completed.contains($0.number) }
    }

    var passages: [PathPassage] { days.map { $0.passage } }
}

// MARK: - Ответ ИИ до проверки
struct PathCandidate: Equatable {
    let bookId: Int
    let chapter: Int
    let verseFrom: Int
    let verseTo: Int
    /// Название книги, которое назвал ИИ: по нему проверяется, что номер книги не перепутан
    let bookName: String?
    let thought: String
    let question: String
}

// MARK: - Правила и запрос
enum PersonalPathLogic {
    /// Сколько дней в пути
    static let daysPerPath = 7
    /// Сколько лишних дней просить у ИИ: часть не пройдёт проверку по Библии
    static let extraCandidates = 2
    /// Самый длинный отрывок в стихах
    static let maxPassageVerses = 6
    /// Самый длинный отрывок в знаках (русский текст), чтобы день читался за пару минут
    static let maxPassageLength = 1100
    static let minThoughtLength = 20
    static let maxThoughtLength = 600
    static let maxQuestionLength = 240

    // MARK: Запрос к ИИ
    static func systemPrompt() -> String {
        """
        You write a short personal reading path for a Christian of the Armenian Apostolic Church. \
        You choose Bible passages from the standard 66-book canon (1 Genesis ... 39 Malachi, 40 Matthew ... 66 Revelation) \
        and write a brief reflection for each, in the spirit of the Holy Fathers of the Armenian Church. \
        Each passage is 1 to \(maxPassageVerses) consecutive verses of one chapter and must express a complete thought on its own. \
        Use both Testaments and many different books, the Psalms are welcome, and never repeat a passage. \
        Do not quote the Bible in the reflection: the app prints the verses itself. \
        The reflection ("thought") is 2 or 3 sentences, at most 45 words: warm, calm and concrete, addressed to "you". \
        The evening "question" is one short sentence that invites quiet prayer or self-examination. \
        Give no medical, legal or financial advice. Never promise healing or a particular outcome. \
        Never say that suffering is a punishment. Do not mention yourself, an app or AI. No markdown. \
        Answer with JSON only.
        """
    }

    static func languageName(_ language: AppLanguage) -> String {
        switch language {
        case .armenian: return "Armenian (modern Eastern Armenian, in Armenian script)"
        case .russian: return "Russian"
        case .english: return "English"
        }
    }

    /// `asked` дней просим у ИИ, из них первые `count` прошедших проверку пойдут в путь как дни `startDay`…
    static func userPrompt(topic: PathTopic, startDay: Int, count: Int, asked: Int, language: AppLanguage,
                           avoid: [PathPassage], memory: String?) -> String {
        let shape = #"{"days":[{"b":19,"n":"Psalms","c":23,"v":1,"to":4,"thought":"...","question":"..."}]}"#
        var text = "The person's situation: \(topic.promptHint). "
        if startDay <= 1 {
            text += "Write a new \(daysPerPath)-day path. "
        } else {
            text += "This continues a \(daysPerPath)-day path whose first \(startDay - 1) day(s) are already written. "
        }
        text += "Give \(asked) candidate days: the first \(count) valid ones are used as days \(startDay) to \(startDay + count - 1) in this order, "
        text += "so they must follow one another. "
        text += "The path as a whole: day 1 gently names the situation and gives a first step; the middle days deepen trust "
        text += "and suggest one small act each; day \(daysPerPath) gives thanks and sends the person on. "
        text += "Write \"thought\" and \"question\" in \(languageName(language)). "
        text += "Answer exactly in this shape: \(shape) "
        text += "where b is the book number, n the English book name, c the chapter, v the first verse and to the last verse "
        text += "(the same as v for a single verse)."
        if !avoid.isEmpty {
            let list = avoid.map { "\($0.bookId):\($0.chapter):\($0.verseFrom)-\(max($0.verseFrom, $0.verseTo))" }.joined(separator: ", ")
            text += " Do not use passages that overlap these (book:chapter:from-to): \(list)."
        }
        if let memory, !memory.isEmpty {
            text += " The person asked the guide to remember this about them: \(memory). Use it gently where it fits and never repeat it word for word."
        }
        return text
    }

    // MARK: Разбор ответа
    /// Дни из ответа ИИ: {"days":[{"b":19,"n":"Psalms","c":23,"v":1,"to":4,"thought":"…","question":"…"}]}.
    /// Ответ иногда приходит завёрнутым в блок кода
    static func parse(_ answer: String) -> [PathCandidate] {
        let cleaned = withoutFence(answer)
        guard let data = cleaned.data(using: .utf8),
              let object = try? JSONSerialization.jsonObject(with: data) else { return [] }
        var items: [Any] = []
        if let dictionary = object as? [String: Any], let list = dictionary["days"] as? [Any] {
            items = list
        } else if let list = object as? [Any] {
            items = list
        }
        var result: [PathCandidate] = []
        for item in items {
            guard let entry = item as? [String: Any],
                  let book = intValue(entry["b"]),
                  let chapter = intValue(entry["c"]),
                  let verse = intValue(entry["v"]),
                  let thought = entry["thought"] as? String else { continue }
            let last = intValue(entry["to"]) ?? verse
            result.append(PathCandidate(
                bookId: book,
                chapter: chapter,
                verseFrom: verse,
                verseTo: last,
                bookName: entry["n"] as? String,
                thought: thought,
                question: (entry["question"] as? String) ?? ""
            ))
        }
        return result
    }

    /// Число из JSON: целое, дробное или в кавычках; нелепые значения отбрасываются
    private static func intValue(_ value: Any?) -> Int? {
        if let number = value as? Int { return number }
        if let number = value as? Double, number.isFinite, abs(number) < 1_000_000 { return Int(number) }
        if let text = value as? String { return Int(text.trimmingCharacters(in: .whitespaces)) }
        return nil
    }

    private static func withoutFence(_ answer: String) -> String {
        var text = answer.trimmingCharacters(in: .whitespacesAndNewlines)
        guard text.hasPrefix("```") else { return text }
        if let newline = text.firstIndex(of: "\n") {
            text = String(text[text.index(after: newline)...])
        }
        if let fence = text.range(of: "```", options: .backwards) {
            text = String(text[..<fence.lowerBound])
        }
        return text.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    // MARK: Проверка по офлайн-Библии
    /// Слова ИИ в одну строку, без разметки и не длиннее предела. Слишком длинный текст без конца предложения не берём
    static func tidy(_ raw: String, limit: Int) -> String {
        let plain = raw
            .replacingOccurrences(of: "**", with: "")
            .replacingOccurrences(of: "`", with: "")
        let text = plain
            .components(separatedBy: .whitespacesAndNewlines)
            .filter { !$0.isEmpty }
            .joined(separator: " ")
        guard text.count > limit else { return text }
        let cut = String(text.prefix(limit))
        let stops: [Character] = [".", "!", "?", "\u{0589}", "\u{2026}"]
        if let index = cut.lastIndex(where: { stops.contains($0) }) {
            return String(cut[...index])
        }
        return ""
    }

    /// Проверяет ссылку от ИИ по Библии: книга и глава есть, название книги не перепутано, стихи существуют;
    /// отрывок обрезается до последнего стиха, который заканчивает мысль, и до разумной длины
    static func checkedPassage(for candidate: PathCandidate) -> PathPassage? {
        guard candidate.bookId >= 1, candidate.chapter >= 1, candidate.verseFrom >= 1,
              let book = BibleDatabase.shared.getBook(id: candidate.bookId),
              candidate.chapter <= book.chaptersCount else { return nil }
        if let name = candidate.bookName, !AIPuzzleLogic.namesMatch(name, book.nameEn) { return nil }

        let last = min(max(candidate.verseTo, candidate.verseFrom), candidate.verseFrom + maxPassageVerses - 1)
        var existing: [BibleVerseText] = []
        for number in candidate.verseFrom...last {
            guard let verse = BibleDatabase.shared.getVerseText(bookId: candidate.bookId, chapter: candidate.chapter, verse: number) else { break }
            existing.append(verse)
        }
        var end = existing.count
        while end > 0 {
            let length = existing[0..<end].reduce(0) { $0 + $1.textRu.count }
            if endsThought(existing[end - 1]) && length <= maxPassageLength { break }
            end -= 1
        }
        // Пустые стихи (в базе бывают пробелы) отрывком не считаем
        guard end > 0, existing[0..<end].reduce(0, { $0 + $1.textRu.count + $1.textEn.count }) >= 40 else { return nil }
        return PathPassage(bookId: candidate.bookId, chapter: candidate.chapter,
                           verseFrom: candidate.verseFrom, verseTo: candidate.verseFrom + end - 1)
    }

    /// Знаки, которыми заканчивается законченное предложение
    private static let sentenceEnds: Set<Character> = [".", "!", "?", "\u{2026}", "\u{00BB}", "\"", "\u{201D}", ")"]

    /// Стих заканчивает мысль: русский и английский текст кончаются точкой, а не запятой, двоеточием или «;».
    /// Мягче, чем VerseQuality.isMeaningful (тот выбирает «стих дня» и отбросил бы многие хорошие отрывки)
    private static func endsThought(_ verse: BibleVerseText) -> Bool {
        for raw in [verse.textRu, verse.textEn] {
            let text = VerseTextCleaner.clean(raw).trimmingCharacters(in: .whitespacesAndNewlines)
            if let last = text.last, !sentenceEnds.contains(last) { return false }
        }
        return true
    }

    /// Первые `count` дней, прошедших проверку: настоящий отрывок, нормальная мысль, без повторов и без уже занятых мест
    static func validated(_ candidates: [PathCandidate], startDay: Int, count: Int, avoiding: Set<PathPassage>) -> [PathDay] {
        var used = Array(avoiding)
        var days: [PathDay] = []
        for candidate in candidates {
            guard days.count < count else { break }
            let thought = tidy(candidate.thought, limit: maxThoughtLength)
            guard thought.count >= minThoughtLength,
                  let found = checkedPassage(for: candidate),
                  !used.contains(where: { $0.overlaps(found) }) else { continue }
            used.append(found)
            days.append(PathDay(
                number: startDay + days.count,
                passage: found,
                thought: thought,
                question: tidy(candidate.question, limit: maxQuestionLength)
            ))
        }
        return days
    }
}
