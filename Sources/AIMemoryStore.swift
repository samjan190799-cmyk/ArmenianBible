import Foundation
import Combine

// MARK: - Хранилище памяти ИИ-чата
// Записи лежат одним файлом в Application Support на этом телефоне: в iCloud (CloudSyncManager) и на сервер
// приложения они не попадают. Как и история чатов, всё работает на главном потоке.

/// Что получилось из команд одного ответа
struct AIMemoryOutcome: Equatable {
    var added: [AIMemoryItem] = []
    var removed: [AIMemoryItem] = []
    var needsPremium = false
    var isFull = false
}

final class AIMemoryStore: ObservableObject {
    static let shared = AIMemoryStore()

    @Published private(set) var items: [AIMemoryItem] = []
    /// Выключенная память: записи остаются, но не отправляются и не пополняются
    @Published private(set) var isEnabled = true
    /// Прикладывать ли места из прошлых бесед (AIChatRecall.swift). nil: человека ещё не спрашивали
    @Published private(set) var recall: Bool? = nil
    /// Что забыл ответ с этим номером: для кнопки «Отменить». Только до закрытия приложения
    private var forgotten: [UUID: [AIMemoryItem]] = [:]

    private let fileURL: URL

    private struct Saved: Codable {
        var isEnabled: Bool
        var items: [AIMemoryItem]
        /// Необязательное: в файле прежней сборки этого поля нет
        var recall: Bool?
    }

    /// `directory` задают только проверки в CI
    init(directory: URL? = nil) {
        let base = directory
            ?? FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? FileManager.default.temporaryDirectory
        try? FileManager.default.createDirectory(at: base, withIntermediateDirectories: true)
        fileURL = base.appendingPathComponent("AIMemory.json")
        if let data = try? Data(contentsOf: fileURL), let saved = try? JSONDecoder().decode(Saved.self, from: data) {
            isEnabled = saved.isEnabled
            items = saved.items
            recall = saved.recall
        }
    }

    // MARK: - Чтение

    func entries(of kind: AIMemoryKind) -> [AIMemoryItem] {
        items.filter { $0.kind == kind }
    }

    func request(canUseFacts: Bool, languageName: String) -> AIMemoryRequest {
        AIMemoryProtocol.request(items: items, isEnabled: isEnabled, canUseFacts: canUseFacts, languageName: languageName)
    }

    private var totalLength: Int {
        items.reduce(0) { $0 + $1.text.utf16.count }
    }

    private func contains(_ text: String, kind: AIMemoryKind) -> Bool {
        items.contains { $0.kind == kind && $0.text.lowercased() == text.lowercased() }
    }

    private func hasRoom(for text: String) -> Bool {
        items.count < AIMemoryLimits.itemCount && totalLength + text.utf16.count <= AIMemoryLimits.totalLength
    }

    // MARK: - Изменение

    func setEnabled(_ enabled: Bool) {
        isEnabled = enabled
        persist()
    }

    /// Ответ человека на окно согласия или переключатель на экране «Память»
    func setRecall(_ enabled: Bool) {
        recall = enabled
        persist()
    }

    /// Новая запись; nil, если текст пустой, такая уже есть или память заполнена
    @discardableResult
    func add(_ raw: String, kind: AIMemoryKind) -> AIMemoryItem? {
        let text = AIMemoryProtocol.sanitize(raw)
        guard !text.isEmpty, !contains(text, kind: kind), hasRoom(for: text) else { return nil }
        let item = AIMemoryItem(kind: kind, text: text)
        items.append(item)
        persist()
        return item
    }

    func remove(_ id: UUID) {
        items.removeAll { $0.id == id }
        persist()
    }

    /// «Забыть всё»
    func removeAll() {
        items = []
        forgotten = [:]
        persist()
    }

    /// Выполняет команды из ответа ИИ. Сначала забывает (так замена указания освобождает место), потом запоминает
    func apply(_ commands: AIMemoryCommands, numbered: [Int: UUID], canUseFacts: Bool) -> AIMemoryOutcome {
        var outcome = AIMemoryOutcome()
        guard isEnabled else { return outcome }

        let ids = Set(commands.forget.compactMap { numbered[$0] })
        if !ids.isEmpty {
            outcome.removed = items.filter { ids.contains($0.id) }
            items.removeAll { ids.contains($0.id) }
        }

        var wanted: [(AIMemoryKind, String)] = commands.rules.map { (AIMemoryKind.rule, $0) }
        if canUseFacts {
            wanted += commands.facts.map { (AIMemoryKind.fact, $0) }
        } else if !commands.facts.isEmpty {
            outcome.needsPremium = true
        }

        for (kind, raw) in wanted {
            let text = AIMemoryProtocol.sanitize(raw)
            if text.isEmpty || contains(text, kind: kind) { continue }
            if let item = add(text, kind: kind) {
                outcome.added.append(item)
            } else {
                outcome.isFull = true
            }
        }
        persist()
        return outcome
    }

    // MARK: - Отмена

    func remember(forgotten list: [AIMemoryItem], for messageID: UUID) {
        guard !list.isEmpty else { return }
        forgotten[messageID] = list
    }

    func canRestore(_ messageID: UUID) -> Bool {
        forgotten[messageID] != nil
    }

    /// Отменяет то, что сделал один ответ: убирает добавленное и возвращает забытое
    func undo(addedIDs: [UUID], messageID: UUID) {
        items.removeAll { addedIDs.contains($0.id) }
        for item in forgotten[messageID] ?? [] where !contains(item.text, kind: item.kind) {
            items.append(item)
        }
        forgotten[messageID] = nil
        items.sort { $0.createdAt < $1.createdAt }
        persist()
    }

    // MARK: - Файл

    private func persist() {
        guard let data = try? JSONEncoder().encode(Saved(isEnabled: isEnabled, items: items, recall: recall)) else { return }
        var options: Data.WritingOptions = [.atomic]
        #if os(iOS)
        options.insert(.completeFileProtectionUntilFirstUserAuthentication)
        #endif
        try? data.write(to: fileURL, options: options)
    }
}
