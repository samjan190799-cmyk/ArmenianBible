import WidgetKit
import SwiftUI
import AppIntents

// MARK: - Перечисления конфигурации для AppIntents
@available(iOS 17.0, *)
enum WidgetLanguageAppEnum: String, AppEnum {
    case followApp = "followApp"
    case armenian = "armenian"
    case russian = "russian"
    case english = "english"
    
    static var typeDisplayRepresentation: TypeDisplayRepresentation {
        "Widget Language"
    }
    
    static var caseDisplayRepresentations: [WidgetLanguageAppEnum: DisplayRepresentation] {
        [
            .followApp: DisplayRepresentation(title: "Same as App", subtitle: "Uses language selected in the main app settings"),
            .armenian: DisplayRepresentation(title: "Հայերեն (Armenian)", subtitle: "Forces Armenian language for the widget"),
            .russian: DisplayRepresentation(title: "Русский (Russian)", subtitle: "Forces Russian language for the widget"),
            .english: DisplayRepresentation(title: "English", subtitle: "Forces English language for the widget")
        ]
    }
    
    var appLanguage: AppLanguage? {
        switch self {
        case .followApp: return nil
        case .armenian: return .armenian
        case .russian: return .russian
        case .english: return .english
        }
    }
}

@available(iOS 17.0, *)
enum TextCategoryAppEnum: String, AppEnum {
    case pearls = "pearls"
    case narekatsi = "narekatsi"
    case psalms = "psalms"
    case wisdom = "wisdom"
    case love = "love"
    case faith = "faith"
    case both = "both"
    case verses = "verses"
    case prayers = "prayers"
    case favorites = "favorites"
    
    static var typeDisplayRepresentation: TypeDisplayRepresentation {
        "Widget Content"
    }
    
    static var caseDisplayRepresentations: [TextCategoryAppEnum: DisplayRepresentation] {
        [
            .pearls: DisplayRepresentation(title: "Same as App", subtitle: "Lock screen category chosen in app Settings (Short Pearls by default)"),
            .narekatsi: DisplayRepresentation(title: "👑 Narekatsi Prayers (PRO)", subtitle: "Concise prayers of St. Gregory of Narek"),
            .psalms: DisplayRepresentation(title: "✝️ Psalms (PRO)", subtitle: "Short verses from Psalms"),
            .wisdom: DisplayRepresentation(title: "📖 Wisdom & Proverbs (PRO)", subtitle: "Short proverbs and wisdom"),
            .love: DisplayRepresentation(title: "❤️ Love & Peace (PRO)", subtitle: "Short verses about love and peace"),
            .faith: DisplayRepresentation(title: "⚓ Faith & Courage (PRO)", subtitle: "Short verses about faith and courage"),
            .both: DisplayRepresentation(title: "All Verses & Prayers", subtitle: "Shows both Bible verses and prayers"),
            .verses: DisplayRepresentation(title: "Bible Verses Only", subtitle: "Shows only biblical verses"),
            .prayers: DisplayRepresentation(title: "🤲 Prayers Only", subtitle: "Shows christian prayers"),
            .favorites: DisplayRepresentation(title: "Favorites Only", subtitle: "Shows only your saved favorite items")
        ]
    }
    
    var textCategory: TextCategory {
        switch self {
        case .both: return .both
        case .verses: return .verses
        case .prayers: return .prayers
        case .favorites: return .favorites
        default: return .both
        }
    }
}

// MARK: - Какие подборки соответствуют выбранному содержимому виджета
@available(iOS 17.0, *)
extension TextCategoryAppEnum {
    /// Короткая подборка для экрана блокировки и малого виджета; у остальных пунктов берётся категория из настроек приложения
    var lockCategory: LockScreenCategory? {
        switch self {
        // «Как в приложении» (значение по умолчанию). Раньше это были «жемчужины», и выбор категории
        // в настройках приложения не действовал ни на один виджет, который не настроили долгим нажатием
        case .pearls: return nil
        case .narekatsi: return .narekatsi
        case .psalms: return .psalms
        case .wisdom: return .wisdom
        case .love: return .love
        case .faith: return .faith
        default: return nil
        }
    }

    /// Подборка для среднего и большого виджета; «Жемчужины», «Любовь» и «Вера» берут категорию из настроек приложения
    var homeCategory: HomeWidgetCategory? {
        switch self {
        case .narekatsi: return .narekatsi
        case .psalms: return .psalms
        case .wisdom: return .wisdom
        case .prayers: return .prayers
        case .favorites: return .favorites
        default: return nil
        }
    }
}

// MARK: - Перечисление стиля оформления виджета и StandBy
// Два вида: «Кадр» и «Святилище». Прежние стили убраны: виджет, у которого был выбран один из них,
// система сбрасывает на «Как в приложении», а приложение показывает «Кадр» (WidgetVisualStyle.migrated).
@available(iOS 17.0, *)
enum WidgetStyleAppEnum: String, AppEnum {
    case followApp = "followApp"
    case posterFrame = "posterFrame"
    case sanctuary = "sanctuary"

    static var typeDisplayRepresentation: TypeDisplayRepresentation {
        "Widget & StandBy Style"
    }

    static var caseDisplayRepresentations: [WidgetStyleAppEnum: DisplayRepresentation] {
        [
            .followApp: DisplayRepresentation(title: "Same as App", subtitle: "Uses visual style chosen in Settings"),
            .posterFrame: DisplayRepresentation(title: "🎞️ Frame", subtitle: "A photo that matches the verse, like the verse of the day card"),
            .sanctuary: DisplayRepresentation(title: "🌙 Sanctuary", subtitle: "Warm darkness and gold, ideal for StandBy")
        ]
    }

    var widgetStyle: WidgetVisualStyle? {
        switch self {
        case .followApp: return nil
        case .posterFrame: return .posterFrame
        case .sanctuary: return .sanctuary
        }
    }
}

// MARK: - Намерение конфигурации виджета (AppIntent)
@available(iOS 17.0, *)
struct ConfigurationAppIntent: WidgetConfigurationIntent {
    static var title: LocalizedStringResource = "Widget Configuration"
    static var description: LocalizedStringResource = "Customize your Bible widget visual style, language and content type."
    
    @Parameter(title: "Visual Style", default: .followApp)
    var visualStyle: WidgetStyleAppEnum
    
    @Parameter(title: "Language", default: .followApp)
    var language: WidgetLanguageAppEnum
    
    @Parameter(title: "Content Style", default: .pearls)
    var category: TextCategoryAppEnum
}

// MARK: - Интерактивное намерение: Следующий стих (Next Verse Intent)
@available(iOS 17.0, *)
struct NextVerseIntent: AppIntent {
    static var title: LocalizedStringResource = "Next Verse"
    static var description: LocalizedStringResource = "Changes to the next Bible verse tailored for this widget size."
    
    @Parameter(title: "Target Size")
    var targetSize: String
    
    init() {
        self.targetSize = "all"
    }
    
    init(targetSize: String) {
        self.targetSize = targetSize
    }
    
    func perform() async throws -> some IntentResult {
        let defaults = AppGroupConstants.sharedDefaults
        let isPremium = AppGroupConstants.sharedBool(forKey: "is_premium_active")
        let lang = getSharedLanguage()
        let savedLockCatRaw = defaults.string(forKey: "lock_screen_category") ?? "pearls"
        let lockCategory = LockScreenCategory(rawValue: savedLockCatRaw) ?? .pearls
        let savedMedRaw = defaults.string(forKey: "medium_widget_category") ?? "all"
        let medCategory = HomeWidgetCategory(rawValue: savedMedRaw) ?? .all
        let savedLargeRaw = defaults.string(forKey: "large_widget_category") ?? "all"
        let largeCategory = HomeWidgetCategory(rawValue: savedLargeRaw) ?? .all

        // Длина цитаты по месту показа (QuoteTier): экран блокировки и малый — короткие, средний — средние, большой — длинные
        func pick(_ tier: QuoteTier) -> BibleVerse? {
            BibleVerse.quotes(
                for: tier, lang: lang, isPremium: isPremium,
                lockCategory: lockCategory,
                homeCategory: tier == .large ? largeCategory : medCategory
            ).randomElement()
        }

        let target = targetSize
        let smallVerse = (target == "small" || target == "all") ? pick(.small) : nil
        let mediumVerse = (target == "medium" || target == "all") ? pick(.medium) : nil
        let largeVerse = (target == "large" || target == "all") ? pick(.large) : nil
        let lockVerse = (target == "lockScreen" || target == "all") ? pick(.lockScreen) : nil

        AppGroupConstants.syncToAll { defs in
            if let v = smallVerse {
                defs.set(v.id.uuidString, forKey: "currentSmallVerseId")
            }
            if let v = mediumVerse {
                defs.set(v.id.uuidString, forKey: "currentMediumVerseId")
            }
            if let v = largeVerse {
                defs.set(v.id.uuidString, forKey: "currentLargeVerseId")
            }
            if let v = lockVerse {
                writeCurrentLockScreenVerse(v, to: defs)
            }
        }
        // Виджет этого размера переходит к следующей цитате своей очереди (QuoteSchedule)
        let tiers: [(String, QuoteTier)] = [("small", .small), ("medium", .medium), ("large", .large), ("lockScreen", .lockScreen)]
        QuoteTier.advance(tiers.filter { target == $0.0 || target == "all" }.map { $0.1 })

        return .result()
    }
}

/// Записывает стих экрана блокировки в общие настройки: их читают приложение и кнопка избранного.
/// Армянский текст пишется во все три ключа, чтобы не остался текст от прошлого стиха.
func writeCurrentLockScreenVerse(_ v: BibleVerse, to defs: UserDefaults) {
    defs.set(v.id.uuidString, forKey: "currentLockScreenVerseId")
    defs.set(v.textHy, forKey: "currentLockScreenTextHy")
    defs.set(v.textHy, forKey: "currentLockScreenTextHyEchmiadzin")
    defs.set(v.textHyArarat, forKey: "currentLockScreenTextHyArarat")
    defs.set(v.textRu, forKey: "currentLockScreenTextRu")
    defs.set(v.textEn, forKey: "currentLockScreenTextEn")
    defs.set(v.refHy, forKey: "currentLockScreenRefHy")
    defs.set(v.refRu, forKey: "currentLockScreenRefRu")
    defs.set(v.refEn, forKey: "currentLockScreenRefEn")
}

// MARK: - Интерактивное намерение: Отметить молитву прочитанной / выполненной
@available(iOS 17.0, *)
struct TogglePrayerCompletedWidgetIntent: AppIntent {
    static var title: LocalizedStringResource = "Toggle Prayer Completed"
    static var description: LocalizedStringResource = "Marks today's prayer as completed directly from the widget."
    
    init() {}

    func perform() async throws -> some IntentResult {
        // Отметка хранится датой под тем же ключом, что читают галочка виджета (isPrayerDone) и приложение
        // (checkPrayerCompletionStatus). Раньше кнопка писала другой ключ, и галочка так и не появлялась
        let key = "daily_prayer_completed_date"
        let doneToday = (AppGroupConstants.sharedDefaults.object(forKey: key) as? Date)
            .map { Calendar.current.isDateInToday($0) } ?? false
        AppGroupConstants.syncToAll { defs in
            if doneToday {
                defs.removeObject(forKey: key)
            } else {
                defs.set(Date(), forKey: key)
            }
        }
        // Галочка есть и на экране блокировки (строчный и круглый виджеты): обновляем все
        WidgetCenter.shared.reloadAllTimelines()
        return .result()
    }
}

// MARK: - Интерактивное намерение: Добавить / удалить из Избранного прямо из виджета
@available(iOS 17.0, *)
struct ToggleFavoriteWidgetIntent: AppIntent {
    static var title: LocalizedStringResource = "Toggle Favorite"
    static var description: LocalizedStringResource = "Adds or removes the current widget verse from favorites."

    // Кнопка несёт тексты того стиха, что показан на виджете. Раньше стих искали по номеру (id) из общих настроек,
    // но у цитат из встроенных списков номер новый при каждом запуске, и номер из приложения в виджете не находился:
    // кнопка ничего не делала, а когда находился, в избранное попадала цитата экрана блокировки, а не показанная
    @Parameter(title: "Text HY") var textHy: String
    @Parameter(title: "Text HY Ararat") var textHyArarat: String
    @Parameter(title: "Text RU") var textRu: String
    @Parameter(title: "Text EN") var textEn: String
    @Parameter(title: "Reference HY") var refHy: String
    @Parameter(title: "Reference RU") var refRu: String
    @Parameter(title: "Reference EN") var refEn: String

    init() {
        self.textHy = ""
        self.textHyArarat = ""
        self.textRu = ""
        self.textEn = ""
        self.refHy = ""
        self.refRu = ""
        self.refEn = ""
    }

    init(verse: BibleVerse) {
        self.textHy = verse.textHy
        self.textHyArarat = verse.textHyArarat
        self.textRu = verse.textRu
        self.textEn = verse.textEn
        self.refHy = verse.refHy
        self.refRu = verse.refRu
        self.refEn = verse.refEn
    }

    func perform() async throws -> some IntentResult {
        let verse = BibleVerse(
            textHy: textHy, textHyArarat: textHyArarat, textRu: textRu, textEn: textEn,
            refHy: refHy, refRu: refRu, refEn: refEn
        )
        guard !verse.textHy.isEmpty || !verse.textRu.isEmpty else { return .result() }

        // Список избранного. Если он есть, но не читается, ничего не записываем: иначе он сменился бы одним этим стихом
        let defaults = AppGroupConstants.sharedDefaults
        var favorites: [FavoriteItem] = []
        if let savedData = defaults.data(forKey: "favorite_verses") {
            guard let decoded = try? JSONDecoder().decode([FavoriteItem].self, from: savedData) else { return .result() }
            favorites = decoded
        }

        if favorites.contains(where: { widgetFavoriteMatches($0, verse) }) {
            favorites.removeAll { widgetFavoriteMatches($0, verse) }
        } else {
            favorites.insert(FavoriteItem(
                id: UUID(),
                isDailyVerse: true,
                textHy: verse.textHy,
                textHyArarat: verse.textHyArarat,
                textRu: verse.textRu,
                textEn: verse.textEn,
                refHy: verse.refHy,
                refRu: verse.refRu,
                refEn: verse.refEn,
                savedAt: Date()
            ), at: 0)
        }

        if let encoded = try? JSONEncoder().encode(favorites) {
            AppGroupConstants.syncToAll { defs in
                defs.set(encoded, forKey: "favorite_verses")
            }
        }
        return .result()
    }
}

/// Тот ли это стих в избранном: по тексту, как сравнивает приложение (BibleManager.isFavorite).
/// Пустой текст не сравнивается, чтобы стих без перевода не совпал с любой записью без него
func widgetFavoriteMatches(_ item: FavoriteItem, _ verse: BibleVerse) -> Bool {
    (!verse.textHy.isEmpty && item.textHy == verse.textHy) || (!verse.textRu.isEmpty && item.textRu == verse.textRu)
}

// MARK: - Модель записи таймлайна (Timeline Entry)
@available(iOS 17.0, *)
struct SimpleEntry: TimelineEntry {
    let date: Date
    let verse: BibleVerse
    let configuration: ConfigurationAppIntent
    let language: AppLanguage
    let visualStyle: WidgetVisualStyle
    var styleTimestamp: Double = 0.0
}

@available(iOS 17.0, *)
typealias BibleWidgetEntry = SimpleEntry

// MARK: - Провайдер временной шкалы виджета (Timeline Provider)
@available(iOS 17.0, *)
struct Provider: AppIntentTimelineProvider {
    typealias Entry = SimpleEntry
    typealias Intent = ConfigurationAppIntent
    
    private let appGroupSuiteName = AppGroupConstants.activeSuiteName
    private let textCategoryKey = "selected_category"
    private let updateIntervalKey = "widgetUpdateInterval"
    
    private func getSharedVisualStyle() -> WidgetVisualStyle {
        AppGroupConstants.sharedVisualStyle()
    }
    
    private func getSharedStyleTimestamp() -> Double {
        for suite in AppGroupConstants.allSuites {
            if let d = UserDefaults(suiteName: suite) {
                let ts = d.double(forKey: "widget_style_timestamp")
                if ts > 0 { return ts }
            }
        }
        return UserDefaults.standard.double(forKey: "widget_style_timestamp")
    }
    
    private func resolveVisualStyle(for configuration: ConfigurationAppIntent) -> WidgetVisualStyle {
        // Свой вид, выбранный в настройках виджета, или тот, что выбран в приложении
        configuration.visualStyle.widgetStyle ?? getSharedVisualStyle()
    }
    
    func placeholder(in context: Context) -> SimpleEntry {
        let style = getSharedVisualStyle()
        let lang = getSharedLanguage()
        let verse = getSharedVerse(for: ConfigurationAppIntent(), family: context.family, widgetSize: context.displaySize)
        return SimpleEntry(
            date: Date(),
            verse: verse,
            configuration: ConfigurationAppIntent(),
            language: lang,
            visualStyle: style,
            styleTimestamp: getSharedStyleTimestamp()
        )
    }
    
    func snapshot(for configuration: ConfigurationAppIntent, in context: Context) async -> SimpleEntry {
        let lang = configuration.language.appLanguage ?? getSharedLanguage()
        let verse = getSharedVerse(for: configuration, family: context.family, widgetSize: context.displaySize)
        let style = resolveVisualStyle(for: configuration)
        return SimpleEntry(
            date: Date(),
            verse: verse,
            configuration: configuration,
            language: lang,
            visualStyle: style,
            styleTimestamp: getSharedStyleTimestamp()
        )
    }
    
    func timeline(for configuration: ConfigurationAppIntent, in context: Context) async -> Timeline<SimpleEntry> {
        let now = Date()
        let lang = configuration.language.appLanguage ?? getSharedLanguage()
        let interval = getSharedUpdateInterval()
        let style = resolveVisualStyle(for: configuration)
        let family = context.family
        let widgetSize = context.displaySize

        let database = getFilteredDatabase(for: configuration.category.textCategory, configuration: configuration, family: family, lang: lang, widgetSize: widgetSize)

        // Цитата стоит свой отрезок времени (QuoteSchedule): отрезки начинаются в полночь и идут по выбранной частоте
        let stepMinutes = max(1, interval.minutes)
        let zone = TimeZone.current
        let period = QuoteSchedule.period(at: now, stepMinutes: stepMinutes, timeZone: zone)
        // Не меньше двух записей: при смене раз в день цитата сменится в полночь, даже если система задержит новый график
        let totalEntries = max(2, min(24, 1440 / stepMinutes))

        var entries: [BibleWidgetEntry] = []
        for offset in 0..<totalEntries {
            // Первая запись показывается сразу, остальные с начала своего отрезка
            let entryDate = offset == 0 ? now : QuoteSchedule.start(of: period + offset, stepMinutes: stepMinutes, timeZone: zone)
            entries.append(BibleWidgetEntry(
                date: entryDate,
                verse: scheduledVerse(in: database, family: family, period: period + offset),
                configuration: configuration,
                language: lang,
                visualStyle: style,
                styleTimestamp: getSharedStyleTimestamp()
            ))
        }

        let reloadDate = QuoteSchedule.start(of: period + totalEntries, stepMinutes: stepMinutes, timeZone: zone)
        return Timeline(entries: entries, policy: .after(max(reloadDate, now.addingTimeInterval(60))))
    }

    /// Подборка цитат для виджета: категория из настроек виджета, длина — по его размеру (QuoteTier)
    private func getFilteredDatabase(for category: TextCategory, configuration: ConfigurationAppIntent? = nil, family: WidgetFamily? = nil, lang: AppLanguage, widgetSize: CGSize? = nil) -> [BibleVerse] {
        guard let family, let tier = QuoteTier(family: family) else {
            return BibleVerse.database
        }
        let defaults = AppGroupConstants.sharedDefaults
        let isPremium = AppGroupConstants.sharedBool(forKey: "is_premium_active")
        let savedLockCatRaw = defaults.string(forKey: "lock_screen_category") ?? "pearls"
        let savedMedRaw = defaults.string(forKey: "medium_widget_category") ?? "all"
        let savedLargeRaw = defaults.string(forKey: "large_widget_category") ?? "all"
        let chosen = configuration?.category

        // Своя категория виджета важнее общей из настроек приложения
        let lockCategory = chosen?.lockCategory ?? LockScreenCategory(rawValue: savedLockCatRaw) ?? .pearls
        let homeCategory = chosen?.homeCategory
            ?? HomeWidgetCategory(rawValue: tier == .large ? savedLargeRaw : savedMedRaw)
            ?? .all

        // «Молитвы» и «Избранное» в виджете были бесплатными, поэтому их Premium не ограничивает
        let isHomeTier = (tier == .medium || tier == .large)
        let unlocked = isPremium || (isHomeTier && (chosen == .prayers || chosen == .favorites))

        let pool = BibleVerse.quotes(for: tier, lang: lang, isPremium: unlocked, lockCategory: lockCategory, homeCategory: homeCategory)
        let selected: [BibleVerse]
        if chosen == .verses {
            let verses = pool.filter { !$0.isPrayer }
            selected = verses.isEmpty ? pool : verses
        } else {
            selected = pool
        }
        return onlyFitting(selected, family: family, lang: lang, widgetSize: widgetSize)
    }

    // MARK: Помещается ли цитата в прямоугольный виджет экрана блокировки

    /// Сколько цитат должно остаться после отбора по месту, чтобы отбор считался осмысленным
    private static let minFittingQuotes = 3

    /// На экране блокировки места на две строки, а число знаков не говорит, поместится ли фраза: по-армянски слова длинные
    /// и широкие, и «Նախ խնդրեցե՛ք Աստծո արքայությունը» в 34 знака обрывалась на полуслове. Для остальных размеров ответ `true`:
    /// там цитату подбирает вёрстка (FittedQuoteText), а места много.
    private func fitsWidget(_ verse: BibleVerse, family: WidgetFamily?, lang: AppLanguage, widgetSize: CGSize?) -> Bool {
        guard family == .accessoryRectangular, let widgetSize, widgetSize.width > 0, widgetSize.height > 0 else { return true }
        let design = AppGroupConstants.sharedLockScreenFontDesign().fontDesign
        return LockQuoteCard.fitsAtSmallestSize(verse.widgetText(for: lang), design: design, widget: widgetSize)
    }

    /// Оставляет в подборке цитаты, которые помещаются в виджет целиком. Если таких меньше трёх (редкая категория или язык),
    /// к ним добавляются помещающиеся из общей подборки экрана блокировки: обрезанную фразу виджет не показывает никогда.
    private func onlyFitting(_ pool: [BibleVerse], family: WidgetFamily?, lang: AppLanguage, widgetSize: CGSize?) -> [BibleVerse] {
        guard family == .accessoryRectangular, widgetSize != nil else { return pool }
        func fitting(_ verses: [BibleVerse]) -> [BibleVerse] {
            verses.filter { fitsWidget($0, family: family, lang: lang, widgetSize: widgetSize) }
        }
        let own = fitting(pool)
        if own.count >= Self.minFittingQuotes { return own }
        let widened = own + fitting(BibleVerse.lockQuotes)
        return widened.isEmpty ? BibleVerse.lockQuotes : widened
    }

    /// Цитата, которая сейчас по графику: для заготовки виджета и предпросмотра в галерее
    private func getSharedVerse(for configuration: ConfigurationAppIntent, family: WidgetFamily? = nil, widgetSize: CGSize? = nil) -> BibleVerse {
        let lang = configuration.language.appLanguage ?? getSharedLanguage()
        let database = getFilteredDatabase(for: configuration.category.textCategory, configuration: configuration, family: family, lang: lang, widgetSize: widgetSize)
        let stepMinutes = max(1, getSharedUpdateInterval().minutes)
        let period = QuoteSchedule.period(at: Date(), stepMinutes: stepMinutes, timeZone: .current)
        return scheduledVerse(in: database, family: family, period: period)
    }

    /// Цитата подборки на отрезке `period`. Нажатия «Следующий» сдвигают очередь вперёд (QuoteTier.advance)
    private func scheduledVerse(in pool: [BibleVerse], family: WidgetFamily?, period: Int) -> BibleVerse {
        guard !pool.isEmpty else { return BibleVerse.lockQuotes[0] }
        let tier = family.flatMap { QuoteTier(family: $0) }
        let shift = tier.map { AppGroupConstants.sharedDefaults.integer(forKey: $0.shiftKey) } ?? 0
        return pool[QuoteSchedule.index(step: period + shift, count: pool.count, seed: tier?.storageScope ?? "")]
    }

    private func getSharedUpdateInterval() -> UpdateInterval {
        let defaults = AppGroupConstants.sharedDefaults
        if let savedRaw = defaults.string(forKey: updateIntervalKey),
           let interval = UpdateInterval(rawValue: savedRaw) {
            return interval
        }
        return .everyHour
    }
}

// MARK: - Вспомогательные функции локализации и тем оформления для виджета
func getSharedLanguage() -> AppLanguage {
    sharedWidgetLanguage()
}

private func getSharedTheme() -> AccentColorTheme {
    let defaults = AppGroupConstants.sharedDefaults
    if let savedRaw = defaults.string(forKey: "accent_theme"),
       let theme = AccentColorTheme(rawValue: savedRaw) {
        return theme
    }
    return .cinnabar
}

extension String {
    func localized(for language: AppLanguage) -> String {
        switch self {
        case "widget_next_verse_btn":
            switch language {
            case .armenian: return "Հաջորդը"
            case .russian: return "Следующий"
            case .english: return "Next"
            }
        case "widget_fav_btn":
            switch language {
            case .armenian: return "Սիրված"
            case .russian: return "Избранное"
            case .english: return "Favorite"
            }
        case "widget_pray_todo_btn":
            switch language {
            case .armenian: return "Աղոթք"
            case .russian: return "Молитва"
            case .english: return "Prayer"
            }
        case "widget_pray_done_btn":
            switch language {
            case .armenian: return "Կատարված"
            case .russian: return "Прочитано"
            case .english: return "Completed"
            }
        case "widget_circular_text":
            switch language {
            case .armenian: return "ԱՍՏ"
            case .russian: return "БИБ"
            case .english: return "BIB"
            }
        case "widget_title":
            switch language {
            case .armenian: return "Աստվածաշունչ"
            case .russian: return "Армянская Библия"
            case .english: return "Armenian Bible"
            }
        case "widget_description":
            switch language {
            case .armenian: return "Աստվածաշնչի ոգեշնչող համարներ կողպեքի և գլխավոր էկրանին:"
            case .russian: return "Вдохновляющие стихи из Библии на экране блокировки и домашнем экране."
            case .english: return "Inspiring Bible verses on Lock Screen and Home Screen."
            }
        case "widget_style_oled":
            switch language {
            case .armenian: return "Ոսկե OLED (StandBy)"
            case .russian: return "Золотой OLED (StandBy)"
            case .english: return "Gold OLED (StandBy)"
            }
        case "widget_style_oled_desc":
            switch language {
            case .armenian: return "Խորը սև OLED և ազնիվ ոսկի"
            case .russian: return "Глубокий черный OLED и благородное золото"
            case .english: return "Pure pitch black OLED and sacred gold"
            }
        case "widget_style_glass":
            switch language {
            case .armenian: return "Ապակե Մինիմալիզմ"
            case .russian: return "Стеклянный Минимализм"
            case .english: return "Glass Modern"
            }
        case "widget_style_glass_desc":
            switch language {
            case .armenian: return "Անփայլ ապակի և ժամանակակից տառատեսակ"
            case .russian: return "Матовое стекло и современный шрифт"
            case .english: return "Frosted glass and modern typography"
            }
        case "widget_style_parchment":
            switch language {
            case .armenian: return "Սուրբ Մագաղաթ"
            case .russian: return "Древний Пергамент"
            case .english: return "Sacred Parchment"
            }
        case "widget_style_parchment_desc":
            switch language {
            case .armenian: return "Հայկական հին ձեռագրերի ոճ"
            case .russian: return "Стиль армянских древних манускриптов"
            case .english: return "Ancient Armenian manuscript aesthetic"
            }
        case "widget_style_royal":
            switch language {
            case .armenian: return "Արքայական Կապույտ"
            case .russian: return "Монастырский Синий"
            case .english: return "Royal Midnight"
            }
        case "widget_style_royal_desc":
            switch language {
            case .armenian: return "Գիշերային շափյուղա և երկնային աստղեր"
            case .russian: return "Ночной сапфир и небесные звезды"
            case .english: return "Monastic midnight sapphire and starlight azure"
            }
        case "widget_style_monochrome":
            switch language {
            case .armenian: return "Մաքուր Մոնոքրոմ"
            case .russian: return "Чистый Монохром"
            case .english: return "Studio Monochrome"
            }
        case "widget_style_monochrome_desc":
            switch language {
            case .armenian: return "Բարձր կոնտրաստով սև ու սպիտակ"
            case .russian: return "Контрастная ч/б типографика"
            case .english: return "High-contrast black & white studio"
            }
        case "widget_style_section_title":
            switch language {
            case .armenian: return "Վիջեթների և StandBy ոճ"
            case .russian: return "Стиль виджетов и StandBy"
            case .english: return "Widget & StandBy Style"
            }
        case "widget_style_section_desc":
            switch language {
            case .armenian: return "Ընտրեք ձևավորումը StandBy և գլխավոր էկրանների համար."
            case .russian: return "Выберите оформление для экрана StandBy и домашнего экрана:"
            case .english: return "Select visual theme for StandBy and Home Screen widgets:"
            }
        default:
            guard let path = Bundle.main.path(forResource: language.localeCode, ofType: "lproj"),
                  let bundle = Bundle(path: path) else {
                return self
            }
            return bundle.localizedString(forKey: self, value: nil, table: nil)
        }
    }
}

// MARK: - Интерфейс виджета (Widget View)
@available(iOS 17.0, *)
struct BibleWidgetEntryView: View {
    var entry: Provider.Entry
    @Environment(\.widgetFamily) var family

    // Выбранный вид виджета и режима StandBy: «Кадр» или «Святилище»
    private var activeStyle: WidgetVisualStyle {
        entry.visualStyle
    }

    private var widgetBackgroundGradient: LinearGradient {
        // Запасной фон контейнера; сам вид рисует PosterWidgetLayout поверх него
        activeStyle.backgroundGradient(for: .dark)
    }

    /// Шрифт специально для виджета Lock Screen — настраивается пользователем отдельно
    private var lockScreenFontDesign: Font.Design {
        AppGroupConstants.sharedLockScreenFontDesign().fontDesign
    }

    /// Куда ведёт нажатие на виджет. На экране блокировки номера цитаты нет, поэтому нажатие открывает эту главу Библии
    /// на нужном стихе (приложение находит место по подписи, см. ScriptureLocator). На остальных виджетах, как раньше, листает стих.
    private var tapURL: URL? {
        guard family == .accessoryRectangular || family == .accessoryInline else {
            return URL(string: "armenianbible://next-verse")
        }
        var components = URLComponents()
        components.scheme = "armenianbible"
        components.host = "ref"
        components.queryItems = [
            URLQueryItem(name: "en", value: entry.verse.refEn),
            URLQueryItem(name: "ru", value: entry.verse.refRu),
            URLQueryItem(name: "hy", value: entry.verse.refHy)
        ]
        return components.url
    }

    private func getLanguage() -> AppLanguage {
        if let forced = entry.configuration.language.appLanguage {
            return forced
        }
        return getSharedLanguage()
    }

    private var isPrayerDone: Bool {
        guard let lastDate = AppGroupConstants.sharedDefaults.object(forKey: "daily_prayer_completed_date") as? Date else {
            return false
        }
        return Calendar.current.isDateInToday(lastDate)
    }

    private var isFavorite: Bool {
        guard let data = AppGroupConstants.sharedDefaults.data(forKey: "favorite_verses"),
              let list = try? JSONDecoder().decode([FavoriteItem].self, from: data) else {
            return false
        }
        // Так же, как ищет кнопка ♥: по одной ссылке совпадали разные молитвы с общей ссылкой
        return list.contains { widgetFavoriteMatches($0, entry.verse) }
    }

    /// Домашние размеры: крупная фраза на фоне вида («Кадр» или «Святилище»), кнопки в углу
    @ViewBuilder
    private func posterContent(_ art: PosterArt) -> some View {
        let size: PosterSize = family == .systemSmall ? .small : (family == .systemMedium ? .medium : .large)
        let target = family == .systemSmall ? "small" : (family == .systemMedium ? "medium" : "large")
        let tint = art.mainColor
        PosterWidgetLayout(
            art: art,
            size: size,
            text: entry.verse.widgetText(for: getLanguage()),
            reference: entry.verse.reference(for: getLanguage()),
            // «Кадр»: фотография по смыслу стиха, тот же подбор, что в карточке стиха дня в приложении
            photo: art == .frame ? QuoteBackdrop.choice(for: entry.verse).imageName : nil
        ) {
            HStack(spacing: 8) {
                if size == .large {
                    Button(intent: TogglePrayerCompletedWidgetIntent()) {
                        PosterGlassIcon(symbol: isPrayerDone ? "checkmark.circle.fill" : "hands.sparkles.fill", tint: isPrayerDone ? .green : tint, size: 34)
                    }
                    .buttonStyle(.plain)
                    Button(intent: ToggleFavoriteWidgetIntent(verse: entry.verse)) {
                        PosterGlassIcon(symbol: isFavorite ? "heart.fill" : "heart", tint: isFavorite ? .red : tint, size: 34)
                    }
                    .buttonStyle(.plain)
                }
                Button(intent: NextVerseIntent(targetSize: target)) {
                    PosterGlassIcon(symbol: "arrow.clockwise", tint: tint, size: size == .large ? 34 : 30)
                }
                .buttonStyle(.plain)
            }
        }
    }

    var body: some View {
        Group {
            switch family {
            case .accessoryRectangular:
                // Прямоугольный виджет на экране блокировки: узорный крест и цитата без подписи (LockScreenQuoteViews.swift);
                // цитата — самая крупная, при которой помещается
                LockQuoteCard(
                    text: entry.verse.widgetText(for: getLanguage()),
                    reference: entry.verse.reference(for: getLanguage()),
                    design: lockScreenFontDesign
                )

            case .accessoryInline:
                // Строчный виджет на экране блокировки над часами
                Text("\(isPrayerDone ? "✓ " : "✠ ")\(entry.verse.reference(for: getLanguage()))")

            case .accessoryCircular:
                // Круглый виджет на экране блокировки: хачкар в кольце, при прочитанной молитве — галочка
                LockQuoteCircle(prayerDone: isPrayerDone)

            case .systemSmall, .systemMedium, .systemLarge:
                posterContent(activeStyle.posterArt)

            default:
                EmptyView()
            }
        }
        .widgetURL(tapURL)
        .widgetBackground(
            (family == .accessoryRectangular || family == .accessoryInline || family == .accessoryCircular)
                ? AnyShapeStyle(Color.clear)
                : AnyShapeStyle(widgetBackgroundGradient)
        )
        .id("bible_widget_\(entry.visualStyle.rawValue)_\(entry.styleTimestamp)")
    }
}

// MARK: - Конфигурация виджета стихов Библии (BibleWidget)
@available(iOS 17.0, *)
struct BibleWidget: Widget {
    let kind: String = "BibleWidget"

    var body: some WidgetConfiguration {
        AppIntentConfiguration(kind: kind, intent: ConfigurationAppIntent.self, provider: Provider()) { entry in
            BibleWidgetEntryView(entry: entry)
        }
        .configurationDisplayName("widget_title".localized(for: getSharedLanguage()))
        .description("widget_description".localized(for: getSharedLanguage()))
        .supportedFamilies([
            .accessoryRectangular,
            .accessoryInline,
            .accessoryCircular,
            .systemSmall,
            .systemMedium,
            .systemLarge
        ])
        .disableContentMarginsIfNeeded()
    }
}

// MARK: - Бандл виджетов приложения (WidgetBundle)
@available(iOS 17.0, *)
@main
struct ArmenianBibleWidgetBundle: WidgetBundle {
    var body: some Widget {
        BibleWidget()
        PrayerCandleWidget()
        CandleLiveActivity()
    }
}

// MARK: - Расширение WidgetConfiguration для поддержки iOS 17
extension WidgetConfiguration {
    func disableContentMarginsIfNeeded() -> some WidgetConfiguration {
        #if compiler(>=5.9)
        if #available(iOS 17.0, *) {
            return self.contentMarginsDisabled()
        }
        #endif
        return self
    }
}

// MARK: - Поддержка контейнерного фона для iOS 17
extension View {
    @ViewBuilder
    func widgetBackground<S: ShapeStyle>(_ style: S) -> some View {
        if #available(iOS 17.0, *) {
            self.containerBackground(style, for: .widget)
        } else {
            self.background(style)
        }
    }
}

// MARK: - Расширение Color для работы с Hex в виджете
extension Color {
    init(hex: String) {
        let hex = hex.trimmingCharacters(in: CharacterSet.alphanumerics.inverted)
        var int: UInt64 = 0
        Scanner(string: hex).scanHexInt64(&int)
        let a, r, g, b: UInt64
        switch hex.count {
        case 3: // RGB
            (a, r, g, b) = (255, (int >> 8) * 17, (int >> 4 & 0xF) * 17, (int & 0xF) * 17)
        case 6: // RGB
            (a, r, g, b) = (255, int >> 16, int >> 8 & 0xFF, int & 0xFF)
        case 8: // ARGB
            (a, r, g, b) = (int >> 24, int >> 16 & 0xFF, int >> 8 & 0xFF, int & 0xFF)
        default:
            (a, r, g, b) = (255, 0, 0, 0)
        }
        self.init(
            .sRGB,
            red: Double(r) / 255,
            green: Double(g) / 255,
            blue: Double(b) / 255,
            opacity: Double(a) / 255
        )
    }
}
