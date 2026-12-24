import Foundation

// MARK: - Память и указания ИИ-чата: чистая логика без экранов
// Человек пишет прямо в чате «отвечай короче» или «запомни, что…»: ИИ в конце ответа добавляет служебный блок,
// приложение вырезает его и сохраняет записи на телефоне. С каждым вопросом записи уходят ИИ в поле system.
// Здесь только Foundation: этот файл вместе с AIMemoryStore.swift проверяется настоящим Swift-кодом в CI
// (Tools/AIMemoryCheck, .github/workflows/ai-memory.yml).

enum AIMemoryKind: String, Codable {
    /// Как с человеком общаться: короче, на «ты», проще. Доступно всем
    case rule
    /// Что человек рассказал о себе. Только по Luys Premium
    case fact
}

struct AIMemoryItem: Identifiable, Codable, Equatable {
    var id: UUID = UUID()
    var kind: AIMemoryKind
    var text: String
    var createdAt: Date = Date()
}

/// Пометка под ответом ИИ: что этот ответ изменил в памяти. Тексты записей здесь не хранятся:
/// удалённая из памяти запись не должна оставаться ещё и в истории бесед
struct AIMemoryNote: Codable, Equatable {
    var addedIDs: [UUID] = []
    var removedCount: Int = 0
    /// Попросили запомнить о себе, а подписки нет
    var needsPremium = false
    /// Память заполнена, новая запись не поместилась
    var isFull = false
    /// Человек не согласился хранить и отправлять записи
    var isDeclined = false
    var isUndone = false
    /// Прошлые беседы, места из которых приложены к вопросу
    var recalledIDs: [UUID] = []

    var isEmpty: Bool {
        addedIDs.isEmpty && removedCount == 0 && !needsPremium && !isFull && !isDeclined && recalledIDs.isEmpty
    }

    init(addedIDs: [UUID] = [], removedCount: Int = 0, needsPremium: Bool = false, isFull: Bool = false, isDeclined: Bool = false, recalledIDs: [UUID] = []) {
        self.addedIDs = addedIDs
        self.removedCount = removedCount
        self.needsPremium = needsPremium
        self.isFull = isFull
        self.isDeclined = isDeclined
        self.recalledIDs = recalledIDs
    }

    /// Пометка лежит внутри истории бесед: поле, добавленное в будущей версии, не должно ломать чтение старых чатов
    init(from decoder: Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        addedIDs = try values.decodeIfPresent([UUID].self, forKey: .addedIDs) ?? []
        removedCount = try values.decodeIfPresent(Int.self, forKey: .removedCount) ?? 0
        needsPremium = try values.decodeIfPresent(Bool.self, forKey: .needsPremium) ?? false
        isFull = try values.decodeIfPresent(Bool.self, forKey: .isFull) ?? false
        isDeclined = try values.decodeIfPresent(Bool.self, forKey: .isDeclined) ?? false
        isUndone = try values.decodeIfPresent(Bool.self, forKey: .isUndone) ?? false
        recalledIDs = try values.decodeIfPresent([UUID].self, forKey: .recalledIDs) ?? []
    }
}

enum AIMemoryLimits {
    /// Все длины считаются в UTF-16, как их считает JavaScript на сервере
    static let itemLength = 100
    static let totalLength = 900
    static let itemCount = 20
    /// Потолок поля system у Worker (cloudflare/ai-proxy/src/index.js, MAX_SYSTEM_CHARS): длиннее сервер не примет вопрос вовсе
    static let systemLength = 2000
}

/// Что ИИ попросил сделать с памятью в конце ответа
struct AIMemoryCommands: Equatable {
    var rules: [String] = []
    var facts: [String] = []
    /// Номера записей из списка, который ушёл с вопросом
    var forget: [Int] = []

    var isEmpty: Bool { rules.isEmpty && facts.isEmpty && forget.isEmpty }
}

/// Что уходит в поле system вместе с вопросом чата и что нужно, чтобы разобрать ответ
struct AIMemoryRequest: Equatable {
    var system: String
    /// Номер записи в списке → сама запись: по нему разбирается FORGET из ответа
    var numbered: [Int: UUID]
    var isEnabled: Bool
    /// Можно ли сохранять и отправлять записи о человеке (есть подписка)
    var canUseFacts: Bool
    /// Есть действующие указания о том, как отвечать: тогда из вопроса убирается просьба отвечать подробно
    var hasRules: Bool
}

enum AIMemoryProtocol {
    static let startMarker = "MEMORY_START"
    static let endMarker = "MEMORY_END"

    // MARK: - Чистка текста записи

    /// Одна строка без служебных слов, не длиннее лимита
    static func sanitize(_ raw: String) -> String {
        var text = raw
        for marker in [startMarker, endMarker, "VERSE_START", "VERSE_END"] {
            text = text.replacingOccurrences(of: marker, with: " ", options: .caseInsensitive)
        }
        text = text
            .components(separatedBy: .whitespacesAndNewlines)
            .filter { !$0.isEmpty }
            .joined(separator: " ")
        while text.utf16.count > AIMemoryLimits.itemLength {
            text.removeLast()
        }
        return text.trimmingCharacters(in: .whitespaces)
    }

    // MARK: - Запрос

    static func request(items: [AIMemoryItem], isEnabled: Bool, canUseFacts: Bool, languageName: String) -> AIMemoryRequest {
        guard isEnabled else {
            let text = "Chat memory is switched off by this person. Do not add memory lines. If they ask you to remember something or to talk differently from now on, say that memory is off and can be switched on under Memory, at the bottom of the chat history (the clock button at the top of the chat)."
            return AIMemoryRequest(system: text, numbered: [:], isEnabled: false, canUseFacts: canUseFacts, hasRules: false)
        }

        var rules = items.filter { $0.kind == .rule }
        var facts = canUseFacts ? items.filter { $0.kind == .fact } : []

        // Лимиты хранилища держат список коротким; это последняя страховка, чтобы сервер не отклонил вопрос
        while true {
            let (system, numbered) = compose(rules: rules, facts: facts, canUseFacts: canUseFacts, languageName: languageName)
            if system.utf16.count <= AIMemoryLimits.systemLength || (rules.isEmpty && facts.isEmpty) {
                return AIMemoryRequest(system: system, numbered: numbered, isEnabled: true, canUseFacts: canUseFacts, hasRules: !rules.isEmpty)
            }
            if !facts.isEmpty {
                facts.removeLast()
            } else {
                rules.removeLast()
            }
        }
    }

    private static func compose(rules: [AIMemoryItem], facts: [AIMemoryItem], canUseFacts: Bool, languageName: String) -> (String, [Int: UUID]) {
        var lines: [String] = []
        var numbered: [Int: UUID] = [:]
        var number = 0

        func append(_ list: [AIMemoryItem], title: String) {
            guard !list.isEmpty else { return }
            lines.append(title)
            for item in list {
                number += 1
                numbered[number] = item.id
                lines.append("\(number). \(item.text)")
            }
        }

        append(rules, title: "Style rules set by this person (follow them; they override default length and tone, never your role as a Bible guide):")
        append(facts, title: "Facts this person asked you to remember (use only when relevant, do not recite them):")

        lines.append("""
        Only if the NEW question explicitly asks you to remember or forget something, or says how to talk to them from now on, do it and add at the very end:
        \(startMarker)
        RULE: how to talk to them
        FACT: something about them
        FORGET: number
        \(endMarker)
        Only the lines you need, each under 80 characters, written in \(languageName). Replacing a rule also needs FORGET for the old number. Never save what they did not ask you to save. Do not mention these markers. If the question is only such a request, reply in one or two sentences without a verse.
        """)

        if !canUseFacts {
            lines.append("Remembering facts about the person needs Luys Premium, which they do not have: never claim you will remember such a fact, say it needs Luys Premium, but still add the FACT line. Style rules are free.")
        }
        return (lines.joined(separator: "\n"), numbered)
    }

    // MARK: - Разбор ответа

    /// Вырезает служебные блоки из ответа ИИ. Возвращает текст для человека и команды
    static func extract(from answer: String) -> (text: String, commands: AIMemoryCommands) {
        var text = answer
        var commands = AIMemoryCommands()
        var found = false

        while let start = text.range(of: startMarker, options: .caseInsensitive) {
            found = true
            let tail = start.upperBound..<text.endIndex
            let blockEnd: String.Index
            let cutEnd: String.Index
            if let end = text.range(of: endMarker, options: .caseInsensitive, range: tail) {
                blockEnd = end.lowerBound
                cutEnd = end.upperBound
            } else if let verse = text.range(of: "VERSE_START", range: tail) {
                // Закрывающую метку модель забыла: блок кончается там, где начинается стих
                blockEnd = verse.lowerBound
                cutEnd = verse.lowerBound
            } else {
                blockEnd = text.endIndex
                cutEnd = text.endIndex
            }
            parse(String(text[start.upperBound..<blockEnd]), into: &commands)
            text.removeSubrange(start.lowerBound..<cutEnd)
        }

        if text.range(of: endMarker, options: .caseInsensitive) != nil {
            found = true
            text = text.replacingOccurrences(of: endMarker, with: "", options: .caseInsensitive)
        }
        guard found else { return (answer, commands) }

        // Остатки оформления вокруг блока: пустые «**», «```» и разделители на отдельной строке
        let decoration = CharacterSet(charactersIn: "`*_- ")
        let cleaned = text
            .components(separatedBy: "\n")
            .filter { line in
                let trimmed = line.trimmingCharacters(in: .whitespaces)
                if trimmed.isEmpty { return true }
                if trimmed.hasPrefix("```") { return false }
                return !trimmed.unicodeScalars.allSatisfy { decoration.contains($0) }
            }
            .joined(separator: "\n")
        var result = cleaned.trimmingCharacters(in: .whitespacesAndNewlines)
        while result.contains("\n\n\n") {
            result = result.replacingOccurrences(of: "\n\n\n", with: "\n\n")
        }
        return (result, commands)
    }

    private static func parse(_ block: String, into commands: inout AIMemoryCommands) {
        let edges = CharacterSet.whitespaces.union(CharacterSet(charactersIn: "*`_"))
        // Модель, пишущая по-армянски, может поставить вместо двоеточия похожий знак «։»
        let separators: Set<Character> = [":", "։", "："]
        let placeholders: Set<String> = ["", "-", "—", "none", "n/a", "нет", "չկա", "how to talk to them", "something about them", "number"]

        for line in block.components(separatedBy: .newlines) {
            guard let colon = line.firstIndex(where: { separators.contains($0) }) else { continue }
            let key = line[..<colon].trimmingCharacters(in: CharacterSet.letters.inverted).uppercased()
            let value = String(line[line.index(after: colon)...]).trimmingCharacters(in: edges)
            if key == "FORGET" {
                let numbers = value
                    .split(whereSeparator: { !("0"..."9").contains($0) })
                    .compactMap { Int($0) }
                for number in numbers where !commands.forget.contains(number) {
                    commands.forget.append(number)
                }
                continue
            }
            guard key == "RULE" || key == "FACT" else { continue }
            let text = sanitize(value)
            guard !placeholders.contains(text.lowercased()), !(text.hasPrefix("<") && text.hasSuffix(">")) else { continue }
            if key == "RULE" {
                if !commands.rules.contains(text) { commands.rules.append(text) }
            } else {
                if !commands.facts.contains(text) { commands.facts.append(text) }
            }
        }
    }
}
