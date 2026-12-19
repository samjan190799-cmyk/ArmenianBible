import SwiftUI
import WidgetKit
import UniformTypeIdentifiers

struct ContentView: View {
    @ObservedObject var manager = BibleManager.shared
    @ObservedObject private var reviewManager = ReviewManager.shared
    @ObservedObject private var updateManager = AppUpdateManager.shared
    @Environment(\.scenePhase) private var scenePhase
    @State private var isShowingOnboarding = OnboardingState.shouldShow
    /// Экран подписки с бесплатной неделей, один раз после знакомства
    @State private var isShowingTrialOffer = false

    private var accentColor: Color {
        manager.accentTheme.color
    }

    /// Если бесплатной недели у человека нет (или App Store не ответил за несколько секунд, а человек уже пользуется
    /// приложением), ничего не показываем
    private func offerTrialAfterOnboarding() {
        guard OnboardingState.takeTrialOffer() else { return }
        let started = Date()
        let startTab = manager.activeTabSelection
        Task { @MainActor in
            let subscription = SubscriptionManager.shared
            if subscription.products.isEmpty {
                await subscription.requestProducts()
            } else {
                await subscription.refreshTrialEligibility()
            }
            guard Date().timeIntervalSince(started) < 5,
                  manager.activeTabSelection == startTab,
                  !updateManager.isForceUpdateRequired,
                  !subscription.isPremium,
                  subscription.yearlyTrialDays != nil else { return }
            isShowingTrialOffer = true
        }
    }

    /// Цвет выбранной вкладки: в тёмной теме — старое золото дизайн-системы, в светлой — акцент пользователя
    private var tabSelectionColor: Color {
        let accent = manager.accentTheme.uiColor
        return Color(uiColor: UIColor { traits in
            traits.userInterfaceStyle == .dark
                ? Paper.uiGold.resolvedColor(with: traits)
                : accent.resolvedColor(with: traits)
        })
    }

    var body: some View {
        ZStack {
            if UserDefaults.standard.string(forKey: "openTab") == "lockscreen" {
                iPadLockScreenShowcaseView()
            } else if UserDefaults.standard.string(forKey: "openTab") == "widgetposters" {
                WidgetPosterShowcaseView()
            } else if UserDefaults.standard.string(forKey: "openTab") == "noah" {
                // То же для «Ноева ковчега»: -noah_scene N -noah_t СЕКУНДА
                NoahStoryView(
                    debugScene: UserDefaults.standard.object(forKey: "noah_scene") == nil ? nil : UserDefaults.standard.integer(forKey: "noah_scene"),
                    debugSecond: UserDefaults.standard.double(forKey: "noah_t")
                )
            } else if UserDefaults.standard.string(forKey: "openTab") == "jonah" {
                // То же для «Ионы и кита»: -jonah_scene N -jonah_t СЕКУНДА
                JonahStoryView(
                    debugScene: UserDefaults.standard.object(forKey: "jonah_scene") == nil ? nil : UserDefaults.standard.integer(forKey: "jonah_scene"),
                    debugSecond: UserDefaults.standard.double(forKey: "jonah_t")
                )
            } else if UserDefaults.standard.string(forKey: "openTab") == "david" {
                // То же для «Давида и Голиафа»: -david_scene N -david_t СЕКУНДА
                DavidStoryView(
                    debugScene: UserDefaults.standard.object(forKey: "david_scene") == nil ? nil : UserDefaults.standard.integer(forKey: "david_scene"),
                    debugSecond: UserDefaults.standard.double(forKey: "david_t")
                )
            } else if UserDefaults.standard.string(forKey: "openTab") == "baptism" {
                // То же для «Крещения Господня»: -baptism_scene N -baptism_t СЕКУНДА
                BaptismStoryView(
                    debugScene: UserDefaults.standard.object(forKey: "baptism_scene") == nil ? nil : UserDefaults.standard.integer(forKey: "baptism_scene"),
                    debugSecond: UserDefaults.standard.double(forKey: "baptism_t")
                )
            } else if UserDefaults.standard.string(forKey: "openTab") == "nativity" {
                // Отладка для съёмки в CI: -nativity_scene N -nativity_t СЕКУНДА ставят мультфильм на паузу в этом кадре
                NativityStoryView(
                    debugScene: UserDefaults.standard.object(forKey: "nativity_scene") == nil ? nil : UserDefaults.standard.integer(forKey: "nativity_scene"),
                    debugSecond: UserDefaults.standard.double(forKey: "nativity_t")
                )
            } else {
                TabView(selection: $manager.activeTabSelection) {
                    // Акцент пользователя задаётся каждой вкладке отдельно: у самой панели свой цвет выбора.
                    // Подложка под панелью (sacredTabBarFade) — на прокручиваемых вкладках с плавным переходом,
                    // на экранах с нижней панелью ввода и навигацией — без него, чтобы не затенять кнопки.
                    HomeView()
                        .sacredTabBarFade()
                        .tint(accentColor)
                        .tabItem {
                            Label("tab_home".localized(for: manager.appLanguage), systemImage: "house")
                        }
                        .tag(0)
                    
                    FavoritesView()
                        .sacredTabBarFade()
                        .tint(accentColor)
                        .tabItem {
                            Label("tab_favorites".localized(for: manager.appLanguage), systemImage: "heart")
                        }
                        .tag(1)
                    
                    AIGuideView()
                        .sacredTabBarFade(reach: 0)
                        .tint(accentColor)
                        .tabItem {
                            Label("tab_ai_guide".localized(for: manager.appLanguage), systemImage: "sparkles")
                        }
                        .tag(2)
                    
                    BibleReaderView()
                        .sacredTabBarFade(reach: 0)
                        .tint(accentColor)
                        .tabItem {
                            Label("tab_bible".localized(for: manager.appLanguage), systemImage: "book.pages")
                        }
                        .tag(3)
                }
                .tint(tabSelectionColor)
                .preferredColorScheme(manager.appearanceMode.colorScheme)
                // Статистика: какие вкладки открывают (Funnel, анонимно)
                .onChange(of: manager.activeTabSelection) { tab in
                    let names = [0: "tab_home", 1: "tab_favorites", 2: "tab_ai", 3: "tab_bible"]
                    if let name = names[tab] {
                        Funnel.track("feature_used", ["feature": name])
                    }
                }
                .onAppear {
                    if let tabArg = UserDefaults.standard.string(forKey: "openTab") {
                        if tabArg == "favorites" { manager.activeTabSelection = 1 }
                        else if tabArg == "ai" { manager.activeTabSelection = 2 }
                        else if tabArg == "bible" { manager.activeTabSelection = 3 }
                        else if tabArg == "narek" { manager.openNarekatsi() }

                        #if DEBUG || targetEnvironment(simulator)
                        // Проверка перехода по ссылке на стих в CI: -openTab bibleverse -bible_book N -bible_chapter N -bible_verse N
                        if tabArg == "bibleverse" {
                            let defaults = UserDefaults.standard
                            manager.openBibleReader(
                                bookId: defaults.integer(forKey: "bible_book"),
                                chapter: defaults.integer(forKey: "bible_chapter"),
                                verse: defaults.integer(forKey: "bible_verse")
                            )
                        }
                        #endif
                    }
                }
            }
            
            // Этот слой закрывает только первый кадр при запуске: листы и алерты ложатся поверх него.
            // От них приложение закрывает замок в отдельном окне (AppLockWindow.swift)
            if manager.isBiometricLockEnabled && !manager.isAppUnlocked {
                BiometricLockOverlayView(manager: manager)
                    .transition(.opacity.combined(with: .scale(scale: 0.98)))
                    .zIndex(999)
            }
            
            // 🚨 Окно обязательного принудительного обновления приложения
            if updateManager.isForceUpdateRequired {
                ForceUpdateOverlayView()
                    .transition(.opacity.combined(with: .scale(scale: 0.98)))
                    .zIndex(1000)
            }
        }
        .animation(.easeInOut(duration: 0.25), value: manager.isAppUnlocked)
        .animation(.spring(response: 0.4, dampingFraction: 0.8), value: updateManager.isForceUpdateRequired)
        .fullScreenCover(isPresented: $isShowingOnboarding, onDismiss: { offerTrialAfterOnboarding() }) {
            OnboardingView()
        }
        // На своём фоне, как и окно обновления ниже: на самом элементе уже висят знакомство и алерт
        .background(
            Color.clear.sheet(isPresented: $isShowingTrialOffer) {
                PaywallView(source: "onboarding")
                    .preferredColorScheme(manager.appearanceMode.colorScheme)
            }
        )
        .alert(
            manager.appLanguage.pick(hy: "Առավոտյան համար", ru: "Утренний стих", en: "A morning verse"),
            isPresented: $manager.isShowingMorningVerseOffer
        ) {
            Button(manager.appLanguage.pick(hy: "Միացնել", ru: "Включить", en: "Turn on")) {
                manager.enableMorningVerseAtEight()
                Funnel.track("feature_used", ["feature": "notify_offer_accepted"])
            }
            Button(manager.appLanguage.pick(hy: "Ոչ հիմա", ru: "Не сейчас", en: "Not now"), role: .cancel) {}
        } message: {
            Text(manager.appLanguage.pick(
                hy: "Ամեն առավոտ ժամը 8:00-ին մեկ համար՝ օրը սկսելու համար: Ժամը կարելի է փոխել Կարգավորումներում:",
                ru: "Один стих каждое утро в 8:00, чтобы начать день. Время можно поменять в «Настройках».",
                en: "One verse every morning at 8:00 to start the day. You can change the time in Settings."
            ))
        }
        // Два окна на одном элементе не уживаются (SwiftUI показывает только последнее), поэтому окно обновления висит на своём фоне
        .background(
            Color.clear.alert(
            manager.appLanguage.pick(hy: "Նոր տարբերակ", ru: "Вышла новая версия", en: "A new version is available"),
            isPresented: $updateManager.isSoftUpdateSuggested
        ) {
            Button(manager.appLanguage.pick(hy: "Թարմացնել", ru: "Обновить", en: "Update")) {
                updateManager.dismissSoftUpdate()
                updateManager.openAppStore()
            }
            Button(manager.appLanguage.pick(hy: "Հետո", ru: "Позже", en: "Later"), role: .cancel) {
                updateManager.dismissSoftUpdate()
            }
        } message: {
            Text(manager.appLanguage.pick(
                hy: "Luys-ի \(updateManager.availableVersion) տարբերակը հասանելի է App Store-ում:",
                ru: "Версия \(updateManager.availableVersion) уже в App Store.",
                en: "Version \(updateManager.availableVersion) is available on the App Store."
            ))
        }
        )
        .onChange(of: scenePhase) { newPhase in
            if newPhase == .background {
                manager.lockApp()
            } else if newPhase == .active {
                SubscriptionManager.shared.refreshEntitlements()
                if manager.isBiometricLockEnabled && !manager.isAppUnlocked {
                    manager.authenticateWithBiometrics()
                }
                updateManager.checkForUpdates(language: manager.appLanguage)
                CandleIslandManager.shared.sync(with: CandleManager.shared.activeCandles, language: manager.appLanguage)
                // Уведомления ставятся на несколько недель вперёд и раньше обновлялись только при холодном запуске:
                // если приложение неделями жило в памяти, напоминания заканчивались, хотя человек открывал его каждый день
                manager.scheduleDailyNotifications()
            }
        }
        .onAppear {
            if manager.isBiometricLockEnabled && !manager.isAppUnlocked {
                manager.authenticateWithBiometrics()
            }
            updateManager.checkForUpdates(language: manager.appLanguage)
            CandleIslandManager.shared.sync(with: CandleManager.shared.activeCandles, language: manager.appLanguage)
        }
    }
}

// MARK: - Экран блокировки Face ID / Touch ID (Biometric Lock Overlay)
struct BiometricLockOverlayView: View {
    @ObservedObject var manager: BibleManager
    @Environment(\.colorScheme) private var colorScheme
    @State private var isPulsing = false
    
    private var accentColor: Color {
        manager.accentTheme.color
    }
    
    var body: some View {
        ZStack {
            // Непрозрачная бумага: скрывает содержимое приложения до разблокировки
            PaperBackground()
            
            VStack(spacing: 28) {
                Spacer()
                
                // Иконка Face ID с пульсирующим свечением
                ZStack {
                    Circle()
                        .fill(accentColor.opacity(isPulsing ? 0.22 : 0.10))
                        .frame(width: 110, height: 110)
                        .scaleEffect(isPulsing ? 1.08 : 0.95)
                    
                    Circle()
                        .stroke(accentColor.opacity(0.3), lineWidth: 2)
                        .frame(width: 90, height: 90)
                    
                    Image(systemName: "faceid")
                        .font(.system(size: 46, weight: .semibold))
                        .foregroundColor(accentColor)
                }
                .onAppear {
                    withAnimation(.easeInOut(duration: 1.6).loops(autoreverses: true)) {
                        isPulsing = true
                    }
                }
                
                VStack(spacing: 10) {
                    Text("app_locked_title".localized(for: manager.appLanguage))
                        .font(PaperFont.font(size: 22, weight: .semibold))
                        .foregroundColor(Paper.ink)
                        .multilineTextAlignment(.center)
                    
                    Text("app_locked_subtitle".localized(for: manager.appLanguage))
                        .font(PaperFont.font(size: 14))
                        .foregroundColor(Paper.inkSecondary)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 32)
                }
                
                Spacer()
                
                // Кнопка разблокировки
                Button {
                    manager.triggerHapticImpact(.medium)
                    manager.authenticateWithBiometrics()
                } label: {
                    HStack(spacing: 10) {
                        Image(systemName: "lock.open.fill")
                            .font(.system(size: 16, weight: .semibold))
                        Text("unlock_app_btn".localized(for: manager.appLanguage))
                            .font(PaperFont.font(size: 16, weight: .semibold))
                    }
                    .foregroundColor(Paper.onAccent)
                    .frame(maxWidth: .infinity)
                    .frame(height: 52)
                    .background(Paper.accentFill)
                    .cornerRadius(16)
                    .shadow(color: Paper.shadow, radius: 10, y: 4)
                }
                .padding(.horizontal, 36)
                .padding(.bottom, 40)
            }
        }
    }
}

struct HomeView: View {
    @ObservedObject var manager = BibleManager.shared
    @ObservedObject private var subscriptionManager = SubscriptionManager.shared
    @ObservedObject private var reviewManager = ReviewManager.shared
    @State private var animateVerse = false
    /// Фотография за стихом дня (CinematicQuoteBackdrop.swift): подбирается по смыслу стиха
    @State private var verseBackdrop: QuoteBackdropChoice? = nil
    @State private var verseBackdropKey: String? = nil
    @AppStorage(VerseCardStyle.storageKey) private var verseCardStyleRaw: String = ""
    /// Список или плитки (HomeTilesLayout.swift): выбор в Настройках
    @AppStorage(HomeLayoutStyle.storageKey) private var homeLayoutRaw: String = ""
    @State private var isHeartBouncing = false
    @State private var isSparkBurstActive = false
    @State private var cardFlipAngle: Double = 0.0
    @State private var isShowingSettings = false
    @State private var isShowingReadingPlans = false
    @State private var isShowingQuiz = false
    @State private var isShowingCalendar = false
    @State private var isShowingSanctuary = false
    @State private var isShowingPomegranateSanctuary = false
    @State private var isShowingPaywall = false
    /// Только для снимков экрана подписки в CI (-openTab paywall -paywall_source …); у людей всегда nil
    @State private var debugPaywallSource: String? = nil
    @State private var manuscriptLaunch: ManuscriptLaunch? = nil
    /// Вызов на дуэль или итог дуэли, пришедшие по ссылке: открываются в викторине
    @State private var incomingDuel: QuizDuel? = nil
    @State private var incomingRoom: String? = nil
    @State private var isShowingCodex = false
    @State private var isShowingConsolation = false
    @State private var isShowingSanctuaryMap = false
    /// Список «Мультфильмы по Библии» (CartoonLibrary.swift)
    @State private var isShowingCartoons = false
    /// Мультфильм, открытый подсказкой в шапке прямо в плеере, без списка
    @State private var playingCartoon: CartoonStory?
    @State private var isShowingPuzzle = false
    @State private var isShowingPrayerHours = false
    @State private var isShowingRecap = false
    /// «Основы веры» (FaithBasicsView.swift)
    @State private var isShowingFaithBasics = false
    /// «Личный путь» (PersonalPathView.swift)
    @State private var isShowingPersonalPath = false
    /// «Стих по фото» (PhotoVerseView.swift)
    @State private var isShowingPhotoVerse = false
    /// Пока несут карточку раздела, главный экран не листается (HomeSectionReorder.swift)
    @State private var isReorderingSections = false

    // Переменные для обработки ошибок ИИ
    @State private var showingErrorAlert = false
    @State private var errorMessage = ""
    @State private var showingNoKeyAlert = false
    
    // Переменные для экспорта картинок
    @State private var shareItem: ShareItem? = nil
    @State private var isShowingWallpaperMaker = false
    
    @Environment(\.colorScheme) private var colorScheme
    
    // MARK: - Палитра «Бумага и чернила» (см. PaperTheme.swift)
    private var accentColor: Color {
        manager.accentTheme.color
    }

    private var secondaryAccentColor: Color {
        Paper.inkSecondary
    }

    private var cardBackgroundColor: Color {
        Paper.sheet
    }

    private var cardBorderColor: LinearGradient {
        LinearGradient(colors: [Paper.hairline, Paper.hairline], startPoint: .top, endPoint: .bottom)
    }

    private var primaryTextColor: Color {
        Paper.ink
    }

    /// Дата в шапке: «Вторник, 29 сентября»
    private var todayTitle: String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: manager.appLanguage.localeCode)
        formatter.setLocalizedDateFormatFromTemplate("EEEEdMMMM")
        return formatter.string(from: Date())
    }

    // MARK: - Стих дня
    // Два вида на выбор в настройках (VerseCardStyle):
    // на всю карточку — кадр-фотография по смыслу стиха, поверх него текст;
    // фото сверху — «миниатюра» рукописи: под золотой чертой стих чернилами на листе цвета темы.
    // Без выбора в тёмной теме первый, в светлой второй.

    private var isVerseMiniature: Bool {
        VerseCardStyle.resolved(verseCardStyleRaw, isLightTheme: colorScheme == .light) == .photoTop
    }

    private var verseReferenceColor: Color {
        isVerseMiniature ? Paper.cinnabar : CinematicPalette.gold
    }

    private var verseReferenceFill: Color {
        isVerseMiniature ? Color.clear : Color.black.opacity(0.28)
    }

    private var verseIconColor: Color {
        isVerseMiniature ? Paper.inkSecondary : CinematicPalette.secondary
    }

    @ViewBuilder
    private var verseCardSurface: some View {
        let shape = RoundedRectangle(cornerRadius: 22, style: .continuous)
        if isVerseMiniature {
            VStack(spacing: 0) {
                // Высота фото задана пустым слоем: он же принимает нажатия, а само фото,
                // которое шире своей рамки, нажатий не перехватывает и не задевает шапку
                Color.clear
                    .frame(height: 206)
                    .contentShape(Rectangle())
                    .background(
                        CinematicQuoteBackground(choice: verseBackdrop, scrim: false)
                            .allowsHitTesting(false)
                    )
                    .clipped()
                Rectangle()
                    .fill(Paper.goldFill)
                    .frame(height: 2)
                verseCardContent
                    .padding(.horizontal, 24)
                    .padding(.top, 16)
                    .padding(.bottom, 12)
            }
            .frame(maxWidth: .infinity)
            .background(
                LinearGradient(colors: [SanctuaryPalette.surfaceLit, SanctuaryPalette.surface], startPoint: .top, endPoint: .bottom)
            )
            .clipShape(shape)
            .overlay(shape.strokeBorder(SanctuaryPalette.border, lineWidth: 1))
            .background(shape.fill(SanctuaryPalette.surface).shadow(color: Paper.shadow, radius: 12, x: 0, y: 8))
        } else {
            verseCardContent
                .padding(.horizontal, 26)
                .padding(.top, 30)
                .padding(.bottom, 14)
                // Карточка не ниже 420 pt: фото должно читаться как кадр, а не как полоска за текстом.
                // Длинный стих растягивает её дальше, содержимое остаётся по центру кадра.
                .frame(maxWidth: .infinity, minHeight: 420)
                .background(CinematicQuoteBackground(choice: verseBackdrop))
                .clipShape(shape)
                .overlay(shape.strokeBorder(CinematicPalette.gold.opacity(0.22), lineWidth: 1))
                .shadow(color: Color.black.opacity(0.45), radius: 18, x: 0, y: 10)
                .environment(\.colorScheme, .dark)
        }
    }

    private var verseCard: some View {
        verseCardSurface
            .padding(.horizontal, 20)
            .onAppear {
                if verseBackdrop == nil {
                    verseBackdrop = QuoteBackdrop.choice(for: manager.currentVerse)
                    verseBackdropKey = manager.currentVerse.rotationKey
                }
            }
            .onChange(of: manager.currentVerse) { verse in
                // Тот же стих (например, пересобранный с новым id) оставляет свой кадр;
                // новый стих не получает кадр предыдущего, чтобы смена была видна
                let key = verse.rotationKey
                guard key != verseBackdropKey else { return }
                verseBackdrop = QuoteBackdrop.choice(for: verse, avoiding: verseBackdrop?.imageName)
                verseBackdropKey = key
            }
            .onTapGesture {
                triggerHaptic(.light)
                Funnel.track("feature_used", ["feature": "verse_next"])

                // Стих растворяется и проступает новым, как чернила на странице
                if PaperMotion.reduceMotion {
                    manager.selectRandomVerse()
                    return
                }
                withAnimation(.easeOut(duration: 0.2)) {
                    animateVerse = false
                }
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.22) {
                    manager.selectRandomVerse()
                    withAnimation(PaperMotion.appear) {
                        animateVerse = true
                    }
                }
            }
            .staggeredEntrance(index: 0)
    }

    private var verseCardContent: some View {
        VStack(spacing: isVerseMiniature ? 14 : 18) {
            PaperOrnament()

            Text(manager.currentVerse.text)
                .font(PaperFont.font(size: 23))
                .foregroundColor(isVerseMiniature ? Paper.ink : CinematicPalette.text)
                .multilineTextAlignment(.center)
                .lineSpacing(7)
                .padding(.horizontal, 4)
                .fixedSize(horizontal: false, vertical: true)
                .shadow(color: isVerseMiniature ? Color.clear : CinematicPalette.textShadow, radius: 10, x: 0, y: 2)
                .opacity(animateVerse ? 1 : 0)
                .offset(y: animateVerse ? 0 : 15)

            // Подпись стиха: если это место из Библии (или строка «в духе Нарекаци»), по нажатию открывается глава на этом стихе
            Group {
                if ScriptureLocator.canOpen(manager.currentVerse) {
                    Button {
                        triggerHaptic(.light)
                        ScriptureLocator.open(manager.currentVerse)
                    } label: {
                        HStack(spacing: 5) {
                            Text(manager.currentVerse.reference.uppercased())
                                .font(PaperFont.font(size: 13, weight: .semibold))
                                .tracking(1.6)
                            Image(systemName: "chevron.right")
                                .font(.system(size: 10, weight: .semibold))
                        }
                        .foregroundColor(verseReferenceColor)
                        .padding(.horizontal, 14)
                        .padding(.vertical, 8)
                        .background(Capsule().fill(verseReferenceFill))
                        .overlay(Capsule().strokeBorder(isVerseMiniature ? Paper.hairline : CinematicPalette.gold.opacity(0.35), lineWidth: 0.8))
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(FluidSpringButtonStyle(scaleDown: 0.94))
                } else {
                    Text(manager.currentVerse.reference.uppercased())
                        .font(PaperFont.font(size: 13, weight: .semibold))
                        .tracking(1.6)
                        .foregroundColor(verseReferenceColor)
                        .padding(.horizontal, 14)
                        .padding(.vertical, 8)
                        .background(Capsule().fill(verseReferenceFill))
                }
            }
            .shadow(color: isVerseMiniature ? Color.clear : CinematicPalette.textShadow, radius: 6, x: 0, y: 1)
            .opacity(animateVerse ? 1 : 0)
            .offset(y: animateVerse ? 0 : 10)

            Rectangle()
                .fill(isVerseMiniature ? Paper.hairline : CinematicPalette.hairline)
                .frame(height: 1)
                .padding(.top, 4)

            // Кнопки управления стихом: Избранное, Обои, Поделиться
            HStack(spacing: 0) {
                // 1. Кнопка Лайка (Избранное) с упругой пружинной анимацией и золотым салютом
                Button {
                    triggerHaptic(.soft)
                    withAnimation(.spring(response: 0.28, dampingFraction: 0.5)) {
                        if manager.isFavorite(manager.currentVerse) {
                            manager.removeFromFavorites(manager.currentVerse)
                            Funnel.track("feature_used", ["feature": "verse_unfavorite"])
                        } else {
                            manager.addToFavorites(manager.currentVerse)
                            Funnel.track("feature_used", ["feature": "verse_favorite"])
                            isHeartBouncing = true
                            isSparkBurstActive = true
                            DispatchQueue.main.asyncAfter(deadline: .now() + 0.55) {
                                isSparkBurstActive = false
                            }
                        }
                    }
                    if isHeartBouncing {
                        DispatchQueue.main.asyncAfter(deadline: .now() + 0.28) {
                            withAnimation(.easeOut(duration: 0.15)) {
                                isHeartBouncing = false
                            }
                        }
                    }
                } label: {
                    ZStack {
                        Image(systemName: manager.isFavorite(manager.currentVerse) ? "heart.fill" : "heart")
                            .symbolReplace()
                            .font(.system(size: 18, weight: .regular))
                            .foregroundColor(manager.isFavorite(manager.currentVerse) ? verseReferenceColor : verseIconColor)
                            .scaleEffect(isHeartBouncing ? 1.35 : 1.0)

                        GoldenSparkBurstView(isTriggered: isSparkBurstActive)
                    }
                    .frame(maxWidth: .infinity, minHeight: 44)
                    .contentShape(Rectangle())
                }
                .buttonStyle(FluidSpringButtonStyle(scaleDown: 0.88))

                // 2. Кнопка «На пергаменте»: этот же стих на странице армянского манускрипта
                Button {
                    triggerHaptic(.soft)
                    Funnel.track("feature_used", ["feature": "verse_vellum"])
                    manuscriptLaunch = ManuscriptLaunch(source: .curated(first: ManuscriptPage.from(verse: manager.currentVerse, language: manager.appLanguage)))
                } label: {
                    Image(systemName: "scroll")
                        .font(.system(size: 18, weight: .regular))
                        .foregroundColor(verseIconColor)
                        .frame(maxWidth: .infinity, minHeight: 44)
                        .contentShape(Rectangle())
                }
                .buttonStyle(FluidSpringButtonStyle(scaleDown: 0.88))
                .accessibilityLabel(Text(ManuscriptText.pick(manager.appLanguage, hy: "Մագաղաթի վրա", ru: "На пергаменте", en: "On vellum")))

                // 3. Кнопка Генератора Обоев для LockScreen
                Button {
                    triggerHaptic(.soft)
                    Funnel.track("feature_used", ["feature": "wallpaper_open"])
                    isShowingWallpaperMaker = true
                } label: {
                    Image(systemName: "photo.artframe")
                        .font(.system(size: 18, weight: .regular))
                        .foregroundColor(verseIconColor)
                        .frame(maxWidth: .infinity, minHeight: 44)
                        .contentShape(Rectangle())
                }
                .buttonStyle(FluidSpringButtonStyle(scaleDown: 0.88))

                // 4. Кнопка Поделиться открыткой
                Button {
                    triggerHaptic(.soft)
                    Funnel.track("feature_used", ["feature": "verse_share"])
                    shareVerseAsImage()
                } label: {
                    Image(systemName: "square.and.arrow.up")
                        .font(.system(size: 18, weight: .regular))
                        .foregroundColor(verseIconColor)
                        .frame(maxWidth: .infinity, minHeight: 44)
                        .contentShape(Rectangle())
                }
                .buttonStyle(FluidSpringButtonStyle(scaleDown: 0.88))
            }
            .opacity(animateVerse ? 1 : 0)
        }
    }

    var body: some View {
        ZStack {
            // MARK: - Фон: тот же, что на всех экранах (SanctuaryAtmosphere.swift)
            SanctuaryBackground()

            ScrollView(showsIndicators: false) {
                VStack(spacing: 24) {
                    // MARK: - Шапка: дата с подсказками по очереди (HomeHeaderTicker.swift) и кнопка настроек
                    HStack(alignment: .center, spacing: 12) {
                        HomeHeaderTicker(dateTitle: todayTitle, language: manager.appLanguage) { hint in
                            openHint(hint)
                        }

                        Button {
                            triggerHaptic(.light)
                            Funnel.track("feature_used", ["feature": "settings_open"])
                            isShowingSettings.toggle()
                        } label: {
                            Image(systemName: "gearshape")
                                .font(.system(size: 18, weight: .regular))
                                .foregroundColor(Paper.inkSecondary)
                                .frame(width: 40, height: 40)
                                .background(Circle().fill(SanctuaryPalette.surface))
                                .overlay(Circle().strokeBorder(SanctuaryPalette.border, lineWidth: 1))
                        }
                        .buttonStyle(FluidSpringButtonStyle(scaleDown: 0.90))
                        .accessibilityLabel(Text("settings_title".localized(for: manager.appLanguage)))
                    }
                    .padding(.horizontal, 24)
                    .padding(.top, 10)

                    // MARK: - Стих дня (см. `verseCard`)
                    verseCard
                    
                    Spacer()
                        .frame(height: 6)
                    
                    if HomeLayoutStyle.resolved(homeLayoutRaw) == .tiles {
                        // Плитки: те же разделы в том же порядке, по две в ряд (HomeTilesLayout.swift).
                        // Плитку можно перетащить за три точки в углу: HomeTilesReorder.swift
                        HomeTilesGrid(language: manager.appLanguage, isReordering: $isReorderingSections) { section in
                            sectionCard(section)
                        }
                    } else {
                        // Разделы переставляются за ручку (три точки в углу карточки): HomeSectionReorder.swift
                        HomeReorderableSections(language: manager.appLanguage, isReordering: $isReorderingSections) { section in
                            sectionCard(section)
                        }
                    }
                }
                .padding(.bottom, 30)
                .frame(maxWidth: 680)
                .frame(maxWidth: .infinity)
            }
            // Пока несут карточку раздела, палец не должен листать страницу (iOS 16 и новее)
            .scrollDisabled(isReorderingSections)
        }
        .environment(\.locale, Locale(identifier: manager.appLanguage.localeCode))
        .modifier(CandleIslandPreviewHook())
        .onAppear {
            if let tabArg = UserDefaults.standard.string(forKey: "openTab") {
                if tabArg == "calendar" {
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) {
                        isShowingCalendar = true
                    }
                } else if tabArg == "quiz" {
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) {
                        isShowingQuiz = true
                    }
                } else if tabArg == "settings" {
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) {
                        isShowingSettings = true
                    }
                } else if tabArg == "wallpaper" {
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) {
                        isShowingWallpaperMaker = true
                    }
                } else if tabArg == "tree" {
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) {
                        isShowingPomegranateSanctuary = true
                    }
                } else if tabArg == "consolation" {
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) {
                        isShowingConsolation = true
                    }
                } else if tabArg == "map" {
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) {
                        isShowingSanctuaryMap = true
                    }
                } else if tabArg == "sanctuary" {
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) {
                        isShowingSanctuary = true
                    }
                } else if tabArg == "manuscript" {
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) {
                        manuscriptLaunch = ManuscriptLaunch(source: ManuscriptPage.debugSource(fallbackLanguage: manager.appLanguage))
                    }
                }
                #if DEBUG || targetEnvironment(simulator)
                // Для снимков в CI: экран подписки с нужным источником (см. .github/workflows/paywall-shots.yml)
                if tabArg == "paywall" {
                    debugPaywallSource = UserDefaults.standard.string(forKey: "paywall_source")
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) {
                        isShowingPaywall = true
                    }
                }
                // Для съёмки в CI (только симулятор и отладочная сборка): игра «Собери стих», подробности в VersePuzzleView.applyDebugLaunch
                if tabArg == "puzzle" {
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) {
                        isShowingPuzzle = true
                    }
                }
                // Для снимков в App Store: «Основы веры» и «Молитвы по часам»
                if tabArg == "faith" {
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) {
                        isShowingFaithBasics = true
                    }
                }
                if tabArg == "prayers" {
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) {
                        isShowingPrayerHours = true
                    }
                }
                // Для снимков в App Store: список «Мультфильмы по Библии»
                if tabArg == "cartoons" {
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) {
                        isShowingCartoons = true
                    }
                }
                #endif
                UserDefaults.standard.removeObject(forKey: "openTab")
            }
            withAnimation(.spring(response: 0.5, dampingFraction: 0.8)) {
                animateVerse = true
            }
            // Перепланируем уведомления на неделю вперед при открытии
            manager.scheduleDailyNotifications()
        }
        .sheet(isPresented: $isShowingPaywall) {
            PaywallView(source: debugPaywallSource ?? "home")
        }
        .sheet(isPresented: $isShowingSettings) {
            SettingsView(isPresented: $isShowingSettings)
        }
        .sheet(isPresented: $isShowingReadingPlans) {
            ReadingPlansCatalogView()
                .preferredColorScheme(manager.appearanceMode.colorScheme)
        }
        .sheet(isPresented: $isShowingQuiz, onDismiss: { incomingDuel = nil; incomingRoom = nil }) {
            BibleQuizView(incomingDuel: incomingDuel, incomingRoom: incomingRoom)
        }
        .sheet(isPresented: $isShowingCalendar) {
            ChurchCalendarView()
        }
        .sheet(isPresented: $isShowingSanctuary) {
            PrayerSanctuaryView()
        }
        .sheet(isPresented: $isShowingPomegranateSanctuary) {
            PomegranateSanctuarySheetView()
        }
        .sheet(isPresented: $isShowingWallpaperMaker) {
            BibleWallpaperMakerView(verse: manager.currentVerse)
        }
        .sheet(isPresented: $reviewManager.isShowingReviewSheet) {
            ReviewPromptSheetView()
        }
        .sheet(item: $shareItem) { item in
            ActivityView(activityItems: [item.image])
        }
        .sheet(isPresented: $isShowingCodex) {
            ManuscriptLibraryView { opened in
                // Библиотека сама закрывается после выбора; мастерская открывается, когда она уйдёт
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.45) {
                    manuscriptLaunch = ManuscriptLaunch(source: .curated(first: opened))
                }
            }
        }
        .fullScreenCover(item: $manuscriptLaunch) { launch in
            ManuscriptStudioView(source: launch.source)
        }
        .fullScreenCover(item: $playingCartoon) { story in
            CartoonStoryView(story: story)
        }
        .sheet(isPresented: $isShowingCartoons) {
            CartoonLibraryView()
                .preferredColorScheme(manager.appearanceMode.colorScheme)
        }
        .sheet(isPresented: $isShowingConsolation) {
            NarekConsolationView()
                .preferredColorScheme(manager.appearanceMode.colorScheme)
        }
        .sheet(isPresented: $isShowingSanctuaryMap) {
            SanctuaryMapView()
                .preferredColorScheme(manager.appearanceMode.colorScheme)
        }
        .modifier(HomeNewFeatureSheets(
            isShowingPuzzle: $isShowingPuzzle,
            isShowingPrayerHours: $isShowingPrayerHours,
            isShowingRecap: $isShowingRecap,
            colorScheme: manager.appearanceMode.colorScheme
        ))
        .modifier(FaithBasicsSheet(
            isPresented: $isShowingFaithBasics,
            colorScheme: manager.appearanceMode.colorScheme
        ))
        .modifier(PersonalPathSheet(
            isPresented: $isShowingPersonalPath,
            colorScheme: manager.appearanceMode.colorScheme
        ))
        .modifier(PhotoVerseSheet(
            isPresented: $isShowingPhotoVerse,
            colorScheme: manager.appearanceMode.colorScheme
        ))
        .modifier(HomeVisitMarks(
            candle: isShowingSanctuary,
            manuscript: isShowingCodex,
            quiz: isShowingQuiz,
            calendar: isShowingCalendar
        ))
        .onReceive(PomegranateTreeManager.shared.$isShowingSanctuarySheet) { show in
            if show {
                isShowingPomegranateSanctuary = true
                PomegranateTreeManager.shared.isShowingSanctuarySheet = false
            }
        }
        .alert("alert_empty_key_title".localized(for: manager.appLanguage), isPresented: $showingNoKeyAlert) {
            Button("alert_ok_button".localized(for: manager.appLanguage), role: .cancel) {
                isShowingSettings = true
            }
        } message: {
            Text(String(format: "alert_empty_key_message".localized(for: manager.appLanguage), manager.activeProvider.displayName))
        }
        .alert("alert_error_title".localized(for: manager.appLanguage), isPresented: $showingErrorAlert) {
            Button("alert_ok_button".localized(for: manager.appLanguage), role: .cancel) {}
        } message: {
            Text(errorMessage)
        }
        .onOpenURL { url in
            if url.scheme == "armenianbible" {
                if let candleId = CandlePrayerRouter.litCandleId(from: url) {
                    // Кнопка «Помолиться» на свече в острове и на экране блокировки
                    triggerHaptic(.soft)
                    CandlePrayerRouter.shared.open(candleId)
                } else if url.host == "sanctuary" || url.host == "candle" {
                    triggerHaptic(.soft)
                    manager.activeTabSelection = 0
                    isShowingSanctuary = true
                } else if url.host == "tree" || url.host == "pomegranate" {
                    triggerHaptic(.soft)
                    manager.activeTabSelection = 0
                    isShowingPomegranateSanctuary = true
                } else if url.host == "next-verse" {
                    triggerHaptic(.soft)
                    manager.activeTabSelection = 0
                    withAnimation(.easeOut(duration: 0.18)) {
                        animateVerse = false
                    }
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.18) {
                        manager.selectRandomVerse()
                        withAnimation(.spring(response: 0.4, dampingFraction: 0.8)) {
                            animateVerse = true
                        }
                    }
                } else if url.host == "ref" {
                    // Нажатие на виджет экрана блокировки: armenianbible://ref?en=John%2014:27&ru=…&hy=…
                    // Место находим по подписи цитаты, как при нажатии на подпись в приложении. Нет места в Библии: просто главный экран
                    let items = URLComponents(url: url, resolvingAgainstBaseURL: true)?.queryItems ?? []
                    func value(_ name: String) -> String { items.first(where: { $0.name == name })?.value ?? "" }
                    let verse = BibleVerse(textHy: "", textRu: "", textEn: "", refHy: value("hy"), refRu: value("ru"), refEn: value("en"))
                    triggerHaptic(.soft)
                    if !ScriptureLocator.open(verse) {
                        manager.activeTabSelection = 0
                    }
                } else if url.host == "read" {
                    // Парсим параметры: armenianbible://read?bookId=43&chapter=3&verse=16
                    guard let components = URLComponents(url: url, resolvingAgainstBaseURL: true),
                          let queryItems = components.queryItems else { return }
                    
                    let bookIdStr = queryItems.first(where: { $0.name == "bookId" })?.value
                    let chapterStr = queryItems.first(where: { $0.name == "chapter" })?.value
                    let verseStr = queryItems.first(where: { $0.name == "verse" })?.value
                    
                    if let bIdStr = bookIdStr, let bId = Int(bIdStr),
                       let cStr = chapterStr, let chapter = Int(cStr) {
                        triggerHaptic(.soft)

                        manager.openBibleReader(bookId: bId, chapter: chapter, verse: verseStr.flatMap { Int($0) })
                    }
                } else if url.host == "tab" {
                    if let components = URLComponents(url: url, resolvingAgainstBaseURL: true),
                       let tabStr = components.queryItems?.first(where: { $0.name == "id" })?.value,
                       let tabInt = Int(tabStr) {
                        manager.activeTabSelection = tabInt
                    }
                } else if url.host == "calendar" {
                    isShowingCalendar = true
                } else if url.host == "gift" {
                    // Лист в подарок: armenianbible://gift?d=… (ссылка с веб-страницы Worker)
                    if let page = ManuscriptGift.page(from: url) {
                        triggerHaptic(.soft)
                        Funnel.track("feature_used", ["feature": "gift_opened"])
                        manuscriptLaunch = ManuscriptLaunch(source: .curated(first: page))
                    }
                } else if url.host == "duel" {
                    // Вызов на дуэль или итог дуэли: armenianbible://duel?d=…
                    if let duel = QuizDuelLink.duel(from: url) {
                        triggerHaptic(.soft)
                        Funnel.track("feature_used", ["feature": "duel_opened"])
                        incomingDuel = duel
                        isShowingQuiz = true
                    }
                } else if url.host == "room" {
                    // Приглашение в дуэль онлайн: armenianbible://room?c=КОД
                    if let code = LiveDuelCode.code(from: url) {
                        triggerHaptic(.soft)
                        Funnel.track("feature_used", ["feature": "live_opened"])
                        incomingDuel = nil
                        incomingRoom = code
                        isShowingQuiz = true
                    }
                } else if url.host == "quiz" {
                    isShowingQuiz = true
                } else if url.host == "settings" {
                    isShowingSettings = true
                }
            }
        }
    }
    
    // MARK: - Подсказка из шапки (HomeHints.swift)
    private func openHint(_ hint: HomeHint) {
        triggerHaptic(.soft)
        if let section = hint.target.section {
            HabitLog.markVisited(section)
        }
        switch hint.target {
        // Обычно подписку открывает сама шапка, со своим источником для статистики
        case .premium: isShowingPaywall = true
        case let .reading(bookId, chapter, verse):
            manager.openBibleReader(bookId: bookId, chapter: chapter, verse: verse)
        case .bible: manager.openBibleReader()
        case .recap: isShowingRecap = true
        case .faithBasics: isShowingFaithBasics = true
        case .narek: manager.openNarekatsi()
        case .assistant: manager.activeTabSelection = 2
        case .prayerHours: isShowingPrayerHours = true
        case .readingPlans: isShowingReadingPlans = true
        case .puzzle: isShowingPuzzle = true
        case .quiz: isShowingQuiz = true
        case .tree: isShowingPomegranateSanctuary = true
        case .candle: isShowingSanctuary = true
        case .calendar: isShowingCalendar = true
        case .consolation: isShowingConsolation = true
        case .manuscript: isShowingCodex = true
        case .map: isShowingSanctuaryMap = true
        case .nativity: playingCartoon = NativityStory.story
        case .baptism: playingCartoon = BaptismStory.story
        case .noah: playingCartoon = NoahStory.story
        case .jonah: playingCartoon = JonahStory.story
        case .david: playingCartoon = DavidStory.story
        }
    }

    // MARK: - Разделы главного экрана (переставляются за ручку: HomeSectionReorder.swift)

    @ViewBuilder
    private func sectionCard(_ section: HomeSection) -> some View {
        switch section {
        case .manuscript:
            // Карточка «Мой Матенадаран»: собранные листы рукописи и новый лист
            // Стих дня на пергаменте открывается кнопкой в верхней карточке стиха
            ManuscriptBannerCardView(
                language: manager.appLanguage,
                primaryTextColor: primaryTextColor,
                onOpenCodex: {
                    triggerHaptic(.soft)
                    isShowingCodex = true
                },
                onNewLeaf: {
                    triggerHaptic(.soft)
                    let fresh = ManuscriptPool.curatedPages(language: manager.appLanguage, excluding: [], count: 1).first
                        ?? ManuscriptPage.from(verse: manager.currentVerse, language: manager.appLanguage)
                    manuscriptLaunch = ManuscriptLaunch(source: .curated(first: fresh))
                }
            )
        case .narekatsi:
            // Карточка Григора Нарекаци (Գրիգոր Նարեկացի)
            NarekatsiBannerCardView(
                language: manager.appLanguage,
                accentColor: accentColor,
                secondaryAccentColor: secondaryAccentColor,
                cardBackgroundColor: cardBackgroundColor,
                cardBorderColor: cardBorderColor,
                primaryTextColor: primaryTextColor,
                onOpenNarek: {
                    triggerHaptic(.soft)
                    manager.openNarekatsi()
                }
            )
        case .consolation:
            // Карточка «Нарек утешает»: глава «Книги скорбных песнопений» под состояние человека
            NarekConsolationBannerCardView(
                language: manager.appLanguage,
                accentColor: accentColor,
                secondaryAccentColor: secondaryAccentColor,
                primaryTextColor: primaryTextColor,
                onOpen: {
                    triggerHaptic(.soft)
                    isShowingConsolation = true
                }
            )
        case .cartoons:
            // Одна карточка на все мультфильмы: открывает список «Мультфильмы по Библии»
            CartoonsBannerCardView(
                language: manager.appLanguage,
                secondaryAccentColor: secondaryAccentColor,
                primaryTextColor: primaryTextColor,
                onOpen: {
                    triggerHaptic(.soft)
                    isShowingCartoons = true
                }
            )
        case .prayer:
            // Карточка Храмовой Молитвы и Свечей (Մոմավառություն)
            PrayerSanctuaryBannerCardView(
                language: manager.appLanguage,
                accentColor: accentColor,
                secondaryAccentColor: secondaryAccentColor,
                cardBackgroundColor: cardBackgroundColor,
                cardBorderColor: cardBorderColor,
                primaryTextColor: primaryTextColor,
                onOpenSanctuary: {
                    triggerHaptic(.soft)
                    isShowingSanctuary = true
                }
            )
        case .prayerHours:
            // Карточка «Молитвы по часам»: утро, день, вечер, ночь и напоминания
            PrayerHoursBannerCardView(
                language: manager.appLanguage,
                primaryTextColor: primaryTextColor,
                secondaryAccentColor: secondaryAccentColor,
                onOpen: {
                    triggerHaptic(.soft)
                    isShowingPrayerHours = true
                }
            )
        case .tree:
            // Карточка Гранатового Древа Веры (Հոգևոր Աճի Նռնենի)
            PomegranateTreeBannerCardView(
                language: manager.appLanguage,
                accentColor: accentColor,
                secondaryAccentColor: secondaryAccentColor,
                cardBackgroundColor: cardBackgroundColor,
                cardBorderColor: cardBorderColor,
                primaryTextColor: primaryTextColor,
                onOpenSanctuary: {
                    triggerHaptic(.soft)
                    isShowingPomegranateSanctuary = true
                }
            )
        case .readingPlan:
            // Карточка Плана Чтения Библии и Стрика (Reading Plans & Daily Streak)
            ReadingPlanBannerCardView(
                language: manager.appLanguage,
                accentColor: accentColor,
                secondaryAccentColor: secondaryAccentColor,
                cardBackgroundColor: cardBackgroundColor,
                cardBorderColor: cardBorderColor,
                primaryTextColor: primaryTextColor,
                onOpenPlans: {
                    triggerHaptic(.soft)
                    isShowingReadingPlans = true
                }
            )
        case .personalPath:
            // Карточка «Личный путь»: семь дней чтения под ситуацию человека (PersonalPathView.swift)
            PersonalPathBannerCardView(
                language: manager.appLanguage,
                primaryTextColor: primaryTextColor,
                secondaryAccentColor: secondaryAccentColor,
                onOpen: {
                    triggerHaptic(.soft)
                    isShowingPersonalPath = true
                }
            )
        case .quiz:
            // Карточка Библейской Викторины
            BibleQuizCardView(
                bestScore: manager.quizBestScore,
                language: manager.appLanguage,
                accentColor: accentColor,
                secondaryAccentColor: secondaryAccentColor,
                cardBackgroundColor: cardBackgroundColor,
                cardBorderColor: cardBorderColor,
                primaryTextColor: primaryTextColor,
                onStartQuiz: {
                    triggerHaptic(.soft)
                    isShowingQuiz = true
                }
            )
        case .puzzle:
            // Карточка «Головоломка дня»: собрать стих по порядку
            VersePuzzleBannerCardView(
                language: manager.appLanguage,
                primaryTextColor: primaryTextColor,
                secondaryAccentColor: secondaryAccentColor,
                onOpen: {
                    triggerHaptic(.soft)
                    isShowingPuzzle = true
                }
            )
        case .photoVerse:
            // Карточка «Стих по фото»: снимок → стих → открытка (PhotoVerseView.swift)
            PhotoVerseBannerCardView(
                language: manager.appLanguage,
                primaryTextColor: primaryTextColor,
                secondaryAccentColor: secondaryAccentColor,
                onOpen: {
                    triggerHaptic(.soft)
                    isShowingPhotoVerse = true
                }
            )
        case .feasts:
            // Карточка Церковных праздников и Календаря
            ChurchFeastsBannerCardView(
                language: manager.appLanguage,
                accentColor: accentColor,
                secondaryAccentColor: secondaryAccentColor,
                cardBackgroundColor: cardBackgroundColor,
                cardBorderColor: cardBorderColor,
                primaryTextColor: primaryTextColor,
                onOpenCalendar: {
                    triggerHaptic(.soft)
                    isShowingCalendar = true
                }
            )
        case .faithBasics:
            // Карточка «Основы веры»: двенадцать коротких тем (FaithBasicsView.swift)
            FaithBasicsBannerCardView(
                language: manager.appLanguage,
                primaryTextColor: primaryTextColor,
                secondaryAccentColor: secondaryAccentColor,
                onOpen: {
                    triggerHaptic(.soft)
                    isShowingFaithBasics = true
                }
            )
        case .sanctuaryMap:
            // Карточка «Карта святынь»
            SanctuaryMapBannerCardView(
                language: manager.appLanguage,
                secondaryAccentColor: secondaryAccentColor,
                primaryTextColor: primaryTextColor,
                onOpen: {
                    triggerHaptic(.soft)
                    isShowingSanctuaryMap = true
                }
            )
        case .recap:
            // Карточка «Мой путь с Luys»: итоги одной картинкой
            LuysRecapBannerCardView(
                language: manager.appLanguage,
                primaryTextColor: primaryTextColor,
                secondaryAccentColor: secondaryAccentColor,
                onOpen: {
                    triggerHaptic(.soft)
                    isShowingRecap = true
                }
            )
        case .premium:
            // Карточка Luys Premium
            PremiumPromoBannerCardView(
                language: manager.appLanguage,
                accentColor: accentColor,
                secondaryAccentColor: secondaryAccentColor,
                cardBackgroundColor: cardBackgroundColor,
                cardBorderColor: cardBorderColor,
                primaryTextColor: primaryTextColor,
                isPremium: subscriptionManager.isPremium,
                onOpenPaywall: {
                    triggerHaptic(.soft)
                    isShowingPaywall = true
                }
            )
        }
    }

    // MARK: - Логика отправки запроса к ИИ
    private func runAIGeneration() {
        // Цитата от ИИ тратит тот же суточный лимит ИИ-вопросов, что и чат: без подписки он ограничен
        guard subscriptionManager.canAskAI() else {
            isShowingPaywall = true
            return
        }

        withAnimation(.easeOut(duration: 0.18)) {
            animateVerse = false
        }
        
        manager.generateVerseWithAI { result in
            DispatchQueue.main.async {
                switch result {
                case .success(_):
                    subscriptionManager.recordAiQuestionUsed()
                    withAnimation(.spring(response: 0.4, dampingFraction: 0.8)) {
                        animateVerse = true
                    }
                case .failure(let error):
                    let prefix = "error_generation_prefix".localized(for: manager.appLanguage)
                    errorMessage = "\(prefix)\(error.localizedDescription)"
                    showingErrorAlert = true
                    withAnimation(.spring(response: 0.4, dampingFraction: 0.8)) {
                        animateVerse = true
                    }
                }
            }
        }
    }
    
    @MainActor
    private func shareVerseAsImage() {
        // Открытка с тем же кадром, что за стихом на экране
        let exportView = VerseCardExportView(
            verse: manager.currentVerse,
            theme: manager.accentTheme,
            colorScheme: colorScheme,
            backdrop: verseBackdrop ?? QuoteBackdrop.choice(for: manager.currentVerse)
        )
        
        // Используем UIHostingController для стабильного рендеринга на всех iOS 16+
        // ImageRenderer(content:).uiImage часто возвращает nil при наличии blur/gradient
        let hostingController = UIHostingController(rootView: exportView)
        hostingController.view.frame = CGRect(x: 0, y: 0, width: 1080, height: 1080)
        hostingController.view.backgroundColor = UIColor.clear
        
        // Принудительный layout
        hostingController.view.setNeedsLayout()
        hostingController.view.layoutIfNeeded()
        
        let renderer = UIGraphicsImageRenderer(size: CGSize(width: 1080, height: 1080))
        let image = renderer.image { context in
            hostingController.view.drawHierarchy(in: hostingController.view.bounds, afterScreenUpdates: true)
        }
        
        self.shareItem = ShareItem(image: image)
    }
    
    private func triggerHaptic(_ style: UIImpactFeedbackGenerator.FeedbackStyle) {
        manager.triggerHapticImpact(style)
    }
}

// MARK: - Баннерная Карточка Григора Нарекаци (Գրիգոր Նարեկացի)
struct NarekatsiBannerCardView: View {
    let language: AppLanguage
    let accentColor: Color
    let secondaryAccentColor: Color
    let cardBackgroundColor: Color
    let cardBorderColor: LinearGradient
    let primaryTextColor: Color
    let onOpenNarek: () -> Void
    
    @ObservedObject private var narekAudio = NarekAudioPlayer.shared
    
    /// Подзаголовок: если есть сохранённая позиция — предлагаем продолжить с того же места
    private var subtitleText: String {
        let saved = narekAudio.savedTimeSeconds
        if saved >= 20 && !narekAudio.isPlaying {
            let secs = Int(saved)
            let time = String(format: "%d:%02d", secs / 60, secs % 60)
            return String(format: "narek_continue_format".localized(for: language), time, narekAudio.savedPrayerId)
        }
        return "narekatsi_subtitle".localized(for: language)
    }
    
    @Environment(\.homeTileMode) private var tileMode

    var body: some View {
        if tileMode {
            tileBody
        } else {
            listBody
        }
    }

    private var tileBody: some View {
        HomeTileButton(onOpen: onOpenNarek) {
            HomeTileFace(
                icon: AnyView(HomeArtTile(art: .narek, side: 52)),
                title: "narekatsi_title".localized(for: language),
                subtitle: subtitleText,
                primaryTextColor: primaryTextColor,
                secondaryTextColor: secondaryAccentColor
            )
        }
    }

    private var listBody: some View {
        Button {
            onOpenNarek()
        } label: {
            HStack(spacing: 14) {
                HomeArtTile(art: .narek)

                VStack(alignment: .leading, spacing: 4) {
                    HStack(spacing: 8) {
                        Text("narekatsi_title".localized(for: language))
                            .font(PaperFont.font(size: 17, weight: .semibold))
                            .foregroundColor(primaryTextColor)

                        if narekAudio.isPlaying {
                            AudioWaveformIndicator(isPlaying: true, color: accentColor)
                        }
                    }

                    Text(subtitleText)
                        .font(PaperFont.font(size: 13))
                        .foregroundColor(secondaryAccentColor)
                        .lineLimit(1)
                }

                Spacer()

                Image(systemName: "chevron.right")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundColor(Paper.inkTertiary)
            }
            .padding(14)
            .paperSheet(cornerRadius: 18)
            .padding(.horizontal, 20)
        }
        .buttonStyle(FluidSpringButtonStyle(scaleDown: 0.96))
    }
}

// MARK: - Баннерная Карточка Молитвенного Притвора и Свечей (Մոմավառություն)
struct PrayerSanctuaryBannerCardView: View {
    let language: AppLanguage
    let accentColor: Color
    let secondaryAccentColor: Color
    let cardBackgroundColor: Color
    let cardBorderColor: LinearGradient
    let primaryTextColor: Color
    let onOpenSanctuary: () -> Void
    
    @ObservedObject private var candleManager = CandleManager.shared
    
    private var giftBadgeText: String {
        language == .armenian ? "ԱՆՎՃԱՐ" : (language == .russian ? "ДАР" : "FREE")
    }

    private var titleText: String {
        language == .armenian ? "Տաճարային մոմավառություն" : (language == .russian ? "Храмовая свеча и молитва" : "Sanctuary prayer candle")
    }

    private var subtitleText: String {
        language == .armenian ? "Վառեք մոմ հարազատների առողջության կամ հոգու համար" : (language == .russian ? "Зажгите свечу о здравии или упокоении близких" : "Light a candle for health, peace, or memory")
    }

    @Environment(\.homeTileMode) private var tileMode

    var body: some View {
        if tileMode {
            tileBody
        } else {
            listBody
        }
    }

    private var tileBody: some View {
        HomeTileButton(onOpen: onOpenSanctuary) {
            HomeTileFace(
                icon: AnyView(HomeArtTile(art: .candles, side: 52)),
                title: titleText,
                subtitle: subtitleText,
                badge: candleManager.hasUsedDailyFreeCandle ? nil : giftBadgeText,
                primaryTextColor: primaryTextColor,
                secondaryTextColor: Paper.inkSecondary
            )
        }
    }

    private var listBody: some View {
        Button {
            onOpenSanctuary()
        } label: {
            HStack(spacing: 14) {
                HomeArtTile(art: .candles)

                VStack(alignment: .leading, spacing: 4) {
                    // Плитка заняла место по ширине: отметка о бесплатной свече стоит над названием, а не рядом с ним
                    if !candleManager.hasUsedDailyFreeCandle {
                        Text(giftBadgeText)
                            .font(PaperFont.font(size: 9, weight: .semibold))
                            .tracking(0.8)
                            .foregroundColor(Paper.gold)
                            .padding(.horizontal, 6)
                            .padding(.vertical, 2)
                            .overlay(
                                Capsule().strokeBorder(Paper.gold.opacity(0.6), lineWidth: 0.8)
                            )
                    }

                    Text(titleText)
                        .font(PaperFont.font(size: 17, weight: .semibold))
                        .foregroundColor(primaryTextColor)
                        .lineLimit(1)
                        .minimumScaleFactor(0.85)

                    Text(subtitleText)
                        .font(PaperFont.font(size: 13))
                        .foregroundColor(Paper.inkSecondary)
                        .lineLimit(2)
                }

                Spacer()

                Image(systemName: "chevron.right")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundColor(Paper.inkTertiary)
            }
            .padding(14)
            .paperSheet(cornerRadius: 18)
            .padding(.horizontal, 20)
        }
        .buttonStyle(FluidSpringButtonStyle(scaleDown: 0.96))
    }
}

// MARK: - Карточка Церковного календаря и праздников на Главном экране
struct ChurchFeastsBannerCardView: View {
    let language: AppLanguage
    let accentColor: Color
    let secondaryAccentColor: Color
    let cardBackgroundColor: Color
    let cardBorderColor: LinearGradient
    let primaryTextColor: Color
    let onOpenCalendar: () -> Void
    
    private var todayFeast: ArmenianChurchFeast? {
        ChurchCalendarService.shared.todayFeast()
    }
    
    private var nextDaghavar: (feast: ArmenianChurchFeast, daysLeft: Int)? {
        ChurchCalendarService.shared.nextDaghavarFeast()
    }
    
    /// Постный день сегодня (nil — обычный или спорный день: ничего не утверждаем)
    private var todayFast: ChurchFastDay? {
        ChurchCalendarService.shared.fastDay(on: Date())
    }
    
    @Environment(\.homeTileMode) private var tileMode

    var body: some View {
        if tileMode {
            tileBody
        } else {
            listBody
        }
    }

    /// Название на плитке: праздник сегодня, иначе пост сегодня, иначе общее название календаря
    private var tileTitle: String {
        if let today = todayFeast {
            return today.title(for: language)
        }
        if let fast = todayFast {
            return fast.kind.title(for: language)
        }
        return "church_calendar_title".localized(for: language)
    }

    private var tileSubtitle: String {
        if let today = todayFeast {
            return today.formattedDate(for: language) + ((today.isFasting || todayFast != nil) ? " • " + "fasting_day_badge".localized(for: language) : "")
        }
        if let next = nextDaghavar {
            return "\(next.feast.title(for: language)) • \(next.daysLeft) " + "days_left_format".localized(for: language)
        }
        return "church_calendar_subtitle".localized(for: language)
    }

    private var tileBody: some View {
        HomeTileButton(onOpen: onOpenCalendar) {
            HomeTileFace(
                icon: AnyView(HomeArtTile(art: .calendar, side: 52)),
                eyebrow: (todayFeast != nil || todayFast != nil) ? "today_badge".localized(for: language) : nil,
                eyebrowColor: todayFeast != nil ? Paper.cinnabar : Paper.plum,
                title: tileTitle,
                subtitle: tileSubtitle,
                primaryTextColor: primaryTextColor,
                secondaryTextColor: Paper.gold
            )
        }
    }

    private var listBody: some View {
        Button {
            onOpenCalendar()
        } label: {
            HStack(spacing: 14) {
                // Иконка
                HomeArtTile(art: .calendar)

                VStack(alignment: .leading, spacing: 4) {
                    if let today = todayFeast {
                        // Плитка заняла место по ширине: отметка «сегодня» стоит над названием праздника
                        VStack(alignment: .leading, spacing: 4) {
                            Text("today_badge".localized(for: language))
                                .font(PaperFont.font(size: 9, weight: .semibold))
                                .tracking(0.8)
                                .foregroundColor(Paper.cinnabar)
                                .padding(.horizontal, 6)
                                .padding(.vertical, 2)
                                .overlay(
                                    Capsule().strokeBorder(Paper.cinnabar.opacity(0.6), lineWidth: 0.8)
                                )

                            Text(today.title(for: language))
                                .font(PaperFont.font(size: 17, weight: .semibold))
                                .foregroundColor(primaryTextColor)
                                .lineLimit(1)
                        }

                        Text(today.formattedDate(for: language) + ((today.isFasting || todayFast != nil) ? " • " + "fasting_day_badge".localized(for: language) : ""))
                            .font(PaperFont.font(size: 13))
                            .foregroundColor(Paper.gold)
                            .lineLimit(1)
                    } else if let fast = todayFast {
                        // Названия постов длинные («Սուրբ Ծննդյան և Աստվածահայտնության պահք»):
                        // плашка над названием, название в две строки
                        VStack(alignment: .leading, spacing: 3) {
                            Text("today_badge".localized(for: language))
                                .font(PaperFont.font(size: 9, weight: .semibold))
                                .tracking(0.8)
                                .foregroundColor(Paper.plum)
                                .padding(.horizontal, 6)
                                .padding(.vertical, 2)
                                .overlay(
                                    Capsule().strokeBorder(Paper.plum.opacity(0.6), lineWidth: 0.8)
                                )

                            Text(fast.kind.title(for: language))
                                .font(PaperFont.font(size: 17, weight: .semibold))
                                .foregroundColor(primaryTextColor)
                                .lineLimit(2)
                                .minimumScaleFactor(0.85)
                                .fixedSize(horizontal: false, vertical: true)
                        }

                        if let next = nextDaghavar {
                            Text("\(next.feast.title(for: language)) • \(next.daysLeft) " + "days_left_format".localized(for: language))
                                .font(PaperFont.font(size: 13))
                                .foregroundColor(Paper.gold)
                                .lineLimit(1)
                        } else {
                            Text("church_calendar_subtitle".localized(for: language))
                                .font(PaperFont.font(size: 13))
                                .foregroundColor(secondaryAccentColor)
                                .lineLimit(1)
                        }
                    } else if let next = nextDaghavar {
                        Text("church_calendar_title".localized(for: language))
                            .font(PaperFont.font(size: 17, weight: .semibold))
                            .foregroundColor(primaryTextColor)

                        Text("\(next.feast.title(for: language)) • \(next.daysLeft) " + "days_left_format".localized(for: language))
                            .font(PaperFont.font(size: 13))
                            .foregroundColor(Paper.gold)
                            .lineLimit(1)
                    } else {
                        Text("church_calendar_title".localized(for: language))
                            .font(PaperFont.font(size: 17, weight: .semibold))
                            .foregroundColor(primaryTextColor)

                        Text("church_calendar_subtitle".localized(for: language))
                            .font(PaperFont.font(size: 13))
                            .foregroundColor(secondaryAccentColor)
                            .lineLimit(1)
                    }
                }

                Spacer()

                Image(systemName: "chevron.right")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundColor(Paper.inkTertiary)
            }
            .padding(14)
            .paperSheet(cornerRadius: 18)
            .padding(.horizontal, 20)
        }
        .buttonStyle(FluidSpringButtonStyle(scaleDown: 0.96))
    }
}

// MARK: - Карточка Подписки Luys Premium на Главном экране
struct PremiumPromoBannerCardView: View {
    let language: AppLanguage
    let accentColor: Color
    let secondaryAccentColor: Color
    let cardBackgroundColor: Color
    let cardBorderColor: LinearGradient
    let primaryTextColor: Color
    let isPremium: Bool
    let onOpenPaywall: () -> Void
    
    private var titleText: String {
        isPremium ? language.pick(hy: "Premium ակտիվ է", ru: "Premium активен", en: "Premium is active") : "Luys Premium"
    }

    private var subtitleText: String {
        isPremium
                         ? language.pick(hy: "Նարեկացին ֆոնում և AI-ն ապաբլոկավորված են", ru: "Нарекаци в фоне и ИИ разблокированы", en: "Narekatsi in the background and AI are unlocked")
                         : language.pick(hy: "Նարեկացին ֆոնում և անսահմանափակ AI", ru: "Нарекаци в фоне и безлимитный ИИ", en: "Background Narekatsi and unlimited AI")
    }

    @Environment(\.homeTileMode) private var tileMode

    var body: some View {
        if tileMode {
            tileBody
        } else {
            listBody
        }
    }

    private var tileBody: some View {
        HomeTileButton(isWide: true, rim: Paper.gold.opacity(0.45), onOpen: onOpenPaywall) {
            HomeTileFace(
                icon: AnyView(HomeArtTile(art: .premium, side: 52)),
                title: titleText,
                subtitle: subtitleText,
                primaryTextColor: primaryTextColor,
                secondaryTextColor: Paper.inkSecondary,
                isWide: true
            )
        }
    }

    private var listBody: some View {
        Button {
            onOpenPaywall()
        } label: {
            HStack(spacing: 14) {
                // Иконка
                HomeArtTile(art: .premium)

                VStack(alignment: .leading, spacing: 4) {
                    Text(titleText)
                        .font(PaperFont.font(size: 17, weight: .semibold))
                        .foregroundColor(primaryTextColor)
                        .lineLimit(1)

                    Text(subtitleText)
                        .font(PaperFont.font(size: 13))
                        .foregroundColor(Paper.inkSecondary)
                        .lineLimit(1)
                }

                Spacer()

                Image(systemName: isPremium ? "checkmark.seal" : "chevron.right")
                    .font(.system(size: isPremium ? 16 : 13, weight: .semibold))
                    .foregroundColor(isPremium ? Paper.gold : Paper.inkTertiary)
            }
            .padding(14)
            .paperSheet(cornerRadius: 18)
            .overlay(
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .strokeBorder(Paper.gold.opacity(0.45), lineWidth: 1)
            )
            .padding(.horizontal, 20)
        }
        .buttonStyle(FluidSpringButtonStyle(scaleDown: 0.96))
    }
}

// MARK: - Представление открытки для экспорта (без Canvas/StaticDotGridView для 100% стабильного рендеринга на iOS 16+)
struct VerseCardExportView: View {
    let verse: BibleVerse
    let theme: AccentColorTheme
    let colorScheme: ColorScheme
    /// Кадр-фотография за стихом. Без него рисуется прежняя бумажная открытка
    var backdrop: QuoteBackdropChoice? = nil

    var body: some View {
        if let backdrop {
            cinematicCard(backdrop)
        } else {
            paperCard
        }
    }

    // MARK: Открытка-кадр: фото на всю площадь, затемнение, текст и ссылка
    private func cinematicCard(_ backdrop: QuoteBackdropChoice) -> some View {
        let entry = backdrop.imageName.flatMap { QuoteBackdropCache.shared.loadNow($0) }
        return ZStack {
            LinearGradient(colors: backdrop.mood.fallbackColors, startPoint: .topLeading, endPoint: .bottomTrailing)

            if let entry {
                Image(uiImage: entry.image)
                    .resizable()
                    .scaledToFill()
                    .frame(width: 1080, height: 1080)
                    .clipped()
            }

            CinematicScrim(luminance: entry?.luminance ?? 0)

            VStack(spacing: 40) {
                PaperOrnament(width: 70)
                    .scaleEffect(2)
                    .padding(.bottom, 6)

                Text(verse.text)
                    .font(PaperFont.font(size: 46, weight: .medium))
                    .foregroundColor(CinematicPalette.text)
                    .multilineTextAlignment(.center)
                    .lineSpacing(14)
                    .minimumScaleFactor(0.45)
                    .shadow(color: CinematicPalette.textShadow, radius: 16, x: 0, y: 3)
                    .frame(maxHeight: 640)

                Text(verse.reference.uppercased())
                    .font(PaperFont.font(size: 26, weight: .semibold))
                    .tracking(3)
                    .foregroundColor(CinematicPalette.gold)
                    .shadow(color: CinematicPalette.textShadow, radius: 8, x: 0, y: 2)

                Text("widget_title".localized(for: BibleManager.shared.appLanguage))
                    .font(PaperFont.font(size: 18, weight: .semibold))
                    .foregroundColor(CinematicPalette.secondary)
                    .padding(.top, 24)
            }
            .padding(.horizontal, 110)
            .padding(.vertical, 90)
        }
        .frame(width: 1080, height: 1080)
        .environment(\.colorScheme, .dark)
    }

    // MARK: Прежняя бумажная открытка (запасной вид)
    private var backgroundColor: Color {
        Paper.page
    }
    
    private var primaryTextColor: Color {
        Paper.ink
    }
    
    private var accentColor: Color {
        Color(hex: theme.colorHex)
    }
    
    private var secondaryTextColor: Color {
        colorScheme == .dark ? Color(hex: theme.secondaryColorHex) : accentColor
    }

    private var paperCard: some View {
        ZStack {
            backgroundColor
            
            // Мягкое фоновое свечение (без blur — совместимость с UIHostingController рендерингом)
            RadialGradient(
                gradient: Gradient(colors: [accentColor.opacity(colorScheme == .dark ? 0.15 : 0.08), Color.clear]),
                center: .center,
                startRadius: 50,
                endRadius: 400
            )
            
            VStack(spacing: 40) {
                Image(systemName: "laurel.leading")
                    .font(.system(size: 64))
                    .foregroundColor(secondaryTextColor.opacity(0.7))
                
                Text(verse.text)
                    .font(PaperFont.font(size: 42, weight: .medium))
                    .foregroundColor(primaryTextColor)
                    .multilineTextAlignment(.center)
                    .lineSpacing(14)
                    .padding(.horizontal, 80)
                
                Text(verse.reference)
                    .font(PaperFont.font(size: 26, weight: .semibold).monospacedDigit())
                    .foregroundColor(secondaryTextColor)
                    .padding(.top, 10)
                
                Image(systemName: "laurel.trailing")
                    .font(.system(size: 32))
                    .foregroundColor(secondaryTextColor.opacity(0.3))
                    .padding(.top, 20)
                
                Spacer()
                    .frame(height: 20)
                
                // Подпись приложения
                VStack(spacing: 6) {
                    Text("widget_title".localized(for: BibleManager.shared.appLanguage))
                        .font(PaperFont.font(size: 16, weight: .semibold))
                        .foregroundColor(primaryTextColor.opacity(0.6))
                    Text("LockScreen Widget App")
                        .font(PaperFont.font(size: 12, weight: .medium).monospacedDigit())
                        .foregroundColor(secondaryTextColor.opacity(0.5))
                }
            }
            .padding(60)
            .frame(width: 960, height: 960)
            .background(
                RoundedRectangle(cornerRadius: 48, style: .continuous)
                    .fill(Paper.sheet)
                    .shadow(color: Color.black.opacity(colorScheme == .dark ? 0.4 : 0.06), radius: 30, x: 0, y: 15)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 48, style: .continuous)
                    .stroke(
                        LinearGradient(
                            colors: [Color.white.opacity(colorScheme == .dark ? 0.12 : 0.4), Color.white.opacity(0.02)],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        ),
                        lineWidth: 2
                    )
            )
        }
        .frame(width: 1080, height: 1080)
    }
}

struct ShareItem: Identifiable {
    let id = UUID()
    let image: UIImage
}

// MARK: - Activity View (Share Sheet) для SwiftUI
struct ActivityView: UIViewControllerRepresentable {
    let activityItems: [Any]
    let applicationActivities: [UIActivity]? = nil
    
    func makeUIViewController(context: Context) -> UIActivityViewController {
        UIActivityViewController(activityItems: activityItems, applicationActivities: applicationActivities)
    }
    
    func updateUIViewController(_ uiViewController: UIActivityViewController, context: Context) {}
}

