import Foundation
import Combine

// MARK: - Хранилище «Личного пути»
// Путь, отметки и время напоминания лежат на этом телефоне (UserDefaults) и в iCloud не уходят.
// Напоминания по дням ставит BibleManager.scheduleAllNotifications (пункт 6): там же все остальные уведомления,
// а iOS держит не больше 64 запланированных.

/// Одно напоминание: на какое время и что показать. Уведомление из него собирает BibleManager
struct PathReminder: Equatable {
    let identifier: String
    let title: String
    let body: String
    /// Год, месяц, день, час и минута срабатывания
    let date: DateComponents
}

final class PersonalPathStore: ObservableObject {
    static let shared = PersonalPathStore()

    /// Номера уведомлений начинаются с этого; по нему NotificationRouter понимает, что нажали на «Личный путь»
    static let notificationPrefix = "personal_path_"
    /// На сколько дней вперёд ставим напоминания (утром читать по одному дню)
    static let reminderDaysAhead = 4
    /// Время напоминания по умолчанию: 8:00
    static let defaultReminderMinutes = 8 * 60

    private static let pathKey = "personal_path_v1"
    private static let remindersKey = "personal_path_reminders_on_v1"
    private static let minutesKey = "personal_path_reminder_minutes_v1"
    private static let freeDayUsedKey = "personal_path_free_day_used_v1"

    @Published private(set) var path: PersonalPath?
    @Published private(set) var remindersOn: Bool
    /// Минуты от полуночи
    @Published private(set) var reminderMinutes: Int
    /// Путь на этом телефоне уже составляли. Бесплатный первый день даётся один раз, поэтому отметка переживает `reset()`
    @Published private(set) var freeDayUsed: Bool

    private init() {
        let savedPath = Self.loadPath()
        // Путь, составленный до появления отметки, свой бесплатный день уже потратил
        if savedPath != nil {
            UserDefaults.standard.set(true, forKey: Self.freeDayUsedKey)
        }
        path = savedPath
        remindersOn = UserDefaults.standard.bool(forKey: Self.remindersKey)
        reminderMinutes = Self.loadMinutes()
        freeDayUsed = UserDefaults.standard.bool(forKey: Self.freeDayUsedKey)
    }

    // MARK: Чтение с диска (в том числе для уведомлений, без самого хранилища)
    private static func loadPath() -> PersonalPath? {
        guard let data = UserDefaults.standard.data(forKey: pathKey) else { return nil }
        return try? JSONDecoder().decode(PersonalPath.self, from: data)
    }

    private static func loadMinutes() -> Int {
        guard let saved = UserDefaults.standard.object(forKey: minutesKey) as? Int, (0..<1440).contains(saved) else {
            return defaultReminderMinutes
        }
        return saved
    }

    private func persist() {
        if let path, let data = try? JSONEncoder().encode(path) {
            UserDefaults.standard.set(data, forKey: Self.pathKey)
        } else {
            UserDefaults.standard.removeObject(forKey: Self.pathKey)
        }
    }

    // MARK: Путь
    /// Начинает новый путь: прежний и его отметки удаляются
    func start(topic: PathTopic, days: [PathDay]) {
        path = PersonalPath(id: UUID(), topic: topic, createdAt: Date(), days: days.sorted { $0.number < $1.number }, completed: [])
        freeDayUsed = true
        UserDefaults.standard.set(true, forKey: Self.freeDayUsedKey)
        persist()
        refreshReminders()
    }

    /// Дописывает дни, которых в пути ещё нет (уже есть день с таким номером: пропускаем)
    func append(_ days: [PathDay]) {
        guard var current = path else { return }
        let known = Set(current.days.map { $0.number })
        let fresh = days.filter { !known.contains($0.number) && $0.number <= PersonalPathLogic.daysPerPath }
        guard !fresh.isEmpty else { return }
        current.days.append(contentsOf: fresh)
        current.days.sort { $0.number < $1.number }
        path = current
        persist()
        refreshReminders()
    }

    /// Отмечает день прочитанным или снимает отметку. Возвращает true, если день отмечен только что
    @discardableResult
    func toggle(day number: Int) -> Bool {
        guard var current = path, current.days.contains(where: { $0.number == number }) else { return false }
        let isNew = !current.completed.contains(number)
        if isNew {
            current.completed.insert(number)
        } else {
            current.completed.remove(number)
        }
        path = current
        persist()
        refreshReminders()
        return isNew
    }

    func reset() {
        path = nil
        persist()
        refreshReminders()
    }

    // MARK: Напоминания
    func setReminders(on: Bool, minutes: Int) {
        remindersOn = on
        reminderMinutes = min(max(minutes, 0), 1439)
        UserDefaults.standard.set(on, forKey: Self.remindersKey)
        UserDefaults.standard.set(reminderMinutes, forKey: Self.minutesKey)
        BibleManager.shared.scheduleAllNotifications()
    }

    /// Путь изменился: если напоминания включены, переставляем их. Все уведомления приложения ставятся одним вызовом,
    /// он сначала стирает прежние
    private func refreshReminders() {
        guard remindersOn else { return }
        BibleManager.shared.scheduleAllNotifications()
    }

    /// Есть ли что напоминать: напоминания включены и в пути остались непрочитанные написанные дни
    static var hasReminders: Bool {
        guard UserDefaults.standard.bool(forKey: remindersKey), let path = loadPath() else { return false }
        return path.nextDay != nil
    }

    /// Напоминания на ближайшие дни: по одному в день, в выбранное время, с отрывком следующего непрочитанного дня.
    /// Если время сегодня уже прошло, начинаем с завтрашнего дня
    static func reminders(language: AppLanguage, now: Date = Date(), calendar: Calendar = .current) -> [PathReminder] {
        guard UserDefaults.standard.bool(forKey: remindersKey), let path = loadPath() else { return [] }
        let remaining = path.days
            .filter { !path.completed.contains($0.number) }
            .sorted { $0.number < $1.number }
        guard !remaining.isEmpty else { return [] }

        let minutes = loadMinutes()
        var firstDay = calendar.startOfDay(for: now)
        if let todayFire = calendar.date(byAdding: .minute, value: minutes, to: firstDay), todayFire <= now,
           let tomorrow = calendar.date(byAdding: .day, value: 1, to: firstDay) {
            firstDay = tomorrow
        }

        var result: [PathReminder] = []
        for (offset, day) in remaining.prefix(reminderDaysAhead).enumerated() {
            guard let date = calendar.date(byAdding: .day, value: offset, to: firstDay) else { continue }
            var components = calendar.dateComponents([.year, .month, .day], from: date)
            components.hour = minutes / 60
            components.minute = minutes % 60
            let total = PersonalPathLogic.daysPerPath
            let reference = day.passage.reference(for: language)
            result.append(PathReminder(
                identifier: "\(notificationPrefix)\(offset)",
                title: language.pick(
                    hy: "Անձնական ճանապարհ · օր \(day.number)՝ \(total)-ից",
                    ru: "Личный путь · день \(day.number) из \(total)",
                    en: "Personal Path · day \(day.number) of \(total)"
                ),
                body: language.pick(
                    hy: "Այսօրվա ընթերցումը՝ \(reference)",
                    ru: "Сегодняшнее чтение: \(reference)",
                    en: "Today's reading: \(reference)"
                ),
                date: components
            ))
        }
        return result
    }
}

// MARK: - Открыть «Личный путь» по нажатию на уведомление
/// NotificationRouter выставляет флаг, главный экран его замечает, открывает окно и сбрасывает флаг.
/// Если приложение только запускалось, флаг ждёт, пока главный экран его подхватит
final class PersonalPathLauncher: ObservableObject {
    static let shared = PersonalPathLauncher()

    @Published var isRequested = false

    private init() {}
}
