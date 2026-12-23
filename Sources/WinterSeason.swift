import SwiftUI
import Combine

// MARK: - Новогоднее оформление: когда показывать
/// Каждый год с 15 декабря по 14 января на Главной идёт снег, а окно со стихом украшено еловыми ветвями.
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
    /// Армянская Церковь празднует его восемь дней, по 13 января. До 6 января отсюда открывается новогодняя записка:
    /// до полуночи запечатанная, потом раскрытая (WinterNote.swift)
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
                target: .newYearNote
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
    @ObservedObject private var note = WinterNoteWindow.shared
    private let pile = WinterPile.shared
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var isSavingPower = ProcessInfo.processInfo.isLowPowerModeEnabled

    func body(content: Content) -> some View {
        let current = mood
        content
            .environment(\.winterMood, current)
            // Пока Главная на экране и снег идёт, сугробы растут
            .task(id: current.isMoving) {
                if current.isMoving { await pile.fall() }
            }
            .background(barProbe(isOn: current.isOn))
            // Об экономии заряда система сообщает не с главного потока
            .onReceive(NotificationCenter.default.publisher(for: .NSProcessInfoPowerStateDidChange).receive(on: DispatchQueue.main)) { _ in
                isSavingPower = ProcessInfo.processInfo.isLowPowerModeEnabled
            }
    }

    /// Высота панели вкладок вместе с полоской жеста: снегу на ней нужно знать, где её верхний край
    private func barProbe(isOn: Bool) -> some View {
        GeometryReader { proxy in
            let height = isOn ? proxy.safeAreaInsets.bottom : 0
            Color.clear
                .onAppear { pile.barHeight = height }
                .onChange(of: height) { pile.barHeight = $0 }
        }
    }

    private var mood: WinterMood {
        WinterMood(
            isOn: isAllowed && WinterSeason.isAllowed && WinterSeason.isNow(),
            isSnowing: !reduceMotion && !isSavingPower,
            isPaused: isCovered || note.isShown || scenePhase != .active
        )
    }
}
