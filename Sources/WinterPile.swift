import SwiftUI
import Combine

// MARK: - Сколько снега намело на Главную
/// Пока Главная открыта и снег идёт, его на карточках, ветвях, окне и панели вкладок становится всё больше: сначала
/// быстро, потом медленнее. Ушли ненадолго, и сугробы на месте. За несколько часов они тают, и всё начинается с тонкого слоя.
/// Рисует снег WinterArt.swift, на экран ставит WinterViews.swift.
@MainActor
final class WinterPile: ObservableObject {
    static let shared = WinterPile()

    /// 0 — лежит только первый снег, 1 — больше не бывает
    @Published private(set) var depth: CGFloat
    /// Сколько внизу экрана занимает панель вкладок: сообщает Главная
    @Published var barHeight: CGFloat = 0

    /// За сколько секунд снегопада наметает половину
    private static let half: Double = 45
    /// За сколько секунд без снегопада половина тает
    private static let thaw: Double = 1800
    /// На сколько должно прибавиться, чтобы снег перерисовали: глаз видит ровный рост, а работы телефону мало
    private static let step: CGFloat = 0.008

    /// Для снимков экрана в CI: -winter_snow_seconds 300
    private static let secondsKey = "winter_snow_seconds"
    private static let savedKey = "winter_snow_saved_at"

    /// Сколько секунд снегопада сейчас лежит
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
        CGFloat(seconds / (seconds + half))
    }

    /// Сколько осталось, если столько времени снега не было
    private static func remains(of seconds: Double, after pause: Double) -> Double {
        max(0, seconds) * pow(0.5, max(0, pause) / thaw)
    }

    /// Снег идёт, пока задачу не отменят: выбрали другую вкладку, открыли лист поверх Главной или вышли из приложения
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
        UserDefaults.standard.set(seconds, forKey: Self.secondsKey)
        UserDefaults.standard.set(lastFall, forKey: Self.savedKey)
    }
}
