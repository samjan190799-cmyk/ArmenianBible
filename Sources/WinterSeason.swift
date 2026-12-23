import SwiftUI
import Combine

// MARK: - Новогоднее оформление: когда показывать
/// Каждый год с 15 декабря по 14 января на Главной идёт снег, а окно со стихом украшено еловыми ветвями.
/// Приходит и уходит само. Кто не хочет, выключает в Настройках (страница «Внешний вид», строка видна только в эти дни).
enum WinterSeason {
    /// Выключатель, сам по себе включён. Для снимков в App Store: -winter_decor_enabled NO
    static let storageKey = "winter_decor_enabled"

    /// Даты всегда по григорианскому календарю, какой бы ни стоял на телефоне
    private static let calendar = Calendar(identifier: .gregorian)

    static func isNow(_ date: Date = Date()) -> Bool {
        let parts = calendar.dateComponents([.month, .day], from: date)
        guard let month = parts.month, let day = parts.day else { return false }
        return (month == 12 && day >= 15) || (month == 1 && day <= 14)
    }

    /// Человек оформление не выключал. Читаем через bool(forKey:): он понимает и «NO» из строки запуска
    static var isAllowed: Bool {
        UserDefaults.standard.object(forKey: storageKey) == nil || UserDefaults.standard.bool(forKey: storageKey)
    }

    // MARK: Поздравление в шапке

    /// До Нового года шапка считает дни, потом поздравляет: с Новым годом, а с 6 января с Рождеством.
    /// Армянская Церковь празднует его восемь дней, по 13 января
    @MainActor
    static func greeting(language: AppLanguage, now: Date) -> HomeHint? {
        guard isAllowed, isNow(now) else { return nil }
        let parts = calendar.dateComponents([.month, .day], from: now)
        guard let month = parts.month, let day = parts.day else { return nil }
        if month == 12 {
            // «Научи нас так счислять дни наши, чтобы нам приобрести сердце мудрое»
            return HomeHint(
                id: "new_year_soon", symbol: "snowflake",
                caption: language.pick(hy: "Մինչև Նոր տարի", ru: "До Нового года", en: "Until New Year"),
                title: PaywallView.daysText(32 - day, language: language),
                target: .reading(bookId: 19, chapter: 90, verse: 12)
            )
        }
        if day < 6 {
            // «Венчаешь лето благости Твоей»
            return HomeHint(
                id: "new_year", symbol: "snowflake",
                caption: language.pick(hy: "Շնորհավոր Նոր տարի", ru: "С Новым годом!", en: "Happy New Year!"),
                title: language.pick(hy: "Խոսք Նոր տարվա համար", ru: "Слово на Новый год", en: "A word for the New Year"),
                target: .reading(bookId: 19, chapter: 65, verse: 11)
            )
        }
        guard day < 14 else { return nil }
        return HomeHint(
            id: "christmas", symbol: "star",
            caption: language.pick(hy: "Քրիստոս ծնաւ եւ յայտնեցաւ", ru: "Христос родился и явился!", en: "Christ is born and revealed!"),
            title: language.pick(hy: "Քրիստոսի ծնունդը", ru: "Рождество Христово", en: "The Nativity"),
            target: .nativity
        )
    }
}

// MARK: - Что из убранства показывать
struct WinterMood: Equatable {
    /// Дни подошли, и человек оформление не выключил
    var isOn = false
    /// Снег падает. Без движения (меньше движения в настройках iPhone, экономия заряда) остаются ветви и снег на карточках
    var isSnowing = false
    /// Главной сейчас не видно: снег замирает и ждёт
    var isPaused = false

    /// Кадры сменяются
    var isMoving: Bool { isOn && isSnowing && !isPaused }
}

private struct WinterMoodKey: EnvironmentKey {
    static let defaultValue = WinterMood()
}

extension EnvironmentValues {
    /// Задаёт Главная. На остальных экранах зимы нет: там читают и молятся
    var winterMood: WinterMood {
        get { self[WinterMoodKey.self] }
        set { self[WinterMoodKey.self] = newValue }
    }
}

/// Решает, есть ли сейчас зимнее убранство, и сообщает об этом всей Главной
struct WinterMoodSource: ViewModifier {
    /// Поверх Главной открыт лист или выбрана другая вкладка
    let isCovered: Bool

    @AppStorage(WinterSeason.storageKey) private var isAllowed = true
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var isSavingPower = ProcessInfo.processInfo.isLowPowerModeEnabled

    func body(content: Content) -> some View {
        content
            .environment(\.winterMood, mood)
            // Об экономии заряда система сообщает не с главного потока
            .onReceive(NotificationCenter.default.publisher(for: .NSProcessInfoPowerStateDidChange).receive(on: DispatchQueue.main)) { _ in
                isSavingPower = ProcessInfo.processInfo.isLowPowerModeEnabled
            }
    }

    private var mood: WinterMood {
        WinterMood(
            isOn: isAllowed && WinterSeason.isAllowed && WinterSeason.isNow(),
            isSnowing: !reduceMotion && !isSavingPower,
            isPaused: isCovered || scenePhase != .active
        )
    }
}
