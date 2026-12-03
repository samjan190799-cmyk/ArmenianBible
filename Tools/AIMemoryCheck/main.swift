import Foundation

// Проверка памяти ИИ-чата настоящим Swift-кодом: Sources/AIMemoryProtocol.swift и Sources/AIMemoryStore.swift.
// Запуск: ai-memory-check. Ничего в сеть не отправляет, пишет только во временную папку.

var failures = 0
var checks = 0
func expect(_ condition: Bool, _ message: String) {
    checks += 1
    if !condition {
        failures += 1
        print("✗ \(message)")
    }
}

// MARK: 1. Разбор ответа

do {
    let (text, commands) = AIMemoryProtocol.extract(from: "Хорошо, буду краток.\nMEMORY_START\nRULE: отвечать коротко\nRULE: обращаться на «ты»\nFACT: у меня двое детей\nMEMORY_END")
    expect(text == "Хорошо, буду краток.", "обычный блок вырезан: \(text)")
    expect(commands.rules == ["отвечать коротко", "обращаться на «ты»"], "указания: \(commands.rules)")
    expect(commands.facts == ["у меня двое детей"], "о себе: \(commands.facts)")
    expect(commands.forget.isEmpty, "забывать нечего")
}
do {
    let (text, commands) = AIMemoryProtocol.extract(from: "Ответ.\n\nVERSE_START\nТекст | Ин 3:16\nVERSE_END\n\n**MEMORY_START**\n- FORGET: 1, 3\n- RULE: short answers\n**MEMORY_END**")
    expect(text.contains("VERSE_START") && text.contains("VERSE_END"), "стих остаётся в тексте: \(text)")
    expect(!text.contains("MEMORY") && !text.contains("**"), "блок и его оформление убраны: \(text)")
    expect(commands.forget == [1, 3], "номера: \(commands.forget)")
    expect(commands.rules == ["short answers"], "указание со списком: \(commands.rules)")
}
do {
    let (text, commands) = AIMemoryProtocol.extract(from: "Լավ։\n```\nMEMORY_START\nRULE։ կարճ պատասխանել\nMEMORY_END\n```")
    expect(text == "Լավ։", "кодовые кавычки убраны, армянская точка цела: \(text)")
    expect(commands.rules == ["կարճ պատասխանել"], "армянское двоеточие: \(commands.rules)")
}
do {
    let (text, commands) = AIMemoryProtocol.extract(from: "Готово.\nMEMORY_START\nRULE: без длинных вступлений\nVERSE_START\nСтих | Пс 22:1\nVERSE_END")
    expect(commands.rules == ["без длинных вступлений"], "блок без закрывающей метки: \(commands.rules)")
    expect(text.hasPrefix("Готово.") && text.contains("VERSE_START") && !text.contains("RULE"), "стих после оборванного блока цел: \(text)")
}
do {
    let (text, commands) = AIMemoryProtocol.extract(from: "Ок.\nMEMORY_START\nRULE: how to talk to them\nFACT: none\nFORGET: number")
    expect(text == "Ок.", "образец вырезан: \(text)")
    expect(commands.isEmpty, "образец и пустышки не запоминаются: \(commands)")
}
do {
    let answer = "Обычный ответ.\n\n---\n**Важно:** текст без памяти."
    let (text, commands) = AIMemoryProtocol.extract(from: answer)
    expect(text == answer && commands.isEmpty, "ответ без блока не меняется")
}

// MARK: 2. Чистка записи

expect(AIMemoryProtocol.sanitize("  две\n  строки  ") == "две строки", "пробелы и переносы схлопнуты")
expect(AIMemoryProtocol.sanitize("a MEMORY_END b VERSE_START") == "a b", "служебные слова убраны")
expect(AIMemoryProtocol.sanitize(String(repeating: "ա", count: 300)).utf16.count == AIMemoryLimits.itemLength, "длина записи ограничена")
expect(AIMemoryProtocol.sanitize(String(repeating: "🙏", count: 80)).utf16.count <= AIMemoryLimits.itemLength, "эмодзи считаются в UTF-16")

// MARK: 3. Хранилище

let folder = FileManager.default.temporaryDirectory.appendingPathComponent("ai-memory-\(UUID().uuidString)", isDirectory: true)
let store = AIMemoryStore(directory: folder)
expect(store.items.isEmpty && store.isEnabled, "новая память пустая и включена")

let short = store.add("отвечать коротко", kind: .rule)
expect(short != nil, "указание добавлено")
expect(store.add("Отвечать Коротко", kind: .rule) == nil, "повтор не добавляется")
expect(store.add("   ", kind: .rule) == nil, "пустое не добавляется")
store.add("у меня двое детей", kind: .fact)

let paid = store.request(canUseFacts: true, languageName: "Russian")
expect(paid.system.contains("отвечать коротко") && paid.system.contains("у меня двое детей"), "с подпиской уходит всё")
expect(paid.hasRules && paid.numbered.count == 2, "номера для двух записей")
let unpaid = store.request(canUseFacts: false, languageName: "Russian")
expect(unpaid.system.contains("отвечать коротко") && !unpaid.system.contains("двое детей"), "без подписки о человеке не отправляется")
expect(unpaid.system.contains("Luys Premium") && unpaid.numbered.count == 1, "без подписки сказано про Premium")

// Замена указания: старое забывается, новое запоминается
var commands = AIMemoryCommands()
commands.forget = [1]
commands.rules = ["отвечать подробно"]
let replaced = store.apply(commands, numbered: paid.numbered, canUseFacts: true)
expect(replaced.removed.map(\.text) == ["отвечать коротко"] && replaced.added.map(\.text) == ["отвечать подробно"], "замена указания")

let messageID = UUID()
store.remember(forgotten: replaced.removed, for: messageID)
expect(store.canRestore(messageID), "отмену можно сделать")
store.undo(addedIDs: replaced.added.map(\.id), messageID: messageID)
expect(store.entries(of: .rule).map(\.text) == ["отвечать коротко"], "отмена вернула прежнее: \(store.items.map(\.text))")

var factCommands = AIMemoryCommands()
factCommands.facts = ["я живу в Гюмри"]
let denied = store.apply(factCommands, numbered: [:], canUseFacts: false)
expect(denied.needsPremium && denied.added.isEmpty, "без подписки о себе не запоминается")

store.setEnabled(false)
expect(store.apply(factCommands, numbered: [:], canUseFacts: true).added.isEmpty, "выключенная память не пополняется")
let off = store.request(canUseFacts: true, languageName: "English")
expect(!off.system.contains("двое детей") && !off.system.contains("коротко") && off.numbered.isEmpty, "выключенная память не отправляется")

let reopened = AIMemoryStore(directory: folder)
expect(!reopened.isEnabled && reopened.items.count == 2, "память пережила перезапуск")

// MARK: 4. Лимиты: запрос всегда проходит на сервер

store.setEnabled(true)
store.removeAll()
var filled = 0
while store.add("\(filled) " + String(repeating: "բ", count: 96), kind: filled % 2 == 0 ? .rule : .fact) != nil {
    filled += 1
}
expect(store.items.reduce(0, { $0 + $1.text.utf16.count }) <= AIMemoryLimits.totalLength, "общий объём ограничен")
var manyCommands = AIMemoryCommands()
manyCommands.rules = [String(repeating: "գ", count: 100)]
expect(store.apply(manyCommands, numbered: [:], canUseFacts: true).isFull, "о заполненной памяти сказано")

store.removeAll()
for number in 0..<AIMemoryLimits.itemCount {
    store.add("\(number) " + String(repeating: "դ", count: 40), kind: number % 2 == 0 ? .rule : .fact)
}
expect(store.add("ещё одна", kind: .rule) == nil, "число записей ограничено")
for canUseFacts in [true, false] {
    let request = store.request(canUseFacts: canUseFacts, languageName: "Armenian")
    expect(request.system.utf16.count <= AIMemoryLimits.systemLength, "system \(request.system.utf16.count) знаков, сервер принимает 2000")
    expect(request.numbered.count == (canUseFacts ? store.items.count : store.entries(of: .rule).count), "все записи поместились (\(request.numbered.count))")
}

store.removeAll()
for number in 0..<9 {
    store.add("\(number) " + String(repeating: "ե", count: 97), kind: .rule)
}
for canUseFacts in [true, false] {
    let request = store.request(canUseFacts: canUseFacts, languageName: "Armenian")
    expect(request.system.utf16.count <= AIMemoryLimits.systemLength, "длинные записи: system \(request.system.utf16.count)")
    expect(request.numbered.count == store.items.count, "длинные записи все поместились (\(request.numbered.count) из \(store.items.count))")
}

// Ответ на окно о прошлых беседах переживает перезапуск, а файл прежней сборки (без этого поля) читается
expect(store.recall == nil, "про прошлые беседы ещё не спрашивали")
store.setRecall(true)
expect(AIMemoryStore(directory: folder).recall == true, "согласие на прошлые беседы сохранено")
let oldFile = "{\"isEnabled\":true,\"items\":[]}"
try? Data(oldFile.utf8).write(to: folder.appendingPathComponent("AIMemory.json"))
let old = AIMemoryStore(directory: folder)
expect(old.isEnabled && old.items.isEmpty && old.recall == nil, "файл прежней сборки читается")

// Пометка из прежней сборки (без прошлых бесед) тоже читается
let oldNote = try? JSONDecoder().decode(AIMemoryNote.self, from: Data("{\"addedIDs\":[],\"removedCount\":1}".utf8))
expect(oldNote?.removedCount == 1 && oldNote?.recalledIDs.isEmpty == true, "старая пометка читается")

// MARK: 5. Поиск по прошлым беседам

expect(AIChatRecall.queryStems(of: "Дай мне молитву о будущем") == ["молит", "будущ"], "частые слова отброшены: \(AIChatRecall.queryStems(of: "Дай мне молитву о будущем"))")
expect(AIChatRecall.queryStems(of: "Ի՞նչ է ապագաիս") == ["ապագա"], "армянские знаки над буквами не рвут слово: \(AIChatRecall.queryStems(of: "Ի՞նչ է ապագաիս"))")

func chat(_ title: String, daysAgo: Double, _ question: String, _ answer: String) -> AIRecallChat {
    AIRecallChat(id: UUID(), title: title, updatedAt: Date().addingTimeInterval(-daysAgo * 86_400), messages: [
        AIRecallMessage(isUser: true, text: question),
        AIRecallMessage(isUser: false, text: answer)
    ])
}

let fear = chat("Страх будущего", daysAgo: 3, "Как справиться со страхом перед будущим?", "Не бойся будущего: Господь рядом.")
let noah = chat("Про Ноя", daysAgo: 1, "Расскажи про Ноя", "Ной построил ковчег по слову Божию.")
let prayer = chat("Աղոթք ապագայի համար", daysAgo: 2, "Տուր ինձ աղոթք ապագաիս համար", "Ահա մի աղոթք քո ապագայի համար։")
let everything = [fear, noah, prayer]

let russian = AIChatRecall.result(question: "Что мы говорили о будущем?", chats: everything, now: Date(), limit: 2200)
expect(russian.usedChatIDs == [fear.id], "по-русски найдена только нужная беседа: \(russian.block)")
expect(russian.block.contains("Как справиться со страхом") && russian.block.contains("Про Ноя"), "есть место из беседы и список последних")
expect(russian.block.hasPrefix("Today is ") && russian.block.hasSuffix("\n\n"), "начало и конец блока")

let armenian = AIChatRecall.result(question: "Ապագայի մասին", chats: everything, now: Date(), limit: 2200)
expect(armenian.usedChatIDs == [prayer.id], "по-армянски найдена по другому окончанию: \(armenian.block)")

let nothing = AIChatRecall.result(question: "привет", chats: everything, now: Date(), limit: 2200)
expect(nothing.usedChatIDs.isEmpty && nothing.block.contains("Recent conversations"), "без совпадений остаётся только список")

expect(AIChatRecall.result(question: "будущее", chats: [], now: Date(), limit: 2200) == .empty, "без прошлых бесед ничего не прикладывается")
expect(AIChatRecall.result(question: "будущее", chats: everything, now: Date(), limit: 0) == .empty, "нет места — ничего не прикладывается")

let longAnswer = String(repeating: "слово ", count: 400) + "будущее " + String(repeating: "ещё ", count: 400)
let many = (0..<30).map { chat("Беседа \($0)", daysAgo: Double($0), "Вопрос о будущем номер \($0)?", longAnswer) }
for limit in [300, 800, 2200] {
    let bounded = AIChatRecall.result(question: "будущее", chats: many + everything, now: Date(), limit: limit)
    expect(bounded.block.utf16.count <= limit + 2, "блок не длиннее \(limit): \(bounded.block.utf16.count)")
}

expect(AIChatRecall.limit(forQuestionLength: 100) == 2200, "обычный вопрос: весь объём")
expect(AIChatRecall.limit(forQuestionLength: 2000) == 800, "длинный вопрос: меньше места")
expect(AIChatRecall.limit(forQuestionLength: 2600) == 0, "очень длинный вопрос: ничего")

// Файл беседы читается, лишние поля не мешают
let chatFile = folder.appendingPathComponent("chat.json")
try? Data("[{\"id\":\"x\",\"isUser\":true,\"text\":\"вопрос\",\"timestamp\":0}]".utf8).write(to: chatFile)
let loaded = AIChatRecall.load([AIRecallSource(id: UUID(), title: "t", updatedAt: Date(), file: chatFile)])
expect(loaded.first?.messages == [AIRecallMessage(isUser: true, text: "вопрос")], "файл беседы прочитан")

try? FileManager.default.removeItem(at: folder)

print("Проверок: \(checks), не прошло: \(failures)")
exit(failures == 0 ? 0 : 1)
