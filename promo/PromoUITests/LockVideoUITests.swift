import XCTest

/// Съёмка для ролика о цитатах на экране блокировки (.github/workflows/promo-video.yml).
/// testA_App проходит по приложению, testB_LockScreen пробует добавить виджет на экран блокировки самой iOS.
/// Экран пишет `simctl io recordVideo`; тесты отмечают время шагов (marks_*.json), кладут снимки и деревья элементов.
/// Подписи кнопок приложения ниже скопированы из исходников скриптом.
final class LockVideoUITests: XCTestCase {
    private let environment = ProcessInfo.processInfo.environment
    private var marks: [[String: Any]] = []
    private var marksName = "app"
    private var step = 0

    private var springboard: XCUIApplication { XCUIApplication(bundleIdentifier: "com.apple.springboard") }
    private var posterBoard: XCUIApplication { XCUIApplication(bundleIdentifier: "com.apple.PosterBoard") }

    private var appArguments: [String] {
        [
            "-openTab", "home",
            "-luys_debug_language", "armenian",
            "-luys_debug_appearance", environment["PROMO_THEME"] ?? "light",
            "-winter_decor_enabled", "NO",
            // Новогодняя записка после полуночи 1 января не должна встать на Главную
            "-winter_note_opened_at", "<date>2027-01-01T00:00:01Z</date>",
        ]
    }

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

    // MARK: - Приложение: где настраивается виджет

    func testA_App() throws {
        marksName = "app"
        let app = XCUIApplication()
        app.launchArguments = appArguments
        app.launch()
        XCTAssertTrue(app.tabBars.firstMatch.waitForExistence(timeout: 90), "Панель вкладок не появилась")
        dismissSystemAlerts()
        waitForFreshHeader(in: app, width: app.windows.firstMatch.frame.size.width, timeout: 30)
        pause(0.5)
        mark("home"); snap("home")
        pause(3.0)

        let gear = try XCTUnwrap(find(button: "Կարգավորումներ", in: app, swipes: 0), "Нет кнопки настроек")
        mark("gear_tap", point: gear)
        gear.tap()
        pause(2.0)
        mark("settings"); snap("settings")
        pause(2.0)
        let widgetsRow = try XCTUnwrap(find(button: "Վիջեթներ", in: app, begins: true), "Нет строки виджетов")
        pause(1.0)
        mark("widgets_tap", point: widgetsRow)
        widgetsRow.tap()
        pause(2.0)
        mark("widgets"); snap("widgets")

        // Размер «Экран блокировки»: предпросмотр как на телефоне
        let lockChip = try XCTUnwrap(find(button: "Կողպեքի էկրան", in: app, swipes: 1), "Нет кнопки экрана блокировки")
        pause(1.5)
        mark("lock_chip_tap", point: lockChip)
        lockChip.tap()
        pause(1.5)
        mark("preview"); snap("preview")
        pause(4.0)
        if let shuffle = find(button: "Պատահական տող", in: app, swipes: 1) {
            mark("shuffle_tap", point: shuffle)
            shuffle.tap()
            pause(3.0)
            mark("shuffle_again", point: shuffle)
            shuffle.tap()
            pause(3.0)
        }
        snap("shuffled")

        // Темы и шрифт: медленно листаем вниз
        mark("themes_scroll")
        drag(in: app, from: 0.78, to: 0.40, speed: 220)
        pause(3.5)
        snap("themes")
        mark("font_scroll")
        drag(in: app, from: 0.78, to: 0.40, speed: 220)
        pause(3.0)
        snap("font")

        // Инструкция самого приложения: пригодится, если настройку iOS снять не удастся
        if let howto = find(button: "Ինչպես ավելացնել վիդջեթը", in: app) {
            pause(1.0)
            mark("howto_tap", point: howto)
            howto.tap()
            pause(2.0)
            mark("howto"); snap("howto")
            pause(6.0)
            let ok = app.buttons["Լավ"].firstMatch
            if ok.waitForExistence(timeout: 5), ok.isHittable { ok.tap() } else { app.swipeDown(velocity: .fast) }
            pause(1.5)
        }

        // Как часто меняется стих: страница стиха дня
        if let back = firstHittable(app.navigationBars.buttons) {
            back.tap()
            pause(1.5)
        }
        if let verseRow = find(button: "Օրվա տողը", in: app, begins: true) {
            mark("verse_tap", point: verseRow)
            verseRow.tap()
            pause(1.5)
            if find(button: "Ամեն ժամ", in: app) != nil {
                drag(in: app, from: 0.70, to: 0.52, speed: 200)
                pause(0.8)
                mark("interval"); snap("interval")
                pause(4.0)
            }
        }
        mark("end_app")
    }

    // MARK: - Экран блокировки iOS: добавить виджет (насколько это даёт симулятор)

    func testB_LockScreen() throws {
        marksName = "lock"
        continueAfterFailure = true
        // При повторе после сбоя устройство может быть заблокировано
        XCUIDevice.shared.press(.home)
        pause(1.0)
        let app = XCUIApplication()
        app.launchArguments = appArguments
        app.launch()
        _ = app.tabBars.firstMatch.waitForExistence(timeout: 90)
        pause(3.0)
        XCUIDevice.shared.press(.home)
        pause(2.0)
        lockAndWake()
        clearNotifications()
        mark("locked"); snap("locked"); dump("locked")

        // Долгое нажатие → «Customize» → редактор с областью виджетов. Кнопку берём по identifier:
        // во время анимации мелькает другой элемент с той же подписью. Редактор не открылся — заново
        var area: XCUIElement?
        for attempt in 1...3 where area == nil {
            let spot = springboard.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.55))
            spot.press(forDuration: attempt == 1 ? 1.2 : 2.5)
            var customize = identified("posterboard-customize-button", timeout: 6)
            if customize == nil { customize = element(["Customize"], timeout: 2) }
            snap("longpress\(attempt)")
            if let customize {
                pause(1.5)
                mark("customize", point: customize)
                tap(customize)
                pause(2.5)
                snap("after_customize"); dump("after_customize")
                // Кнопка на экране подписана «ADD WIDGETS», а метка у неё «Add Widget»: ищем по идентификатору
                area = widgetArea(timeout: 10)
                if area == nil, let choice = element(["Lock Screen"], timeout: 3) {
                    mark("choose_lock", point: choice)
                    tap(choice)
                    pause(2.5)
                    snap("editor"); dump("editor")
                    area = widgetArea(timeout: 6)
                }
            } else {
                dump("longpress\(attempt)")
            }
            if area == nil { lockAndWake() }
        }
        guard let addArea = area else { stop("нет области виджетов"); return }
        pause(1.5)
        mark("add_widgets", point: addArea)
        tap(addArea)
        pause(3.0)
        snap("gallery"); dump("gallery")

        var luys = element(["Luys"], timeout: 3) ?? element(["Luys"], timeout: 1, contains: true)
        var swipes = 0
        while luys == nil && swipes < 8 {
            let from = springboard.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.85))
            let to = springboard.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.55))
            mark("gallery_scroll")
            from.press(forDuration: 0.05, thenDragTo: to)
            pause(1.0)
            luys = element(["Luys"], timeout: 1) ?? element(["Luys"], timeout: 0.5, contains: true)
            swipes += 1
        }
        guard let luysRow = luys else { stop("нет Luys в списке виджетов"); return }
        pause(1.5)
        mark("luys", point: luysRow)
        tap(luysRow)
        pause(3.0)
        snap("luys_widgets"); dump("luys_widgets")

        // Прямоугольный виджет с цитатой. Добавлен он или нет, видно по новой кнопке «Remove …»
        let before = removeButtons()
        var added = false
        for point in widgetPoints() {
            pause(1.0)
            mark("widget_pick", at: point)
            springboard.coordinate(withNormalizedOffset: .zero).withOffset(CGVector(dx: point.x, dy: point.y)).tap()
            pause(2.5)
            added = removeButtons() > before
            if added { break }
        }
        print("LOCK_WIDGET добавлен: \(added)")
        snap("picked"); dump("picked")

        // Пока открыт лист виджетов, кнопки Done нет. Сначала крестик листа Luys (назад к списку),
        // потом ручка списка тянется вниз; касание мимо листа у правого края остаётся запасным
        var done = identified("editing-done", timeout: 1)
        if done == nil, let cross = element(["close"], timeout: 3) {
            mark("close_luys", point: cross)
            tap(cross)
            pause(2.0)
            done = identified("editing-done", timeout: 2)
        }
        if done == nil, let grabber = element(["Sheet Grabber"], timeout: 3), let grip = try? grabber.snapshot().frame {
            mark("close_gallery")
            let from = springboard.coordinate(withNormalizedOffset: .zero).withOffset(CGVector(dx: grip.midX, dy: grip.midY))
            let bottom = springboard.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.98))
            from.press(forDuration: 0.1, thenDragTo: bottom)
            pause(2.0)
            done = identified("editing-done", timeout: 3)
        }
        if done == nil {
            springboard.coordinate(withNormalizedOffset: .zero).withOffset(CGVector(dx: 598, dy: 694)).tap()
            pause(2.0)
            done = identified("editing-done", timeout: 3)
        }
        snap("closed"); dump("closed")
        if let done {
            pause(1.5)
            mark("done", point: done)
            tap(done)
            pause(3.0)
        } else {
            stop("нет кнопки Done")
        }
        snap("after_done"); dump("after_done")
        // После настройки iOS может показать выбор обоев: касание по центру возвращает на экран блокировки
        springboard.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).tap()
        pause(3.0)
        mark("result"); snap("result"); dump("result")
        pause(4.0)
        // Настоящий экран блокировки с виджетом: заблокировать и разбудить
        lockAndWake()
        pause(1.0)
        mark("lockscreen"); snap("lockscreen")
        pause(4.0)
        mark("end_lock")
    }

    // MARK: - Как часто меняется стих

    func testA2_Interval() throws {
        marksName = "interval"
        continueAfterFailure = true
        let app = XCUIApplication()
        app.launchArguments = appArguments
        app.launch()
        _ = app.tabBars.firstMatch.waitForExistence(timeout: 90)
        dismissSystemAlerts()
        pause(2.0)
        guard let gear = find(button: "Կարգավորումներ", in: app, swipes: 0) else { stop("нет кнопки настроек"); return }
        gear.tap()
        pause(2.0)
        guard let row = find(button: "Օրվա տողը", in: app, begins: true) else { stop("нет строки стиха дня"); return }
        pause(1.5)
        mark("settings_row", point: row); snap("settings_row")
        pause(2.5)
        let rows = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "Օրվա տողը"))
        for _ in 1...3 {
            mark("verse_tap", point: row)
            row.tap()
            pause(2.5)
            if !rows.firstMatch.exists || !rows.firstMatch.isHittable { break }
        }
        pause(1.5)
        mark("verse_page"); snap("verse_page"); dump("verse_page")
        pause(2.0)
        mark("interval_scroll")
        if find(button: "Ամեն ժամ", in: app) != nil {
            drag(in: app, from: 0.70, to: 0.52, speed: 200)
            pause(1.0)
        }
        mark("interval"); snap("interval")
        pause(4.0)
        mark("end_interval")
    }

    // MARK: - Помощники

    /// Процессы, в которых живут экран блокировки и его редактор
    private var hosts: [XCUIApplication] {
        // Приостановленный в фоне процесс не отвечает на запросы, и тест падает (kAXErrorServerNotFound)
        [posterBoard, springboard].filter { $0.state == .runningForeground || $0.state == .runningBackground }
    }

    private func identified(_ identifier: String, timeout: TimeInterval) -> XCUIElement? {
        let deadline = Date().addingTimeInterval(timeout)
        repeat {
            for app in hosts {
                let found = app.buttons.matching(identifier: identifier).firstMatch
                if found.exists, let shape = try? found.snapshot().frame, !shape.isEmpty { return found }
            }
            pause(0.4)
        } while Date() < deadline
        return nil
    }

    private func widgetArea(timeout: TimeInterval) -> XCUIElement? {
        identified("grouped-widgets-reticle-view", timeout: timeout) ?? element(["Add Widget", "Add Widgets"], timeout: 1)
    }

    private func removeButtons() -> Int {
        hosts.map { $0.buttons.matching(identifier: "DeleteButton").count }.max() ?? 0
    }

    /// Куда тапать за прямоугольным виджетом: карточки с названием, затем самые широкие кнопки листа, затем наугад
    private func widgetPoints() -> [CGPoint] {
        var named: [CGRect] = []
        var wide: [CGRect] = []
        let skip = ["Close", "Done", "Cancel", "Add Widget", "Add Quick Action", "Luys", "Flashlight", "Camera", "appearance", "Depth Effect", "Clock Widget"]
        func walk(_ node: XCUIElementSnapshot) {
            let frame = node.frame
            if node.elementType == .button, frame.minY > 240, frame.maxY < 930, frame.width >= 110, frame.width <= 420,
               frame.height >= 50, frame.height <= 220, !skip.contains(node.label), !node.label.hasPrefix("Remove") {
                if node.label.contains("Աստվածաշունչ") { named.append(frame) } else { wide.append(frame) }
            }
            for child in node.children { walk(child) }
        }
        for app in hosts {
            if let root = try? app.snapshot() { walk(root) }
        }
        wide.sort { $0.width > $1.width }
        var points = (named + wide.prefix(3)).map { CGPoint(x: $0.midX, y: $0.midY) }
        points += [CGPoint(x: 140, y: 690), CGPoint(x: 220, y: 690), CGPoint(x: 220, y: 760)]
        return points
    }

    /// Уведомление на экране блокировки в кадре лишнее: смахиваем его влево
    private func clearNotifications() {
        // Уведомления живут в SpringBoard: PosterBoard здесь не спрашиваем, он может спать
        let news = NSPredicate(format: "label CONTAINS[c] %@", "Apple Intelligence")
        let banner = springboard.buttons.matching(news).firstMatch
        guard banner.waitForExistence(timeout: 2) else { return }
        guard let frame = try? banner.snapshot().frame else { return }
        let origin = springboard.coordinate(withNormalizedOffset: .zero)
        let start = origin.withOffset(CGVector(dx: min(frame.maxX - 20, 400), dy: frame.midY))
        start.press(forDuration: 0.05, thenDragTo: origin.withOffset(CGVector(dx: 2, dy: frame.midY)))
        pause(1.0)
        if let clear = element(["Clear"], timeout: 1) {
            tap(clear)
            pause(1.0)
        }
    }

    private func lockAndWake() {
        XCUIDevice.shared.perform(NSSelectorFromString("pressLockButton"))
        pause(2.0)
        XCUIDevice.shared.press(.home)
        pause(2.0)
    }

    private func stop(_ reason: String) {
        print("LOCK_STOP " + reason)
        mark("stop")
        snap("stop"); dump("stop")
    }

    /// Первый видимый элемент с такой подписью в редакторе обоев (PosterBoard) или в SpringBoard
    private func element(_ labels: [String], timeout: TimeInterval, contains: Bool = false) -> XCUIElement? {
        let format = contains ? "label CONTAINS[c] %@" : "label ==[c] %@"
        let deadline = Date().addingTimeInterval(timeout)
        repeat {
            for app in hosts {
                for label in labels {
                    let predicate = NSPredicate(format: format, label)
                    let queries = [app.buttons, app.staticTexts, app.cells, app.otherElements]
                    for query in queries {
                        let found = query.matching(predicate).firstMatch
                        if found.exists, let shape = try? found.snapshot().frame, !shape.isEmpty { return found }
                    }
                }
            }
            pause(0.4)
        } while Date() < deadline
        return nil
    }

    /// Касание по центру элемента: на экране блокировки isHittable часто врёт
    /// Координата берётся из снимка: элемент, исчезнувший во время анимации, просто не нажимается,
    /// а не роняет тест («No matches found»)
    private func tap(_ element: XCUIElement) {
        guard let shape = try? element.snapshot().frame, !shape.isEmpty else { return }
        springboard.coordinate(withNormalizedOffset: .zero).withOffset(CGVector(dx: shape.midX, dy: shape.midY)).tap()
    }

    private func firstHittable(_ query: XCUIElementQuery) -> XCUIElement? {
        for index in 0..<query.count {
            let element = query.element(boundBy: index)
            if element.isHittable { return element }
        }
        return nil
    }

    /// Кнопка приложения с такой подписью, до которой можно дотронуться; при необходимости листает вниз
    private func find(button text: String, in app: XCUIApplication, begins: Bool = false, swipes: Int = 8) -> XCUIElement? {
        let predicate = NSPredicate(format: begins ? "label BEGINSWITH %@" : "label CONTAINS %@", text)
        for attempt in 0...swipes {
            let query = app.buttons.matching(predicate)
            if query.firstMatch.waitForExistence(timeout: attempt == 0 ? 8 : 1), let found = firstHittable(query) {
                return found
            }
            if attempt < swipes {
                drag(in: app, from: 0.72, to: 0.48, speed: 500)
                pause(0.6)
            }
        }
        print("LOCK_MISSING " + text)
        return nil
    }

    private func drag(in app: XCUIApplication, from: CGFloat, to: CGFloat, speed: CGFloat) {
        let window = app.windows.firstMatch
        let start = window.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: from))
        let end = window.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: to))
        start.press(forDuration: 0.05, thenDragTo: end, withVelocity: XCUIGestureVelocity(rawValue: speed), thenHoldForDuration: 0.3)
    }

    private func pause(_ seconds: TimeInterval) {
        Thread.sleep(forTimeInterval: seconds)
    }

    /// Время шага по часам Mac (запись экрана на тех же часах) и точка касания в точках экрана
    private func mark(_ name: String, point element: XCUIElement? = nil, at place: CGPoint? = nil) {
        var item: [String: Any] = ["name": name, "t": Date().timeIntervalSince1970]
        if let element, let frame = try? element.snapshot().frame {
            item["x"] = frame.midX
            item["y"] = frame.midY
        }
        if let place {
            item["x"] = place.x
            item["y"] = place.y
        }
        marks.append(item)
        print("LOCK_MARK \(marksName) \(name)")
        if let data = try? JSONSerialization.data(withJSONObject: marks, options: [.prettyPrinted, .sortedKeys]) {
            write(data, "marks_\(marksName).json")
        }
    }

    private func snap(_ name: String) {
        step += 1
        write(XCUIScreen.main.screenshot().pngRepresentation, "shots/\(marksName)_\(String(format: "%02d", step))_\(name).png")
    }

    private func dump(_ name: String) {
        var text = "=== springboard\n" + springboard.debugDescription
        if posterBoard.state == .runningForeground || posterBoard.state == .runningBackground {
            text += "\n=== PosterBoard\n" + posterBoard.debugDescription
        }
        write(Data(text.utf8), "dumps/\(name).txt")
    }

    private func write(_ data: Data, _ relative: String) {
        guard let root = environment["LOCK_OUT"], !root.isEmpty else { return }
        let url = URL(fileURLWithPath: root).appendingPathComponent(relative)
        try? FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try? data.write(to: url)
    }

    /// Системное окно (уведомления, отслеживание) не должно попасть в кадр
    private func dismissSystemAlerts() {
        for _ in 0..<3 {
            let alert = springboard.alerts.firstMatch
            guard alert.waitForExistence(timeout: 1.5) else { return }
            let labels = ["Don’t Allow", "Don't Allow", "Ask App Not to Track", "Not Now", "OK"]
            guard let label = labels.first(where: { alert.buttons[$0].exists }) else { return }
            alert.buttons[label].tap()
            pause(1.0)
        }
    }

    /// Шапка Главной показывает дату, потом по очереди подсказки: ждём свежую смену, без предложения Premium
    private func waitForFreshHeader(in app: XCUIApplication, width: CGFloat, timeout: TimeInterval) {
        let deadline = Date().addingTimeInterval(timeout)
        var last = header(in: app, width: width)
        while Date() < deadline {
            pause(0.2)
            let now = header(in: app, width: width)
            if now != last, !now.isEmpty, !now.contains("Premium") { return }
            last = now
        }
    }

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
}
