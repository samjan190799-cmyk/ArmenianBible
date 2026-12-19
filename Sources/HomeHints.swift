import Foundation

// MARK: - Чем человек пользуется
/// Память о привычках для подсказок на Главной. Лежит только на телефоне и никуда не отправляется.
/// Каждое действие в разделе добавляет единицу «интереса», за неделю без действий интерес падает вдвое.
/// Источник действий — те же вызовы `Funnel.track("feature_used", …)`, что уже стоят в разделах.
/// Автоматические события (`tree_task`, `tree_perfect_day`, `app_open`) выбором человека не считаются.
enum HabitLog {
    enum Habit: String, CaseIterable {
        case reading, narek, consolation, prayerHours, plan, puzzle, quiz, tree, candle, manuscript, map, nativity, baptism, noah, jonah, david, assistant, calendar, recap, faith
    }

    private static let storageKey = "luys_habits_v1"
    private static let visitedKey = "luys_visited_sections_v1"
    private static let halfLifeDays: Double = 7
    private static let lock = NSLock()

    static func habit(forFeature feature: String) -> Habit? {
        switch feature {
        case "chapter_open", "bible_open", "verse_link": return .reading
        case "narek_audio": return .narek
        case "consolation": return .consolation
        case "prayer_hours_opened", "prayer_hour_done", "prayer_notification_open": return .prayerHours
        case "plans_opened", "plan_started": return .plan
        case "puzzle_opened", "puzzle_solved": return .puzzle
        case "quiz", "duel_start", "duel_accept", "live_finish": return .quiz
        case "tree_opened", "tree_confirm": return .tree
        case "candle": return .candle
        case "manuscript", "codex_reader", "verse_vellum": return .manuscript
        // Тип назван явно: у опционала есть свой `map`
        case "sanctuary_map": return Habit.map
        case "nativity": return .nativity
        case "baptism": return .baptism
        case "noah": return .noah
        case "jonah": return .jonah
        case "david": return .david
        case "ai_question": return .assistant
        case "recap_opened": return .recap
        case "faith_basics_opened": return .faith
        default: return nil
        }
    }

    static func record(feature: String, now: Date = Date()) {
        // Вкладку помощника открыли, но ничего не спросили: это не привычка, но раздел уже не новый
        if feature == "tab_ai" { markVisited(.assistant) }
        guard let habit = habit(forFeature: feature) else { return }
        lock.lock()
        defer { lock.unlock() }
        var stored = load()
        let value = decayed(stored[habit.rawValue], now: now) + 1
        stored[habit.rawValue] = [value, now.timeIntervalSince1970]
        UserDefaults.standard.set(stored, forKey: storageKey)
    }

    /// Раздел открывали хотя бы раз: больше не предлагаем его как новый
    static func markVisited(_ habit: Habit) {
        lock.lock()
        defer { lock.unlock() }
        var list = UserDefaults.standard.stringArray(forKey: visitedKey) ?? []
        guard !list.contains(habit.rawValue) else { return }
        list.append(habit.rawValue)
        UserDefaults.standard.set(list, forKey: visitedKey)
    }

    /// Разделы, где человек уже бывал: отмеченные и те, по которым есть привычка
    static func visited() -> Set<Habit> {
        lock.lock()
        defer { lock.unlock() }
        let marked = UserDefaults.standard.stringArray(forKey: visitedKey) ?? []
        return Set((marked + Array(load().keys)).compactMap { Habit(rawValue: $0) })
    }

    /// Интерес к разделам на сейчас. Раздела нет в ответе — человек им не пользовался
    static func weights(now: Date = Date()) -> [Habit: Double] {
        lock.lock()
        defer { lock.unlock() }
        var result: [Habit: Double] = [:]
        for (key, value) in load() {
            guard let habit = Habit(rawValue: key) else { continue }
            result[habit] = decayed(value, now: now)
        }
        return result
    }

    private static func load() -> [String: [Double]] {
        UserDefaults.standard.dictionary(forKey: storageKey) as? [String: [Double]] ?? [:]
    }

    /// Запись: [интерес, когда посчитан]
    private static func decayed(_ entry: [Double]?, now: Date) -> Double {
        guard let entry = entry, entry.count == 2 else { return 0 }
        let days = max(0, now.timeIntervalSince1970 - entry[1]) / 86_400
        return entry[0] * pow(0.5, days / halfLifeDays)
    }
}

// MARK: - Подсказка в шапке Главной
enum HomeHintTarget: Equatable {
    case reading(bookId: Int, chapter: Int, verse: Int?)
    case bible, narek, prayerHours, readingPlans, puzzle, quiz, tree, candle, calendar, consolation, manuscript, map, nativity, baptism, noah, jonah, david, assistant, recap, faithBasics
    /// Экран подписки
    case premium

    /// Какой раздел открывает подсказка; у предложения подписки раздела нет
    var section: HabitLog.Habit? {
        switch self {
        case .premium: return nil
        case .reading, .bible: return .reading
        case .narek: return .narek
        case .prayerHours: return .prayerHours
        case .readingPlans: return .plan
        case .puzzle: return .puzzle
        case .quiz: return .quiz
        case .tree: return .tree
        case .candle: return .candle
        case .calendar: return .calendar
        case .consolation: return .consolation
        case .manuscript: return .manuscript
        case .map: return .map
        case .nativity: return .nativity
        case .baptism: return .baptism
        case .noah: return .noah
        case .jonah: return .jonah
        case .david: return .david
        case .assistant: return .assistant
        case .recap: return .recap
        case .faithBasics: return .faith
        }
    }
}

struct HomeHint: Identifiable, Equatable {
    let id: String
    let symbol: String
    /// Что предлагается: «Продолжить чтение»
    let caption: String
    /// Что именно: «Ефесянам 3»
    let title: String
    let target: HomeHintTarget
}

// MARK: - Подбор подсказок
/// Своё — то, что ждёт человека сегодня или чем он пользуется (не больше трёх, важное первым), и в каждом круге
/// раздел, где он ещё не был. Если своего меньше трёх, новыми разделами круг добирается до трёх.
/// Без подписки в каждом круге ещё и предложение Luys Premium.
@MainActor
enum HomeHintEngine {
    static let maxOwnHints = 3
    /// С какого нового раздела начинать следующий круг
    private static let cursorKey = "luys_hint_new_cursor_v1"

    static func hints(language: AppLanguage, now: Date = Date()) -> [HomeHint] {
        var round = sectionHints(language: language, now: now)
        // Подписку вторым: первой остаётся самая нужная человеку подсказка
        if let offer = premiumHint(language: language) {
            round.insert(offer, at: min(1, round.count))
        }
        return round
    }

    private static func premiumHint(language: AppLanguage) -> HomeHint? {
        let subscription = SubscriptionManager.shared
        guard !subscription.isPremium else { return nil }
        if let days = subscription.yearlyTrialDays {
            let period = PaywallView.daysText(days, language: language)
            return HomeHint(
                id: "premium", symbol: "gift.fill", caption: "Luys Premium",
                title: language.pick(hy: "\(period) անվճար", ru: "\(period) бесплатно", en: "\(period) free"),
                target: .premium
            )
        }
        return HomeHint(
            id: "premium", symbol: "crown.fill", caption: "Luys Premium",
            title: language.pick(hy: "Բացել Premium-ը", ru: "Открыть Premium", en: "Unlock Premium"),
            target: .premium
        )
    }

    private static func sectionHints(language: AppLanguage, now: Date) -> [HomeHint] {
        let weights = HabitLog.weights(now: now)
        let own = ownHints(language: language, weights: weights, now: now)
            .sorted { $0.score > $1.score }
            .prefix(maxOwnHints)
            .map { $0.hint }
        let candidates = discoveries(language: language, now: now)
            .filter { candidate in !own.contains { $0.target == candidate.target } }
        let fresh = takeInTurn(candidates, count: max(1, maxOwnHints - own.count))
        guard let first = own.first else { return fresh }
        // Самое важное своё первым, сразу за ним новое: до конца круга досматривают не все
        var round = [first]
        round.append(contentsOf: fresh.prefix(1))
        round.append(contentsOf: own.dropFirst())
        round.append(contentsOf: fresh.dropFirst())
        return round
    }

    /// Берёт следующие по очереди, чтобы все новые места показались, а не одно и то же
    private static func takeInTurn(_ list: [HomeHint], count: Int) -> [HomeHint] {
        guard !list.isEmpty else { return [] }
        let start = max(0, UserDefaults.standard.integer(forKey: cursorKey))
        let amount = min(count, list.count)
        UserDefaults.standard.set((start + amount) % 10_000, forKey: cursorKey)
        return (0..<amount).map { list[(start + $0) % list.count] }
    }

    private struct Ranked {
        let score: Double
        let hint: HomeHint
    }

    private static func ownHints(language: AppLanguage, weights: [HabitLog.Habit: Double], now: Date) -> [Ranked] {
        var result: [Ranked] = []
        func used(_ habit: HabitLog.Habit) -> Bool { (weights[habit] ?? 0) > 0.05 }
        /// Чем чаще человек сюда заходит, тем выше подсказка
        func add(_ base: Double, _ habit: HabitLog.Habit?, _ hint: HomeHint) {
            let interest = habit.flatMap { weights[$0] } ?? 0
            result.append(Ranked(score: base + min(40, interest * 8), hint: hint))
        }

        // План чтения: сегодняшний день ещё не отмечен
        let plans = ReadingPlanManager.shared
        if let plan = plans.activePlan,
           plans.completedDaysCount(for: plan.id) < plan.daysCount,
           plans.lastStreakDate != dayStamp(now),
           let day = plans.nextIncompleteDay(for: plan.id) {
            add(70, .plan, HomeHint(
                id: "plan", symbol: "calendar.badge.clock",
                caption: language.pick(hy: "Այսօրվա ընթերցումը", ru: "Чтение на сегодня", en: "Today's reading"),
                title: day.target.title(for: language),
                target: .readingPlans
            ))
        }

        // Праздник сегодня
        if let feast = ChurchCalendarService.shared.todayFeast(from: now) {
            add(65, nil, HomeHint(
                id: "feast", symbol: "calendar",
                caption: language.pick(hy: "Այսօր տոն է", ru: "Сегодня праздник", en: "Feast today"),
                title: feast.title(for: language),
                target: .calendar
            ))
        }

        // Место, где остановились в Библии
        if let last = BibleManager.shared.readingProgress.lastLocation,
           let book = ScriptureReferenceParser.book(id: last.bookId) {
            let name = language.pick(hy: book.nameHy, ru: book.nameRu, en: book.nameEn)
            add(50, .reading, HomeHint(
                id: "reading", symbol: "book",
                caption: language.pick(hy: "Շարունակել ընթերցումը", ru: "Продолжить чтение", en: "Continue reading"),
                title: "\(name) \(last.chapter)",
                target: .reading(bookId: last.bookId, chapter: last.chapter, verse: last.verse)
            ))
        }

        // Молитва этого часа открыта и ещё не прочитана
        let prayers = PrayerHoursStore.shared
        prayers.refresh()
        let hour = PrayerHour.current(at: now)
        if prayers.isOpen(hour, at: now), !prayers.doneToday.contains(hour) {
            add(used(.prayerHours) ? 45 : 30, .prayerHours, HomeHint(
                id: "prayer_\(hour.rawValue)", symbol: "hands.sparkles",
                caption: language.pick(hy: "Աղոթքի ժամն է", ru: "Время молитвы", en: "Time to pray"),
                title: hour.title(for: language),
                target: .prayerHours
            ))
        }

        // Недослушанная глава Нарека
        let narek = NarekAudioPlayer.shared
        if narek.savedTimeSeconds >= 20, !narek.isPlaying {
            let chapter = narek.savedPrayerId
            add(35, .narek, HomeHint(
                id: "narek", symbol: "headphones",
                caption: language.pick(hy: "Շարունակել ունկնդրումը", ru: "Продолжить слушать", en: "Keep listening"),
                title: language.pick(hy: "Նարեկացի, գլուխ \(chapter)", ru: "Нарекаци, глава \(chapter)", en: "Narekatsi, chapter \(chapter)"),
                target: .narek
            ))
        }

        // «Собери стих»: есть начатая игра и что решать дальше
        let puzzle = VersePuzzleStore.shared
        let puzzleCaption = language.pick(hy: "Հավաքեք համարը", ru: "Соберите стих", en: "Verse puzzle")
        if SubscriptionManager.shared.isPremium {
            if puzzle.completedLevels > 0 {
                let level = puzzle.nextLevel
                add(30, .puzzle, HomeHint(
                    id: "puzzle", symbol: "puzzlepiece.extension", caption: puzzleCaption,
                    title: language.pick(hy: "Մակարդակ \(level)", ru: "Уровень \(level)", en: "Level \(level)"),
                    target: .puzzle
                ))
            }
        } else if puzzle.releasedLevels > 0 {
            let left = (1...puzzle.releasedLevels).filter { puzzle.stars(for: $0) == 0 }.count
            if left > 0 {
                add(30, .puzzle, HomeHint(
                    id: "puzzle", symbol: "puzzlepiece.extension", caption: puzzleCaption,
                    title: language.pick(hy: "Մնացել է՝ \(left)", ru: "Осталось: \(left)", en: "\(left) left"),
                    target: .puzzle
                ))
            }
        }

        // Задания Гранатового древа
        if used(.tree) {
            let tree = PomegranateTreeManager.shared
            let total = tree.todayTasks.count
            let done = tree.todayTasks.filter { tree.completedTasks.contains($0) }.count
            if done < total {
                add(20, .tree, HomeHint(
                    id: "tree", symbol: "leaf",
                    caption: language.pick(hy: "Օրվա առաջադրանքները", ru: "Задания дня", en: "Today's tasks"),
                    title: language.pick(hy: "Կատարված է՝ \(done) / \(total)", ru: "Выполнено: \(done) из \(total)", en: "Done: \(done) of \(total)"),
                    target: .tree
                ))
            }
        }

        if used(.quiz) {
            add(15, .quiz, HomeHint(
                id: "quiz", symbol: "questionmark.circle",
                caption: language.pick(hy: "Ստուգեք ինքներդ ձեզ", ru: "Проверьте себя", en: "Test yourself"),
                title: "quiz_title".localized(for: language),
                target: .quiz
            ))
        }

        if used(.consolation) {
            add(12, .consolation, HomeHint(
                id: "consolation", symbol: "heart.text.square",
                caption: language.pick(hy: "Մխիթարության խոսք", ru: "Слово утешения", en: "A word of comfort"),
                title: language.pick(hy: "Նարեկը մխիթարում է", ru: "Нарек утешает", en: "Narek Consoles"),
                target: .consolation
            ))
        }

        if used(.candle), CandleManager.shared.activeCandles.isEmpty {
            add(12, .candle, HomeHint(
                id: "candle", symbol: "flame",
                caption: language.pick(hy: "Աղոթք հարազատների համար", ru: "Молитва о близких", en: "Pray for loved ones"),
                title: language.pick(hy: "Վառել մոմ", ru: "Зажечь свечу", en: "Light a candle"),
                target: .candle
            ))
        }

        if used(.manuscript) {
            add(10, .manuscript, HomeHint(
                id: "manuscript", symbol: "book.closed",
                caption: language.pick(hy: "Ձեր ձեռագիրը", ru: "Ваша рукопись", en: "Your manuscript"),
                title: language.pick(hy: "Իմ Մատենադարանը", ru: "Мой Матенадаран", en: "My Matenadaran"),
                target: .manuscript
            ))
        }

        if used(.assistant) {
            add(10, .assistant, HomeHint(
                id: "assistant", symbol: "sparkles",
                caption: language.pick(hy: "Օգնական", ru: "Помощник", en: "Assistant"),
                title: language.pick(hy: "Տվեք Ձեր հարցը", ru: "Задайте вопрос", en: "Ask a question"),
                target: .assistant
            ))
        }

        return result
    }

    /// Разделы, где человек ещё не был
    private static func discoveries(language: AppLanguage, now: Date) -> [HomeHint] {
        let caption = language.pick(hy: "Փորձեք", ru: "Попробуйте", en: "Try this")
        let visited = HabitLog.visited()
        var result: [HomeHint] = []
        func add(_ symbol: String, _ title: String, _ target: HomeHintTarget) {
            guard let section = target.section, !visited.contains(section), !hasTraces(section) else { return }
            result.append(HomeHint(id: "new_\(section.rawValue)", symbol: symbol, caption: caption, title: title, target: target))
        }

        // Мультфильмы о Рождестве и Крещении к месту в декабре и январе: Армянская Церковь празднует их 6 января вместе
        let month = Calendar(identifier: .gregorian).component(.month, from: now)
        if month == 12 || month == 1 {
            add("star", language.pick(hy: "Քրիստոսի ծնունդը", ru: "Рождество Христово", en: "The Nativity"), .nativity)
            add("drop", language.pick(hy: "Տիրոջ մկրտությունը", ru: "Крещение Господне", en: "The Baptism of the Lord"), .baptism)
        }
        add("hands.sparkles", language.pick(hy: "Աղոթք ժամերով", ru: "Молитвы по часам", en: "Prayers by the hour"), .prayerHours)
        add("text.book.closed", language.pick(hy: "Հավատքի հիմունքներ", ru: "Основы веры", en: "Basics of Faith"), .faithBasics)
        add("sailboat", language.pick(hy: "Նոյյան տապանը", ru: "Ноев ковчег", en: "Noah's Ark"), .noah)
        add("water.waves", language.pick(hy: "Հովնան և կետը", ru: "Иона и кит", en: "Jonah and the Whale"), .jonah)
        add("shield", language.pick(hy: "Դավիթ և Գողիաթ", ru: "Давид и Голиаф", en: "David and Goliath"), .david)
        add("puzzlepiece.extension", language.pick(hy: "Հավաքեք համարը", ru: "Соберите стих", en: "Verse puzzle"), .puzzle)
        add("heart.text.square", language.pick(hy: "Նարեկը մխիթարում է", ru: "Нарек утешает", en: "Narek Consoles"), .consolation)
        add("headphones", language.pick(hy: "Լսեք Նարեկացի", ru: "Послушайте Нарекаци", en: "Listen to Narekatsi"), .narek)
        add("leaf", "pomegranate_sanctuary_title".localized(for: language), .tree)
        add("map", language.pick(hy: "Սրբավայրերի քարտեզ", ru: "Карта святынь", en: "Map of Sanctuaries"), .map)
        add("flame", language.pick(hy: "Վառել մոմ", ru: "Зажечь свечу", en: "Light a candle"), .candle)
        add("questionmark.circle", "quiz_title".localized(for: language), .quiz)
        add("book.closed", language.pick(hy: "Իմ Մատենադարանը", ru: "Мой Матенадаран", en: "My Matenadaran"), .manuscript)
        add("calendar.badge.clock", "reading_plans_title".localized(for: language), .readingPlans)
        add("calendar", "church_calendar_title".localized(for: language), .calendar)
        add("sparkles", language.pick(hy: "Հարցրեք օգնականին", ru: "Спросите помощника", en: "Ask the assistant"), .assistant)
        add("book", language.pick(hy: "Բացեք Աստվածաշունչը", ru: "Откройте Библию", en: "Open the Bible"), .bible)
        add("chart.bar", language.pick(hy: "Իմ ճանապարհը Luys-ի հետ", ru: "Мой путь с Luys", en: "My journey with Luys"), .recap)
        return result
    }

    /// Человек бывал в разделе ещё до того, как приложение стало это запоминать: видно по сохранённому
    private static func hasTraces(_ section: HabitLog.Habit) -> Bool {
        let defaults = UserDefaults.standard
        switch section {
        case .reading: return BibleManager.shared.readingProgress.lastLocation != nil
        case .narek: return NarekAudioPlayer.shared.savedTimeSeconds >= 20
        case .puzzle: return VersePuzzleStore.shared.releasedLevels > 0 || VersePuzzleStore.shared.completedLevels > 0
        case .quiz: return BibleManager.shared.quizBestScore > 0
        case .plan: return ReadingPlanManager.shared.activePlanId != nil || !ReadingPlanManager.shared.completedDays.isEmpty
        case .prayerHours: return PrayerHoursStore.hasHistory
        case .candle: return CandleManager.shared.hasEverLit
        case .manuscript: return !ManuscriptLibrary.shared.pages.isEmpty
        case .consolation: return defaults.string(forKey: "taste_narek_consolation_date") != nil
        case .tree: return PomegranateTreeManager.shared.perfectDays > 0
        case .assistant: return !AIChatStore.shared.summaries.isEmpty
        case .nativity: return defaults.object(forKey: "nativity_offer_last") != nil
        case .baptism: return defaults.object(forKey: "baptism_offer_last") != nil
        case .noah: return defaults.object(forKey: "noah_offer_last") != nil
        case .jonah: return defaults.object(forKey: "jonah_offer_last") != nil
        case .david: return defaults.object(forKey: "david_offer_last") != nil
        case .faith: return FaithBasicsStore.shared.readCount > 0
        case .map, .calendar, .recap: return false
        }
    }

    /// День в том же виде, в каком его записывает план чтения (`ReadingPlanManager.recordStreakForToday`)
    private static func dayStamp(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy-MM-dd"
        formatter.timeZone = TimeZone.current
        return formatter.string(from: date)
    }
}
