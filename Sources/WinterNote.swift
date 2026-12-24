import Foundation

// MARK: - Новогодняя записка: слова и время
/// Записка — сюрприз: до полуночи на 1 января в приложении о ней ни слова.
/// С этой полуночи и весь январь она встаёт первой у каждого, кто откроет приложение, один раз за год: и у новичка,
/// и у того, кто выключил новогоднее оформление (WinterNoteWindow.swift). Перечитать можно из шапки Главной
/// по 5 января. В тестовой сборке её в любой день показывает кнопка в начале Настроек.
/// Экран записки в WinterNoteView.swift, рисунки в WinterNoteArt.swift, картинка для «Поделиться» в WinterNoteCard.swift.
enum WinterNote {
    /// Когда человек видел записку в последний раз
    private static let openedKey = "winter_note_opened_at"

    /// Время всегда по часам телефона и по григорианскому календарю
    private static var calendar: Calendar { Calendar(identifier: .gregorian) }

    // MARK: Слова

    /// Слова автора приложения
    static func text(_ language: AppLanguage) -> String {
        language.pick(
            hy: "Թող նոր տարում ամեն մեկը գտնի իր լույսը",
            ru: "Пусть каждый в новом году найдёт свой свет",
            en: "May everyone find their own light in the new year"
        )
    }

    static func title(_ language: AppLanguage) -> String {
        language.pick(hy: "Ամանորյա երկտող", ru: "Новогодняя записка", en: "A New Year note")
    }

    static func greeting(_ language: AppLanguage) -> String {
        language.pick(hy: "Շնորհավոր Նոր տարի", ru: "С Новым годом!", en: "Happy New Year!")
    }

    /// Лист рукописи с запиской: под словами стоит год, внизу поздравление, Luys и год армянского летоисчисления
    static func page(_ language: AppLanguage, at date: Date = Date()) -> ManuscriptPage {
        let newYear = arrivedYear(date) ?? calendar.component(.year, from: midnight(after: date))
        return ManuscriptPage(
            text: text(language),
            reference: String(newYear),
            language: language,
            style: .cilicia,
            surface: .parchment,
            script: .regular,
            name: "Luys",
            createdAt: calendar.date(from: DateComponents(year: newYear, month: 1, day: 1, hour: 12)) ?? date
        )
    }

    // MARK: Время

    /// Год, который уже наступил: с полуночи 1 января и весь январь. В остальные дни nil
    static func arrivedYear(_ date: Date = Date()) -> Int? {
        let parts = calendar.dateComponents([.year, .month], from: date)
        return parts.month == 1 ? parts.year : nil
    }

    /// Ближайшая новогодняя полночь
    static func midnight(after date: Date) -> Date {
        let current = calendar.component(.year, from: date)
        return calendar.date(from: DateComponents(year: current + 1, month: 1, day: 1)) ?? date
    }

    // MARK: Кому показать

    /// Год наступил, а его записку здесь ещё не видели
    static func isWaiting(at now: Date = Date()) -> Bool {
        let newYear = arrivedYear(now)
        let mark = UserDefaults.standard.object(forKey: openedKey) as? Date
        // Отметка из будущего: часы на телефоне переводили вперёд, чтобы увидеть записку заранее, а потом вернули.
        // Такая отметка не должна оставить человека без записки в настоящую полночь
        if let mark, mark > now {
            UserDefaults.standard.removeObject(forKey: openedKey)
            return newYear != nil
        }
        guard newYear != nil else { return false }
        return mark.map { calendar.component(.year, from: $0) } != newYear
    }

    /// Записку дочитали или закрыли. До полуночи отметка не ставится: кто посмотрел записку кнопкой тестовой сборки,
    /// увидит её и в срок
    static func markOpened() {
        guard arrivedYear() != nil else { return }
        UserDefaults.standard.set(Date(), forKey: openedKey)
    }
}
