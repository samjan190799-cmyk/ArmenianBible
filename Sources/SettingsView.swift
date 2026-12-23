import SwiftUI
import WidgetKit
import LocalAuthentication

// MARK: - Экран Настроек (Settings View)
struct SettingsView: View {
    @Binding var isPresented: Bool
    @ObservedObject var manager = BibleManager.shared
    @ObservedObject var subscriptionManager = SubscriptionManager.shared
    @ObservedObject var appIconManager = AppIconManager.shared
    @ObservedObject var candleManager = CandleManager.shared
    @ObservedObject var cloudSync = CloudSyncManager.shared

    @State var isShowingPaywall = false
    @State var isShowingSanctuarySheet = false
    @State var selectedCandleTierForDirectLight: CandleTier? = nil
    @State var selectedLanguage: AppLanguage = .armenian
    @State var isCheckingModels = false
    @State var activeKeyCheckToast: String? = nil
    
    @State var selectedInterval: UpdateInterval = .everyHour
    @State var selectedCategory: TextCategory = .both
    @State var selectedScope: VerseSourceScope = .allBible
    @State var selectedTheme: AccentColorTheme = .cinnabar
    @State var selectedAppearanceMode: AppAppearanceMode = .dark
    @AppStorage(VerseCardStyle.storageKey) var verseCardStyleRaw: String = ""
    @AppStorage(HomeLayoutStyle.storageKey) var homeLayoutRaw: String = ""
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
    @State var isClearingCache = false
    @State var showCacheClearedToast = false
    @State var backupShareUrl: URL? = nil
    @State var isShowingShareSheet = false
    
    // Настройки ИИ (Тон толкования и очистка истории)
    @State var selectedTheologicalTone: AITheologicalTone = .patristic
    @State var isShowingClearAIChatAlert = false
    @State var showAIChatClearedToast = false
    @State var isShowingAIMemory = false
    @State var isShowingPhotoCredits = false

    // Настройки Викторины (Количество, Таймер, Звук, Сброс)
    @State var quizDefaultCount: Int = 10
    @State var quizTimerDuration: Int = 0
    @State var quizSoundEnabled: Bool = true
    @State var isShowingResetQuizAlert = false
    @State var showQuizResetToast = false
    
    // Настройки Аудиоплеера Нарекаци (Пункт 2)
    @ObservedObject var narekPlayer = NarekAudioPlayer.shared
    
    // Всплывающая инструкция по виджетам
    @State var isShowingWidgetInstruction = false
    @State var isShowingWallpaperAutomation = false
    
    /// Анонимная статистика (воронка): человек может выключить
    @State var isFunnelEnabled = Funnel.isEnabled
    /// Ответ на кнопку «Восстановить» в карточке подписки (раньше нажатие ничего не показывало)
    @State var restoreResultMessage: String? = nil
    @State var isWidgetsUpdatedSuccess = false

    @Environment(\.colorScheme) var colorScheme
    
    var backgroundColor: Color {
        Paper.page
    }
    
    var primaryTextColor: Color {
        Paper.ink
    }
    
    var inputFieldBgColor: Color {
        Paper.fillMuted
    }
    
    var inputFieldBorderColor: Color {
        Paper.hairline
    }
    
    var aboutBlockBgColor: Color {
        Paper.fillSubtle
    }
    
    var aboutBlockBorderColor: Color {
        Paper.fillMuted
    }
    
    var cardBackgroundColor: Color {
        Paper.sheet
    }
    
    var cardBorderColor: LinearGradient {
        LinearGradient(colors: [Paper.hairline, Paper.hairline], startPoint: .top, endPoint: .bottom)
    }
    
    // MARK: - Элемент секции со стиранием типа (Type Erasure) для защиты от переполнения стека рантайма
    private struct SettingsSectionItem: Identifiable {
        let id: String
        let view: AnyView
        /// Секция без собственной карточки: подряд идущие такие секции собираются на одну общую карточку
        var isFlat = false
    }

    /// Группа настроек по смыслу: заголовок и секции под ним
    private struct SettingsGroup: Identifiable {
        let id: String
        /// nil — группа без заголовка (подписка вверху)
        let title: String?
        let icon: String
        let items: [SettingsSectionItem]
    }

    /// Либо секция со своей карточкой, либо несколько плоских секций на общей карточке
    private enum SettingsBlock: Identifiable {
        case single(SettingsSectionItem)
        case flatCard(id: String, items: [SettingsSectionItem])

        var id: String {
            switch self {
            case .single(let item): return item.id
            case .flatCard(let id, _): return id
            }
        }
    }

    /// Порядок экрана: от того, что нужно всем (подписка, внешний вид), к узким возможностям и системным настройкам.
    /// Похожее стоит рядом: что показывать, как часто и где (стих дня → виджеты → обои); свечи и напоминания;
    /// помощник, викторина и аудио; данные (iCloud, резервная копия, кэш) — в одной карточке.
    private var settingGroups: [SettingsGroup] {
        let language = selectedLanguage
        var groups: [SettingsGroup] = [
            SettingsGroup(id: "premium", title: nil, icon: "", items: [
                SettingsSectionItem(id: "premium", view: AnyView(premiumMembershipSection))
            ]),
            // Связь с автором — на виду, сразу под подпиской: сюда пишут предложения и замечания
            SettingsGroup(id: "contact", title: nil, icon: "", items: [
                SettingsSectionItem(id: "contact", view: AnyView(contactAuthorSection))
            ]),
            SettingsGroup(
                id: "look",
                title: language.pick(hy: "Արտաքին տեսք և լեզու", ru: "Внешний вид и язык", en: "Appearance & Language"),
                icon: "paintbrush.pointed",
                items: [
                    SettingsSectionItem(id: "language", view: AnyView(appLanguageSection), isFlat: true),
                    SettingsSectionItem(id: "appearance", view: AnyView(appearanceModeSection), isFlat: true),
                    SettingsSectionItem(id: "verseCard", view: AnyView(verseCardStyleSection), isFlat: true),
                    SettingsSectionItem(id: "homeLayout", view: AnyView(homeLayoutSection), isFlat: true),
                    SettingsSectionItem(id: "theme", view: AnyView(colorThemeSection), isFlat: true),
                    SettingsSectionItem(id: "icon", view: AnyView(appIconSection), isFlat: true)
                ]
            ),
            SettingsGroup(
                id: "verse",
                title: language.pick(hy: "Օրվա տողը և վիջեթներ", ru: "Стих дня и виджеты", en: "Verse of the Day & Widgets"),
                icon: "text.quote",
                items: [
                    SettingsSectionItem(id: "scope", view: AnyView(verseSourceScopeSection), isFlat: true),
                    SettingsSectionItem(id: "content", view: AnyView(contentTypeSection), isFlat: true),
                    SettingsSectionItem(id: "interval", view: AnyView(updateIntervalSection), isFlat: true),
                    SettingsSectionItem(id: "widgets", view: AnyView(widgetsUnifiedSection)),
                    SettingsSectionItem(id: "wallpaper", view: AnyView(autoWallpaperSection))
                ]
            ),
            SettingsGroup(
                id: "prayer",
                title: language.pick(hy: "Աղոթք և հիշեցումներ", ru: "Молитва и напоминания", en: "Prayer & Reminders"),
                icon: "flame",
                items: [
                    SettingsSectionItem(id: "candles", view: AnyView(sanctuaryCandlesSection)),
                    SettingsSectionItem(id: "notifications", view: AnyView(spiritualNotificationsSection))
                ]
            ),
            SettingsGroup(
                id: "learning",
                title: language.pick(hy: "Օգնական և ուսուցում", ru: "Помощник и обучение", en: "Assistant & Learning"),
                icon: "sparkles",
                items: [
                    SettingsSectionItem(id: "ai", view: AnyView(aiAssistantSection)),
                    SettingsSectionItem(id: "quiz", view: AnyView(quizSettingsSection), isFlat: true),
                    SettingsSectionItem(id: "audio", view: AnyView(narekAudioSection), isFlat: true)
                ]
            ),
            SettingsGroup(
                id: "app",
                title: language.pick(hy: "Հավելված", ru: "Приложение", en: "App"),
                icon: "gearshape",
                items: [
                    SettingsSectionItem(id: "system", view: AnyView(systemAndDataSection)),
                    SettingsSectionItem(id: "about", view: AnyView(aboutSection))
                ]
            )
        ]
        // Переключатель режима теста Авто/Free/Pro: в самом начале экрана, только в TestFlight и DEBUG
        if SubscriptionManager.devToolsAvailable {
            groups.insert(
                SettingsGroup(id: "devmode", title: nil, icon: "", items: [
                    SettingsSectionItem(id: "devmode", view: AnyView(developerModeBlock))
                ]),
                at: 0
            )
        }
        return groups
    }

    private func blocks(of items: [SettingsSectionItem]) -> [SettingsBlock] {
        var result: [SettingsBlock] = []
        var pending: [SettingsSectionItem] = []
        func flush() {
            guard !pending.isEmpty else { return }
            result.append(.flatCard(id: pending.map { $0.id }.joined(separator: "+"), items: pending))
            pending = []
        }
        for item in items {
            if item.isFlat {
                pending.append(item)
            } else {
                flush()
                result.append(.single(item))
            }
        }
        flush()
        return result
    }

    private func blockView(_ block: SettingsBlock) -> AnyView {
        switch block {
        case .single(let item):
            return item.view
        case .flatCard(_, let items):
            return AnyView(
                VStack(alignment: .leading, spacing: 18) {
                    ForEach(Array(items.enumerated()), id: \.element.id) { index, item in
                        if index > 0 {
                            Divider().opacity(0.3)
                        }
                        item.view
                    }
                }
                .padding(16)
                .paperSheet(cornerRadius: 18)
            )
        }
    }

    private func settingsGroupHeader(title: String, icon: String) -> some View {
        HStack(spacing: 8) {
            Image(systemName: icon)
                .font(.system(size: 12, weight: .semibold))
            Text(title.uppercased())
                .font(PaperFont.font(size: 12, weight: .semibold))
                .tracking(1.2)
        }
        .foregroundColor(Paper.inkSecondary)
        .padding(.horizontal, 6)
        .accessibilityAddTraits(.isHeader)
    }

    var body: some View {
        NavigationStack {
            ZStack {
                PaperBackground()
                
                ScrollView {
                    VStack(alignment: .leading, spacing: 30) {
                        ForEach(settingGroups) { group in
                            VStack(alignment: .leading, spacing: 14) {
                                if let title = group.title {
                                    settingsGroupHeader(title: title, icon: group.icon)
                                }
                                ForEach(blocks(of: group.items)) { block in
                                    blockView(block)
                                }
                            }
                        }
                    }
                    .padding(20)
                    .frame(maxWidth: 680)
                    .frame(maxWidth: .infinity)
                }
                .scrollDismissesKeyboard(.interactively)
            }
            .navigationTitle("settings_title".localized(for: selectedLanguage))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("close_button".localized(for: selectedLanguage)) {
                        Haptics.impact(.light)
                        isPresented = false
                    }
                    .foregroundColor(primaryTextColor)
                }
            }
            .onAppear {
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
                cacheSizeDisplay = manager.calculateCacheSize()
                selectedTheologicalTone = manager.aiTheologicalTone
                quizDefaultCount = manager.quizDefaultQuestionCount
                quizTimerDuration = manager.quizTimerDuration
                quizSoundEnabled = manager.quizSoundEffectsEnabled
                pickVerseForCurrentSize(previewWidgetSize)
                appIconManager.syncWithSystem()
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
                WidgetInstructionSheetView(
                    language: selectedLanguage,
                    accentColor: selectedTheme.color,
                    cardBackgroundColor: cardBackgroundColor,
                    cardBorderColor: cardBorderColor,
                    primaryTextColor: primaryTextColor
                )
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
                    withAnimation {
                        showAIChatClearedToast = true
                    }
                    DispatchQueue.main.asyncAfter(deadline: .now() + 2.5) {
                        withAnimation {
                            showAIChatClearedToast = false
                        }
                    }
                }
                Button("cancel_button".localized(for: selectedLanguage), role: .cancel) {}
            } message: {
                Text("ai_clear_chat_confirm_msg".localized(for: selectedLanguage))
            }
            .alert("quiz_reset_confirm_title".localized(for: selectedLanguage), isPresented: $isShowingResetQuizAlert) {
                Button("quiz_reset_stats_btn".localized(for: selectedLanguage), role: .destructive) {
                    manager.resetQuizFullStats()
                    Haptics.notify(.success)
                    withAnimation {
                        showQuizResetToast = true
                    }
                    DispatchQueue.main.asyncAfter(deadline: .now() + 2.5) {
                        withAnimation {
                            showQuizResetToast = false
                        }
                    }
                }
                Button("cancel_button".localized(for: selectedLanguage), role: .cancel) {}
            } message: {
                Text("quiz_reset_confirm_msg".localized(for: selectedLanguage))
            }
        }
        .preferredColorScheme(manager.appearanceMode.colorScheme)
        .environment(\.locale, Locale(identifier: selectedLanguage.localeCode))
    }
    
    // MARK: - Подсекции настроек
    @ViewBuilder
    var premiumMembershipSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 12) {
                ZStack {
                    Circle()
                        .fill(
                            LinearGradient(
                                colors: [Paper.gold.opacity(0.3), Paper.gold.opacity(0.15)],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                        )
                        .frame(width: 44, height: 44)
                    
                    Image(systemName: subscriptionManager.isPremium ? "crown.fill" : "sparkles")
                        .font(.system(size: 20, weight: .semibold))
                        .foregroundColor(Paper.gold)
                }
                
                VStack(alignment: .leading, spacing: 2) {
                    HStack(spacing: 6) {
                        Text("Luys Premium")
                            .font(PaperFont.font(size: 16, weight: .semibold))
                            .foregroundColor(primaryTextColor)
                        
                        if subscriptionManager.isPremium {
                            Text("PRO")
                                .font(PaperFont.font(size: 10, weight: .semibold))
                                .foregroundColor(Paper.gold)
                                .padding(.horizontal, 6)
                                .padding(.vertical, 2)
                                .background(Paper.gold.opacity(0.18))
                                .cornerRadius(6)
                        }
                    }
                    
                    Text(subscriptionManager.isPremium ?
                         selectedLanguage.pick(hy: "Կարգավիճակ՝ Ակտիվ (Բոլոր ֆունկցիաները բացված են)", ru: "Статус: Активен (Все функции открыты)", en: "Status: Active (all features unlocked)") :
                         selectedLanguage.pick(hy: "Բացեք Նարեկացին ֆոնում, անսահմանափակ AI-ն և PRO պաստառները", ru: "Нарекаци в фоне, безлимитный ИИ и PRO обои", en: "Background Narekatsi, unlimited AI and PRO wallpapers"))
                        .font(PaperFont.font(size: 12))
                        .foregroundColor(Paper.inkSecondary)
                        .lineLimit(2)
                }
            }
            
            HStack(spacing: 10) {
                Button {
                    Haptics.impact(.soft)
                    isShowingPaywall = true
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: subscriptionManager.isPremium ? "crown.fill" : "sparkles")
                            .font(.system(size: 13, weight: .semibold))
                        Text(subscriptionManager.isPremium ?
                             selectedLanguage.pick(hy: "Կառավարել", ru: "Управление", en: "Manage") :
                             selectedLanguage.pick(hy: "Ստանալ Premium", ru: "Оформить Premium", en: "Get Premium"))
                            .font(PaperFont.font(size: 13, weight: .semibold))
                    }
                    .foregroundColor(Paper.onGold)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 10)
                    .background(Paper.goldFill)
                    .cornerRadius(12)
                }
                .buttonStyle(ScaleButtonStyle())
                
                Button {
                    Haptics.impact(.light)
                    Task {
                        let restored = await subscriptionManager.restorePurchases()
                        Funnel.track("restore_result", ["result": restored ? "success" : "none"])
                        restoreResultMessage = restored
                            ? selectedLanguage.pick(hy: "Premium-ը վերականգնված է", ru: "Premium восстановлен", en: "Premium has been restored")
                            : (subscriptionManager.purchaseErrorMessage ?? selectedLanguage.pick(hy: "Գնումներ չեն գտնվել", ru: "Покупки не найдены", en: "No purchases found"))
                    }
                } label: {
                    Text(selectedLanguage.pick(hy: "Վերականգնել", ru: "Восстановить", en: "Restore"))
                        .font(PaperFont.font(size: 13, weight: .semibold))
                        .foregroundColor(primaryTextColor)
                        .padding(.horizontal, 14)
                        .padding(.vertical, 10)
                        .paperField(cornerRadius: 12)
                }
                .buttonStyle(ScaleButtonStyle())
            }
        }
        .padding(16)
        .paperSheet(cornerRadius: 18)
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
    
    // MARK: - Секция Храмовых Молитвенных Свечей
    @ViewBuilder
    var sanctuaryCandlesSection: some View {
        VStack(alignment: .leading, spacing: 14) {
            // Заголовок секции
            HStack(spacing: 12) {
                ZStack {
                    Circle()
                        .fill(
                            LinearGradient(
                                colors: [Paper.gold.opacity(0.3), Paper.gold.opacity(0.15)],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                        )
                        .frame(width: 44, height: 44)
                    
                    FlickeringCandleFlame(baseColor: Paper.gold, iconSize: 20, showsAura: false)
                }
                
                VStack(alignment: .leading, spacing: 2) {
                    HStack(spacing: 6) {
                        Text(selectedLanguage == .armenian ? "Տաճարային Մոմավառություն" : (selectedLanguage == .russian ? "Храмовая молитва и свечи" : "Sanctuary & Prayer Candles"))
                            .font(PaperFont.font(size: 16, weight: .semibold))
                            .foregroundColor(primaryTextColor)
                        
                        Spacer()
                        
                        if !CandleManager.shared.activeCandles.isEmpty {
                            Text("\(CandleManager.shared.activeCandles.count)")
                                .font(PaperFont.font(size: 11, weight: .semibold).monospacedDigit())
                                .foregroundColor(Paper.gold)
                                .padding(.horizontal, 8)
                                .padding(.vertical, 3)
                                .background(Paper.gold.opacity(0.2))
                                .clipShape(Capsule())
                        }
                    }
                    
                    Text(selectedLanguage == .armenian ? "Օրական անվճար մոմ, ավելին՝ Premium-ով" : (selectedLanguage == .russian ? "Бесплатная ежедневная свеча, больше свечей: в Premium" : "Free daily candle, more candles with Premium"))
                        .font(PaperFont.font(size: 12))
                        .foregroundColor(Paper.inkSecondary)
                        .lineLimit(2)
                }
            }
            
            // Список вариантов свечей (бесплатный + Premium)
            VStack(spacing: 8) {
                // 1. Бесплатная ежедневная свеча
                settingsCandleTierCard(
                    tier: .freeDaily,
                    title: selectedLanguage == .armenian ? "Օրական Մոմ" : (selectedLanguage == .russian ? "Ежедневная свеча" : "Daily Candle"),
                    subtitle: selectedLanguage == .armenian ? "12 ժամ • Ամեն օր հասանելի է անվճար" : (selectedLanguage == .russian ? "12 часов • Доступна каждый день бесплатно" : "12 hrs • Available free every day"),
                    badge: CandleManager.shared.hasUsedDailyFreeCandle
                        ? (selectedLanguage == .armenian ? "Վառված է" : (selectedLanguage == .russian ? "Уже зажжена" : "Lit Today"))
                        : (selectedLanguage == .armenian ? "ԱՆՎՃԱՐ" : (selectedLanguage == .russian ? "БЕСПЛАТНО" : "FREE")),
                    badgeColor: CandleManager.shared.hasUsedDailyFreeCandle ? Color.gray : Paper.moss,
                    icon: "flame"
                )
                
                // 2. Молитвенная свеча на 24 часа: Premium
                settingsCandleTierCard(
                    tier: .rewarded,
                    title: selectedLanguage == .armenian ? "Աղոթքի Մոմ" : (selectedLanguage == .russian ? "Молитвенная свеча" : "Prayer Candle"),
                    subtitle: selectedLanguage == .armenian ? "24 ժամ • Premium-ով, անսահմանափակ քանակ" : (selectedLanguage == .russian ? "24 часа • С Premium, без ограничений" : "24 hrs • With Premium, unlimited"),
                    badge: "PREMIUM",
                    badgeColor: Paper.gold,
                    icon: "crown.fill"
                )
            }
            
            // Кнопка перехода в общий притвор храма
            Button {
                Haptics.impact(.soft)
                isShowingSanctuarySheet = true
            } label: {
                HStack(spacing: 8) {
                    Image(systemName: "building.columns.fill")
                        .font(.system(size: 13, weight: .semibold))
                    Text(selectedLanguage == .armenian ? "Մտնել Տաճար • Տեսնել բոլոր մոմերը" : (selectedLanguage == .russian ? "Войти в притвор • Все горящие свечи" : "Enter Sanctuary • View All Candles"))
                        .font(PaperFont.font(size: 13, weight: .semibold))
                    Spacer()
                    Image(systemName: "chevron.right")
                        .font(.system(size: 12, weight: .semibold))
                        .opacity(0.7)
                }
                .foregroundColor(Paper.onGold)
                .padding(.horizontal, 14)
                .padding(.vertical, 11)
                .background(Paper.goldFill)
                .cornerRadius(12)
            }
            .buttonStyle(ScaleButtonStyle())
            
            // Выбор свечи для отображения в виджете (Lock Screen и Home Screen)
            if !candleManager.activeCandles.isEmpty {
                VStack(alignment: .leading, spacing: 8) {
                    HStack(spacing: 6) {
                        Image(systemName: "apps.iphone")
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundColor(Paper.gold)
                        Text(selectedLanguage == .armenian ? "Վիջեթի մոմը" : (selectedLanguage == .russian ? "Свеча на виджете" : "Candle on Widget"))
                            .font(PaperFont.font(size: 13, weight: .semibold))
                            .foregroundColor(primaryTextColor)
                        
                        Spacer()
                        
                        Text(candleManager.selectedWidgetCandleId == nil ? (selectedLanguage == .armenian ? "Ավտոմատ" : (selectedLanguage == .russian ? "Автовыбор" : "Auto")) : (selectedLanguage == .armenian ? "Ընտրված" : (selectedLanguage == .russian ? "Выбрана" : "Fixed")))
                            .font(PaperFont.font(size: 10, weight: .semibold))
                            .foregroundColor(Paper.gold)
                            .padding(.horizontal, 6)
                            .padding(.vertical, 2)
                            .background(Paper.gold.opacity(0.15))
                            .clipShape(Capsule())
                    }
                    
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 8) {
                            // Опция 1: Автоматически (последняя зажженная)
                            let isAutoSelected = candleManager.selectedWidgetCandleId == nil || candleManager.selectedWidgetCandleId == "latest"
                            Button {
                                candleManager.setSelectedWidgetCandle(id: nil)
                            } label: {
                                HStack(spacing: 6) {
                                    Image(systemName: isAutoSelected ? "checkmark.circle.fill" : "sparkles")
                                        .font(.system(size: 11, weight: .semibold))
                                    Text(selectedLanguage == .armenian ? "Վերջին մոմը (Ավտո)" : (selectedLanguage == .russian ? "Последняя (Авто)" : "Latest (Auto)"))
                                        .font(PaperFont.font(size: 12, weight: isAutoSelected ? .semibold : .medium))
                                }
                                .padding(.horizontal, 12)
                                .padding(.vertical, 8)
                                .background(isAutoSelected ? Paper.gold.opacity(0.25) : inputFieldBgColor)
                                .foregroundColor(isAutoSelected ? Paper.gold : Paper.inkSecondary)
                                .cornerRadius(10)
                                .overlay(
                                    RoundedRectangle(cornerRadius: 10)
                                        .stroke(isAutoSelected ? Paper.gold : inputFieldBorderColor, lineWidth: 1.2)
                                )
                            }
                            .buttonStyle(ScaleButtonStyle())
                            
                            // Каждая активная зажженная свеча
                            ForEach(candleManager.activeCandles) { candle in
                                let isSelected = candleManager.selectedWidgetCandleId == candle.id.uuidString
                                let name = candle.personName.isEmpty ? candle.intention.title(for: selectedLanguage) : candle.personName
                                Button {
                                    candleManager.setSelectedWidgetCandle(id: candle.id.uuidString)
                                } label: {
                                    HStack(spacing: 6) {
                                        Image(appSymbol: isSelected ? "checkmark.circle.fill" : candle.intention.icon, size: 11)
                                            .font(.system(size: 11, weight: .semibold))
                                        Text(name)
                                            .font(PaperFont.font(size: 12, weight: isSelected ? .semibold : .medium))
                                            .lineLimit(1)
                                        Text(candle.remainingTimeText(for: selectedLanguage))
                                            .font(PaperFont.font(size: 10, weight: .semibold).monospacedDigit())
                                            .opacity(0.7)
                                    }
                                    .padding(.horizontal, 12)
                                    .padding(.vertical, 8)
                                    .background(isSelected ? Paper.gold.opacity(0.25) : inputFieldBgColor)
                                    .foregroundColor(isSelected ? Paper.gold : primaryTextColor)
                                    .cornerRadius(10)
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 10)
                                            .stroke(isSelected ? Paper.gold : inputFieldBorderColor, lineWidth: 1.2)
                                    )
                                }
                                .buttonStyle(ScaleButtonStyle())
                            }
                        }
                        .padding(.vertical, 2)
                    }
                }
                .padding(.top, 4)
            }
            
            // Подсказка по виджету
            HStack(alignment: .top, spacing: 8) {
                Image(systemName: "hand.tap.fill")
                    .font(.system(size: 12))
                    .foregroundColor(Paper.gold)
                    .padding(.top, 2)
                
                Text(selectedLanguage == .armenian
                     ? "Հուշում. ընտրեք մոմը վերևում կամ երկար սեղմեք հենց վիջեթի վրա Lock Screen-ում՝ ցանկացած մոմ տեղադրելու համար:"
                     : (selectedLanguage == .russian
                        ? "Подсказка: выберите свечу прямо в списке выше или нажмите «Поставить на виджет» при просмотре свечи в притворе."
                        : "Tip: Select a candle above or tap 'Set for Widget' in the sanctuary view to display it on your widget."))
                    .font(PaperFont.font(size: 11))
                    .foregroundColor(Paper.inkSecondary)
                    .lineSpacing(2)
            }
            .padding(.top, 2)

            // Молитва на пергаменте и экран блокировки: относятся к свечам, а не к системным настройкам
            Divider().opacity(0.3)

            ManuscriptSpeedSettingsRow(language: selectedLanguage, primaryTextColor: primaryTextColor)

            Divider().opacity(0.3)

            CandleLockPrayerRow(language: selectedLanguage)
        }
        .padding(16)
        .paperSheet(cornerRadius: 16)
    }
    
    @ViewBuilder
    private func settingsCandleTierCard(
        tier: CandleTier,
        title: String,
        subtitle: String,
        badge: String,
        badgeColor: Color,
        icon: String
    ) -> some View {
        Button {
            Haptics.impact(.light)
            selectedCandleTierForDirectLight = tier
        } label: {
            HStack(spacing: 12) {
                ZStack {
                    RoundedRectangle(cornerRadius: 10)
                        .fill(badgeColor.opacity(0.15))
                        .frame(width: 36, height: 36)
                    
                    Image(systemName: icon)
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundColor(badgeColor)
                }
                
                VStack(alignment: .leading, spacing: 2) {
                    Text(title)
                        .font(PaperFont.font(size: 13.5, weight: .semibold))
                        .foregroundColor(primaryTextColor)
                    
                    Text(subtitle)
                        .font(PaperFont.font(size: 11))
                        .foregroundColor(Paper.inkSecondary)
                        .lineLimit(1)
                }
                
                Spacer()
                
                Text(badge)
                    .font(PaperFont.font(size: 10, weight: .semibold).monospacedDigit())
                    .foregroundColor(badgeColor)
                    .padding(.horizontal, 7)
                    .padding(.vertical, 3.5)
                    .background(badgeColor.opacity(0.12))
                    .clipShape(Capsule())
                
                Image(systemName: "chevron.right")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundColor(Paper.inkSecondary.opacity(0.6))
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 8)
            .background(Paper.ink.opacity(0.03))
            .cornerRadius(12)
        }
        .buttonStyle(ScaleButtonStyle())
    }
    
    // MARK: - Подсекции настроек
    @ViewBuilder
    var appLanguageSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("ai_language".localized(for: selectedLanguage))
                .font(PaperFont.font(size: 15, weight: .semibold))
                .foregroundColor(primaryTextColor)
            
            Text("ai_language_description".localized(for: selectedLanguage))
                .font(PaperFont.font(size: 13))
                .foregroundColor(Paper.inkSecondary)
                .lineSpacing(4)
            
            Picker("ai_language", selection: $selectedLanguage) {
                ForEach(AppLanguage.allCases) { language in
                    Text(language.displayName).tag(language)
                }
            }
            .pickerStyle(.segmented)
            .tint(Paper.ink)
            .padding(.vertical, 4)
            .onChange(of: selectedLanguage) { newLang in
                withAnimation(.spring(response: 0.35, dampingFraction: 0.8)) {
                    manager.setAppLanguage(newLang)
                    manager.forceRefreshUI()
                }
            }
            
            if selectedLanguage == .armenian {
                VStack(alignment: .leading, spacing: 8) {
                    HStack(spacing: 6) {
                        Image(systemName: "book.pages")
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundColor(selectedTheme.color)
                        Text("cards_translation_title".localized(for: selectedLanguage))
                            .font(PaperFont.font(size: 13, weight: .semibold))
                            .foregroundColor(primaryTextColor)
                    }
                    .padding(.top, 2)
                    
                    Text("cards_translation_desc".localized(for: selectedLanguage))
                        .font(PaperFont.font(size: 11.5))
                        .foregroundColor(Paper.inkSecondary)
                        .lineSpacing(3)
                    
                    Picker("cards_translation_title", selection: $selectedArmenianEdition) {
                        Text("edition_ararat_badge".localized(for: selectedLanguage))
                            .tag(ArmenianBibleEdition.ararat)
                        Text("edition_echmiadzin_badge".localized(for: selectedLanguage))
                            .tag(ArmenianBibleEdition.echmiadzin)
                    }
                    .pickerStyle(.segmented)
                    .tint(selectedTheme.color)
                    .onChange(of: selectedArmenianEdition) { newEd in
                        Haptics.impact(.soft)
                        manager.setArmenianEdition(newEd)
                        manager.forceRefreshUI()
                    }
                }
                .padding(12)
                .background(
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .fill(cardBackgroundColor)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .stroke(Paper.ink.opacity(0.08), lineWidth: 1)
                )
                .transition(.opacity.combined(with: .move(edge: .top)))
            }
        }
        .padding(.horizontal, 4)
    }
    
    @ViewBuilder
    var appearanceModeSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("appearance_section_title".localized(for: selectedLanguage))
                .font(PaperFont.font(size: 15, weight: .semibold))
                .foregroundColor(primaryTextColor)
            
            Picker("appearance_section_title", selection: $selectedAppearanceMode) {
                ForEach(AppAppearanceMode.allCases) { mode in
                    Text(mode.localizedName(for: selectedLanguage))
                        .tag(mode)
                }
            }
            .pickerStyle(.segmented)
            .tint(Paper.ink)
            .padding(.vertical, 4)
            .onChange(of: selectedAppearanceMode) { newMode in
                Haptics.impact(.light)
                manager.setAppearanceMode(newMode)
            }
        }
        .padding(.horizontal, 4)
    }

    /// Вид карточки стиха на Главной: выбранный действует и в светлой, и в тёмной теме
    @ViewBuilder
    var verseCardStyleSection: some View {
        let current = VerseCardStyle.resolved(verseCardStyleRaw)
        VStack(alignment: .leading, spacing: 10) {
            Text("verse_card_style_title".localized(for: selectedLanguage))
                .font(PaperFont.font(size: 15, weight: .semibold))
                .foregroundColor(primaryTextColor)

            HStack(spacing: 12) {
                ForEach(VerseCardStyle.allCases) { style in
                    let isSelected = current == style
                    Button {
                        Haptics.impact(.light)
                        verseCardStyleRaw = style.rawValue
                    } label: {
                        VStack(spacing: 8) {
                            VerseCardStyleSample(style: style)
                            Text(style.localizedName(for: selectedLanguage))
                                .font(PaperFont.font(size: 13, weight: isSelected ? .semibold : .regular))
                                .foregroundColor(isSelected ? primaryTextColor : Paper.inkSecondary)
                                .multilineTextAlignment(.center)
                        }
                        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
                        .padding(10)
                        .background(
                            RoundedRectangle(cornerRadius: 14, style: .continuous)
                                .fill(isSelected ? Paper.fillMuted : Paper.fillSubtle)
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: 14, style: .continuous)
                                .strokeBorder(isSelected ? Paper.gold : Paper.hairline, lineWidth: isSelected ? 1.5 : 1)
                        )
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityAddTraits(isSelected ? .isSelected : [])
                }
            }
            .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.horizontal, 4)
    }

    /// Вид Главной: список (как был) или квадратные плитки по две в ряд
    @ViewBuilder
    var homeLayoutSection: some View {
        let current = HomeLayoutStyle.resolved(homeLayoutRaw)
        VStack(alignment: .leading, spacing: 10) {
            Text("home_layout_title".localized(for: selectedLanguage))
                .font(PaperFont.font(size: 15, weight: .semibold))
                .foregroundColor(primaryTextColor)

            HStack(spacing: 12) {
                ForEach(HomeLayoutStyle.allCases) { style in
                    let isSelected = current == style
                    Button {
                        Haptics.impact(.light)
                        homeLayoutRaw = style.rawValue
                    } label: {
                        VStack(spacing: 8) {
                            HomeLayoutSample(style: style)
                            Text(style.localizedName(for: selectedLanguage))
                                .font(PaperFont.font(size: 13, weight: isSelected ? .semibold : .regular))
                                .foregroundColor(isSelected ? primaryTextColor : Paper.inkSecondary)
                                .multilineTextAlignment(.center)
                        }
                        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
                        .padding(10)
                        .background(
                            RoundedRectangle(cornerRadius: 14, style: .continuous)
                                .fill(isSelected ? Paper.fillMuted : Paper.fillSubtle)
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: 14, style: .continuous)
                                .strokeBorder(isSelected ? Paper.gold : Paper.hairline, lineWidth: isSelected ? 1.5 : 1)
                        )
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityAddTraits(isSelected ? .isSelected : [])
                }
            }
            .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.horizontal, 4)
    }

    @ViewBuilder
    var colorThemeSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("theme_section_title".localized(for: selectedLanguage))
                .font(PaperFont.font(size: 15, weight: .semibold))
                .foregroundColor(primaryTextColor)
            
            HStack(spacing: 16) {
                ForEach(AccentColorTheme.allCases) { theme in
                    let isSelected = selectedTheme == theme
                    // В светлой теме кружок показывает цвет, которым и правда рисуются кнопки на пергаменте
                    let swatch = colorScheme == .light ? theme.fillColor : Color(hex: theme.colorHex)
                    ZStack {
                        Circle()
                            .fill(swatch)
                            .frame(width: 40, height: 40)
                            .scaleEffect(isSelected ? 1.08 : 1.0)
                            .shadow(color: swatch.opacity(isSelected ? 0.45 : 0.2), radius: isSelected ? 6 : 4, y: 2)
                        
                        if isSelected {
                            Circle()
                                .stroke(primaryTextColor, lineWidth: 2)
                                .frame(width: 50, height: 50)
                                .transition(.scale.combined(with: .opacity))
                        }
                    }
                    .contentShape(Circle())
                    .onTapGesture {
                        Haptics.impact(.light)
                        withAnimation(.spring(response: 0.3, dampingFraction: 0.7)) {
                            selectedTheme = theme
                            manager.setAccentTheme(theme)
                        }
                    }
                }
            }
            .animation(.spring(response: 0.3, dampingFraction: 0.7), value: selectedTheme)
            .padding(.vertical, 6)
        }
        .padding(.horizontal, 4)
    }
    
    @ViewBuilder
    var appIconSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                VStack(alignment: .leading, spacing: 4) {
                    Text("settings_app_icon_title".localized(for: selectedLanguage))
                        .font(PaperFont.font(size: 15, weight: .semibold))
                        .foregroundColor(primaryTextColor)
                    
                    Text("settings_app_icon_subtitle".localized(for: selectedLanguage))
                        .font(PaperFont.font(size: 13))
                        .foregroundColor(Paper.inkSecondary)
                }
                
                Spacer()
            }
            
            if let errorMsg = appIconManager.errorMessage {
                HStack(spacing: 8) {
                    Image(systemName: "exclamationmark.triangle.fill")
                        .foregroundColor(Paper.gold)
                        .font(.system(size: 13))
                    Text(errorMsg)
                        .font(PaperFont.font(size: 12))
                        .foregroundColor(primaryTextColor)
                        .lineLimit(2)
                    Spacer()
                    Button("OK") {
                        appIconManager.clearError()
                    }
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundColor(selectedTheme.color)
                }
                .padding(10)
                .background(Paper.gold.opacity(0.12))
                .cornerRadius(10)
            }
            
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 14) {
                    ForEach(AppIconOption.allCases) { option in
                        let isSelected = appIconManager.currentOption == option
                        let isLocked = option.isPremium && !subscriptionManager.isPremium
                        
                        Button {
                            Haptics.impact(.soft)
                            
                            _ = withAnimation(.spring(response: 0.32, dampingFraction: 0.72)) {
                                appIconManager.selectIcon(option) {
                                    isShowingPaywall = true
                                }
                            }
                        } label: {
                            VStack(spacing: 8) {
                                ZStack(alignment: .topTrailing) {
                                    Image(option.assetPreviewName)
                                        .resizable()
                                        .aspectRatio(contentMode: .fit)
                                        .frame(width: 68, height: 68)
                                        .scaleEffect(isSelected ? 1.04 : 1.0)
                                        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                                        .overlay(
                                            RoundedRectangle(cornerRadius: 16, style: .continuous)
                                                .stroke(isSelected ? selectedTheme.color : (colorScheme == .light ? Paper.hairline : Color.white.opacity(0.15)), lineWidth: isSelected ? 2.5 : 1)
                                        )
                                        .shadow(color: isSelected ? selectedTheme.color.opacity(0.4) : Color.black.opacity(0.15), radius: isSelected ? 8 : 4, y: 3)
                                    
                                    if isSelected {
                                        ZStack {
                                            Circle()
                                                .fill(selectedTheme.color)
                                                .frame(width: 22, height: 22)
                                            Image(systemName: "checkmark")
                                                .font(.system(size: 11, weight: .semibold))
                                                .foregroundColor(Paper.onAccent)
                                        }
                                        .offset(x: 6, y: -6)
                                        .transition(.scale.combined(with: .opacity))
                                    } else if isLocked {
                                        ZStack {
                                            Circle()
                                                .fill(Paper.goldFill)
                                                .frame(width: 22, height: 22)
                                            Image(systemName: "lock.fill")
                                                .font(.system(size: 10, weight: .semibold))
                                                .foregroundColor(Paper.onGold)
                                        }
                                        .offset(x: 6, y: -6)
                                    }
                                }
                                
                                VStack(spacing: 2) {
                                    HStack(spacing: 4) {
                                        Text(option.title(for: selectedLanguage))
                                            .font(PaperFont.font(size: 12, weight: .semibold))
                                            .foregroundColor(primaryTextColor)
                                            .lineLimit(1)
                                        
                                        if option.isPremium {
                                            Text("PRO")
                                                .font(PaperFont.font(size: 8, weight: .semibold))
                                                .foregroundColor(Paper.gold)
                                                .padding(.horizontal, 4)
                                                .padding(.vertical, 1)
                                                .background(Paper.gold.opacity(0.18))
                                                .cornerRadius(4)
                                        }
                                    }
                                }
                                .frame(width: 80)
                            }
                            .padding(.vertical, 8)
                            .padding(.horizontal, 6)
                            .background(
                                RoundedRectangle(cornerRadius: 16, style: .continuous)
                                    .fill(isSelected ? selectedTheme.color.opacity(0.08) : Color.clear)
                            )
                        }
                        .buttonStyle(ScaleButtonStyle())
                    }
                }
                .padding(.horizontal, 4)
                .padding(.vertical, 4)
            }
        }
        .padding(.horizontal, 4)
    }
    
}

// MARK: - Набросок Главной для настроек: строки списком или квадратные плитки
private struct HomeLayoutSample: View {
    let style: HomeLayoutStyle

    private var tileFill: Color { Paper.fillMuted }

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: 10, style: .continuous)
        Group {
            if style == .list {
                VStack(spacing: 6) {
                    ForEach(0..<3, id: \.self) { _ in
                        HStack(spacing: 6) {
                            RoundedRectangle(cornerRadius: 3, style: .continuous)
                                .fill(Paper.gold.opacity(0.7))
                                .frame(width: 14, height: 14)
                            VStack(alignment: .leading, spacing: 3) {
                                Capsule().fill(Paper.inkSecondary).frame(width: 40, height: 3)
                                Capsule().fill(Paper.inkTertiary).frame(width: 28, height: 3)
                            }
                            Spacer(minLength: 0)
                        }
                        .padding(.horizontal, 6)
                        .frame(height: 20)
                        .background(RoundedRectangle(cornerRadius: 5, style: .continuous).fill(tileFill))
                    }
                }
                .padding(8)
            } else {
                VStack(spacing: 6) {
                    ForEach(0..<2, id: \.self) { _ in
                        HStack(spacing: 6) {
                            ForEach(0..<2, id: \.self) { _ in
                                VStack(alignment: .leading, spacing: 3) {
                                    RoundedRectangle(cornerRadius: 3, style: .continuous)
                                        .fill(Paper.gold.opacity(0.7))
                                        .frame(width: 12, height: 12)
                                    Spacer(minLength: 0)
                                    Capsule().fill(Paper.inkSecondary).frame(width: 30, height: 3)
                                    Capsule().fill(Paper.inkTertiary).frame(width: 22, height: 3)
                                }
                                .padding(6)
                                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                                .background(RoundedRectangle(cornerRadius: 5, style: .continuous).fill(tileFill))
                            }
                        }
                    }
                }
                .padding(8)
            }
        }
        .frame(width: 96, height: 88)
        .background(Paper.sheet)
        .clipShape(shape)
        .overlay(shape.strokeBorder(Paper.hairline, lineWidth: 1))
        .accessibilityHidden(true)
    }
}

// MARK: - Набросок карточки стиха для настроек: где фото, а где стих
/// Рама настоящая, уменьшенная (HomeVerseWindow.swift), вместо фото небо, вместо стиха полоски
private struct VerseCardStyleSample: View {
    let style: VerseCardStyle

    private static let size = CGSize(width: 96, height: 104)
    /// Сколько у вида «фото сверху» занимает само фото
    private static let photoHeight: CGFloat = 60

    private var sky: LinearGradient {
        LinearGradient(
            colors: [Color(red: 0.45, green: 0.58, blue: 0.74), Color(red: 0.07, green: 0.10, blue: 0.17)],
            startPoint: .top,
            endPoint: .bottom
        )
    }

    private func textLines(_ color: Color) -> some View {
        VStack(spacing: 5) {
            Capsule().fill(color).frame(width: 52, height: 3.5)
            Capsule().fill(color).frame(width: 60, height: 3.5)
            Capsule().fill(color).frame(width: 40, height: 3.5)
        }
    }

    var body: some View {
        VStack(spacing: 0) {
            if style == .full {
                sky
                    .padding(2)
                    .overlay(HomeWindowFrame(isClosed: true).equatable())
                    .overlay(alignment: .bottom) {
                        textLines(CinematicPalette.text)
                            .padding(.bottom, 14)
                    }
            } else {
                sky
                    .padding([.top, .horizontal], 2)
                    .overlay(HomeWindowFrame(isClosed: false).equatable())
                    .frame(height: Self.photoHeight)
                textLines(Paper.inkSecondary)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
        .frame(width: Self.size.width, height: Self.size.height)
        .background(
            HomeWindowCardShape()
                .fill(Paper.sheet)
                .overlay(HomeWindowCardShape().strokeBorder(Paper.hairline, lineWidth: 1))
        )
        .accessibilityHidden(true)
    }
}
