import Foundation

// MARK: - Разбор ответа чата
/// Сервер присылает ответ одним текстом: стихи между VERSE_START и VERSE_END, вокруг них объяснение, иногда с разметкой Markdown.
/// Здесь стихи отделяются от объяснения, а объяснение делится на абзацы. Только Foundation: проверяет тест
/// (Tests/ScriptureSearchTests, CI «Scripture Search»).
enum AIAnswerParser {
    static let startMarker = "VERSE_START"
    static let endMarker = "VERSE_END"

    /// Стих, как его написал ИИ. Настоящий текст берётся потом из Библии приложения (QuotedVerseFinder.swift)
    struct Quote: Equatable {
        let text: String
        /// Подпись на языке ответа: «Псалом 46:1»
        let reference: String
        /// То же место по-английски: «Psalms 46:1»
        let code: String?
    }

    // MARK: Стихи и объяснение

    static func split(_ answer: String) -> (text: String, quotes: [Quote]) {
        // Метки бывают в одной строке со стихом: ставим каждую на свою
        let lines = answer
            .replacingOccurrences(of: "\r\n", with: "\n")
            .replacingOccurrences(of: startMarker, with: "\n\(startMarker)\n", options: .caseInsensitive)
            .replacingOccurrences(of: endMarker, with: "\n\(endMarker)\n", options: .caseInsensitive)
            .components(separatedBy: "\n")

        var text: [String] = []
        var quotes: [Quote] = []
        var block: [String]?
        for line in lines {
            switch line {
            case startMarker:
                // Прошлый блок так и не закрыли
                if let open = block { finish(open, isClosed: false, quotes: &quotes, text: &text) }
                block = []
            case endMarker:
                if let open = block { finish(open, isClosed: true, quotes: &quotes, text: &text) }
                block = nil
            default:
                if block != nil {
                    block?.append(line)
                } else {
                    // От «**VERSE_START**» остаются строки из одних звёздочек
                    text.append(line.allSatisfy({ "*_` ".contains($0) }) ? "" : line)
                }
            }
        }
        if let open = block { finish(open, isClosed: false, quotes: &quotes, text: &text) }

        var joined = text.joined(separator: "\n").trimmingCharacters(in: .whitespacesAndNewlines)
        while joined.contains("\n\n\n") {
            joined = joined.replacingOccurrences(of: "\n\n\n", with: "\n\n")
        }
        return (joined, quotes)
    }

    /// Стихи из строк между метками. Стих мог занять несколько строк: собираем их, пока не встретится подпись после «|»
    private static func finish(_ lines: [String], isClosed: Bool, quotes: inout [Quote], text: inout [String]) {
        var gathered = ""
        var found = 0
        for (index, line) in lines.enumerated() {
            let trimmed = line.trimmingCharacters(in: .whitespaces)
            if !isClosed, found > 0, !trimmed.contains("|") {
                // Закрывающей метки нет: после стиха пошло объяснение
                text.append("")
                text.append(contentsOf: lines[index...])
                return
            }
            guard !trimmed.isEmpty else { continue }
            gathered += gathered.isEmpty ? trimmed : " " + trimmed
            if let quote = quote(in: gathered) ?? (trimmed.hasSuffix(")") ? quoteWithBrackets(in: gathered) : nil) {
                quotes.append(quote)
                found += 1
                gathered = ""
            }
        }
        guard !gathered.isEmpty else { return }
        if let quote = quoteWithBrackets(in: gathered) {
            quotes.append(quote)
        } else if found == 0 {
            text.append(gathered)
        }
    }

    /// «Текст | Подпись | Reference»
    private static func quote(in line: String) -> Quote? {
        let parts = line.components(separatedBy: "|").map { tidy($0) }
        guard parts.count >= 2, !parts[0].isEmpty, parts[1].contains(where: { $0.isNumber }) else { return nil }
        let code = parts.count > 2 && !parts[2].isEmpty ? parts[2] : nil
        return Quote(text: withoutListMark(parts[0]), reference: parts[1], code: code)
    }

    /// «Текст (Псалом 46:1)»: подпись в скобках вместо черты
    private static func quoteWithBrackets(in line: String) -> Quote? {
        guard let open = line.lastIndex(of: "("), let close = line.lastIndex(of: ")"), open < close else { return nil }
        let reference = String(line[line.index(after: open)..<close])
        let text = withoutListMark(tidy(String(line[..<open])))
        guard !text.isEmpty, reference.contains(where: { $0.isNumber }) else { return nil }
        return Quote(text: text, reference: tidy(reference), code: nil)
    }

    private static func tidy(_ part: String) -> String {
        part.trimmingCharacters(in: CharacterSet(charactersIn: " \t*_`\"“”„«»[]"))
    }

    private static func withoutListMark(_ line: String) -> String {
        listItem(line).map { tidy($0.text) } ?? line
    }

    // MARK: Абзацы объяснения

    struct Run: Equatable {
        let text: String
        let isStrong: Bool
    }

    struct Block: Equatable {
        enum Kind: Equatable {
            case paragraph
            case heading
            /// Пункт списка: «1.» или «•»
            case item(String)
        }

        let kind: Kind
        let runs: [Run]
    }

    /// Абзацы, заголовки и пункты списков. Разметка Markdown уходит, жирные слова остаются выделенными
    static func blocks(in text: String) -> [Block] {
        var result: [Block] = []
        var paragraph: [String] = []

        func add(_ kind: Block.Kind, _ words: String) {
            let pieces = runs(in: words)
            if !pieces.isEmpty {
                result.append(Block(kind: kind, runs: pieces))
            }
        }
        func closeParagraph() {
            add(.paragraph, paragraph.joined(separator: "\n"))
            paragraph = []
        }

        for raw in text.components(separatedBy: "\n") {
            var line = raw.trimmingCharacters(in: .whitespaces)
            while line.hasPrefix(">") {
                line = String(line.dropFirst()).trimmingCharacters(in: .whitespaces)
            }
            // Пустая строка или черта «---» кончает абзац
            if line.allSatisfy({ "-*_ ".contains($0) }) {
                closeParagraph()
            } else if line.hasPrefix("#") {
                closeParagraph()
                add(.heading, String(line.drop { $0 == "#" }).trimmingCharacters(in: .whitespaces))
            } else if let item = listItem(line) {
                closeParagraph()
                add(.item(item.marker), item.text)
            } else {
                paragraph.append(line)
            }
        }
        closeParagraph()
        return result
    }

    /// Тот же текст без разметки: для копирования и для строки в истории бесед
    static func plain(_ text: String) -> String {
        blocks(in: text).map { block -> String in
            let words = block.runs.map { $0.text }.joined()
            if case .item(let marker) = block.kind { return "\(marker) \(words)" }
            return words
        }.joined(separator: "\n\n")
    }

    /// Начало пункта списка: «1. », «2) », «- », «* », «• »
    private static func listItem(_ line: String) -> (marker: String, text: String)? {
        guard let space = line.firstIndex(of: " ") else { return nil }
        let mark = line[..<space]
        let text = String(line[space...]).trimmingCharacters(in: .whitespaces)
        guard !text.isEmpty else { return nil }
        if ["-", "*", "•"].contains(String(mark)) { return ("•", text) }
        guard mark.count <= 3, let last = mark.last, last == "." || last == ")", let number = Int(mark.dropLast()) else { return nil }
        return ("\(number).", text)
    }

    /// Жирное между «**», остальные звёздочки и обратные кавычки убираются
    private static func runs(in text: String) -> [Run] {
        let parts = text.components(separatedBy: "**")
        // Нечётная звёздочка без пары: выделять нечего
        let isPaired = parts.count % 2 == 1
        var result: [Run] = []
        for (index, part) in parts.enumerated() {
            let clean = part.filter { $0 != "*" && $0 != "`" }
            guard !clean.isEmpty else { continue }
            result.append(Run(text: clean, isStrong: isPaired && index % 2 == 1))
        }
        return result
    }
}
