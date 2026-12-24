import SwiftUI
import WidgetKit
import Foundation
import UserNotifications
import LocalAuthentication

// MARK: - Менеджер стихов (Bible Manager)
class BibleManager: ObservableObject {
    static let shared = BibleManager()
    
    @Published var currentVerse: BibleVerse
    @Published var isGeneratingAI = false
    @Published var isGeneratingText: Bool = false
    @Published var updateInterval: UpdateInterval = .everyHour
    @Published var selectedCategory: TextCategory = .both
    @Published var activeProvider: AIProvider = .gemini
    @Published var appLanguage: AppLanguage = .armenian
    @Published var favoriteVerses: [FavoriteItem] = []
    @Published var appearanceMode: AppAppearanceMode = .dark
    @Published var accentTheme: AccentColorTheme = .cinnabar
    @Published var dailyNotificationsEnabled: Bool = false
    @Published var dailyNotificationTime: Date = Date()
    
    // Духовные уведомления нового поколения
    @Published var morningNotificationsEnabled: Bool = false
    /// Предложение утреннего стиха после первого осмысленного действия (избранное, прочитанная глава); окно в ContentView
    @Published var isShowingMorningVerseOffer: Bool = false
    @Published var morningNotificationTime: Date = Date()
    @Published var eveningNotificationsEnabled: Bool = false
    @Published var eveningNotificationTime: Date = Date()
    @Published var churchFeastsNotificationsEnabled: Bool = false
    @Published var readingPlanNotificationsEnabled: Bool = false
    @Published var readingPlanNotificationTime: Date = Date()
    @Published var widgetLanguage: WidgetLanguage = .followApp
    @Published var widgetVisualStyle: WidgetVisualStyle = .posterFrame
    @Published var verseSourceScope: VerseSourceScope = .allBible
    
    // Системные настройки и безопасность (Пункт 6)
    @Published var isHapticsEnabled: Bool = true
    @Published var isBiometricLockEnabled: Bool = false
    @Published var isAppUnlocked: Bool = true
    @Published var cachedStorageSize: String = "0 KB"
    
    // Переменные для полной Библии и Deep Link
    @Published var bibleFontSize: Double = 18.0
    @Published var activeTabSelection: Int = 0
    @Published var selectedReaderSection: Int = 0 // 0: Библия, 1: Нарекаци
    @Published var quizBestScore: Int = 0
    @Published var highlightedVerses: [String: String] = [:]
    @Published var annotations: [String: VerseAnnotation] = [:]
    @Published var isPrayerCompletedToday: Bool = false
    @Published var armenianEdition: ArmenianBibleEdition = .ararat
    
    // Глубокие ссылки для чтения Библии
    @Published var deepLinkBookId: Int? = nil
    @Published var deepLinkChapter: Int? = nil
    @Published var deepLinkVerse: Int? = nil
    /// Прочитанные главы по книгам (для экранов; источник правды — readingProgress)
    @Published var readChaptersByBook: [Int: Set<Int>] = [:]
    /// Единая модель прогресса чтения: прочитанные главы и место остановки по каждой книге
    var readingProgress = ReadingProgress()
    /// Глава, открытая сейчас у читателя. Не @Published: перерисовывать экраны по ней не нужно
    private(set) var activeReading: (bookId: Int, chapter: Int)? = nil
    /// Ожидание, после которого прочитанная глава питает Гранатовое древо
    private var readingDewTask: Task<Void, Never>?
    /// С тех пор как открыли книгу, хотя бы одну главу читали по-настоящему, а не листали
    private var hasReadForReal = false
    private var readerReviewTask: Task<Void, Never>?
    
    // MARK: - История чатов Духовного Помощника
    // Беседы хранит AIChatStore (файл на каждую беседу); здесь осталась только кнопка «Очистить всё» из настроек.
    func clearAIChat() {
        AIChatStore.shared.deleteAll()
    }

    /// Когда в последний раз просили открыть «Нарека» с другого экрана. Экран Библии при входе на вкладку возвращает
    /// каталог книг и сбрасывал раздел на «Библию», из-за чего баннер на главном и подпись цитаты открывали каталог.
    var narekOpenRequestedAt: Date? = nil

    /// Переход в «Нарек» ещё не дошёл до экрана (вход на вкладку вызывает сброс раздела один-два раза за долю секунды)
    var isNarekOpenPending: Bool {
        guard let requestedAt = narekOpenRequestedAt else { return false }
        return Date().timeIntervalSince(requestedAt) < 1.5
    }

    func openNarekatsi() {
        self.narekOpenRequestedAt = Date()
        self.selectedReaderSection = 1
        self.activeTabSelection = 3
    }
    
    func openBibleReader() {
        self.narekOpenRequestedAt = nil
        self.selectedReaderSection = 0
        self.activeTabSelection = 3
    }

    /// Открывает главу Библии, на стихе, если он задан. Главу и стих записываем раньше номера книги: читалка забирает
    /// все три поля в тот момент, когда приходит deepLinkBookId. Если номер книги записать первым, она возьмёт главу
    /// и стих прошлой ссылки.
    func openBibleReader(bookId: Int, chapter: Int, verse: Int?) {
        self.deepLinkChapter = chapter
        self.deepLinkVerse = verse
        self.deepLinkBookId = bookId
        openBibleReader()
    }
    
    // Идентификатор App Group для совместного доступа к данным между приложением и виджетом
    let appGroupSuiteName = AppGroupConstants.activeSuiteName
    
    let textKey = "currentVerseText"
    let referenceKey = "currentVerseReference"
    let apiKeyStoreKey = "gemini_api_key_secure"
    let openaiApiKeyStoreKey = "openai_api_key_secure"
    let anthropicApiKeyStoreKey = "anthropic_api_key_secure"
    let updateIntervalKey = "widgetUpdateInterval"
    let categoryKey = "selectedCategory"
    let activeProviderKey = "active_ai_provider"
    let appLanguageKey = "app_language"
    let favoritesKey = "favorite_verses"
    let verseSourceScopeKey = "verse_source_scope"
    let appearanceModeKey = "app_appearance_mode"
    let accentThemeKey = "accent_theme"
    let notificationsEnabledKey = "daily_notifications_enabled"
    let notificationTimeKey = "daily_notification_time"
    let morningNotificationsEnabledKey = "morning_notifications_enabled"
    let morningNotificationTimeKey = "morning_notification_time"
    let eveningNotificationsEnabledKey = "evening_notifications_enabled"
    let eveningNotificationTimeKey = "evening_notification_time"
    let churchFeastsNotificationsEnabledKey = "church_feasts_notifications_enabled"
    let readingPlanNotificationsEnabledKey = "reading_plan_notifications_enabled"
    let readingPlanNotificationTimeKey = "reading_plan_notification_time"
    let hapticsEnabledKey = "haptics_enabled"
    let biometricLockEnabledKey = "biometric_lock_enabled"
    let aiTheologicalToneKey = "ai_theological_tone"
    let quizDefaultQuestionCountKey = "quiz_default_question_count"
    let quizTimerDurationKey = "quiz_timer_duration"
    let quizSoundEffectsEnabledKey = "quiz_sound_effects_enabled"
    let lockScreenCategoryKey = "lock_screen_category"
    let mediumWidgetCategoryKey = "medium_widget_category"
    let largeWidgetCategoryKey = "large_widget_category"
    let widgetVisualStyleKey = "widget_visual_style"
    let lockScreenFontDesignKey = "lock_screen_font_design"
    
    @Published var aiTheologicalTone: AITheologicalTone = .patristic
    @Published var quizDefaultQuestionCount: Int = 10
    @Published var quizTimerDuration: Int = 0
    @Published var quizSoundEffectsEnabled: Bool = true
    @Published var lockScreenCategory: LockScreenCategory = .pearls
    @Published var lockScreenFontDesign: LockScreenFontDesign = .serif
    @Published var mediumWidgetCategory: HomeWidgetCategory = .all
    @Published var largeWidgetCategory: HomeWidgetCategory = .all
    
    var sharedDefaults: UserDefaults? {
        AppGroupConstants.sharedDefaults
    }
    
    // Свойство для получения и сохранения API-ключа Gemini
    var geminiApiKey: String {
        get {
            UserDefaults.standard.string(forKey: apiKeyStoreKey) ?? ""
        }
        set {
            UserDefaults.standard.set(newValue, forKey: apiKeyStoreKey)
            objectWillChange.send()
        }
    }
    
    // Свойство для получения и сохранения API-ключа OpenAI (ChatGPT)
    var openaiApiKey: String {
        get {
            UserDefaults.standard.string(forKey: openaiApiKeyStoreKey) ?? ""
        }
        set {
            UserDefaults.standard.set(newValue, forKey: openaiApiKeyStoreKey)
            objectWillChange.send()
        }
    }
    
    // Свойство для получения и сохранения API-ключа Anthropic (Claude)
    var anthropicApiKey: String {
        get {
            UserDefaults.standard.string(forKey: anthropicApiKeyStoreKey) ?? ""
        }
        set {
            UserDefaults.standard.set(newValue, forKey: anthropicApiKeyStoreKey)
            objectWillChange.send()
        }
    }
    
    private init() {
        // Подключаем провайдер поиска текстов стихов из базы данных SQLite
        BibleVerse.textLookupProvider = { ref in
            BibleDatabase.shared.lookupVerseTexts(referenceHy: ref)
        }
        
        // Попытка загрузить сохраненный стих из общей памяти App Group
        if let defaults = UserDefaults(suiteName: appGroupSuiteName) {
            if let savedIdString = defaults.string(forKey: "currentVerseId"),
               let savedId = UUID(uuidString: savedIdString),
               let foundVerse = BibleVerse.database.first(where: { $0.id == savedId }) {
                self.currentVerse = foundVerse
            } else if let savedText = defaults.string(forKey: textKey),
                      let savedRef = defaults.string(forKey: referenceKey) {
                if let foundVerse = BibleVerse.database.first(where: {
                    $0.textHy == savedText || $0.textRu == savedText || $0.textEn == savedText
                }) {
                    self.currentVerse = foundVerse
                } else {
                    self.currentVerse = BibleVerse(text: savedText, reference: savedRef)
                }
            } else {
                let defaultVerse = BibleVerse.database[0]
                self.currentVerse = defaultVerse
                defaults.set(defaultVerse.id.uuidString, forKey: "currentVerseId")
                defaults.set(defaultVerse.text, forKey: textKey)
                defaults.set(defaultVerse.reference, forKey: referenceKey)
            }
        } else {
            self.currentVerse = BibleVerse.database[0]
        }
        
        // Загрузка интервала обновления
        if let defaults = sharedDefaults,
           let savedIntervalRaw = defaults.string(forKey: updateIntervalKey),
           let savedInterval = UpdateInterval(rawValue: savedIntervalRaw) {
            self.updateInterval = savedInterval
        } else {
            self.updateInterval = .everyHour
        }
        
        // Загрузка категории отображаемого текста
        if let defaults = sharedDefaults,
           let savedCategoryRaw = defaults.string(forKey: categoryKey),
           let savedCategory = TextCategory(rawValue: savedCategoryRaw) {
            self.selectedCategory = savedCategory
        } else {
            self.selectedCategory = .both
        }
        
        // Загрузка активного провайдера ИИ
        if let defaults = sharedDefaults,
           let savedProviderRaw = defaults.string(forKey: activeProviderKey),
           let savedProvider = AIProvider(rawValue: savedProviderRaw) {
            self.activeProvider = savedProvider
        } else {
            self.activeProvider = .gemini
        }
        
        // Загрузка языка приложения
        if let defaults = sharedDefaults {
            if let savedLanguageRaw = defaults.string(forKey: appLanguageKey),
               let savedLanguage = AppLanguage(rawValue: savedLanguageRaw) {
                self.appLanguage = savedLanguage
            } else {
                // Первый запуск: язык берём у телефона и просим показать знакомство (OnboardingView).
                // Язык записывается сразу, поэтому у уже установленных приложений знакомства не будет
                let detected = AppLanguage.fromSystemSettings
                self.appLanguage = detected
                AppGroupConstants.syncToAll { defs in
                    defs.set(detected.rawValue, forKey: appLanguageKey)
                }
                UserDefaults.standard.set(true, forKey: OnboardingState.pendingKey)
            }
        } else {
            self.appLanguage = AppLanguage.fromSystemSettings
        }
        // Язык из аргумента запуска (-luys_debug_language russian): для скриншотов в CI, на устройствах не используется
        if let override = UserDefaults.standard.string(forKey: "luys_debug_language"),
           let debugLanguage = AppLanguage(rawValue: override) {
            self.appLanguage = debugLanguage
            // BibleVerse.text и список книг читают язык из общих настроек: для кадров записываем его и туда
            AppGroupConstants.syncToAll { defs in
                defs.set(debugLanguage.rawValue, forKey: appLanguageKey)
            }
        }
        
        // Загрузка Избранного
        if let defaults = sharedDefaults,
           let savedFavoritesData = defaults.data(forKey: favoritesKey) {
            if let decoded = try? JSONDecoder().decode([FavoriteItem].self, from: savedFavoritesData) {
                self.favoriteVerses = decoded
            } else if let decodedOld = try? JSONDecoder().decode([BibleVerse].self, from: savedFavoritesData) {
                // Конвертируем старый формат в новый
                self.favoriteVerses = decodedOld.map { verse in
                    FavoriteItem(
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
                }
            }
        }
        
        // Загрузка размера шрифта Библии
        if let defaults = sharedDefaults {
            let savedFontSize = defaults.double(forKey: "bible_font_size")
            self.bibleFontSize = savedFontSize > 0 ? savedFontSize : 18.0
        } else {
            self.bibleFontSize = 18.0
        }
        
        // Загрузка рекорда викторины и цветных маркеров
        if let defaults = sharedDefaults {
            self.quizBestScore = defaults.integer(forKey: "quiz_best_score")
            if let savedHighlights = defaults.dictionary(forKey: "highlighted_verses_map") as? [String: String] {
                self.highlightedVerses = savedHighlights
            }
            if let savedAnnotationsData = defaults.data(forKey: "verse_annotations_map"),
               let decoded = try? JSONDecoder().decode([String: VerseAnnotation].self, from: savedAnnotationsData) {
                self.annotations = decoded
            }
            let savedEdRaw = defaults.string(forKey: "armenian_bible_edition") ?? UserDefaults.standard.string(forKey: "armenian_bible_edition")
            if let savedEdRaw,
               let ed = ArmenianBibleEdition(rawValue: savedEdRaw) {
                self.armenianEdition = ed
            }
            if let savedScopeRaw = defaults.string(forKey: verseSourceScopeKey),
               let savedScope = VerseSourceScope(rawValue: savedScopeRaw) {
                self.verseSourceScope = savedScope
            } else {
                self.verseSourceScope = .allBible
            }
        }
        
        // Проверка статуса молитвы дня
        checkPrayerCompletionStatus()
        
        // Загрузка темы оформления (System / Light / Dark)
        if let defaults = sharedDefaults,
           let savedModeRaw = defaults.string(forKey: appearanceModeKey),
           let savedMode = AppAppearanceMode(rawValue: savedModeRaw) {
            self.appearanceMode = savedMode
        } else {
            // Тема по умолчанию — тёмная («Sacred Dark»). Светлая остаётся в настройках:
            // кто выбрал её сам, у того выбор сохранён и не меняется.
            self.appearanceMode = .dark
        }
        #if DEBUG || targetEnvironment(simulator)
        // Тема из аргумента запуска (-luys_debug_appearance light): для снимков в CI, выбор не сохраняется
        if let raw = UserDefaults.standard.string(forKey: "luys_debug_appearance"),
           let debugMode = AppAppearanceMode(rawValue: raw) {
            self.appearanceMode = debugMode
        }
        #endif

        // Загрузка Цветовой темы
        if let defaults = sharedDefaults,
           let savedThemeRaw = defaults.string(forKey: accentThemeKey),
           let savedTheme = AccentColorTheme(rawValue: savedThemeRaw) {
            self.accentTheme = savedTheme
        } else {
            self.accentTheme = .cinnabar
        }
        
        // Загрузка визуального стиля виджетов и StandBy (отказоустойчивый опрос всех хранилищ)
        self.widgetVisualStyle = AppGroupConstants.sharedVisualStyle()
        
        // Загрузка шрифта виджета Lock Screen
        self.lockScreenFontDesign = AppGroupConstants.sharedLockScreenFontDesign()
        
        // Загрузка Уведомлений
        let notifDefaults = sharedDefaults ?? UserDefaults.standard
        let hasMorningKey = notifDefaults.object(forKey: morningNotificationsEnabledKey) != nil
        if hasMorningKey {
            self.morningNotificationsEnabled = notifDefaults.bool(forKey: morningNotificationsEnabledKey)
        } else {
            self.morningNotificationsEnabled = notifDefaults.bool(forKey: notificationsEnabledKey)
        }
        
        if let savedMorning = notifDefaults.object(forKey: morningNotificationTimeKey) as? Date {
            self.morningNotificationTime = savedMorning
        } else if let savedLegacy = notifDefaults.object(forKey: notificationTimeKey) as? Date {
            self.morningNotificationTime = savedLegacy
        } else {
            var comp = DateComponents()
            comp.hour = 8
            comp.minute = 30
            self.morningNotificationTime = Calendar.current.date(from: comp) ?? Date()
        }
        
        self.dailyNotificationsEnabled = self.morningNotificationsEnabled
        self.dailyNotificationTime = self.morningNotificationTime
        
        self.eveningNotificationsEnabled = notifDefaults.bool(forKey: eveningNotificationsEnabledKey)
        if let savedEvening = notifDefaults.object(forKey: eveningNotificationTimeKey) as? Date {
            self.eveningNotificationTime = savedEvening
        } else {
            var comp = DateComponents()
            comp.hour = 21
            comp.minute = 30
            self.eveningNotificationTime = Calendar.current.date(from: comp) ?? Date()
        }
        
        self.churchFeastsNotificationsEnabled = notifDefaults.bool(forKey: churchFeastsNotificationsEnabledKey)
        
        self.readingPlanNotificationsEnabled = notifDefaults.bool(forKey: readingPlanNotificationsEnabledKey)
        if let savedPlanTime = notifDefaults.object(forKey: readingPlanNotificationTimeKey) as? Date {
            self.readingPlanNotificationTime = savedPlanTime
        } else {
            var comp = DateComponents()
            comp.hour = 20
            comp.minute = 30
            self.readingPlanNotificationTime = Calendar.current.date(from: comp) ?? Date()
        }
        
        // Загрузка тактильного отклика и биометрии
        if notifDefaults.object(forKey: hapticsEnabledKey) != nil {
            self.isHapticsEnabled = notifDefaults.bool(forKey: hapticsEnabledKey)
        } else {
            self.isHapticsEnabled = true
        }
        
        self.isBiometricLockEnabled = notifDefaults.bool(forKey: biometricLockEnabledKey)
        self.isAppUnlocked = !self.isBiometricLockEnabled
        self.cachedStorageSize = calculateCacheSize()
        
        // Загрузка тона ИИ
        if let savedToneRaw = notifDefaults.string(forKey: aiTheologicalToneKey),
           let savedTone = AITheologicalTone(rawValue: savedToneRaw) {
            self.aiTheologicalTone = savedTone
        } else {
            self.aiTheologicalTone = .patristic
        }
        
        // Загрузка настроек викторины
        let savedQuizCount = notifDefaults.integer(forKey: quizDefaultQuestionCountKey)
        self.quizDefaultQuestionCount = savedQuizCount > 0 ? savedQuizCount : 10
        self.quizTimerDuration = notifDefaults.integer(forKey: quizTimerDurationKey)
        if notifDefaults.object(forKey: quizSoundEffectsEnabledKey) != nil {
            self.quizSoundEffectsEnabled = notifDefaults.bool(forKey: quizSoundEffectsEnabledKey)
        } else {
            self.quizSoundEffectsEnabled = true
        }
        
        // Загрузка языка виджета
        if let defaults = sharedDefaults,
           let savedWidgetLangRaw = defaults.string(forKey: "widget_language"),
           let savedWidgetLang = WidgetLanguage(rawValue: savedWidgetLangRaw) {
            self.widgetLanguage = savedWidgetLang
        } else {
            self.widgetLanguage = .followApp
        }
        
        // Загрузка категории для экрана блокировки
        if let defaults = sharedDefaults,
           let savedLockCatRaw = defaults.string(forKey: lockScreenCategoryKey),
           let savedLockCat = LockScreenCategory(rawValue: savedLockCatRaw) {
            self.lockScreenCategory = savedLockCat
        } else {
            self.lockScreenCategory = .pearls
        }
        
        // Загрузка категорий для среднего и большого виджетов
        if let defaults = sharedDefaults {
            if let savedMedRaw = defaults.string(forKey: mediumWidgetCategoryKey),
               let savedMed = HomeWidgetCategory(rawValue: savedMedRaw) {
                self.mediumWidgetCategory = savedMed
            } else {
                self.mediumWidgetCategory = .all
            }
            if let savedLargeRaw = defaults.string(forKey: largeWidgetCategoryKey),
               let savedLarge = HomeWidgetCategory(rawValue: savedLargeRaw) {
                self.largeWidgetCategory = savedLarge
            } else {
                self.largeWidgetCategory = .all
            }
        }
        
        // Прогресс чтения: прочитанные главы и место остановки (при первом запуске новой версии собирается из старых значений)
        loadReadingProgress()

        if let defaults = sharedDefaults {
            // Гарантируем первоначальную инициализацию короткого стиха для экрана блокировки, если еще не настроен
            if defaults.string(forKey: "currentLockScreenVerseId") == nil {
                syncLockScreenWidget()
            }
        }
        
        // Гарантируем, что текущий стих дня полностью обогащен обоими армянскими переводами из базы SQLite
        self.currentVerse = BibleDatabase.shared.enrichVerse(self.currentVerse)
    }
    
    // MARK: - Прогресс чтения Библии (обёртка над ReadingProgress)

    /// Главу открыли (или читатель перелистнул на неё): отмечаем прочитанной и запускаем ожидание для древа.
    /// Место остановки здесь НЕ пишется: оно пишется только когда человек реально читает (прокрутил, сам сменил главу,
    /// остался на главе), иначе случайное открытие главы 1 затирало настоящее место.
    func saveLastReadLocation(bookId: Int, chapter: Int) {
        activeReading = (bookId, chapter)
        trackChapterOpenedOncePerDay()
        markChapterAsRead(bookId: bookId, chapter: chapter)
        scheduleTreeDewForReading(bookId: bookId, chapter: chapter)
    }

    /// Первая за день открытая глава: статистике нужно отличать «зашёл во вкладку Библии» от «открыл текст». Книга и глава не передаются.
    private func trackChapterOpenedOncePerDay() {
        let key = "reading_open_tracked_at"
        if let last = UserDefaults.standard.object(forKey: key) as? Date, Calendar.current.isDateInToday(last) { return }
        UserDefaults.standard.set(Date(), forKey: key)
        Funnel.track("feature_used", ["feature": "chapter_open"])
    }

    /// Глава питает древо, когда её читают хотя бы 20 секунд: простое пролистывание глав не считается
    private func scheduleTreeDewForReading(bookId: Int, chapter: Int) {
        readingDewTask?.cancel()
        // Человек снова читает: с просьбой об оценке не мешаем
        readerReviewTask?.cancel()
        readingDewTask = Task { @MainActor in
            try? await Task.sleep(nanoseconds: 20_000_000_000)
            guard !Task.isCancelled else { return }
            self.hasReadForReal = true
            PomegranateTreeManager.shared.record(.chapter(book: bookId, chapter: chapter))
            self.offerMorningVerseIfNeeded(after: "chapter")
        }
    }

    /// Человек ушёл с экрана чтения раньше, чем прошло время: глава древу не засчитывается
    func cancelReadingDew() {
        readingDewTask?.cancel()
    }

    /// Человек закрыл книгу после настоящего чтения. Того, кто читает уже не первый день, просим оценить приложение:
    /// никогда посреди чтения и не поверх других окон
    func offerReviewAfterReading() {
        guard hasReadForReal else { return }
        hasReadForReal = false
        readerReviewTask?.cancel()
        readerReviewTask = Task { @MainActor in
            // Сначала страница уходит, и человек видит список книг
            try? await Task.sleep(nanoseconds: 1_200_000_000)
            guard !Task.isCancelled,
                  UIApplication.shared.applicationState == .active,
                  self.activeTabSelection == 3,
                  !self.isShowingMorningVerseOffer,
                  !self.isBiometricLockEnabled || self.isAppUnlocked,
                  !WinterNoteWindow.shared.isShown,
                  !AppUpdateManager.shared.isForceUpdateRequired,
                  let top = NotificationRouter.topViewController(),
                  top.presentingViewController == nil else { return }
            let habit = self.readingHabit
            ReviewManager.shared.askReader(days: habit.days, chapters: habit.chapters)
        }
    }

    /// Сколько разных дней человек читал и сколько глав прочёл
    private var readingHabit: (days: Int, chapters: Int) {
        let calendar = Calendar.current
        var days = Set<Date>()
        var chapters = 0
        for book in readingProgress.books.values {
            chapters += book.read.count
            for stamp in book.read.values where stamp > 0 {
                days.insert(calendar.startOfDay(for: Date(timeIntervalSince1970: stamp)))
            }
        }
        return (days: days.count, chapters: chapters)
    }

    // MARK: Прочитанные главы
    func markChapterAsRead(bookId: Int, chapter: Int) {
        if readingProgress.markRead(bookId: bookId, chapter: chapter, now: Date().timeIntervalSince1970) {
            readChaptersByBook[bookId] = readingProgress.readChapters(bookId: bookId)
            persistReadingProgress()
        }
    }

    func isChapterRead(bookId: Int, chapter: Int) -> Bool {
        return readChaptersByBook[bookId]?.contains(chapter) ?? false
    }

    func toggleChapterRead(bookId: Int, chapter: Int) {
        readingProgress.toggleRead(bookId: bookId, chapter: chapter, now: Date().timeIntervalSince1970)
        readChaptersByBook[bookId] = readingProgress.readChapters(bookId: bookId)
        persistReadingProgress()
    }

    func getBookProgress(bookId: Int, totalChapters: Int) -> (readCount: Int, percent: Double) {
        let count = readChaptersByBook[bookId]?.count ?? 0
        let percent = totalChapters > 0 ? min(1.0, Double(count) / Double(totalChapters)) : 0.0
        return (count, percent)
    }

    // MARK: Место остановки
    /// Глава, на которой остановились в книге (нет сохранённого места: наибольшая прочитанная, иначе первая)
    func getBookLastReadChapter(bookId: Int) -> Int {
        return readingProgress.resumePoint(bookId: bookId).chapter
    }

    /// Стих остановки в книге; nil — глава с начала
    func getBookLastReadVerse(bookId: Int) -> Int? {
        return readingProgress.resumePoint(bookId: bookId).verse
    }

    /// Записывает место остановки (nil вместо стиха — глава с начала). Без изменений ничего не пишет.
    func saveBookLastReadVerse(bookId: Int, chapter: Int, verse: Int?) {
        if readingProgress.setPosition(bookId: bookId, chapter: chapter, verse: verse, now: Date().timeIntervalSince1970) {
            persistReadingProgress()
        }
    }

    /// Прокрутка внутри главы: пишем, только если эта глава сейчас открыта у читателя
    /// (страницы соседних глав подгружаются заранее и к чтению отношения не имеют)
    func recordReadingScroll(bookId: Int, chapter: Int, verse: Int?) {
        guard let active = activeReading, active.bookId == bookId, active.chapter == chapter else { return }
        saveBookLastReadVerse(bookId: bookId, chapter: chapter, verse: verse)
    }

    /// Читатель сам перелистнул или выбрал главу: место остановки — её начало
    func recordChapterChange(bookId: Int, chapter: Int) {
        saveBookLastReadVerse(bookId: bookId, chapter: chapter, verse: nil)
    }

    /// Читатель пробыл на главе заметное время. Если место остановки уже на этой главе, оно не меняется
    /// (сохранённый стих остаётся); иначе глава становится местом остановки (стих — из ссылки, если открывали по ссылке).
    func recordChapterDwell(bookId: Int, chapter: Int, verse: Int?) {
        guard readingProgress.position(bookId: bookId)?.chapter != chapter else { return }
        saveBookLastReadVerse(bookId: bookId, chapter: chapter, verse: verse)
    }

    /// Последняя книга и глава, которые читали (для виджетов и ссылок «продолжить», если появятся)
    var lastReadBookId: Int? { readingProgress.lastLocation?.bookId }
    var lastReadChapter: Int? { readingProgress.lastLocation?.chapter }

    // MARK: Хранение
    private func persistReadingProgress() {
        let snapshot = readingProgress
        AppGroupConstants.syncToAll { defaults in
            ReadingProgressStore.save(snapshot, to: defaults)
        }
    }

    /// Подхватывает прогресс при запуске (при первом запуске новой версии собирает его из старых значений)
    private func loadReadingProgress() {
        let shared = AppGroupConstants.sharedDefaults
        let progress = ReadingProgressStore.loadOrMigrate(
            primary: shared,
            extraSources: [UserDefaults.standard],
            persist: { migrated in
                AppGroupConstants.syncToAll { defaults in
                    ReadingProgressStore.save(migrated, to: defaults)
                }
            }
        )
        readingProgress = progress
        readChaptersByBook = progress.allReadChapters()
    }

    /// Перечитывает прогресс из общего хранилища после того, как его обновила синхронизация iCloud
    func reloadReadingProgressFromStorage() {
        if let progress = ReadingProgressStore.load(from: AppGroupConstants.sharedDefaults) {
            readingProgress = progress
            readChaptersByBook = progress.allReadChapters()
        }
    }

    // MARK: - Сохранение активного провайдера ИИ
    func setActiveProvider(_ provider: AIProvider) {
        self.activeProvider = provider
        AppGroupConstants.syncToAll { defaults in
            defaults.set(provider.rawValue, forKey: activeProviderKey)
        }
        WidgetCenter.shared.reloadAllTimelines()
    }
    
    // MARK: - Сохранение языка приложения
    func setAppLanguage(_ language: AppLanguage) {
        self.appLanguage = language
        AppGroupConstants.syncToAll { defaults in
            defaults.set(language.rawValue, forKey: appLanguageKey)
        }
        WidgetCenter.shared.reloadTimelines(ofKind: "BibleWidget")
        WidgetCenter.shared.reloadAllTimelines()
    }
    
    // MARK: - Сохранение языка виджета
    func setWidgetLanguage(_ language: WidgetLanguage) {
        self.widgetLanguage = language
        AppGroupConstants.syncToAll { defaults in
            defaults.set(language.rawValue, forKey: "widget_language")
        }
        WidgetCenter.shared.reloadTimelines(ofKind: "BibleWidget")
        WidgetCenter.shared.reloadAllTimelines()
    }
    
    // MARK: - Сохранение категории для экрана блокировки
    func setLockScreenCategory(_ category: LockScreenCategory) {
        self.lockScreenCategory = category
        AppGroupConstants.syncToAll { defaults in
            defaults.set(category.rawValue, forKey: lockScreenCategoryKey)
        }
        syncLockScreenWidget()
    }
    
    // MARK: - Сохранение шрифта виджета экрана блокировки
    func setLockScreenFontDesign(_ design: LockScreenFontDesign) {
        self.lockScreenFontDesign = design
        AppGroupConstants.syncToAll { defaults in
            defaults.set(design.rawValue, forKey: lockScreenFontDesignKey)
        }
        WidgetCenter.shared.reloadAllTimelines()
    }
    
    // MARK: - Сохранение категории для среднего виджета (4x2)
    func setMediumWidgetCategory(_ category: HomeWidgetCategory) {
        self.mediumWidgetCategory = category
        AppGroupConstants.syncToAll { defaults in
            defaults.set(category.rawValue, forKey: mediumWidgetCategoryKey)
        }
        syncLockScreenWidget()
    }
    
    // MARK: - Сохранение категории для большого виджета (4x4)
    func setLargeWidgetCategory(_ category: HomeWidgetCategory) {
        self.largeWidgetCategory = category
        AppGroupConstants.syncToAll { defaults in
            defaults.set(category.rawValue, forKey: largeWidgetCategoryKey)
        }
        syncLockScreenWidget()
    }
    
    // MARK: - Сохранение армянского перевода Библии
    func setArmenianEdition(_ edition: ArmenianBibleEdition) {
        self.armenianEdition = edition
        
        // Синхронизируем ключ во всех хранилищах
        AppGroupConstants.syncToAll { defaults in
            defaults.set(edition.rawValue, forKey: "armenian_bible_edition")
        }
        
        // Обогащаем текущий стих актуальными текстами из базы данных SQLite
        self.currentVerse = BibleDatabase.shared.enrichVerse(self.currentVerse)
        
        AppGroupConstants.syncToAll { defaults in
            // Обновляем текст текущего стиха для виджетов под выбранный перевод
            defaults.set(currentVerse.text(for: .armenian), forKey: "currentVerseTextHy")
            defaults.set(currentVerse.textHy, forKey: "currentVerseTextHyEchmiadzin")
            defaults.set(currentVerse.textHyArarat, forKey: "currentVerseTextHyArarat")
            defaults.set(currentVerse.text, forKey: textKey)
        }
        
        syncLockScreenWidget()
        WidgetCenter.shared.reloadAllTimelines()
        objectWillChange.send()
    }
    
    // MARK: - Мгновенная синхронизация и случайные стихи для всех размеров виджетов
    func syncLockScreenWidget() {
        let isPremium = AppGroupConstants.sharedBool(forKey: "is_premium_active")
        let lang = sharedWidgetLanguage()

        // Длина цитаты по месту показа (QuoteTier): экран блокировки и малый виджет — короткие, средний — средние, большой — длинные
        func pick(_ tier: QuoteTier) -> BibleVerse? {
            BibleVerse.quotes(
                for: tier, lang: lang, isPremium: isPremium,
                lockCategory: lockScreenCategory,
                homeCategory: tier == .large ? largeWidgetCategory : mediumWidgetCategory
            ).randomElement()
        }

        let randomPearl = pick(.lockScreen) ?? BibleVerse.shortPearls.first
        let enrichedPearl = randomPearl.map { BibleDatabase.shared.enrichVerse($0) }
        let randomSmall = pick(.small) ?? BibleVerse.shortPearls.first
        let randomMed = pick(.medium)
        let randomLarge = pick(.large)

        AppGroupConstants.syncToAll { defaults in
            // 1. Экран блокировки (Lock Screen) - короткие фразы
            if let enrichedPearl {
                defaults.set(enrichedPearl.id.uuidString, forKey: "currentLockScreenVerseId")
                defaults.set(enrichedPearl.textHy, forKey: "currentLockScreenTextHy")
                defaults.set(enrichedPearl.textHy, forKey: "currentLockScreenTextHyEchmiadzin")
                defaults.set(enrichedPearl.textHyArarat, forKey: "currentLockScreenTextHyArarat")
                defaults.set(enrichedPearl.textRu, forKey: "currentLockScreenTextRu")
                defaults.set(enrichedPearl.textEn, forKey: "currentLockScreenTextEn")
                defaults.set(enrichedPearl.refHy, forKey: "currentLockScreenRefHy")
                defaults.set(enrichedPearl.refRu, forKey: "currentLockScreenRefRu")
                defaults.set(enrichedPearl.refEn, forKey: "currentLockScreenRefEn")
            }
            
            // 2. Малый виджет (System Small 2x2) - короткие стихи активной категории
            if let randomSmall {
                defaults.set(randomSmall.id.uuidString, forKey: "currentSmallVerseId")
            }
            
            // 3. Средний виджет (System Medium 4x2) - стихи средней длины с учетом mediumWidgetCategory
            if let randomMed {
                defaults.set(randomMed.id.uuidString, forKey: "currentMediumVerseId")
            }
            
            // 4. Большой виджет (System Large 4x4) - длинные отрывки с учетом largeWidgetCategory
            if let randomLarge {
                defaults.set(randomLarge.id.uuidString, forKey: "currentLargeVerseId")
            }
        }
        
        WidgetCenter.shared.reloadAllTimelines()
    }
    
    // MARK: - Принудительное обновление UI после смены языка/темы
    func forceRefreshUI() {
        objectWillChange.send()
    }
    
    // MARK: - Сохранение интервала обновления и перезапуск виджета
    func setUpdateInterval(_ interval: UpdateInterval) {
        self.updateInterval = interval
        AppGroupConstants.syncToAll { defaults in
            defaults.set(interval.rawValue, forKey: updateIntervalKey)
        }
        WidgetCenter.shared.reloadAllTimelines()
    }
    
    // MARK: - Сохранение категории контента и перезапуск виджета
    func setSelectedCategory(_ category: TextCategory) {
        self.selectedCategory = category
        AppGroupConstants.syncToAll { defaults in
            defaults.set(category.rawValue, forKey: categoryKey)
        }
        WidgetCenter.shared.reloadAllTimelines()
    }
    
    // MARK: - Получение отфильтрованной базы данных стихов/молитв (для виджета и PUSH)
    func getFilteredDatabase(for category: TextCategory) -> [BibleVerse] {
        switch category {
        case .verses:
            return BibleVerse.database.filter { !$0.isPrayer }
        case .prayers:
            // Целые молитвы (BibleVerseDatabase+Prayers.swift); куски для среднего виджета нужны только виджету
            return BibleVerse.prayers
        case .favorites:
            // Фильтруем элементы избранного, которые применимы к виджетам (isDailyVerse = true)
            let dailyFavorites = favoriteVerses.filter { $0.isDailyVerse }
            if dailyFavorites.isEmpty {
                return BibleVerse.database
            }
            return dailyFavorites.map { item in
                BibleVerse(
                    id: item.id,
                    textHy: item.textHy,
                    textRu: item.textRu,
                    textEn: item.textEn,
                    refHy: item.refHy,
                    refRu: item.refRu,
                    refEn: item.refEn,
                    isPrayer: false
                )
            }
        case .both:
            return BibleVerse.database + BibleVerse.prayers
        }
    }

    // MARK: - Управление Избранным
    func addToFavorites(_ verse: BibleVerse) {
        if !favoriteVerses.contains(where: { $0.textHy == verse.textHy || $0.textRu == verse.textRu }) {
            let favorite = FavoriteItem(
                id: verse.id,
                isDailyVerse: true,
                bookId: nil,
                chapter: nil,
                verseNumber: nil,
                textHy: verse.textHy,
                // Без этого в Избранном вместо текста, который человек сохранил, стоял бы другой перевод
                textHyArarat: verse.textHyArarat,
                textRu: verse.textRu,
                textEn: verse.textEn,
                refHy: verse.refHy,
                refRu: verse.refRu,
                refEn: verse.refEn,
                savedAt: Date()
            )
            favoriteVerses.append(favorite)
            saveFavorites()
            offerMorningVerseIfNeeded(after: "favorite")
        }
    }
    
    func addToFavorites(verseText: BibleVerseText, bookName: String) {
        if !favoriteVerses.contains(where: { $0.bookId == verseText.bookId && $0.chapter == verseText.chapter && $0.verseNumber == verseText.verseNumber }) {
            // Подпись на каждом языке своя: раньше во все три записывалось название на языке, который стоял в ту минуту
            let book = BibleDatabase.shared.getBook(id: verseText.bookId)
            let place = "\(verseText.chapter):\(verseText.verseNumber)"
            
            let favorite = FavoriteItem(
                id: UUID(),
                isDailyVerse: false,
                bookId: verseText.bookId,
                chapter: verseText.chapter,
                verseNumber: verseText.verseNumber,
                textHy: verseText.textHy,
                textHyArarat: verseText.textHyArarat,
                textRu: verseText.textRu,
                textEn: verseText.textEn,
                refHy: "\(book?.nameHy ?? bookName) \(place)",
                refRu: "\(book?.nameRu ?? bookName) \(place)",
                refEn: "\(book?.nameEn ?? bookName) \(place)",
                savedAt: Date()
            )
            favoriteVerses.append(favorite)
            saveFavorites()
            offerMorningVerseIfNeeded(after: "favorite")
        }
    }
    
    func removeFromFavorites(_ verse: BibleVerse) {
        favoriteVerses.removeAll(where: { $0.textHy == verse.textHy || $0.textRu == verse.textRu })
        saveFavorites()
    }
    
    func removeFromFavorites(verseText: BibleVerseText) {
        favoriteVerses.removeAll(where: { $0.bookId == verseText.bookId && $0.chapter == verseText.chapter && $0.verseNumber == verseText.verseNumber })
        saveFavorites()
    }
    
    func removeFromFavorites(id: UUID) {
        favoriteVerses.removeAll(where: { $0.id == id })
        saveFavorites()
    }
    
    /// Возвращает только что убранные стихи на прежние места
    func restoreFavorites(_ removed: [(offset: Int, element: FavoriteItem)]) {
        guard !removed.isEmpty else { return }
        for item in removed.sorted(by: { $0.offset < $1.offset })
        where !favoriteVerses.contains(where: { $0.id == item.element.id }) {
            favoriteVerses.insert(item.element, at: min(item.offset, favoriteVerses.count))
        }
        saveFavorites()
    }

    func isFavorite(_ verse: BibleVerse) -> Bool {
        favoriteVerses.contains(where: { $0.textHy == verse.textHy || $0.textRu == verse.textRu })
    }
    
    func isFavorite(verseText: BibleVerseText) -> Bool {
        favoriteVerses.contains(where: { $0.bookId == verseText.bookId && $0.chapter == verseText.chapter && $0.verseNumber == verseText.verseNumber })
    }
    
    /// Избранное могла изменить кнопка ♥ на большом виджете, пока приложение было в памяти. Перечитываем общий список,
    /// иначе экран показывал старый, а следующее сохранение из приложения стирало стих, добавленный с виджета
    func reloadFavoritesFromSharedStore() {
        guard let data = AppGroupConstants.sharedDefaults.data(forKey: favoritesKey),
              let items = try? JSONDecoder().decode([FavoriteItem].self, from: data),
              items != favoriteVerses else { return }
        favoriteVerses = items
    }

    private func saveFavorites() {
        if let encoded = try? JSONEncoder().encode(favoriteVerses) {
            AppGroupConstants.syncToAll { defaults in
                defaults.set(encoded, forKey: favoritesKey)
            }
            WidgetCenter.shared.reloadAllTimelines()
        }
    }
    
    // MARK: - Управление шрифтом Библии
    func setBibleFontSize(_ size: Double) {
        self.bibleFontSize = size
        AppGroupConstants.syncToAll { defaults in
            defaults.set(size, forKey: "bible_font_size")
        }
    }
    
    // MARK: - Сохранение темы оформления (Системная / Светлая / Темная)
    func setAppearanceMode(_ mode: AppAppearanceMode) {
        self.appearanceMode = mode
        AppGroupConstants.syncToAll { defaults in
            defaults.set(mode.rawValue, forKey: appearanceModeKey)
        }
    }
    
    // MARK: - Сохранение цветовой темы
    func setAccentTheme(_ theme: AccentColorTheme) {
        self.accentTheme = theme
        objectWillChange.send()
        AppGroupConstants.syncToAll { defaults in
            defaults.set(theme.rawValue, forKey: accentThemeKey)
        }
        WidgetCenter.shared.reloadTimelines(ofKind: "BibleWidget")
        WidgetCenter.shared.reloadAllTimelines()
    }
    
    // MARK: - Сохранение стиля виджетов и режима StandBy
    func setWidgetVisualStyle(_ style: WidgetVisualStyle) {
        self.widgetVisualStyle = style
        objectWillChange.send()
        let now = Date().timeIntervalSince1970
        AppGroupConstants.syncToAll { defaults in
            defaults.set(style.rawValue, forKey: widgetVisualStyleKey)
            defaults.set(style.rawValue, forKey: "widgetVisualStyle")
            defaults.set(style.rawValue, forKey: "widget_visual_style")
            defaults.set(now, forKey: "widget_style_timestamp")
        }
        UserDefaults.standard.set(style.rawValue, forKey: "widget_visual_style")
        UserDefaults.standard.set(style.rawValue, forKey: "widgetVisualStyle")
        UserDefaults.standard.set(now, forKey: "widget_style_timestamp")
        UserDefaults.standard.synchronize()
        
        syncLockScreenWidget()
        WidgetCenter.shared.reloadTimelines(ofKind: "BibleWidget")
        WidgetCenter.shared.reloadAllTimelines()
    }
    
}
