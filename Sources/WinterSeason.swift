import SwiftUI

// MARK: - Новогоднее оформление: когда показывать
/// Каждый год с 15 декабря по 14 января во всём приложении идёт снег, а окно со стихом на Главной украшено еловыми ветвями.
/// Приходит и уходит само. Кто не хочет, выключает в Настройках (страница «Внешний вид», строка видна только в эти дни).
enum WinterSeason {
    /// Выключатель, сам по себе включён. Для снимков в App Store: -winter_decor_enabled NO
    static let storageKey = "winter_decor_enabled"

    /// Даты всегда по григорианскому календарю, какой бы ни стоял на телефоне
    private static var calendar: Calendar { Calendar(identifier: .gregorian) }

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
    /// Армянская Церковь празднует его восемь дней, по 13 января. С 1 по 5 января отсюда можно перечитать новогоднюю
    /// записку (WinterNote.swift). До полуночи о ней ни слова, это сюрприз: счёт дней открывает историю Рождества
    @MainActor
    static func greeting(language: AppLanguage, now: Date) -> HomeHint? {
        guard isAllowed, isNow(now) else { return nil }
        let parts = calendar.dateComponents([.month, .day], from: now)
        guard let month = parts.month, let day = parts.day else { return nil }
        if month == 12 {
            return HomeHint(
                id: "new_year_soon", symbol: "snowflake",
                caption: language.pick(hy: "Մինչև Նոր տարի", ru: "До Нового года", en: "Until New Year"),
                title: PaywallView.daysText(32 - day, language: language),
                target: .nativity
            )
        }
        if day < 6 {
            return HomeHint(
                id: "new_year", symbol: "snowflake",
                caption: WinterNote.greeting(language),
                title: WinterNote.title(language),
                target: .newYearNote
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

// MARK: - Окно со стихом в зимние дни
/// Что видно на Главной: ветви, огоньки и снег за окном. Снег на остальных экранах решает сам (WinterWeather)
struct WinterMood: Equatable {
    /// Дни подошли, и человек оформление не выключил
    var isOn = false
    /// Снег падает. Без движения (меньше движения в настройках iPhone, экономия заряда) остаются ветви и снег на карточках
    var isSnowing = false
    /// Главной сейчас не видно: снег за окном и огоньки замирают и ждут
    var isPaused = false

    /// Кадры сменяются
    var isMoving: Bool { isOn && isSnowing && !isPaused }
}

private struct WinterMoodKey: EnvironmentKey {
    static let defaultValue = WinterMood()
}

extension EnvironmentValues {
    /// Задаёт Главная для своего окна со стихом
    var winterMood: WinterMood {
        get { self[WinterMoodKey.self] }
        set { self[WinterMoodKey.self] = newValue }
    }
}

/// Сообщает окну на Главной, какая сейчас погода и видно ли его
struct WinterMoodSource: ViewModifier {
    /// Поверх Главной открыт лист или выбрана другая вкладка
    let isCovered: Bool

    @ObservedObject private var weather = WinterWeather.shared
    @ObservedObject private var note = WinterNoteWindow.shared
    @Environment(\.scenePhase) private var scenePhase

    func body(content: Content) -> some View {
        content.environment(\.winterMood, WinterMood(
            isOn: weather.isOn,
            isSnowing: weather.isSnowing,
            isPaused: isCovered || note.isShown || scenePhase != .active
        ))
    }
}
