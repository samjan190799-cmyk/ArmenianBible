import Foundation
import SwiftUI
import WidgetKit
import UserNotifications

extension BibleManager {
    // MARK: - Сохранение и планирование духовных уведомлений
    func setMorningNotificationsEnabled(_ enabled: Bool) {
        self.morningNotificationsEnabled = enabled
        self.dailyNotificationsEnabled = enabled
        let defaults = sharedDefaults ?? UserDefaults.standard
        defaults.set(enabled, forKey: morningNotificationsEnabledKey)
        defaults.set(enabled, forKey: notificationsEnabledKey)
        handleNotificationToggleChange(enabled: enabled)
    }
    
    func setMorningNotificationTime(_ time: Date) {
        self.morningNotificationTime = time
        self.dailyNotificationTime = time
        let defaults = sharedDefaults ?? UserDefaults.standard
        defaults.set(time, forKey: morningNotificationTimeKey)
        defaults.set(time, forKey: notificationTimeKey)
        if morningNotificationsEnabled {
            scheduleAllNotifications()
        }
    }
    
    func setEveningNotificationsEnabled(_ enabled: Bool) {
        self.eveningNotificationsEnabled = enabled
        let defaults = sharedDefaults ?? UserDefaults.standard
        defaults.set(enabled, forKey: eveningNotificationsEnabledKey)
        handleNotificationToggleChange(enabled: enabled)
    }
    
    func setEveningNotificationTime(_ time: Date) {
        self.eveningNotificationTime = time
        let defaults = sharedDefaults ?? UserDefaults.standard
        defaults.set(time, forKey: eveningNotificationTimeKey)
        if eveningNotificationsEnabled {
            scheduleAllNotifications()
        }
    }
    
    func setChurchFeastsNotificationsEnabled(_ enabled: Bool) {
        self.churchFeastsNotificationsEnabled = enabled
        let defaults = sharedDefaults ?? UserDefaults.standard
        defaults.set(enabled, forKey: churchFeastsNotificationsEnabledKey)
        handleNotificationToggleChange(enabled: enabled)
    }
    
    func setReadingPlanNotificationsEnabled(_ enabled: Bool) {
        self.readingPlanNotificationsEnabled = enabled
        let defaults = sharedDefaults ?? UserDefaults.standard
        defaults.set(enabled, forKey: readingPlanNotificationsEnabledKey)
        handleNotificationToggleChange(enabled: enabled)
    }
    
    func setReadingPlanNotificationTime(_ time: Date) {
        self.readingPlanNotificationTime = time
        let defaults = sharedDefaults ?? UserDefaults.standard
        defaults.set(time, forKey: readingPlanNotificationTimeKey)
        if readingPlanNotificationsEnabled {
            scheduleAllNotifications()
        }
    }
    
    private func handleNotificationToggleChange(enabled: Bool) {
        if enabled {
            requestNotificationPermission { [weak self] granted in
                guard let self = self else { return }
                if granted {
                    self.scheduleAllNotifications()
                } else {
                    self.morningNotificationsEnabled = false
                    self.eveningNotificationsEnabled = false
                    self.churchFeastsNotificationsEnabled = false
                    self.readingPlanNotificationsEnabled = false
                    self.dailyNotificationsEnabled = false
                    self.scheduleAllNotifications()
                }
            }
        } else {
            self.scheduleAllNotifications()
        }
    }
    
    // MARK: - Предложение утреннего стиха
    /// Включает утренний стих на 8:00 (разрешение на уведомления спрашивается здесь же)
    func enableMorningVerseAtEight() {
        var parts = DateComponents()
        parts.hour = 8
        parts.minute = 0
        if let eight = Calendar.current.date(from: parts) {
            setMorningNotificationTime(eight)
        }
        setMorningNotificationsEnabled(true)
    }

    /// После первого осмысленного действия (добавил стих в избранное, прочитал главу) один раз предлагает утренний стих.
    /// Не предлагается, если уведомления уже включены, человек их запретил в системе или знакомство ещё не закончено
    func offerMorningVerseIfNeeded(after trigger: String) {
        let defaults = UserDefaults.standard
        guard !defaults.bool(forKey: "morning_offer_shown_v1"),
              !defaults.bool(forKey: OnboardingState.pendingKey),
              !morningNotificationsEnabled else { return }
        UNUserNotificationCenter.current().getNotificationSettings { [weak self] settings in
            DispatchQueue.main.async {
                guard let self, settings.authorizationStatus != .denied,
                      !defaults.bool(forKey: "morning_offer_shown_v1") else { return }
                defaults.set(true, forKey: "morning_offer_shown_v1")
                Funnel.track("feature_used", ["feature": "notify_offer_" + trigger])
                self.isShowingMorningVerseOffer = true
            }
        }
    }

    func setDailyNotificationsEnabled(_ enabled: Bool) {
        setMorningNotificationsEnabled(enabled)
    }
    
    func setDailyNotificationTime(_ time: Date) {
        setMorningNotificationTime(time)
    }
    
    func requestNotificationPermission(completion: @escaping (Bool) -> Void = { _ in }) {
        UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound]) { granted, _ in
            DispatchQueue.main.async {
                completion(granted)
            }
        }
    }
    
    func scheduleDailyNotifications() {
        scheduleAllNotifications()
    }
    
    func scheduleAllNotifications() {
        UNUserNotificationCenter.current().removeAllPendingNotificationRequests()
        
        let hasPathReminders = PersonalPathStore.hasReminders
        let anyEnabled = morningNotificationsEnabled || eveningNotificationsEnabled || churchFeastsNotificationsEnabled || readingPlanNotificationsEnabled
            || PrayerHoursStore.hasEnabledReminders || hasPathReminders
        guard anyEnabled else { return }

        let calendar = Calendar.current
        let now = Date()

        // 1. Утренний стих дня (почти на три недели вперёд: iOS хранит до 64 запланированных уведомлений,
        //    всего здесь выходит не больше 64 — утро 20, вечер 14, праздники 12, посты 7, план чтения 7,
        //    молитвы по часам 4 повторяющихся; при напоминаниях «Личного пути» (4) утро идёт на 16 дней)
        if morningNotificationsEnabled {
            let database = getFilteredDatabase(for: selectedCategory)
            if !database.isEmpty {
                let timeComponents = calendar.dateComponents([.hour, .minute], from: morningNotificationTime)
                for dayOffset in 0..<(hasPathReminders ? 16 : 20) {
                    let verse = database.randomElement() ?? database[0]
                    let content = UNMutableNotificationContent()
                    content.title = appLanguage == .armenian ? "Առավոտյան օրվա համար" : (appLanguage == .russian ? "Утренний стих дня" : "Morning Verse of the Day")
                    content.body = "\(verse.text(for: appLanguage)) (\(verse.reference(for: appLanguage)))"
                    content.sound = .default
                    
                    guard let targetDate = calendar.date(byAdding: .day, value: dayOffset, to: now) else { continue }
                    var components = calendar.dateComponents([.year, .month, .day], from: targetDate)
                    components.hour = timeComponents.hour
                    components.minute = timeComponents.minute
                    
                    if let scheduledDate = calendar.date(from: components), scheduledDate <= now {
                        continue
                    }
                    
                    let trigger = UNCalendarNotificationTrigger(dateMatching: components, repeats: false)
                    let request = UNNotificationRequest(
                        identifier: "morning_verse_\(dayOffset)",
                        content: content,
                        trigger: trigger
                    )
                    UNUserNotificationCenter.current().add(request, withCompletionHandler: nil)
                }
            }
        }
        
        // 2. Вечерняя молитва и покой (на две недели вперёд): настоящая молитва на этот день, та же, что на экране
        //    молитв по часам вечером. Нажатие открывает экран молитв (NotificationRouter)
        if eveningNotificationsEnabled {
            let timeComponents = calendar.dateComponents([.hour, .minute], from: eveningNotificationTime)
            for dayOffset in 0..<14 {
                guard let targetDate = calendar.date(byAdding: .day, value: dayOffset, to: now),
                      let prayer = PrayerHour.evening.prayer(forDay: VersePuzzleLogic.dayNumber(for: targetDate)) else { continue }
                var components = calendar.dateComponents([.year, .month, .day], from: targetDate)
                components.hour = timeComponents.hour
                components.minute = timeComponents.minute

                if let scheduledDate = calendar.date(from: components), scheduledDate <= now {
                    continue
                }

                let content = UNMutableNotificationContent()
                content.title = appLanguage == .armenian ? "Երեկոյան աղոթք և խաղաղություն" : (appLanguage == .russian ? "Вечерняя молитва и покой" : "Evening Peace & Prayer")
                content.body = prayer.hourText(for: appLanguage)
                content.sound = .default

                let trigger = UNCalendarNotificationTrigger(dateMatching: components, repeats: false)
                let request = UNNotificationRequest(
                    identifier: "evening_verse_\(dayOffset)",
                    content: content,
                    trigger: trigger
                )
                UNUserNotificationCenter.current().add(request, withCompletionHandler: nil)
            }
        }
        
        // 3. Праздники и посты Церкви (ААЦ) на 14 дней вперед (накануне в 19:30)
        if churchFeastsNotificationsEnabled {
            // Год и месяц праздников — по григорианскому календарю, каким бы ни был календарь устройства
            let feastCalendar = ChurchCalendarService.gregorian
            let currentYear = feastCalendar.component(.year, from: now)
            var upcomingFeasts = ChurchCalendarService.shared.feasts(for: currentYear)
            if feastCalendar.component(.month, from: now) == 12 {
                upcomingFeasts.append(contentsOf: ChurchCalendarService.shared.feasts(for: currentYear + 1))
            }
            
            let todayStart = calendar.startOfDay(for: now)
            if let maxDate = calendar.date(byAdding: .day, value: 14, to: todayStart) {
                let relevantFeasts = upcomingFeasts.filter {
                    let feastDay = calendar.startOfDay(for: $0.date)
                    return feastDay >= todayStart && feastDay <= maxDate
                }
                
                for (idx, feast) in relevantFeasts.prefix(12).enumerated() {
                    guard let eveDate = calendar.date(byAdding: .day, value: -1, to: feast.date) else { continue }
                    var components = calendar.dateComponents([.year, .month, .day], from: eveDate)
                    components.hour = 19
                    components.minute = 30
                    
                    if let scheduledDate = calendar.date(from: components), scheduledDate <= now {
                        continue
                    }
                    
                    let content = UNMutableNotificationContent()
                    content.title = appLanguage == .armenian ? "ՀԱԵ Տոնացույց" : (appLanguage == .russian ? "Церковный календарь ААЦ" : "Armenian Church Calendar")
                    
                    let feastTitle = feast.title(for: appLanguage)
                    let feastTypeStr = feast.type.localizedTitle(for: appLanguage)
                    content.body = appLanguage == .armenian ? "Վաղը՝ \(feastTitle) (\(feastTypeStr))" : (appLanguage == .russian ? "Завтра: \(feastTitle) (\(feastTypeStr))" : "Tomorrow: \(feastTitle) (\(feastTypeStr))")
                    content.sound = .default
                    
                    let trigger = UNCalendarNotificationTrigger(dateMatching: components, repeats: false)
                    let request = UNNotificationRequest(
                        identifier: "feast_\(idx)_\(feast.id)",
                        content: content,
                        trigger: trigger
                    )
                    UNUserNotificationCenter.current().add(request, withCompletionHandler: nil)
                }
            }
        }
        
        // 3.1. Накануне постных дней (до 7 напоминаний на 10 дней вперед, в 19:30).
        // Неделя поста даёт одно напоминание — в канун её первого дня. Включается тем же переключателем.
        if churchFeastsNotificationsEnabled {
            let fastStarts = ChurchCalendarService.shared.fastReminderDays(from: now, horizonDays: 10)
            for (idx, item) in fastStarts.prefix(7).enumerated() {
                // Начало Великого поста уже напоминает праздничный блок выше, а каждый понедельник
                // поста повторял бы «Завтра: Великий пост»
                if item.fast.kind == .greatLent { continue }
                
                // Праздник-пост (Передовой пост и т. п.) уже получил своё напоминание в блоке праздников
                let itemYear = ChurchCalendarService.gregorian.component(.year, from: item.date)
                let hasFastingFeastReminder = ChurchCalendarService.shared.feasts(for: itemYear).contains {
                    $0.isFasting && calendar.isDate($0.date, inSameDayAs: item.date)
                }
                if hasFastingFeastReminder { continue }
                
                guard let eveDate = calendar.date(byAdding: .day, value: -1, to: item.date) else { continue }
                var components = calendar.dateComponents([.year, .month, .day], from: eveDate)
                components.hour = 19
                components.minute = 30
                
                if let scheduledDate = calendar.date(from: components), scheduledDate <= now {
                    continue
                }
                
                let content = UNMutableNotificationContent()
                content.title = appLanguage == .armenian ? "ՀԱԵ Տոնացույց" : (appLanguage == .russian ? "Церковный календарь ААЦ" : "Armenian Church Calendar")
                content.body = item.fast.kind.reminderBody(for: appLanguage)
                content.sound = .default
                
                let trigger = UNCalendarNotificationTrigger(dateMatching: components, repeats: false)
                let request = UNNotificationRequest(
                    identifier: "fast_\(idx)_\(item.fast.kind.rawValue)",
                    content: content,
                    trigger: trigger
                )
                UNUserNotificationCenter.current().add(request, withCompletionHandler: nil)
            }
        }
        
        // 4. План чтения Библии и сохранение стрика (7 дней вперед)
        if readingPlanNotificationsEnabled {
            let timeComponents = calendar.dateComponents([.hour, .minute], from: readingPlanNotificationTime)
            for dayOffset in 0..<7 {
                guard let targetDate = calendar.date(byAdding: .day, value: dayOffset, to: now) else { continue }
                var components = calendar.dateComponents([.year, .month, .day], from: targetDate)
                components.hour = timeComponents.hour
                components.minute = timeComponents.minute
                
                if let scheduledDate = calendar.date(from: components), scheduledDate <= now {
                    continue
                }
                
                let content = UNMutableNotificationContent()
                content.title = appLanguage == .armenian ? "Աստվածաշնչի ընթերցում" : (appLanguage == .russian ? "Чтение Библии" : "Daily Bible Reading")
                content.body = appLanguage == .armenian ? "Մի մոռացեք այսօրվա ընթերցանությունը՝ ձեր սթրիքը պահպանելու համար:" : (appLanguage == .russian ? "Уделите время чтению Писания сегодня, чтобы не прервать стрик!" : "Don't forget today's Bible reading to keep your reading streak alive!")
                content.sound = .default
                
                let trigger = UNCalendarNotificationTrigger(dateMatching: components, repeats: false)
                let request = UNNotificationRequest(
                    identifier: "reading_plan_\(dayOffset)",
                    content: content,
                    trigger: trigger
                )
                UNUserNotificationCenter.current().add(request, withCompletionHandler: nil)
            }
        }

        // 5. Молитвы по часам (PrayerHours.swift): до четырёх повторяющихся напоминаний, у каждого своё время
        for request in PrayerHoursStore.reminderRequests(language: appLanguage) {
            UNUserNotificationCenter.current().add(request, withCompletionHandler: nil)
        }

        // 6. «Личный путь» (PersonalPathStore.swift): по одному напоминанию в день, до четырёх дней вперёд, с отрывком
        //    следующего непрочитанного дня. Нажатие открывает путь (NotificationRouter)
        for reminder in PersonalPathStore.reminders(language: appLanguage, now: now, calendar: calendar) {
            let content = UNMutableNotificationContent()
            content.title = reminder.title
            content.body = reminder.body
            content.sound = .default
            let trigger = UNCalendarNotificationTrigger(dateMatching: reminder.date, repeats: false)
            let request = UNNotificationRequest(identifier: reminder.identifier, content: content, trigger: trigger)
            UNUserNotificationCenter.current().add(request, withCompletionHandler: nil)
        }
    }
    
}
