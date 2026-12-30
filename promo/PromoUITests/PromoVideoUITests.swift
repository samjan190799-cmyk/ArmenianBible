import XCTest

/// Проход по экранам для рекламного ролика (.github/workflows/promo-video.yml).
/// Экран пишет `simctl io recordVideo`, а тест отмечает время каждого шага (PROMO_MARKS),
/// по этим меткам promo/montage.py режет запись. Паузы длиннее, чем нужно ролику: монтажу нужен запас.
final class PromoVideoUITests: XCTestCase {
    /// Ссылка на карточке «Стих дня» в Проводнике (AIGuideWelcome.swift)
    private let verseLink = "Հարցնել այս տողի մասին"
    /// Медленная прокрутка ответа: доля высоты экрана и скорость в точках в секунду. Короткая намеренно:
    /// в прогоне 52770613274 на прокрутке примерно в 100 точек экран замер и приложение больше минуты
    /// не отвечало (причина не установлена)
    private let dragFrom: CGFloat = 0.74
    private let dragTo: CGFloat = 0.672
    private let dragSpeed: CGFloat = 40
    private let dragPress: TimeInterval = 0.05
    private let dragHold: TimeInterval = 0.6

    private let environment = ProcessInfo.processInfo.environment
    private var marks: [[String: Any]] = []

    override func setUpWithError() throws {
        continueAfterFailure = false
        addUIInterruptionMonitor(withDescription: "Системные окна") { alert in
            for label in ["Don’t Allow", "Don't Allow", "Not Now", "OK"] where alert.buttons[label].exists {
                alert.buttons[label].tap()
                return true
            }
            return false
        }
    }

    func testPromoWalkthrough() throws {
        let app = XCUIApplication()
        app.launchArguments = [
            "-openTab", "home",
            "-luys_debug_language", "armenian",
            "-luys_debug_appearance", environment["PROMO_THEME"] ?? "light",
            "-winter_decor_enabled", "NO",
            // Согласие на ИИ уже дано: окно согласия в ролик не попадает
            "-ai_server_consent_v2", "YES",
        ]
        app.launch()
        let window = app.windows.firstMatch
        XCTAssertTrue(app.tabBars.firstMatch.waitForExistence(timeout: 90), "Панель вкладок не появилась")
        dismissSystemAlerts()

        // 1. Главная со стихом дня
        waitForFreshHeader(in: app, width: window.frame.size.width, timeout: 30)
        pause(0.5)
        mark("home")
        pause(4.4)

        // 2. Проводник: карточка «Стих дня»
        let guideTab = app.tabBars.buttons.element(boundBy: 2)
        XCTAssertTrue(guideTab.waitForExistence(timeout: 10), "Нет вкладки Проводника")
        guideTab.tap()
        let card = verseCard(in: app)
        XCTAssertTrue(card.exists, "В Проводнике нет карточки стиха дня")
        pause(2.4)
        mark("guide")

        // 3. Нажатие на стих: точка на тексте стиха внутри карточки
        let before = Set(texts(in: app))
        let frame = card.frame
        let isWholeCard = card.elementType == .button
        let point = CGPoint(x: frame.midX, y: isWholeCard ? frame.minY + frame.height * 0.45 : frame.midY)
        let size = window.frame.size
        mark("tap_before", extra: ["x": point.x, "y": point.y, "w": size.width, "h": size.height, "card": isWholeCard])
        app.coordinate(withNormalizedOffset: .zero).withOffset(CGVector(dx: point.x, dy: point.y)).tap()
        mark("tap_after", extra: ["x": point.x, "y": point.y, "w": size.width, "h": size.height])

        // 4. Ответ Проводника: новые строки перестали меняться
        let answer = waitForAnswer(in: app, before: before, timeout: 150)
        XCTAssertFalse(answer.isEmpty, "Ответ Проводника не пришёл")
        print("PROMO_ANSWER " + answer.joined(separator: " ¶ "))
        pause(1.2)

        // 5. Медленная прокрутка ответа
        let start = window.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: dragFrom))
        let end = window.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: dragTo))
        let drag = Double((dragFrom - dragTo) * size.height / dragSpeed)
        mark("scroll_before", extra: ["drag": drag, "press": dragPress, "hold": dragHold])
        start.press(forDuration: dragPress, thenDragTo: end, withVelocity: XCUIGestureVelocity(rawValue: dragSpeed), thenHoldForDuration: dragHold)
        mark("scroll_after", extra: ["drag": drag, "press": dragPress, "hold": dragHold])
        pause(1.5)
        mark("end")

        // Диагностика после кадров ролика (PROMO_DIAG=1): прежняя длинная прокрутка, на которой приложение
        // замирало. Workflow в это время снимает стек процесса. Монтаж эту часть не берёт
        if environment["PROMO_DIAG"] == "1" {
            pause(1.0)
            mark("diag")
            let far = window.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.30))
            start.press(forDuration: 0.12, thenDragTo: far, withVelocity: XCUIGestureVelocity(rawValue: 85), thenHoldForDuration: 0.6)
            mark("diag_after")
        }
    }

    // MARK: - Помощники

    /// Системное окно (уведомления, отслеживание) не должно попасть в кадр: закрываем, не дожидаясь касания
    private func dismissSystemAlerts() {
        let springboard = XCUIApplication(bundleIdentifier: "com.apple.springboard")
        for _ in 0..<3 {
            let alert = springboard.alerts.firstMatch
            guard alert.waitForExistence(timeout: 1.5) else { return }
            let labels = ["Don’t Allow", "Don't Allow", "Ask App Not to Track", "Not Now", "OK"]
            guard let label = labels.first(where: { alert.buttons[$0].exists }) else { return }
            print("PROMO_ALERT " + alert.label + " → " + label)
            alert.buttons[label].tap()
            pause(1.0)
        }
    }

    /// Шапка Главной показывает дату, потом по очереди подсказки (HomeHeaderTicker.swift). Ждём свежую смену,
    /// чтобы в первые секунды ролика там ничего не дёргалось, и не берём предложение Premium
    private func waitForFreshHeader(in app: XCUIApplication, width: CGFloat, timeout: TimeInterval) {
        let deadline = Date().addingTimeInterval(timeout)
        var last = header(in: app, width: width)
        while Date() < deadline {
            pause(0.2)
            let now = header(in: app, width: width)
            if now != last, !now.isEmpty, !now.contains("Premium") {
                print("PROMO_HEADER " + now)
                return
            }
            last = now
        }
        print("PROMO_HEADER_TIMEOUT " + last)
    }

    /// Надписи левой части шапки (шестерёнка настроек справа не в счёт)
    private func header(in app: XCUIApplication, width: CGFloat) -> String {
        guard let root = try? app.snapshot() else { return "" }
        var result: [String] = []
        func walk(_ node: XCUIElementSnapshot) {
            let frame = node.frame
            if node.elementType == .button || node.elementType == .staticText,
               frame.midY > 50, frame.midY < 140, frame.midX < width * 0.75, !node.label.isEmpty {
                result.append(node.label)
            }
            for child in node.children { walk(child) }
        }
        walk(root)
        return result.joined(separator: " | ")
    }

    private func pause(_ seconds: TimeInterval) {
        Thread.sleep(forTimeInterval: seconds)
    }

    /// Время шага по часам Mac: симулятор живёт на тех же часах, что и запись экрана
    private func mark(_ name: String, extra: [String: Any] = [:]) {
        var item: [String: Any] = ["name": name, "t": Date().timeIntervalSince1970]
        for (key, value) in extra { item[key] = value }
        marks.append(item)
        if let data = try? JSONSerialization.data(withJSONObject: item, options: [.sortedKeys]),
           let line = String(data: data, encoding: .utf8) {
            print("PROMO_MARK " + line)
        }
        guard let path = environment["PROMO_MARKS"], !path.isEmpty,
              let data = try? JSONSerialization.data(withJSONObject: marks, options: [.prettyPrinted, .sortedKeys]) else { return }
        try? data.write(to: URL(fileURLWithPath: path))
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
        print("PROMO_TEXTS " + texts(in: app).joined(separator: " ¶ "))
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
        print("PROMO_TEXTS " + last.joined(separator: " ¶ "))
        return []
    }
}
