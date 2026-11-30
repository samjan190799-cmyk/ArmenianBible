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
            .pearls: DisplayRepresentation(title: "🕊️ Short Pearls (Free)", subtitle: "Ultra-compact inspiring verses (up to 45 chars)"),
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
        case .pearls: return .pearls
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
            // `id` стиха живёт до перезапуска процесса, виджет его не узнает. Поэтому для «Следующий» достаточно сбросить
            // запись о текущей цитате: следующий график сам возьмёт следующую цитату по кругу, без повторов (QuoteRotation)
            if let v = smallVerse {
                defs.set(v.id.uuidString, forKey: "currentSmallVerseId")
                defs.removeObject(forKey: Provider.slotKey(for: .small))
            }
            if let v = mediumVerse {
                defs.set(v.id.uuidString, forKey: "currentMediumVerseId")
                defs.removeObject(forKey: Provider.slotKey(for: .medium))
            }
            if let v = largeVerse {
                defs.set(v.id.uuidString, forKey: "currentLargeVerseId")
                defs.removeObject(forKey: Provider.slotKey(for: .large))
            }
            if let v = lockVerse {
                writeCurrentLockScreenVerse(v, to: defs)
            }
        }

        return .result()
    }
}

/// Записывает стих экрана блокировки в ключи, которые читают и приложение, и виджет.
/// Армянский текст пишется во все три ключа: раньше «Следующий» обновлял только `…TextHy`, а виджет читал `…TextHyEchmiadzin`
/// от прошлого стиха, и армянский текст не совпадал с подписью.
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
        let defaults = AppGroupConstants.sharedDefaults
        
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy-MM-dd"
        let todayStr = formatter.string(from: Date())
        
        let currentStatus = defaults.bool(forKey: "prayer_completed_\(todayStr)")
        AppGroupConstants.syncToAll { defs in
            defs.set(!currentStatus, forKey: "prayer_completed_\(todayStr)")
        }
        
        return .result()
    }
}

// MARK: - Интерактивное намерение: Добавить / удалить из Избранного прямо из виджета
@available(iOS 17.0, *)
struct ToggleFavoriteWidgetIntent: AppIntent {
    static var title: LocalizedStringResource = "Toggle Favorite"
    static var description: LocalizedStringResource = "Adds or removes the current widget verse from favorites."
    
    init() {}
    
    func perform() async throws -> some IntentResult {
        let defaults = AppGroupConstants.sharedDefaults
        
        // 1. Получаем текущий ID стиха из виджета
        var currentVerseIdStr = defaults.string(forKey: "currentLockScreenVerseId")
        if currentVerseIdStr == nil {
            currentVerseIdStr = defaults.string(forKey: "currentMediumVerseId")
        }
        if currentVerseIdStr == nil {
            currentVerseIdStr = defaults.string(forKey: "currentSmallVerseId")
        }
        
        guard let idStr = currentVerseIdStr, let verseId = UUID(uuidString: idStr) else {
            return .result()
        }
        
        // 2. Находим сам стих в базе (разбито на под-выражения для компилятора Swift)
        var foundVerse: BibleVerse? = BibleVerse.database.first(where: { $0.id == verseId })
        if foundVerse == nil { foundVerse = BibleVerse.shortPearls.first(where: { $0.id == verseId }) }
        if foundVerse == nil { foundVerse = BibleVerse.shortNarekatsi.first(where: { $0.id == verseId }) }
        if foundVerse == nil { foundVerse = BibleVerse.shortPsalms.first(where: { $0.id == verseId }) }
        if foundVerse == nil { foundVerse = BibleVerse.shortWisdom.first(where: { $0.id == verseId }) }
        if foundVerse == nil { foundVerse = BibleVerse.shortLove.first(where: { $0.id == verseId }) }
        if foundVerse == nil { foundVerse = BibleVerse.shortFaith.first(where: { $0.id == verseId }) }
        guard let verse = foundVerse else {
            return .result()
        }
        
        // 3. Загружаем сохраненный список избранного
        var favorites: [FavoriteItem] = []
        if let savedData = defaults.data(forKey: "favorite_verses"),
           let decoded = try? JSONDecoder().decode([FavoriteItem].self, from: savedData) {
            favorites = decoded
        }
        
        // 4. Добавляем или удаляем
        if let index = favorites.firstIndex(where: { $0.id == verse.id }) {
            favorites.remove(at: index)
        } else {
            let newItem = FavoriteItem(
                id: verse.id,
                isDailyVerse: true,
                bookId: nil,
                chapter: nil,
                verseNumber: nil,
                textHy: verse.textHy,
                textRu: verse.textRu,
                textEn: verse.textEn,
                refHy: verse.refHy,
                refRu: verse.refRu,
                refEn: verse.refEn
            )
            favorites.insert(newItem, at: 0)
        }
        
        // 5. Сохраняем обратно во все App Group контейнеры
        if let encoded = try? JSONEncoder().encode(favorites) {
            AppGroupConstants.syncToAll { defs in
                defs.set(encoded, forKey: "favorite_verses")
            }
        }
        
        return .result()
    }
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
        let fallback = database.first ?? BibleVerse.shortPearls[0]

        let minutesStep = max(1, interval.minutes)
        let stepSeconds = TimeInterval(minutesStep * 60)
        let totalEntries = max(1, min(12, 1440 / minutesStep))

        // Цитаты по записям графика: по кругу и без повторов (QuoteRotation), первая идёт сейчас
        let schedule = scheduledQuotes(
            pool: database,
            fallback: fallback,
            family: family,
            lang: lang,
            widgetSize: widgetSize,
            count: totalEntries,
            stepSeconds: stepSeconds,
            now: now
        )

        var entries: [BibleWidgetEntry] = []
        for (index, verse) in schedule.verses.enumerated() {
            // Первая запись показывается сразу. Остальные сменяют друг друга каждые `stepSeconds`, считая от конца первой
            let entryDate = index == 0 ? now : schedule.start.addingTimeInterval(TimeInterval(index) * stepSeconds)
            entries.append(BibleWidgetEntry(
                date: entryDate,
                verse: verse,
                configuration: configuration,
                language: lang,
                visualStyle: style,
                styleTimestamp: getSharedStyleTimestamp()
            ))
        }

        // Новый график нужен, когда последняя запись отстоит свой шаг. Раньше он просился ровно на время второй записи и каждый раз
        // начинал заново с одного и того же сохранённого стиха, поэтому смена цитат почти не доходила до экрана.
        // `.atEnd` не годится: при редкой смене в графике одна запись, и перезагрузка запросилась бы тут же, в цикле
        let reloadDate = schedule.start.addingTimeInterval(TimeInterval(schedule.verses.count) * stepSeconds)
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

    /// Тот же стих в подборке виджета: по английской подписи и английскому тексту (армянский приложение могло подставить из базы).
    /// Стих экрана блокировки, записанный в общие настройки, берётся только из подборки: так на виджет не попадает
    /// цитата из прежней версии или длиннее, чем он вмещает.
    private static func matching(_ verse: BibleVerse, in pool: [BibleVerse]) -> BibleVerse? {
        pool.first { $0.refEn == verse.refEn && $0.textEn == verse.textEn }
    }

    private func getSharedVerse(for configuration: ConfigurationAppIntent, family: WidgetFamily? = nil, widgetSize: CGSize? = nil) -> BibleVerse {
        let lang = configuration.language.appLanguage ?? getSharedLanguage()
        let database = getFilteredDatabase(for: configuration.category.textCategory, configuration: configuration, family: family, lang: lang, widgetSize: widgetSize)
        let fallback = database.first ?? BibleVerse.shortPearls[0]
        let defaults = AppGroupConstants.sharedDefaults
        let tier = family.flatMap { QuoteTier(family: $0) }
        let isLockScreen = (tier == .lockScreen)

        let key: String
        switch tier {
        case .lockScreen?: key = "currentLockScreenVerseId"
        case .small?: key = "currentSmallVerseId"
        case .medium?: key = "currentMediumVerseId"
        case .large?: key = "currentLargeVerseId"
        case nil: key = "currentVerseId"
        }

        // Сохранённый стих этого размера: берём, только если он есть в подборке (а она уже отобрана по длине)
        let idStr = defaults.string(forKey: key) ?? (isLockScreen ? nil : defaults.string(forKey: "currentVerseId"))
        if let idStr, let uuid = UUID(uuidString: idStr), let found = database.first(where: { $0.id == uuid }) {
            return found
        }

        // Экран блокировки: стих, записанный приложением или кнопкой «Следующий», только если он есть в подборке виджета
        if isLockScreen {
            if let external = externalLockVerse(), let known = Self.matching(external, in: database) {
                return known
            }
            return database.randomElement() ?? fallback
        }

        // Стих приложения (в том числе от ИИ или из SQLite): берём, только если он подходит по длине для этого размера.
        // Стих из основного приложения в малый виджет не попадает.
        if let tier, let textHy = defaults.string(forKey: "currentVerseTextHy"), !textHy.isEmpty {
            let custom = BibleVerse(
                id: idStr.flatMap { UUID(uuidString: $0) } ?? UUID(),
                textHy: defaults.string(forKey: "currentVerseTextHyEchmiadzin") ?? textHy,
                textHyArarat: defaults.string(forKey: "currentVerseTextHyArarat") ?? "",
                textRu: defaults.string(forKey: "currentVerseTextRu") ?? "",
                textEn: defaults.string(forKey: "currentVerseTextEn") ?? "",
                refHy: defaults.string(forKey: "currentVerseRefHy") ?? "",
                refRu: defaults.string(forKey: "currentVerseRefRu") ?? "",
                refEn: defaults.string(forKey: "currentVerseRefEn") ?? ""
            )
            if tier.limit.contains(custom.text(for: lang).count) {
                return custom
            }
        }

        return database.randomElement() ?? fallback
    }

    // MARK: Смена цитат

    /// Цитата, которая сейчас на виджете: с какого момента она идёт и для какой подборки выбрана
    private struct QuoteSlot: Codable {
        var verse: BibleVerse
        var since: Double
        var signature: String
    }

    static func slotKey(for tier: QuoteTier) -> String { "quoteSlot_\(tier.storageScope)" }
    static func historyKey(for tier: QuoteTier) -> String { "quoteHistory_\(tier.storageScope)" }

    private func loadSlot(for tier: QuoteTier, from defaults: UserDefaults) -> QuoteSlot? {
        guard let data = defaults.data(forKey: Self.slotKey(for: tier)) else { return nil }
        return try? JSONDecoder().decode(QuoteSlot.self, from: data)
    }

    /// Стих экрана блокировки, который записало приложение или кнопка «Следующий»: он лежит в общих настройках текстом
    private func externalLockVerse() -> BibleVerse? {
        let defaults = AppGroupConstants.sharedDefaults
        guard let textHy = defaults.string(forKey: "currentLockScreenTextHy"), !textHy.isEmpty else { return nil }
        return BibleVerse(
            id: defaults.string(forKey: "currentLockScreenVerseId").flatMap { UUID(uuidString: $0) } ?? UUID(),
            textHy: defaults.string(forKey: "currentLockScreenTextHyEchmiadzin") ?? textHy,
            textHyArarat: defaults.string(forKey: "currentLockScreenTextHyArarat") ?? "",
            textRu: defaults.string(forKey: "currentLockScreenTextRu") ?? "",
            textEn: defaults.string(forKey: "currentLockScreenTextEn") ?? "",
            refHy: defaults.string(forKey: "currentLockScreenRefHy") ?? "",
            refRu: defaults.string(forKey: "currentLockScreenRefRu") ?? "",
            refEn: defaults.string(forKey: "currentLockScreenRefEn") ?? ""
        )
    }

    /// Цитаты для записей графика по порядку смены (`QuoteRotation`) и время, с которого идёт первая из них.
    ///
    /// Цитата стоит на виджете один шаг (`stepSeconds`) и меняется на следующую по кругу: пока не показаны все цитаты подборки,
    /// ни одна не повторяется. Что показано и с какого момента, лежит в общих настройках: виджет запускается заново на каждый
    /// график, и по `id` стих не узнать (он новый в каждом запуске), поэтому всё держится на `rotationKey`.
    private func scheduledQuotes(
        pool: [BibleVerse],
        fallback: BibleVerse,
        family: WidgetFamily,
        lang: AppLanguage,
        widgetSize: CGSize,
        count: Int,
        stepSeconds: TimeInterval,
        now: Date
    ) -> (verses: [BibleVerse], start: Date) {
        guard let tier = QuoteTier(family: family), !pool.isEmpty else {
            return ((0..<count).map { _ in pool.randomElement() ?? fallback }, now)
        }
        let defaults = AppGroupConstants.sharedDefaults
        // Подпись подборки: сменили категорию, язык или состав (избранное), и сохранённая цитата уже не из неё
        let signature = QuoteKey.make(tier.storageScope, lang.rawValue, String(pool.count), pool.first?.rotationKey ?? "")

        // 1. Что стоит сейчас
        var current: BibleVerse?
        var start = now
        if let slot = loadSlot(for: tier, from: defaults), slot.signature == signature {
            current = slot.verse
            start = min(Date(timeIntervalSince1970: slot.since), now)
        }
        // 2. Цитату мог поставить не виджет, а человек кнопкой «Следующий» или приложение: тогда она стоит с этого момента
        if tier == .lockScreen, let external = externalLockVerse(), let known = Self.matching(external, in: pool),
           known.rotationKey != current?.rotationKey {
            current = known
            start = now
        }
        // 3. Цитата стоит свой шаг. Просроченную и не подходящую по длине или месту заменяем
        if let verse = current {
            let isFresh = now.timeIntervalSince(start) < stepSeconds
            let isSuitable = tier.limit.contains(verse.text(for: lang).count)
                && fitsWidget(verse, family: family, lang: lang, widgetSize: widgetSize)
            if !isFresh || !isSuitable {
                current = nil
                start = now
            }
        }

        // 4. Порядок показа: по кругу, без повторов
        let history = defaults.stringArray(forKey: Self.historyKey(for: tier)) ?? []
        var generator = SystemRandomNumberGenerator()
        let byKey = Dictionary(pool.map { ($0.rotationKey, $0) }, uniquingKeysWith: { first, _ in first })
        let plan = QuoteRotation.plan(
            pool: pool.map { $0.rotationKey },
            history: history,
            first: current?.rotationKey,
            count: count,
            using: &generator
        )
        var verses = plan.order.map { byKey[$0] ?? fallback }
        // Цитата от приложения может быть не из подборки: на первом месте показываем именно её
        if let current, !verses.isEmpty { verses[0] = current }
        guard let shownNow = verses.first else { return ([fallback], now) }

        // 5. Запоминаем, что показано и с какого момента. Для экрана блокировки заодно пишем стих в те ключи, которые читает приложение
        let slotData = try? JSONEncoder().encode(QuoteSlot(verse: shownNow, since: start.timeIntervalSince1970, signature: signature))
        let pickedHere = (current == nil)
        AppGroupConstants.syncToAll { defs in
            defs.set(plan.history, forKey: Self.historyKey(for: tier))
            if let slotData { defs.set(slotData, forKey: Self.slotKey(for: tier)) }
            if pickedHere, tier == .lockScreen { writeCurrentLockScreenVerse(shownNow, to: defs) }
        }
        return (verses, start)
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
        return list.contains { $0.refHy == entry.verse.refHy || $0.textHy == entry.verse.textHy }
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
                    Button(intent: ToggleFavoriteWidgetIntent()) {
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
