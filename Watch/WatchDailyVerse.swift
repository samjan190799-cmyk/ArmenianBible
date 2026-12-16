import Foundation

/// Стих дня на часах. Берётся из коротких законченных стихов (`lockQuotes`): они помещаются на маленьком экране.
/// Меняется в полночь по местному времени, и пока не показаны все, ни один не повторяется
enum WatchDailyVerse {
    static func verse(on date: Date, timeZone: TimeZone = .current) -> BibleVerse {
        let pool = BibleVerse.lockQuotes
        let day = QuoteSchedule.period(at: date, stepMinutes: 24 * 60, timeZone: timeZone)
        return pool[QuoteSchedule.index(step: day, count: pool.count, seed: "watch_daily")]
    }
}

/// Общие файлы приложения переводят названия настроек; на часах этих настроек нет
extension String {
    func localized(for language: AppLanguage) -> String { self }
}
