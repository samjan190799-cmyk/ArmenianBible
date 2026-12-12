import Foundation

// MARK: - Поиск по тексту стихов: слова запроса, запрос к FTS5, подсветка
// Чистая логика без базы и без интерфейса: её гоняют тесты в Tests/ScriptureSearchTests (CI «Scripture Search»).

/// Слова русского текста, в которых стоит «ё».
/// FTS5 ищет слова в том написании, в каком они лежат в базе: «ещё» и «еще» для неё два разных слова, а человек
/// считает их одним и пишет как придётся. В базе «ё» всего в сотне слов, поэтому сначала собираем их список
/// (`BibleTextSearchEngine`), а потом к каждому слову запроса добавляем нужные написания через «ИЛИ».
struct YoVocabulary {
    private var byFolded: [String: [String]] = [:]
    private var all: [String] = []

    init(words: [String]) {
        var seen = Set<String>()
        for raw in words {
            let word = raw.lowercased()
            guard word.contains("ё"), seen.insert(word).inserted else { continue }
            all.append(word)
            byFolded[BibleTextSearch.fold(word), default: []].append(word)
        }
    }

    var count: Int { all.count }

    /// Слова с «ё», которые после замены «ё» на «е» совпадают с `folded` («еще» → «ещё»)
    func forms(of folded: String) -> [String] {
        byFolded[folded] ?? []
    }

    /// Для последнего слова запроса, которое может быть началом слова: начала слов с «ё» такой же длины,
    /// отличающиеся от `folded` только «ё» вместо «е» («еще» → «ещё»; «ещ» ничего не меняет)
    func prefixForms(of folded: String) -> [String] {
        guard !folded.isEmpty else { return [] }
        var found: [String] = []
        for word in all where BibleTextSearch.fold(word).hasPrefix(folded) {
            let prefix = String(word.prefix(folded.count))
            if prefix != folded, !found.contains(prefix) { found.append(prefix) }
        }
        return found
    }
}

enum BibleTextSearch {
    /// Слово состоит из букв и цифр; всё остальное (пробелы, знаки, дефис) разделяет слова
    static func isWordCharacter(_ ch: Character) -> Bool {
        ch.isLetter || ch.isNumber
    }

    /// Нижний регистр, «ё» как «е»: так сравниваются слова запроса и слова стиха
    static func fold(_ text: String) -> String {
        text.lowercased().replacingOccurrences(of: "ё", with: "е")
    }

    /// Слова запроса в том виде, в каком они идут в поиск: «Господи, помилуй!» → [«господи», «помилуй»]
    static func queryWords(_ query: String) -> [String] {
        query
            .split(whereSeparator: { !BibleTextSearch.isWordCharacter($0) })
            .map { BibleTextSearch.fold(String($0)) }
    }

    /// Слова текста как они написаны (без приведения регистра)
    static func rawWords(_ text: String) -> [String] {
        text
            .split(whereSeparator: { !BibleTextSearch.isWordCharacter($0) })
            .map { String($0) }
    }

    /// Два запроса к FTS5 для одного набора слов
    struct FTSQueries: Equatable {
        /// Слова подряд, как в запросе (nil, если слово одно)
        let phrase: String?
        /// Все слова где угодно в стихе
        let allWords: String
    }

    /// Запросы к FTS5. В запрос идут только слова (буквы и цифры) в кавычках: знаки препинания в запросе FTS5 это синтаксис,
    /// и «Господи, помилуй» или «не убий!» раньше роняли запрос. Последнее слово может быть началом слова («возлюб» находит «возлюбил»).
    /// `yo` добавляет написания с «ё».
    static func ftsQueries(words: [String], yo: YoVocabulary) -> FTSQueries? {
        guard !words.isEmpty else { return nil }

        var spellingsPerWord: [[String]] = []
        var groups: [String] = []
        for (position, word) in words.enumerated() {
            let isLast = position == words.count - 1
            let extra = isLast ? yo.prefixForms(of: word) : yo.forms(of: word)
            let spellings = [word] + extra
            spellingsPerWord.append(spellings)
            let tokens = spellings.map { isLast ? "\"\($0)\"*" : "\"\($0)\"" }
            groups.append(tokens.count == 1 ? tokens[0] : "(" + tokens.joined(separator: " OR ") + ")")
        }
        let allWords = groups.joined(separator: " AND ")
        guard words.count > 1 else { return FTSQueries(phrase: nil, allWords: allWords) }

        // Фраза: каждое сочетание написаний («еще раз», «ещё раз»). Слишком много сочетаний не берём: только слова как набраны.
        let total = spellingsPerWord.reduce(1) { $0 * $1.count }
        var combinations: [[String]] = []
        if total > 8 {
            combinations = [spellingsPerWord.map { $0[0] }]
        } else {
            combinations = [[]]
            for spellings in spellingsPerWord {
                var next: [[String]] = []
                for combination in combinations {
                    for spelling in spellings { next.append(combination + [spelling]) }
                }
                combinations = next
            }
        }
        // «"слово слово" *»: звёздочка после кавычек делает последнее слово началом слова
        let phrase = combinations
            .map { "\"" + $0.joined(separator: " ") + "\" *" }
            .joined(separator: " OR ")
        return FTSQueries(phrase: phrase, allWords: allWords)
    }

    /// Куда в тексте стиха попали слова запроса (для подсветки): слово текста совпадает со словом запроса
    /// без учёта регистра и «ё», а последнее слово запроса может быть его началом.
    static func highlightRanges(in text: String, words: [String]) -> [Range<String.Index>] {
        guard let last = words.last else { return [] }
        let wanted = Set(words)
        let prefixAllowed = last.count >= 2
        var ranges: [Range<String.Index>] = []

        func matches(_ word: Substring) -> Bool {
            let folded = BibleTextSearch.fold(String(word))
            if wanted.contains(folded) { return true }
            return prefixAllowed && folded.hasPrefix(last)
        }

        var start: String.Index? = nil
        var position = text.startIndex
        while position < text.endIndex {
            if BibleTextSearch.isWordCharacter(text[position]) {
                if start == nil { start = position }
            } else if let begin = start {
                if matches(text[begin..<position]) { ranges.append(begin..<position) }
                start = nil
            }
            position = text.index(after: position)
        }
        if let begin = start, matches(text[begin..<text.endIndex]) {
            ranges.append(begin..<text.endIndex)
        }
        return ranges
    }
}
