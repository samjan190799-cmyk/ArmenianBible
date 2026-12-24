import SwiftUI
import Combine

// MARK: - Сколько снега намело
/// Пока приложение открыто и снег идёт, его на карточках, кнопках, ветвях и панели вкладок становится всё больше: не спеша,
/// за минуту прибавляется немного. Закрыли ненадолго, и сугробы на месте. За несколько часов они тают, и всё начинается с
/// тонкого слоя. Встряхнули телефон, и снег осыпался (WinterFall.swift): края пустые, и он ложится на них заново.
/// Когда идёт снег, решает WinterWeather (WinterSky.swift), рисует его WinterArt.swift, на экран ставит WinterViews.swift.
@MainActor
final class WinterPile: ObservableObject {
    static let shared = WinterPile()

    /// −1 — пусто, 0 — лежит первый тонкий снег, 1 — больше не бывает
    @Published private(set) var depth: CGFloat
    /// Телефон встряхнули, снег вот-вот сорвётся: каждый край сообщает, где он на экране (WinterMark)
    @Published private(set) var isBreaking = false
    /// Сколько раз снег сходил
    @Published private(set) var clearings = 0
    /// В последний раз он не упал, а растаял на месте
    private(set) var isMelting = false

    /// Есть чему осыпаться
    var hasSnow: Bool { depth > -0.9 }

    /// За сколько секунд снегопада наметает половину
    private static let half: Double = 240
    /// Сколько секунд после встряски ложится первый тонкий снег
    private static let first: Double = 90
    /// За сколько секунд без снегопада половина тает
    private static let thaw: Double = 1800
    /// На сколько должно прибавиться, чтобы снег перерисовали: глаз видит ровный рост, а работы телефону мало
    private static let step: CGFloat = 0.008

    /// Для снимков экрана в CI: -winter_snow_seconds 1500
    private static let secondsKey = "winter_snow_seconds"
    private static let savedKey = "winter_snow_saved_at"

    /// Сколько секунд снегопада сейчас лежит. Меньше нуля, пока первый снег после встряски ещё не лёг
    private var seconds: Double
    /// Когда снег шёл в последний раз
    private var lastFall: Date

    private init() {
        let defaults = UserDefaults.standard
        let now = Date()
        let saved = defaults.object(forKey: Self.savedKey) as? Date ?? now
        let left = Self.remains(of: defaults.double(forKey: Self.secondsKey), after: now.timeIntervalSince(saved))
        lastFall = now
        seconds = left
        depth = Self.depth(after: left)
    }

    private static func depth(after seconds: Double) -> CGFloat {
        seconds < 0 ? CGFloat(max(-1, seconds / first)) : CGFloat(seconds / (seconds + half))
    }

    /// Сколько осталось, если столько времени снега не было. Со временем всё приходит к первому тонкому слою: и сугробы, и пустые края
    private static func remains(of seconds: Double, after pause: Double) -> Double {
        seconds * pow(0.5, max(0, pause) / thaw)
    }

    /// Снег идёт, пока задачу не отменят: вышли из приложения, открылась новогодняя записка или снег выключили
    func fall() async {
        seconds = Self.remains(of: seconds, after: Date().timeIntervalSince(lastFall))
        depth = Self.depth(after: seconds)
        var last = ProcessInfo.processInfo.systemUptime
        while !Task.isCancelled {
            try? await Task.sleep(nanoseconds: 250_000_000)
            let now = ProcessInfo.processInfo.systemUptime
            seconds += min(1, now - last)
            last = now
            lastFall = Date()
            let grown = Self.depth(after: seconds)
            if grown - depth >= Self.step {
                depth = grown
            }
        }
        save()
    }

    /// Каждый край на экране отвечает, где он: по этим меткам снег и посыплется
    func startBreaking() {
        isBreaking = true
    }

    /// Всё, что лежало, сошло. `melting` — растаяло на месте, а не упало
    func clear(melting: Bool) {
        isMelting = melting
        isBreaking = false
        clearings += 1
        seconds = -Self.first
        lastFall = Date()
        depth = -1
        save()
    }

    private func save() {
        UserDefaults.standard.set(seconds, forKey: Self.secondsKey)
        UserDefaults.standard.set(lastFall, forKey: Self.savedKey)
    }
}
