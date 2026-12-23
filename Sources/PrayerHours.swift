import SwiftUI
import Combine
import UserNotifications

// MARK: - Молитвы по часам
// Четыре короткие паузы в течение дня: утро, день, вечер, ночь. Сначала молитва из самого приложения
// (BibleVerse.prayers: «Отче наш», молитвы из молитвослова и святых отцов), ниже отрывок Писания из Библии приложения;
// по желанию тихое напоминание. Своих молитв приложение не сочиняет.
// Каждый день молитва и отрывок новые (отрывков больше ста тридцати наборов, PrayerPassages.swift), а видны они только
// с назначенного часа: до этого времени вместо молитвы закрытая карточка.

// MARK: Часы молитвы
enum PrayerHour: String, CaseIterable, Identifiable {
    case morning
    case noon
    case evening
    case night

    var id: String { rawValue }

    var symbol: String {
        switch self {
        case .morning: return "sunrise.fill"
        case .noon: return "sun.max.fill"
        case .evening: return "sunset.fill"
        case .night: return "moon.stars.fill"
        }
    }

    /// Тот же значок контуром: для полосы «Сегодня» на Главной
    var outlineSymbol: String {
        symbol.replacingOccurrences(of: ".fill", with: "")
    }

    /// Краска ниши: рассвет, полдень, закат, ночь
    var pigment: LuysPigment {
        switch self {
        case .morning: return .amber
        case .noon: return .moss
        case .evening: return .garnet
        case .night: return .lapis
        }
    }

    /// Время напоминания по умолчанию, минут от полуночи
    var defaultMinutes: Int {
        switch self {
        case .morning: return 7 * 60 + 30
        case .noon: return 12 * 60
        case .evening: return 18 * 60 + 30
        case .night: return 21 * 60 + 30
        }
    }

    /// Какой час молитвы сейчас по местному времени
    static func current(at date: Date = Date()) -> PrayerHour {
        let hour = Calendar.current.component(.hour, from: date)
        switch hour {
        case 4..<11: return .morning
        case 11..<16: return .noon
        case 16..<21: return .evening
        default: return .night
        }
    }

    func title(for language: AppLanguage) -> String {
        switch self {
        case .morning: return language.pick(hy: "Առավոտյան աղոթք", ru: "Утренняя молитва", en: "Morning prayer")
        case .noon: return language.pick(hy: "Կեսօրվա աղոթք", ru: "Полуденная молитва", en: "Midday prayer")
        case .evening: return language.pick(hy: "Երեկոյան աղոթք", ru: "Вечерняя молитва", en: "Evening prayer")
        case .night: return language.pick(hy: "Գիշերային աղոթք", ru: "Молитва на ночь", en: "Night prayer")
        }
    }

    /// Время для надписи, в формате языка приложения («18:30» или «6:30 PM»)
    static func timeText(_ minutes: Int, language: AppLanguage) -> String {
        let date = Calendar.current.date(bySettingHour: minutes / 60, minute: minutes % 60, second: 0, of: Date()) ?? Date()
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: language.localeCode)
        formatter.dateStyle = .none
        formatter.timeStyle = .short
        return formatter.string(from: date)
    }

    /// Подпись часа, который ещё не настал: «с 18:00»
    static func opensFromText(_ minutes: Int, language: AppLanguage) -> String {
        let time = timeText(minutes, language: language)
        return language.pick(hy: "\(time)-ից", ru: "с \(time)", en: "from \(time)")
    }

    func shortTitle(for language: AppLanguage) -> String {
        switch self {
        case .morning: return language.pick(hy: "Առավոտ", ru: "Утро", en: "Morning")
        case .noon: return language.pick(hy: "Կեսօր", ru: "День", en: "Midday")
        case .evening: return language.pick(hy: "Երեկո", ru: "Вечер", en: "Evening")
        case .night: return language.pick(hy: "Գիշեր", ru: "Ночь", en: "Night")
        }
    }

    func invitation(for language: AppLanguage) -> String {
        switch self {
        case .morning:
            return language.pick(
                hy: "Սկսեք օրը շնորհակալությամբ և լույսով",
                ru: "Начните день с благодарности и света",
                en: "Begin the day with thanks and light"
            )
        case .noon:
            return language.pick(
                hy: "Կանգ առեք մեկ րոպե օրվա մեջտեղում",
                ru: "Остановитесь на минуту посреди дня",
                en: "Pause for a minute in the middle of the day"
            )
        case .evening:
            return language.pick(
                hy: "Շնորհակալ եղեք անցած օրվա համար և հանձնեք ձեր հոգսերը Աստծուն",
                ru: "Поблагодарите за прожитый день и передайте Богу свои заботы",
                en: "Give thanks for the day and hand your cares to God"
            )
        case .night:
            return language.pick(
                hy: "Բաց թողեք օրը և խաղաղությամբ պառկեք քնելու",
                ru: "Отпустите день и ложитесь спать с миром",
                en: "Let the day go and lie down in peace"
            )
        }
    }

    /// Молитвы этого часа из BibleVerse.prayers: каждая узнаётся по началу русского текста
    /// (scripts/prayer_passages_check.mjs проверяет, что каждое начало находит ровно одну молитву)
    var prayerStarts: [String] {
        switch self {
        case .morning: return ["Слава Тебе, Господи Боже мой", "Отче наш", "Хранитель всех", "Господи Иисусе Христе, умножь", "Отец Небесный, благослови", "Благодарю Тебя"]
        case .noon: return ["Отче наш", "Даруй нам мир Твой", "Господи и Владыка живота моего", "Исцели меня", "Господь сохранит тебя", "Господи Иисусе Христе, умножь"]
        case .evening: return ["Господи Боже наш, если согрешил", "Благодарю Тебя", "Прими с благоволением", "Господи мой и Бог мой! Ради", "Даруй нам мир Твой", "Отец Небесный, благослови"]
        case .night: return ["Господи Боже наш, если согрешил", "Хранитель всех", "Господи мой и Бог мой! Ради", "Отче наш", "Прими с благоволением"]
        }
    }

    /// Молитва этого часа на заданный день: молитвы идут по кругу
    func prayer(forDay day: Int) -> BibleVerse? {
        let list = prayerStarts.compactMap { start in
            BibleVerse.prayers.first { $0.textRu.hasPrefix(start) }
        }
        guard !list.isEmpty else { return nil }
        let shift: Int
        switch self {
        case .morning: shift = 0
        case .noon: shift = 2
        case .evening: shift = 4
        case .night: shift = 1
        }
        return list[((day + shift) % list.count + list.count) % list.count]
    }

    /// Все наборы отрывков этого часа (таблица в PrayerPassages.swift). Каждый набор показывается вместе
    var passageSets: [[PrayerPassage]] {
        let table: [[[Int]]]
        switch self {
        case .morning: table = PrayerPassageTable.morning
        case .noon: table = PrayerPassageTable.noon
        case .evening: table = PrayerPassageTable.evening
        case .night: table = PrayerPassageTable.night
        }
        return table.map { group in
            group.map { PrayerPassage(bookId: $0[0], chapter: $0[1], from: $0[2], to: $0[3]) }
        }
    }

    /// Набор отрывков на заданный день: набор идёт по кругу, поэтому молитва каждый день новая.
    /// У каждого часа свой сдвиг и свой размер таблицы, так что утро, день, вечер и ночь не повторяют друг друга в одном порядке
    func passages(forDay day: Int) -> [PrayerPassage] {
        let sets = passageSets
        guard !sets.isEmpty else { return [] }
        let shift: Int
        switch self {
        case .morning: shift = 0
        case .noon: shift = 11
        case .evening: shift = 5
        case .night: shift = 17
        }
        let index = ((day + shift) % sets.count + sets.count) % sets.count
        return sets[index]
    }

    /// Отрывки на сегодня
    var passages: [PrayerPassage] {
        passages(forDay: VersePuzzleLogic.dayNumber())
    }
}

struct PrayerPassage {
    let bookId: Int
    let chapter: Int
    let from: Int
    let to: Int
}

/// Отрывок, прочитанный из базы: ссылка и текст на языке интерфейса
struct PrayerPassageText: Identifiable {
    let reference: String
    let text: String
    var id: String { reference }

    /// Приводит стих из базы к читаемому виду. Убирает заголовок Псалма в квадратных скобках («[Псалом Давида.]»), букву алфавита
    /// в начале стиха («NUN. Thy word…») и примечания переводчиков в фигурных скобках с двоеточием («{lamp: or, candle}»).
    /// Слова, добавленные переводчиком («{is}»), и слова в квадратных скобках остаются, но без скобок
    static func clean(_ raw: String) -> String {
        var text = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        if text.hasPrefix("["), let close = text.firstIndex(of: "]") {
            text.removeSubrange(text.startIndex...close)
            text = text.trimmingCharacters(in: .whitespacesAndNewlines)
        }
        if let dot = text.firstIndex(of: "."), text.distance(from: text.startIndex, to: dot) <= 7,
           !text[text.startIndex..<dot].isEmpty,
           text[text.startIndex..<dot].allSatisfy({ $0.isASCII && $0.isUppercase }) {
            text.removeSubrange(text.startIndex...dot)
        }
        var result = ""
        var index = text.startIndex
        while index < text.endIndex {
            let character = text[index]
            if character == "{", let close = text[index...].firstIndex(of: "}") {
                let inner = text[text.index(after: index)..<close]
                if !inner.contains(":") { result += String(inner) }
                index = text.index(after: close)
            } else {
                result.append(character)
                index = text.index(after: index)
            }
        }
        result = result.replacingOccurrences(of: "[", with: "").replacingOccurrences(of: "]", with: "")
        while result.contains("  ") { result = result.replacingOccurrences(of: "  ", with: " ") }
        return result.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    static func load(_ passage: PrayerPassage, language: AppLanguage) -> PrayerPassageText? {
        var parts: [String] = []
        for verse in passage.from...passage.to {
            if let found = BibleDatabase.shared.getVerseText(bookId: passage.bookId, chapter: passage.chapter, verse: verse) {
                let text = clean(found.text(for: language))
                if !text.isEmpty { parts.append(text) }
            }
        }
        guard !parts.isEmpty else { return nil }
        var bookName = ""
        if let book = ScriptureReferenceParser.book(id: passage.bookId) {
            switch language {
            case .armenian: bookName = book.nameHy
            case .russian: bookName = book.nameRu
            case .english: bookName = book.nameEn
            }
        }
        let verses = passage.from == passage.to ? "\(passage.from)" : "\(passage.from)–\(passage.to)"
        let reference = bookName.isEmpty ? "\(passage.chapter):\(verses)" : "\(bookName) \(passage.chapter):\(verses)"
        return PrayerPassageText(reference: reference, text: parts.joined(separator: " "))
    }
}

// MARK: Хранилище: напоминания и «помолился сегодня»
final class PrayerHoursStore: ObservableObject {
    static let shared = PrayerHoursStore()

    private let defaults = UserDefaults.standard
    private let doneDayKey = "prayer_hours_done_day_v1"
    private let doneIdsKey = "prayer_hours_done_ids_v1"

    @Published private(set) var enabled: Set<PrayerHour> = []
    @Published private(set) var minutes: [PrayerHour: Int] = [:]
    @Published private(set) var doneToday: Set<PrayerHour> = []
    /// Человек отказал в уведомлениях: подсказываем, где их разрешить
    @Published var showsPermissionHint = false

    private static func enabledKey(_ hour: PrayerHour) -> String { "prayer_hour_\(hour.rawValue)_on_v1" }
    private static func minutesKey(_ hour: PrayerHour) -> String { "prayer_hour_\(hour.rawValue)_minutes_v1" }

    private init() {
        for hour in PrayerHour.allCases {
            if defaults.bool(forKey: Self.enabledKey(hour)) { enabled.insert(hour) }
            minutes[hour] = defaults.object(forKey: Self.minutesKey(hour)) as? Int ?? hour.defaultMinutes
        }
        refreshDone()
    }

    /// Включено ли хотя бы одно напоминание (читает прямо из хранилища: годится для любого потока)
    static var hasEnabledReminders: Bool {
        PrayerHour.allCases.contains { UserDefaults.standard.bool(forKey: enabledKey($0)) }
    }

    /// Человек уже пользовался разделом: включал напоминание или хоть раз отмечал молитву
    static var hasHistory: Bool {
        hasEnabledReminders || UserDefaults.standard.object(forKey: "prayer_hours_done_day_v1") != nil
    }

    /// Напоминания для планировщика. Повторяющиеся: в системе каждое занимает одну запись из 64 возможных
    static func reminderRequests(language: AppLanguage) -> [UNNotificationRequest] {
        let defaults = UserDefaults.standard
        return PrayerHour.allCases.compactMap { hour -> UNNotificationRequest? in
            guard defaults.bool(forKey: enabledKey(hour)) else { return nil }
            let total = defaults.object(forKey: minutesKey(hour)) as? Int ?? hour.defaultMinutes
            var parts = DateComponents()
            parts.hour = min(23, max(0, total / 60))
            parts.minute = min(59, max(0, total % 60))

            let content = UNMutableNotificationContent()
            content.title = hour.title(for: language)
            content.body = language.pick(
                hy: "Լռության և աղոթքի րոպե։ Բացեք Luys-ը։",
                ru: "Минута тишины и молитвы. Откройте Luys.",
                en: "A quiet minute for prayer. Open Luys."
            )
            content.sound = .default
            let trigger = UNCalendarNotificationTrigger(dateMatching: parts, repeats: true)
            return UNNotificationRequest(identifier: "prayer_hour_\(hour.rawValue)", content: content, trigger: trigger)
        }
    }

    func isEnabled(_ hour: PrayerHour) -> Bool { enabled.contains(hour) }

    func reminderMinutes(for hour: PrayerHour) -> Int { minutes[hour] ?? hour.defaultMinutes }

    // MARK: Когда молитва открывается
    /// Молитва открывается в назначенное время своего часа (время напоминания; по умолчанию 7:30, 12:00, 18:30 и 21:30)
    /// и остаётся открытой до полуночи. Ночная после полуночи остаётся открытой до утреннего времени.
    /// Напоминание включать не обязательно: время работает и без него
    func isOpen(_ hour: PrayerHour, at date: Date = Date()) -> Bool {
        let now = Self.minutesOfDay(date)
        if now >= openingMinutes(for: hour) { return true }
        return hour == .night && now < reminderMinutes(for: .morning)
    }

    /// Со скольки минут от полуночи открыта молитва этого часа. Вечерняя открывается и к приходу уведомления
    /// «Вечерняя молитва и покой», если оно настроено раньше: нажатие на него не должно вести на закрытую карточку
    func openingMinutes(for hour: PrayerHour) -> Int {
        let own = reminderMinutes(for: hour)
        let manager = BibleManager.shared
        guard hour == .evening, manager.eveningNotificationsEnabled else { return own }
        return min(own, Self.minutesOfDay(manager.eveningNotificationTime))
    }

    /// Через сколько минут молитва откроется; nil, если уже открыта
    func minutesUntilOpen(_ hour: PrayerHour, at date: Date = Date()) -> Int? {
        guard !isOpen(hour, at: date) else { return nil }
        return max(1, openingMinutes(for: hour) - Self.minutesOfDay(date))
    }

    private static func minutesOfDay(_ date: Date) -> Int {
        let parts = Calendar.current.dateComponents([.hour, .minute], from: date)
        return (parts.hour ?? 0) * 60 + (parts.minute ?? 0)
    }

    func setEnabled(_ hour: PrayerHour, _ on: Bool) {
        if on {
            BibleManager.shared.requestNotificationPermission { [weak self] granted in
                guard let self else { return }
                if granted {
                    self.enabled.insert(hour)
                    self.defaults.set(true, forKey: Self.enabledKey(hour))
                    self.showsPermissionHint = false
                    BibleManager.shared.scheduleAllNotifications()
                    Funnel.track("feature_used", ["feature": "prayer_reminder_on"])
                } else {
                    self.showsPermissionHint = true
                    self.objectWillChange.send()
                }
            }
        } else {
            enabled.remove(hour)
            defaults.set(false, forKey: Self.enabledKey(hour))
            BibleManager.shared.scheduleAllNotifications()
        }
    }

    func setMinutes(_ hour: PrayerHour, _ value: Int) {
        let clamped = min(24 * 60 - 1, max(0, value))
        minutes[hour] = clamped
        defaults.set(clamped, forKey: Self.minutesKey(hour))
        if enabled.contains(hour) {
            BibleManager.shared.scheduleAllNotifications()
        }
    }

    // MARK: Помолился сегодня
    private func refreshDone() {
        let today = VersePuzzleLogic.dayNumber()
        if defaults.integer(forKey: doneDayKey) == today {
            let ids = defaults.array(forKey: doneIdsKey) as? [String] ?? []
            doneToday = Set(ids.compactMap { PrayerHour(rawValue: $0) })
        } else {
            doneToday = []
        }
    }

    /// Отметка «Аминь». Возвращает true, если час отмечен впервые за сегодня
    @discardableResult
    func markDone(_ hour: PrayerHour) -> Bool {
        refreshDone()
        guard !doneToday.contains(hour) else { return false }
        doneToday.insert(hour)
        defaults.set(VersePuzzleLogic.dayNumber(), forKey: doneDayKey)
        defaults.set(doneToday.map { $0.rawValue }, forKey: doneIdsKey)
        return true
    }

    /// Новый день: вчерашние отметки больше не показываются
    func refresh() {
        refreshDone()
    }

    /// Сколько молитв сегодня прочитано; пока ни одной, nil
    func doneText(for language: AppLanguage) -> String? {
        let done = doneToday.count
        guard done > 0 else { return nil }
        return language.pick(
            hy: "Այսօր աղոթել եք՝ \(done) / 4",
            ru: "Сегодня помолились: \(done) из 4",
            en: "Prayed today: \(done) of 4"
        )
    }
}

// MARK: Карточка на главном экране
struct PrayerHoursBannerCardView: View {
    let language: AppLanguage
    let primaryTextColor: Color
    let secondaryAccentColor: Color
    let onOpen: () -> Void

    @ObservedObject private var store = PrayerHoursStore.shared

    private var subtitle: String {
        if let done = store.doneText(for: language) { return done }
        let now = PrayerHour.current()
        return language.pick(
            hy: "Հիմա՝ \(now.title(for: .armenian).lowercased())",
            ru: "Сейчас: \(now.title(for: .russian).lowercased())",
            en: "Now: \(now.title(for: .english).lowercased())"
        )
    }

    var body: some View {
        HomeSectionCard(
            art: .prayerHours,
            eyebrow: language.pick(hy: "ԱՂՈԹՔ ԺԱՄԵՐՈՎ", ru: "МОЛИТВЫ ПО ЧАСАМ", en: "PRAYERS BY THE HOUR"),
            title: language.pick(hy: "Աղոթքի րոպե օրվա ընթացքում", ru: "Минута молитвы в течение дня", en: "A minute of prayer through the day"),
            subtitle: subtitle,
            status: store.doneText(for: language),
            onOpen: onOpen
        )
        .onAppear { store.refresh() }
    }
}

// MARK: Экран молитв по часам
struct PrayerHoursView: View {
    @Environment(\.dismiss) private var dismiss
    @ObservedObject private var manager = BibleManager.shared
    @ObservedObject private var store = PrayerHoursStore.shared
    /// Выбор «современный / грабар»: экран перерисовывается, если выбор сменили
    @ObservedObject private var textSettings = PrayerTextSettings.shared

    @State private var selected: PrayerHour
    @State private var passages: [PrayerPassageText] = []
    /// Текущее время: обновляется раз в несколько секунд, чтобы закрытая молитва раскрылась сама, когда придёт её час
    @State private var now = Date()
    private let clock = Timer.publish(every: 5, on: .main, in: .common).autoconnect()
    /// Закрытие, когда экран показан поверх приложения по нажатию на уведомление (NotificationRouter)
    private let onClose: (() -> Void)?

    private var language: AppLanguage { manager.appLanguage }

    /// `initialHour`: час из уведомления; без него открывается тот, что идёт сейчас
    init(initialHour: PrayerHour? = nil, onClose: (() -> Void)? = nil) {
        self.onClose = onClose
        _selected = State(initialValue: initialHour ?? PrayerHour.current())
    }

    var body: some View {
        ZStack {
            PaperBackground()

            VStack(spacing: 0) {
                header

                ScrollView(showsIndicators: false) {
                    VStack(spacing: 24) {
                        hourSelector
                        prayerCard
                        reminders
                    }
                    .padding(.horizontal, 20)
                    .padding(.top, 8)
                    .padding(.bottom, 28)
                    .frame(maxWidth: 640)
                    .frame(maxWidth: .infinity)
                }
            }
        }
        .onAppear {
            NotificationRouter.shared.visiblePrayerScreens += 1
            now = Date()
            store.refresh()
            loadPassages()
            Funnel.track("feature_used", ["feature": "prayer_hours_opened"])
        }
        .onDisappear {
            NotificationRouter.shared.visiblePrayerScreens -= 1
        }
        .onReceive(NotificationRouter.shared.hourRequests) { hour in
            now = Date()
            store.refresh()
            withAnimation(.easeInOut(duration: 0.3)) { selected = hour }
        }
        .onReceive(clock) { value in
            withAnimation(.easeInOut(duration: 0.5)) { now = value }
        }
        .onChange(of: selected) { _ in loadPassages() }
        .onChange(of: manager.appLanguage) { _ in loadPassages() }
    }

    // MARK: Верх экрана
    private var header: some View {
        LuysSheetBar(
            title: language.pick(hy: "Աղոթք ժամերով", ru: "Молитвы по часам", en: "Prayers by the hour"),
            language: language,
            onClose: {
                if let onClose {
                    onClose()
                } else {
                    dismiss()
                }
            }
        )
    }

    // MARK: Выбор часа
    /// Четыре арки. Чей час настал, та цветная; остальные пустые, под ними время открытия
    private var hourSelector: some View {
        HStack(alignment: .top, spacing: 6) {
            ForEach(PrayerHour.allCases) { hour in
                Button {
                    guard hour != selected else { return }
                    Haptics.selection()
                    withAnimation(PaperMotion.animation(PaperMotion.swap)) { selected = hour }
                } label: {
                    hourArch(hour)
                }
                .buttonStyle(FluidSpringButtonStyle(scaleDown: 0.95))
                .accessibilityLabel(Text(hour.title(for: language)))
                .accessibilityValue(Text(hourNote(hour) ?? ""))
                .accessibilityAddTraits(hour == selected ? .isSelected : [])
            }
        }
    }

    private func hourArch(_ hour: PrayerHour) -> some View {
        let isSelected = hour == selected
        let isDone = store.doneToday.contains(hour)
        return VStack(spacing: 7) {
            Group {
                if store.isOpen(hour, at: now) || isDone {
                    LuysIconNiche(symbol: hour.symbol, pigment: hour.pigment, width: 58)
                } else {
                    HomeNicheShape(inset: 0.5)
                        .fill(SanctuaryPalette.surface)
                        .overlay(HomeNicheShape(inset: 0.5).stroke(SanctuaryPalette.border, lineWidth: 1))
                        .overlay {
                            Image(systemName: hour.outlineSymbol)
                                .font(.system(size: 22))
                                .foregroundColor(Paper.inkTertiary)
                                .offset(y: 3)
                        }
                        .frame(width: 58, height: 68)
                }
            }
            .overlay(alignment: .bottom) {
                if isDone {
                    Image(systemName: "checkmark")
                        .font(.system(size: 10, weight: .bold))
                        .foregroundColor(Paper.onGold)
                        .frame(width: 20, height: 20)
                        .background(Circle().fill(Paper.goldFill))
                        .overlay(Circle().strokeBorder(Paper.page, lineWidth: 2))
                        .offset(y: 8)
                }
            }

            VStack(spacing: 2) {
                Text(hour.shortTitle(for: language))
                    .font(PaperFont.font(size: 14, weight: isSelected ? .semibold : .medium))
                    .foregroundColor(isSelected ? Paper.ink : Paper.inkSecondary)
                if let note = hourNote(hour) {
                    Text(note)
                        .font(PaperFont.font(size: 12.5))
                        .foregroundColor(Paper.inkSecondary)
                }
            }
            .lineLimit(1)
            .minimumScaleFactor(0.7)
            .padding(.top, 2)

            Capsule()
                .fill(isSelected ? Paper.goldFill : Color.clear)
                .frame(width: 26, height: 2.5)
        }
        .frame(maxWidth: .infinity)
        .contentShape(Rectangle())
    }

    /// Под закрытым часом время, когда он откроется
    private func hourNote(_ hour: PrayerHour) -> String? {
        guard !store.isOpen(hour, at: now), !store.doneToday.contains(hour) else { return nil }
        return PrayerHour.opensFromText(store.openingMinutes(for: hour), language: language)
    }

    // MARK: Молитва выбранного часа: до назначенного времени закрыта
    @ViewBuilder
    private var prayerCard: some View {
        if store.isOpen(selected, at: now) {
            openCard.transition(.opacity)
        } else {
            lockedCard.transition(.opacity)
        }
    }

    /// Закрытая карточка: ни отрывка, ни ссылки, ни приглашения, ни кнопки «Аминь», только час и сколько осталось
    private var lockedCard: some View {
        let opensAtText = PrayerHour.timeText(store.openingMinutes(for: selected), language: language)
        let wait = store.minutesUntilOpen(selected, at: now) ?? 1
        return VStack(spacing: 16) {
            VStack(spacing: 7) {
                Text(selected.title(for: language))
                    .font(PaperFont.font(size: 23, weight: .semibold))
                    .foregroundColor(Paper.ink)
                    .accessibilityAddTraits(.isHeader)
                Text(language.pick(
                    hy: "Աղոթքը կբացվի ժամը \(opensAtText)-ին",
                    ru: "Откроется в \(opensAtText)",
                    en: "Opens at \(opensAtText)"
                ))
                .font(PaperFont.font(size: 17, weight: .semibold))
                .foregroundColor(Paper.gold)
                Text(waitText(wait))
                    .font(PaperFont.font(size: 14).monospacedDigit())
                    .foregroundColor(Paper.inkSecondary)
            }

            Text(language.pick(
                hy: "Աղոթքի տեքստը երևում է միայն իր ժամին։ Վերադարձեք, երբ ժամանակը գա։",
                ru: "Текст молитвы виден только в свой час. Возвращайтесь, когда придёт время.",
                en: "The prayer is revealed only at its hour. Come back when the time comes."
            ))
            .font(PaperFont.font(size: 14.5))
            .foregroundColor(Paper.inkSecondary)
            .lineSpacing(AIChatText.spacing(14.5, line: 1.42, language: language))
            .fixedSize(horizontal: false, vertical: true)
        }
        .multilineTextAlignment(.center)
        .padding(.horizontal, 22)
        .padding(.vertical, 28)
        .frame(maxWidth: .infinity)
        .paperSheet(cornerRadius: 20)
    }

    /// Сколько осталось, по-человечески: «2 ч 35 мин», «12 мин»
    private func waitText(_ minutes: Int) -> String {
        let total = max(1, minutes)
        let hours = total / 60
        let mins = total % 60
        if hours > 0 {
            return language.pick(hy: "Մնաց՝ \(hours) ժ \(mins) ր", ru: "Осталось \(hours) ч \(mins) мин", en: "In \(hours) h \(mins) min")
        }
        return language.pick(hy: "Մնաց՝ \(mins) ր", ru: "Осталось \(mins) мин", en: "In \(mins) min")
    }

    /// Открытая молитва: молитва и отрывок Писания на сегодня, кнопка «Аминь»
    private var openCard: some View {
        let done = store.doneToday.contains(selected)
        let prayer = selected.prayer(forDay: VersePuzzleLogic.dayNumber())
        return VStack(spacing: 20) {
            VStack(spacing: 6) {
                Text(selected.title(for: language))
                    .font(PaperFont.font(size: 23, weight: .semibold))
                    .foregroundColor(Paper.ink)
                    .accessibilityAddTraits(.isHeader)
                Text(selected.invitation(for: language))
                    .font(PaperFont.font(size: 14))
                    .foregroundColor(Paper.inkSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }

            if let prayer {
                sacredText(prayer.hourText(for: language), reference: prayer.reference(for: language), size: 19)

                HStack(spacing: 12) {
                    line
                    Text(language.capitals(language.pick(hy: "Ընթերցում Սուրբ Գրքից", ru: "Чтение из Писания", en: "Scripture reading")))
                        .font(PaperFont.font(size: 11.5, weight: .semibold))
                        .tracking(1.1)
                        .foregroundColor(Paper.gold)
                        .fixedSize()
                    line
                }
            }

            if passages.isEmpty {
                Text(language.pick(
                    hy: "Տեքստը հասանելի չէ",
                    ru: "Текст сейчас недоступен",
                    en: "The text is not available right now"
                ))
                .font(PaperFont.font(size: 14.5))
                .foregroundColor(Paper.inkSecondary)
            } else {
                VStack(spacing: 20) {
                    ForEach(passages) { passage in
                        sacredText(passage.text, reference: passage.reference, size: 18)
                    }
                }
            }

            if done {
                HStack(spacing: 8) {
                    Image(systemName: "checkmark.circle.fill")
                        .font(.system(size: 17))
                    Text(language.pick(hy: "Այսօր աղոթել եք", ru: "Сегодня помолились", en: "Prayed today"))
                        .font(PaperFont.font(size: 16, weight: .semibold))
                }
                .foregroundColor(Paper.moss)
                .frame(minHeight: 52)
                .accessibilityElement(children: .combine)
            } else {
                Button(language.pick(hy: "Ամեն", ru: "Аминь", en: "Amen")) {
                    amen()
                }
                .buttonStyle(LuysButtonStyle())
            }
        }
        .multilineTextAlignment(.center)
        .padding(.horizontal, 20)
        .padding(.top, 24)
        .padding(.bottom, 20)
        .frame(maxWidth: .infinity)
        .paperSheet(cornerRadius: 20)
    }

    private var line: some View {
        Rectangle()
            .fill(Paper.goldFill.opacity(0.4))
            .frame(height: 1)
    }

    private func sacredText(_ text: String, reference: String, size: CGFloat) -> some View {
        VStack(spacing: 8) {
            Text(text)
                .font(PaperFont.font(size: size))
                .foregroundColor(Paper.ink)
                .lineSpacing(AIChatText.spacing(size, line: 1.5, language: language))
                .fixedSize(horizontal: false, vertical: true)
            Text(reference)
                .font(PaperFont.font(size: 14, weight: .semibold))
                .foregroundColor(Paper.gold)
        }
    }

    // MARK: Время молитв и напоминания
    private var reminders: some View {
        VStack(spacing: 12) {
            VStack(spacing: 4) {
                LuysSectionTitle(text: language.pick(hy: "Աղոթքի ժամեր", ru: "Время молитв", en: "Prayer times"), language: language)
                Text(language.pick(
                    hy: "Այս ժամին աղոթքը բացվում է։ Հիշեցումը՝ ըստ ցանկության։",
                    ru: "В это время молитва открывается. Напоминание по желанию.",
                    en: "The prayer opens at this time. The reminder is optional."
                ))
                .font(PaperFont.font(size: 13.5))
                .foregroundColor(Paper.inkSecondary)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .padding(.horizontal, 6)

            VStack(spacing: 0) {
                ForEach(PrayerHour.allCases) { hour in
                    HStack(spacing: 13) {
                        LuysIconNiche(symbol: hour.symbol, pigment: hour.pigment, width: 36)
                        Text(hour.shortTitle(for: language))
                            .font(PaperFont.font(size: 16.5, weight: .medium))
                            .foregroundColor(Paper.ink)
                            .lineLimit(1)
                            .minimumScaleFactor(0.75)
                        Spacer(minLength: 4)
                        DatePicker("", selection: timeBinding(for: hour), displayedComponents: .hourAndMinute)
                            .labelsHidden()
                            .accessibilityLabel(Text(language.pick(hy: "Աղոթքի ժամը", ru: "Время молитвы", en: "Prayer time")))
                        Toggle("", isOn: toggleBinding(for: hour))
                            .labelsHidden()
                            .tint(Paper.goldFill)
                            .accessibilityLabel(Text(language.pick(hy: "Հիշեցում", ru: "Напоминание", en: "Reminder")))
                    }
                    .padding(.horizontal, 16)
                    .padding(.vertical, 10)
                    if hour != PrayerHour.allCases.last {
                        LuysDivider(inset: 65)
                    }
                }
            }
            .paperSheet(cornerRadius: 20)

            if store.showsPermissionHint {
                Text(language.pick(
                    hy: "Թույլատրեք ծանուցումները Luys-ի համար iPhone-ի կարգավորումներում",
                    ru: "Разрешите уведомления для Luys в настройках iPhone",
                    en: "Allow notifications for Luys in the iPhone Settings"
                ))
                .font(PaperFont.font(size: 14, weight: .medium))
                .foregroundColor(Paper.cinnabar)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 6)
            }
        }
    }

    // MARK: Привязки и действия
    private func toggleBinding(for hour: PrayerHour) -> Binding<Bool> {
        Binding(
            get: { store.isEnabled(hour) },
            set: { store.setEnabled(hour, $0) }
        )
    }

    private func timeBinding(for hour: PrayerHour) -> Binding<Date> {
        Binding(
            get: {
                let total = store.reminderMinutes(for: hour)
                return Calendar.current.date(bySettingHour: total / 60, minute: total % 60, second: 0, of: Date()) ?? Date()
            },
            set: { newValue in
                let parts = Calendar.current.dateComponents([.hour, .minute], from: newValue)
                store.setMinutes(hour, (parts.hour ?? 0) * 60 + (parts.minute ?? 0))
            }
        )
    }

    private func loadPassages() {
        passages = selected.passages.compactMap { PrayerPassageText.load($0, language: language) }
    }

    private func amen() {
        guard store.isOpen(selected), store.markDone(selected) else { return }
        Haptics.notify(.success)
        // Молитва питает Гранатовое древо так же, как шаг плана чтения: задание дня не засчитывается, но древо поливается
        PomegranateTreeManager.shared.record(.plan)
        Funnel.track("feature_used", ["feature": "prayer_hour_done"])
    }
}
