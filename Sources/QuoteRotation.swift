import Foundation

// MARK: - Порядок смены цитат в виджете
/// Какая цитата стоит в виджете, определяют часы: сутки делятся по местному времени на отрезки выбранной длины
/// (час, 6 или 12 часов, день), отрезки начинаются в полночь, и каждому соответствует своя цитата. Порядок внутри
/// круга перемешан: пока не показаны все цитаты подборки, ни одна не повторяется.
///
/// Раньше показанная цитата хранилась в общих настройках с момента первой записи графика. Любая перезагрузка виджета
/// (из приложения или системой) считала её просроченной и брала новую, хотя на экране уже шла следующая по графику,
/// а прямоугольный и круглый виджеты переписывали эту память друг у друга: цитаты менялись не с той частотой, что
/// выбрана. Теперь памяти о показанном нет: один и тот же момент всегда даёт одну и ту же цитату.
///
/// Файл знает только Foundation: его проверяет Tools/LockQuoteFitTest.
enum QuoteSchedule {
    /// Номер отрезка по местному времени: растёт на 1 при каждой смене цитаты
    static func period(at date: Date, stepMinutes: Int, timeZone: TimeZone) -> Int {
        let local = date.timeIntervalSince1970 + TimeInterval(timeZone.secondsFromGMT(for: date))
        return Int((local / TimeInterval(max(1, stepMinutes) * 60)).rounded(.down))
    }

    /// Момент начала отрезка
    static func start(of period: Int, stepMinutes: Int, timeZone: TimeZone) -> Date {
        let local = TimeInterval(period) * TimeInterval(max(1, stepMinutes) * 60)
        // Смещение берётся на сам момент начала: это важно в день перехода на летнее время
        let roughOffset = timeZone.secondsFromGMT(for: Date(timeIntervalSince1970: local))
        let rough = Date(timeIntervalSince1970: local - TimeInterval(roughOffset))
        return Date(timeIntervalSince1970: local - TimeInterval(timeZone.secondsFromGMT(for: rough)))
    }

    /// Номер цитаты в подборке из `count` штук на шаге `step` (номер отрезка плюс нажатия «Следующий»)
    static func index(step: Int, count: Int, seed: String) -> Int {
        guard count > 1 else { return 0 }
        let position = ((step % count) + count) % count
        let cycle = (step - position) / count
        return order(cycle: cycle, count: count, seed: seed)[position]
    }

    /// Порядок одного круга. Первая цитата круга не совпадает с последней в предыдущем
    private static func order(cycle: Int, count: Int, seed: String) -> [Int] {
        var result = shuffled(cycle: cycle, count: count, seed: seed)
        if count > 2, result[0] == shuffled(cycle: cycle - 1, count: count, seed: seed)[count - 1] {
            result.swapAt(0, 1)
        }
        return result
    }

    /// Перемешивание Фишера — Йетса с предсказуемой случайностью (SplitMix64): одинаковое во всех запусках
    private static func shuffled(cycle: Int, count: Int, seed: String) -> [Int] {
        var state = UInt64(QuoteKey.make(seed, String(cycle)), radix: 16) ?? 0
        var result = Array(0..<count)
        for last in stride(from: count - 1, to: 0, by: -1) {
            state &+= 0x9E37_79B9_7F4A_7C15
            var mixed = state
            mixed = (mixed ^ (mixed >> 30)) &* 0xBF58_476D_1CE4_E5B9
            mixed = (mixed ^ (mixed >> 27)) &* 0x94D0_49BB_1331_11EB
            mixed ^= mixed >> 31
            result.swapAt(last, Int(mixed % UInt64(last + 1)))
        }
        return result
    }
}

// MARK: - Ключ цитаты
/// Постоянный ключ цитаты. `hashValue` и `UUID()` у каждого запуска свои, а ключ должен пережить перезапуск виджета:
/// это хеш FNV-1a (64 бита) от переданных строк, записанный шестнадцатеричным числом.
enum QuoteKey {
    static func make(_ parts: String...) -> String {
        var hash: UInt64 = 0xcbf29ce484222325
        for part in parts {
            for byte in part.utf8 {
                hash ^= UInt64(byte)
                hash = hash &* 0x100000001b3
            }
            // Разделитель, чтобы ("ab", "c") и ("a", "bc") не совпали
            hash ^= 0x1f
            hash = hash &* 0x100000001b3
        }
        return String(hash, radix: 16)
    }
}
