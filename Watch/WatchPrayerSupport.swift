import Foundation

/// Молитва дня на часах. Берётся из коротких законченных молитв (`shortPrayers`): они помещаются на маленьком экране.
/// Меняется в полночь по местному времени, и пока не показаны все, ни одна не повторяется
enum WatchDailyPrayer {
    static func prayer(on date: Date, timeZone: TimeZone = .current) -> BibleVerse {
        let pool = BibleVerse.shortPrayers
        let day = QuoteSchedule.period(at: date, stepMinutes: 24 * 60, timeZone: timeZone)
        return pool[QuoteSchedule.index(step: day, count: pool.count, seed: "watch_prayer")]
    }
}

/// Файл молитв приложения (`BibleVerseDatabase+Prayers.swift`) в списке `prayers` ссылается на `shortFaith2`,
/// а этот список слишком большой для часов и сюда не входит. Целые молитвы из него часам не нужны, поэтому он пуст
extension BibleVerse {
    static var shortFaith2: [BibleVerse] { [] }
}
