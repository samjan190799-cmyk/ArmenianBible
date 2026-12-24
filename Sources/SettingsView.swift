import SwiftUI
import WidgetKit
import LocalAuthentication

// MARK: - Страницы настроек
/// На первой странице короткий список, подробности открываются на своих страницах
enum SettingsPage: String, Hashable {
    case root, language, look, verse, widgets, candles, reminders, assistant, quiz, audio, system, about

    func title(_ language: AppLanguage) -> String {
        switch self {
        case .root: return "settings_title".localized(for: language)
        case .language: return "ai_language".localized(for: language)
        case .look: return language.pick(hy: "Արտաքին տեսք", ru: "Внешний вид", en: "Appearance")
        case .verse: return language.pick(hy: "Օրվա տողը", ru: "Стих дня", en: "Verse of the day")
        case .widgets: return language.pick(hy: "Վիջեթներ", ru: "Виджеты", en: "Widgets")
        case .candles: return language.pick(hy: "Մոմեր", ru: "Свечи", en: "Candles")
        case .reminders: return "notification_section_title".localized(for: language)
        case .assistant: return "ai_guide_title".localized(for: language)
        case .quiz: return "quiz_settings_section_title".localized(for: language)
        case .audio: return "narek_audio_settings_title".localized(for: language)
        case .system: return "system_storage_section_title".localized(for: language)
        case .about: return "about_app_title".localized(for: language)
        }
    }

    var symbol: String {
        switch self {
        case .root: return "gearshape"
        case .language: return "globe"
        case .look: return "paintbrush.pointed"
        case .verse: return "text.quote"
        case .widgets: return "apps.iphone"
        case .candles: return "flame"
        case .reminders: return "bell"
        case .assistant: return "sparkles"
        case .quiz: return "questionmark.bubble"
        case .audio: return "headphones"
        case .system: return "gearshape"
        case .about: return "info"
        }
    }

    var pigment: LuysPigment {
        switch self {
        case .root, .language, .assistant: return .lapis
        case .look, .audio: return .plum
        case .verse, .reminders: return .garnet
        case .widgets, .system: return .moss
        case .candles: return .amber
        case .quiz, .about: return .clay
        }
    }
}

// MARK: - Экран Настроек (Settings View)
/// Одна и та же структура рисует и список, и каждую страницу: у страницы своё состояние, при открытии она берёт
/// значения из BibleManager. Поэтому кнопки, окна и предупреждения работают внутри страницы так же, как раньше в списке
struct SettingsView: View {
    @Binding var isPresented: Bool
    var page: SettingsPage = .root
    @ObservedObject var manager = BibleManager.shared
    @ObservedObject var subscriptionManager = SubscriptionManager.shared
    @ObservedObject var appIconManager = AppIconManager.shared
    @ObservedObject var candleManager = CandleManager.shared
    @ObservedObject var cloudSync = CloudSyncManager.shared

    @State var isShowingPaywall = false
    @State var isShowingSanctuarySheet = false
    @State var selectedCandleTierForDirectLight: CandleTier? = nil
    @State var selectedLanguage: AppLanguage = BibleManager.shared.appLanguage
    
    @State var selectedInterval: UpdateInterval = .everyHour
    @State var selectedCategory: TextCategory = .both
    @State var selectedScope: VerseSourceScope = .allBible
    @State var selectedTheme: AccentColorTheme = .cinnabar
    @State var selectedAppearanceMode: AppAppearanceMode = BibleManager.shared.appearanceMode
    @AppStorage(VerseCardStyle.storageKey) var verseCardStyleRaw: String = ""
    @AppStorage(HomeLayoutStyle.storageKey) var homeLayoutRaw: String = ""
    @AppStorage(WinterSeason.storageKey) var isWinterDecorOn: Bool = true
    @State var selectedWidgetLanguage: WidgetLanguage = .followApp
    @State var selectedWidgetStyle: WidgetVisualStyle = .posterFrame
    @State var selectedLockCategory: LockScreenCategory = .pearls
    @State var selectedLockFontDesign: LockScreenFontDesign = .serif
    @State var selectedMediumCategory: HomeWidgetCategory = .all
    @State var selectedLargeCategory: HomeWidgetCategory = .all
    @State var selectedArmenianEdition: ArmenianBibleEdition = .ararat
    @State var previewWidgetSize: PreviewWidgetSize = .small
    @State var previewVerse: BibleVerse = BibleVerse.lockScreenPearls[0]
    
    // Переменные для духовных уведомлений
    @State var morningNotificationsEnabled = false
    @State var morningNotificationTime = Date()
    @State var eveningNotificationsEnabled = false
    @State var eveningNotificationTime = Date()
    @State var churchFeastsNotificationsEnabled = false
    @State var readingPlanNotificationsEnabled = false
    @State var readingPlanNotificationTime = Date()
    
    // Системные настройки и данные (Haptics, Face ID, Cache, Backup)
    @State var isHapticsEnabled = true
    @State var isBiometricLockEnabled = false
    @State var cacheSizeDisplay = "0 KB"
    @State var backupShareUrl: URL? = nil
    @State var isShowingShareSheet = false
    
    // Настройки ИИ (Тон толкования и очистка истории)
    @State var selectedTheologicalTone: AITheologicalTone = .patristic
    @State var isShowingClearAIChatAlert = false
    @State var isShowingAIMemory = false
    @State var isShowingPhotoCredits = false

    // Настройки Викторины (Количество, Таймер, Звук, Сброс)
    @State var quizDefaultCount: Int = 10
    @State var quizTimerDuration: Int = 0
    @State var quizSoundEnabled: Bool = true
    @State var isShowingResetQuizAlert = false
    
    // Настройки Аудиоплеера Нарекаци (Пункт 2)
    @ObservedObject var narekPlayer = NarekAudioPlayer.shared
    
    // Всплывающая инструкция по виджетам
    @State var isShowingWidgetInstruction = false
    @State var isShowingWallpaperAutomation = false
    
    /// Анонимная статистика (воронка): человек может выключить
    @State var isFunnelEnabled = Funnel.isEnabled
    /// Ответ на кнопку «Восстановить» в карточке подписки (раньше нажатие ничего не показывало)
    @State var restoreResultMessage: String? = nil
    /// Короткий ответ внизу экрана: кэш очищен, виджеты обновлены
    @State var toast: String? = nil

    @Environment(\.colorScheme) var colorScheme

    // MARK: Каркас

    var body: some View {
        screen
            .onAppear(perform: loadValues)
            .onChange(of: manager.appLanguage) { newLanguage in
                // Язык меняют на своей странице, а список под ней уже нарисован
                if selectedLanguage != newLanguage {
                    selectedLanguage = newLanguage
                }
            }
            .sheet(isPresented: $isShowingPaywall) {
                PaywallView(source: "settings")
            }
            .sheet(isPresented: $isShowingAIMemory) {
                AIMemoryView()
            }
            .sheet(isPresented: $isShowingPhotoCredits) {
                PhotoCreditsView()
            }
            .sheet(isPresented: $isShowingWidgetInstruction) {
                WidgetInstructionSheetView(language: selectedLanguage)
            }
            .sheet(isPresented: $isShowingWallpaperAutomation) {
                WallpaperAutomationSheetView()
            }
            .sheet(isPresented: $isShowingSanctuarySheet) {
                PrayerSanctuaryView()
            }
            .sheet(item: $selectedCandleTierForDirectLight) { tier in
                LightCandleFormSheetView(language: selectedLanguage, initialTier: tier)
            }
            .sheet(isPresented: $isShowingShareSheet) {
                if let url = backupShareUrl {
                    ActivityView(activityItems: [url])
                }
            }
            .alert("ai_clear_chat_confirm_title".localized(for: selectedLanguage), isPresented: $isShowingClearAIChatAlert) {
                Button("ai_clear_chat_btn".localized(for: selectedLanguage), role: .destructive) {
                    manager.clearAIChat()
                    Haptics.notify(.success)
                    showToast("ai_clear_chat_cleared_toast".localized(for: selectedLanguage))
                }
                Button("cancel_button".localized(for: selectedLanguage), role: .cancel) {}
            } message: {
                Text("ai_clear_chat_confirm_msg".localized(for: selectedLanguage))
            }
            .alert("quiz_reset_confirm_title".localized(for: selectedLanguage), isPresented: $isShowingResetQuizAlert) {
                Button("quiz_reset_stats_btn".localized(for: selectedLanguage), role: .destructive) {
                    manager.resetQuizFullStats()
                    Haptics.notify(.success)
                    showToast("quiz_stats_reset_toast".localized(for: selectedLanguage))
                }
                Button("cancel_button".localized(for: selectedLanguage), role: .cancel) {}
            } message: {
                Text("quiz_reset_confirm_msg".localized(for: selectedLanguage))
            }
    }

    /// Стирание типа (AnyView) защищает от переполнения стека рантайма: секций много, и вложенность типов у них большая
    private var screen: AnyView {
        guard page == .root else { return AnyView(pageScroll) }
        return AnyView(
            NavigationStack {
                pageScroll
                    .toolbar {
                        LuysCloseItem(language: selectedLanguage) {
                            Haptics.impact(.light)
                            isPresented = false
                        }
                    }
                    .navigationDestination(for: SettingsPage.self) { page in
                        SettingsView(isPresented: $isPresented, page: page)
                    }
            }
            .tint(Paper.gold)
            .preferredColorScheme(manager.appearanceMode.colorScheme)
            .environment(\.locale, Locale(identifier: selectedLanguage.localeCode))
        )
    }

    private var pageScroll: some View {
        ZStack {
            PaperBackground()
            ScrollView(showsIndicators: false) {
                VStack(spacing: 28) {
                    ForEach(Array(sections.enumerated()), id: \.offset) { _, section in
                        section
                    }
                }
                .padding(.horizontal, 20)
                .padding(.top, 12)
                .padding(.bottom, 32)
                .frame(maxWidth: 640)
                .frame(maxWidth: .infinity)
            }
            .scrollDismissesKeyboard(.interactively)
        }
        .luysToast(toast)
        .navigationTitle(page.title(selectedLanguage))
        .navigationBarTitleDisplayMode(.inline)
    }

    /// Что стоит на этой странице, сверху вниз
    private var sections: [AnyView] {
        switch page {
        case .root: return rootSections
        case .language: return [AnyView(appLanguageSection)]
        case .look: return lookSections
        case .verse: return [AnyView(verseSourceScopeSection), AnyView(contentTypeSection), AnyView(updateIntervalSection)]
        case .widgets: return widgetSections
        case .candles: return [AnyView(sanctuaryCandlesSection), AnyView(candleWidgetSection), AnyView(candlePrayerSection)]
        case .reminders: return [AnyView(spiritualNotificationsSection), AnyView(prayerTextSection)]
        case .assistant: return [AnyView(aiTheologicalToneSection), AnyView(aiHistorySection)]
        case .quiz: return [AnyView(quizRoundSection), AnyView(quizStatsSection)]
        case .audio: return [AnyView(narekAudioSection)]
        case .system: return [AnyView(systemSection), AnyView(dataSection)]
        case .about: return [AnyView(aboutSection)]
        }
    }

    private var lookSections: [AnyView] {
        var result = [AnyView(appearanceModeSection)]
        // Выключатель есть только в новогодние дни: в остальное время выключать нечего
        if WinterSeason.isNow() {
            result.append(AnyView(winterDecorSection))
        }
        result.append(AnyView(verseCardStyleSection))
        result.append(AnyView(homeLayoutSection))
        result.append(AnyView(colorThemeSection))
        result.append(AnyView(appIconSection))
        return result
    }

    private func loadValues() {
        selectedLanguage = manager.appLanguage
        selectedInterval = manager.updateInterval
        selectedCategory = manager.selectedCategory
        selectedScope = manager.verseSourceScope
        selectedTheme = manager.accentTheme
        selectedAppearanceMode = manager.appearanceMode
        morningNotificationsEnabled = manager.morningNotificationsEnabled
        morningNotificationTime = manager.morningNotificationTime
        eveningNotificationsEnabled = manager.eveningNotificationsEnabled
        eveningNotificationTime = manager.eveningNotificationTime
        churchFeastsNotificationsEnabled = manager.churchFeastsNotificationsEnabled
        readingPlanNotificationsEnabled = manager.readingPlanNotificationsEnabled
        readingPlanNotificationTime = manager.readingPlanNotificationTime
        selectedWidgetLanguage = manager.widgetLanguage
        selectedWidgetStyle = manager.widgetVisualStyle
        selectedLockCategory = manager.lockScreenCategory
        selectedLockFontDesign = manager.lockScreenFontDesign
        selectedMediumCategory = manager.mediumWidgetCategory
        selectedLargeCategory = manager.largeWidgetCategory
        selectedArmenianEdition = manager.armenianEdition
        isHapticsEnabled = manager.isHapticsEnabled
        isBiometricLockEnabled = manager.isBiometricLockEnabled
        selectedTheologicalTone = manager.aiTheologicalTone
        quizDefaultCount = manager.quizDefaultQuestionCount
        quizTimerDuration = manager.quizTimerDuration
        quizSoundEnabled = manager.quizSoundEffectsEnabled
        // Размер кэша считается обходом папок, предпросмотр подбирает стих: только там, где это видно
        if page == .system {
            cacheSizeDisplay = manager.calculateCacheSize()
        }
        if page == .widgets {
            pickVerseForCurrentSize(previewWidgetSize)
        }
        if page == .look {
            appIconManager.syncWithSystem()
        }
    }

    func showToast(_ text: String) {
        toast = text
        DispatchQueue.main.asyncAfter(deadline: .now() + 2.5) {
            if toast == text {
                toast = nil
            }
        }
    }

    /// Пояснения в строках языка кончаются двоеточием: раньше под ними сразу стоял переключатель
    func note(_ key: String) -> String {
        let text = key.localized(for: selectedLanguage)
        return text.hasSuffix(":") ? String(text.dropLast()) : text
    }

    // MARK: - Первая страница

    /// Сверху то, что нужно всем: подписка и связь с автором. Ниже разделы, похожее стоит рядом
    private var rootSections: [AnyView] {
        let language = selectedLanguage
        var result: [AnyView] = []
        // Переключатель режима теста Авто/Free/Pro: в самом начале экрана, только в TestFlight и DEBUG
        if SubscriptionManager.devToolsAvailable {
            result.append(AnyView(developerModeBlock))
        }
        result.append(AnyView(premiumMembershipSection))
        result.append(AnyView(contactAuthorSection))
        result.append(AnyView(
            LuysGroup(title: language.pick(hy: "Արտաքին տեսք և լեզու", ru: "Внешний вид и язык", en: "Appearance & Language"), language: language) {
                pageRow(.language, caption: language.displayName)
                LuysDivider(inset: 67)
                pageRow(.look, caption: manager.appearanceMode.localizedName(for: language))
            }
        ))
        result.append(AnyView(
            LuysGroup(title: language.pick(hy: "Օրվա տողը և վիջեթներ", ru: "Стих дня и виджеты", en: "Verse of the Day & Widgets"), language: language) {
                pageRow(.verse, caption: manager.updateInterval.localizedTitle(for: language))
                LuysDivider(inset: 67)
                pageRow(.widgets, caption: manager.widgetVisualStyle.localizedName(for: language))
                LuysDivider(inset: 67)
                Button {
                    Haptics.impact(.soft)
                    isShowingWallpaperAutomation = true
                } label: {
                    LuysRow(
                        title: "settings_auto_wallpaper_title".localized(for: language),
                        caption: "settings_auto_wallpaper_subtitle".localized(for: language)
                    ) {
                        LuysIconNiche(symbol: "photo", pigment: .lapis)
                    }
                }
                .buttonStyle(PaperRowButtonStyle())
            }
        ))
        result.append(AnyView(
            LuysGroup(title: language.pick(hy: "Աղոթք և հիշեցումներ", ru: "Молитва и напоминания", en: "Prayer & Reminders"), language: language) {
                pageRow(.candles, caption: candlesCaption)
                LuysDivider(inset: 67)
                pageRow(.reminders, caption: note("notification_section_desc"))
            }
        ))
        result.append(AnyView(
            LuysGroup(title: language.pick(hy: "Օգնական և ուսուցում", ru: "Помощник и обучение", en: "Assistant & Learning"), language: language) {
                pageRow(.assistant, caption: manager.aiTheologicalTone.localizedTitle(for: language))
                LuysDivider(inset: 67)
                pageRow(.quiz, caption: "\("quiz_default_count_title".localized(for: language)) · \(manager.quizDefaultQuestionCount)")
                LuysDivider(inset: 67)
                pageRow(.audio, caption: "\("narek_playback_rate_title".localized(for: language)) · \(String(format: "%gx", narekPlayer.playbackRate))")
            }
        ))
        result.append(AnyView(
            LuysGroup(title: language.pick(hy: "Հավելված", ru: "Приложение", en: "App"), language: language) {
                pageRow(.system, caption: note("system_storage_section_desc"))
                LuysDivider(inset: 67)
                pageRow(.about, caption: "\("about_app_version".localized(for: language)) \(appVersion)")
            }
        ))
        return result
    }

    private func pageRow(_ page: SettingsPage, caption: String?) -> some View {
        NavigationLink(value: page) {
            LuysRow(title: page.title(selectedLanguage), caption: caption) {
                LuysIconNiche(symbol: page.symbol, pigment: page.pigment)
            }
        }
        .buttonStyle(PaperRowButtonStyle())
    }

    private var candlesCaption: String {
        let count = candleManager.activeCandles.count
        guard count > 0 else {
            return selectedLanguage.pick(hy: "Օրական անվճար մոմ, ավելին՝ Premium-ով", ru: "Бесплатная ежедневная свеча, больше свечей: в Premium", en: "Free daily candle, more candles with Premium")
        }
        return selectedLanguage.pick(hy: "Այժմ վառվում է՝ \(count)", ru: "Сейчас горит: \(count)", en: "Burning now: \(count)")
    }

    var appVersion: String {
        Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? ""
    }

    // MARK: - Подписка

    var premiumMembershipSection: some View {
        let language = selectedLanguage
        let isPremium = subscriptionManager.isPremium
        return VStack(spacing: 14) {
            HStack(spacing: 16) {
                HomeNiche(art: .premium, width: 62)
                VStack(alignment: .leading, spacing: 4) {
                    Text("Luys Premium")
                        .font(PaperFont.font(size: 20, weight: .semibold))
                        .foregroundColor(Paper.ink)
                    Text(isPremium ?
                         language.pick(hy: "Կարգավիճակ՝ Ակտիվ (Բոլոր ֆունկցիաները բացված են)", ru: "Статус: Активен (Все функции открыты)", en: "Status: Active (all features unlocked)") :
                         language.pick(hy: "Բացեք Նարեկացին ֆոնում, անսահմանափակ AI-ն և PRO պաստառները", ru: "Нарекаци в фоне, безлимитный ИИ и PRO обои", en: "Background Narekatsi, unlimited AI and PRO wallpapers"))
                        .font(PaperFont.font(size: 14))
                        .foregroundColor(Paper.inkSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }

            Button(isPremium ?
                   language.pick(hy: "Կառավարել", ru: "Управление", en: "Manage") :
                   language.pick(hy: "Ստանալ Premium", ru: "Оформить Premium", en: "Get Premium")) {
                Haptics.impact(.soft)
                isShowingPaywall = true
            }
            .buttonStyle(LuysButtonStyle(kind: isPremium ? .secondary : .primary))
            .padding(.top, 2)

            Button {
                Haptics.impact(.light)
                Task {
                    let restored = await subscriptionManager.restorePurchases()
                    Funnel.track("restore_result", ["result": restored ? "success" : "none"])
                    restoreResultMessage = restored
                        ? language.pick(hy: "Premium-ը վերականգնված է", ru: "Premium восстановлен", en: "Premium has been restored")
                        : (subscriptionManager.purchaseErrorMessage ?? language.pick(hy: "Գնումներ չեն գտնվել", ru: "Покупки не найдены", en: "No purchases found"))
                }
            } label: {
                Text(language.pick(hy: "Վերականգնել գնումները", ru: "Восстановить покупки", en: "Restore Purchases"))
                    .font(PaperFont.font(size: 14.5, weight: .medium))
                    .foregroundColor(Paper.inkSecondary)
                    .frame(maxWidth: .infinity, minHeight: 40)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .disabled(subscriptionManager.isPurchasing)
        }
        .padding(.horizontal, 18)
        .padding(.top, 18)
        .padding(.bottom, 8)
        .paperSheet(cornerRadius: 20)
        .alert(
            restoreResultMessage ?? "",
            isPresented: Binding(
                get: { restoreResultMessage != nil },
                set: { if !$0 { restoreResultMessage = nil } }
            )
        ) {
            Button("OK", role: .cancel) {}
        }
    }
}
