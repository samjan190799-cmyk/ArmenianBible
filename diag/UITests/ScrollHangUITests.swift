import XCTest

/// Проверка зависания на долгой прокрутке ответа ИИ (.github/workflows/scroll-hang.yml).
/// Спрашивает про стих дня, ждёт ответ и долго тянет беседу вверх и вниз. Метки пишутся в HANG_MARKS:
/// по ним workflow снимает стек процесса, пока приложение занято. В main не сливается
final class ScrollHangUITests: XCTestCase {
    private let verseLink = "Հարցնել այս տողի մասին"
    /// Дольше этого прокрутка не возвращается, только если приложение занято: XCUITest 60 с ждёт его простоя
    private let limit: TimeInterval = 30

    private let environment = ProcessInfo.processInfo.environment
    private var marks: [[String: Any]] = []

    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    func testLongScroll() throws {
        let app = XCUIApplication()
        app.launchArguments = [
            "-openTab", "ai",
            "-luys_debug_language", "armenian",
            "-luys_debug_appearance", "light",
            "-winter_decor_enabled", environment["HANG_WINTER"] ?? "NO",
            "-ai_server_consent_v2", "YES",
        ]
        app.launch()
        let window = app.windows.firstMatch
        XCTAssertTrue(app.tabBars.firstMatch.waitForExistence(timeout: 90), "Панель вкладок не появилась")
        dismissSystemAlerts()

        let card = verseCard(in: app)
        XCTAssertTrue(card.exists, "В Проводнике нет карточки стиха дня")
        pause(1.0)
        let before = Set(texts(in: app))
        let frame = card.frame
        let isWholeCard = card.elementType == .button
        app.coordinate(withNormalizedOffset: .zero)
            .withOffset(CGVector(dx: frame.midX, dy: isWholeCard ? frame.minY + frame.height * 0.45 : frame.midY))
            .tap()
        let answer = waitForAnswer(in: app, before: before, timeout: 150)
        XCTAssertFalse(answer.isEmpty, "Ответ Проводника не пришёл")
        pause(1.5)
        shot("0_answer")

        // Первая прокрутка та самая, на которой приложение замирало: пальцем с 0,74 до 0,30 высоты, 85 точек в секунду.
        // Дальше ещё раз вниз по ответу и два раза назад к вопросу
        let steps: [(String, CGFloat, CGFloat)] = [
            ("drag1", 0.74, 0.30), ("drag2", 0.74, 0.30), ("drag3", 0.30, 0.74), ("drag4", 0.30, 0.74),
        ]
        for (index, step) in steps.enumerated() {
            let start = window.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: step.1))
            let end = window.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: step.2))
            mark(step.0)
            let began = Date()
            start.press(forDuration: 0.12, thenDragTo: end, withVelocity: XCUIGestureVelocity(rawValue: 85), thenHoldForDuration: 0.6)
            let seconds = Date().timeIntervalSince(began)
            mark(step.0 + "_after", extra: ["seconds": seconds])
            print(String(format: "HANG_DRAG %@ %.1f с", step.0, seconds))
            shot("\(index + 1)_\(step.0)")
            if seconds > limit {
                XCTFail("Приложение не отвечало после прокрутки \(step.0): \(Int(seconds)) с")
                return
            }
        }
        print("HANG_OK все прокрутки вернулись")
    }

    // MARK: - Помощники

    private func shot(_ name: String) {
        guard let folder = environment["HANG_SHOTS"], !folder.isEmpty else { return }
        try? XCUIScreen.main.screenshot().pngRepresentation.write(to: URL(fileURLWithPath: folder + "/" + name + ".png"))
    }

    private func pause(_ seconds: TimeInterval) {
        Thread.sleep(forTimeInterval: seconds)
    }

    private func mark(_ name: String, extra: [String: Any] = [:]) {
        var item: [String: Any] = ["name": name, "t": Date().timeIntervalSince1970]
        for (key, value) in extra { item[key] = value }
        marks.append(item)
        guard let path = environment["HANG_MARKS"], !path.isEmpty,
              let data = try? JSONSerialization.data(withJSONObject: marks, options: [.prettyPrinted, .sortedKeys]) else { return }
        try? data.write(to: URL(fileURLWithPath: path))
    }

    /// Системное окно (уведомления, отслеживание) не должно попасть в кадр: закрываем, не дожидаясь касания
    private func dismissSystemAlerts() {
        let springboard = XCUIApplication(bundleIdentifier: "com.apple.springboard")
        for _ in 0..<3 {
            let alert = springboard.alerts.firstMatch
            guard alert.waitForExistence(timeout: 1.5) else { return }
            let labels = ["Don’t Allow", "Don't Allow", "Ask App Not to Track", "Not Now", "OK"]
            guard let label = labels.first(where: { alert.buttons[$0].exists }) else { return }
            print("HANG_ALERT " + alert.label + " → " + label)
            alert.buttons[label].tap()
            pause(1.0)
        }
    }

    /// Карточка стиха дня целиком (кнопка); если кнопки в дереве нет, сама ссылка на ней
    private func verseCard(in app: XCUIApplication) -> XCUIElement {
        let predicate = NSPredicate(format: "label CONTAINS %@", verseLink)
        let deadline = Date().addingTimeInterval(30)
        while Date() < deadline {
            let button = app.buttons.matching(predicate).firstMatch
            if button.exists { return button }
            let holder = app.buttons.containing(predicate).firstMatch
            if holder.exists { return holder }
            let link = app.staticTexts.matching(predicate).firstMatch
            if link.exists { return link }
            pause(0.4)
        }
        print("HANG_TEXTS " + texts(in: app).joined(separator: " ¶ "))
        return app.buttons.matching(predicate).firstMatch
    }

    /// Все надписи на экране одним снимком дерева (быстрее, чем по одной)
    private func texts(in app: XCUIApplication) -> [String] {
        guard let root = try? app.snapshot() else { return [] }
        var result: [String] = []
        func walk(_ node: XCUIElementSnapshot) {
            if node.elementType == .staticText || node.elementType == .textView {
                if !node.label.isEmpty { result.append(node.label) }
                if let value = node.value as? String, !value.isEmpty, value != node.label { result.append(value) }
            }
            for child in node.children { walk(child) }
        }
        walk(root)
        return result
    }

    /// Ждёт, пока после вопроса появится длинный новый текст и 2,5 с не меняется
    private func waitForAnswer(in app: XCUIApplication, before: Set<String>, timeout: TimeInterval) -> [String] {
        let deadline = Date().addingTimeInterval(timeout)
        var last: [String] = []
        var stableSince = Date()
        while Date() < deadline {
            let fresh = texts(in: app).filter { !before.contains($0) }
            let total = fresh.reduce(0) { $0 + $1.count }
            if fresh != last {
                last = fresh
                stableSince = Date()
            } else if total >= 240, Date().timeIntervalSince(stableSince) >= 2.5 {
                mark("answer", extra: ["chars": total])
                return fresh
            }
            pause(0.5)
        }
        print("HANG_TEXTS " + last.joined(separator: " ¶ "))
        return []
    }
}
