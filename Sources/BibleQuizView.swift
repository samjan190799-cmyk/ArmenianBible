import SwiftUI
import UIKit
import AudioToolbox

// MARK: - Тип модального предупреждения викторины
private enum QuizAlertType: Identifiable {
    case noKey
    /// ИИ-викторина только по подписке, а сервер её не подтвердил; в тексте подсказка, что делать
    case premiumNeeded(String)
    case aiFailure(String)
    case duelMismatch

    var id: String {
        switch self {
        case .noKey: return "noKey"
        case .premiumNeeded(let msg): return "premiumNeeded_\(msg)"
        case .aiFailure(let msg): return "aiFailure_\(msg)"
        case .duelMismatch: return "duelMismatch"
        }
    }
}

// MARK: - Главный Экран Викторины
struct BibleQuizView: View {
    @ObservedObject var manager = BibleManager.shared
    @ObservedObject var achievements = AchievementsManager.shared
    @ObservedObject private var subscriptionManager = SubscriptionManager.shared
    @State private var isShowingPaywall = false
    /// Подписку открыли с экрана итогов: в воронке это отдельный источник
    @State private var paywallFromResult = false
    @Environment(\.dismiss) private var dismiss
    
    @State private var selectedCategory: QuizCategory = .all
    @State private var selectedQuestionCount = 10
    @AppStorage("quiz_ai_generation_enabled") private var isAIGenerationEnabled = true
    @State private var isGeneratingAI = false
    @State private var activeAlert: QuizAlertType? = nil
    @State private var aiGenerationStep = 0
    @State private var aiStepTimer: Timer? = nil
    @State private var quizStarted = false
    @State private var currentQuestionIndex = 0
    @State private var score = 0
    @State private var selectedAnswerIndex: Int? = nil
    @State private var showAnswerDetails = false
    @State private var quizFinished = false
    @State private var activeQuestions: [QuizQuestion] = []
    @State private var categoryBreakdown: [QuizCategory: Int] = [:]
    @State private var isShowingAchievements = false
    @State private var newlyUnlockedBadges: [AchievementBadge] = []

    // Дуэль с другом: вызов из ссылки ждёт ответа, ответная ссылка показывает итог, а своя партия идёт с activeDuel
    @State private var pendingInvite: QuizDuel?
    @State private var incomingResult: QuizDuel?
    @State private var activeDuel: QuizDuel?
    @State private var isDuelResponder = false
    @State private var duelShare: PairShareItem?

    // Дуэль в реальном времени: окно входа, сам экран комнаты и код из ссылки, который открывается при появлении
    @State private var showLiveEntry = false
    @State private var liveLaunch: LiveDuelLaunch?
    @State private var pendingRoomCode: String?

    init(incomingDuel: QuizDuel? = nil, incomingRoom: String? = nil) {
        if let code = incomingRoom, LiveDuelCode.isValid(code) {
            _pendingRoomCode = State(initialValue: code)
        }
        if let duel = incomingDuel {
            if duel.isFinished {
                _incomingResult = State(initialValue: duel)
            } else if duel.isChallenge {
                _pendingInvite = State(initialValue: duel)
            }
        }
    }
    
    // Таймер на ответ
    @State private var timeRemaining: Int = 0
    @State private var questionCountdownTimer: Timer? = nil
    
    private var language: AppLanguage { manager.appLanguage }

    /// Идёт игра: в шапке номер вопроса и счёт
    private var isPlaying: Bool {
        quizStarted && !quizFinished && currentQuestionIndex < activeQuestions.count
    }

    var body: some View {
        ZStack {
            PaperBackground()

            VStack(spacing: 0) {
                topBar
                stage
            }
            .frame(maxWidth: 640)
            .frame(maxWidth: .infinity)

            if isGeneratingAI {
                waitingOverlay
                    .transition(.opacity)
            }
        }
        .animation(PaperMotion.animation(PaperMotion.swap), value: isGeneratingAI)
        .sheet(isPresented: $isShowingAchievements) {
            BibleAchievementsView()
        }
        .sheet(isPresented: $isShowingPaywall, onDismiss: { paywallFromResult = false }) {
            PaywallView(source: paywallFromResult ? "quiz_result" : "quiz")
        }
        .sheet(item: $duelShare) { item in
            ActivityView(activityItems: item.items)
        }
        .sheet(isPresented: $showLiveEntry) {
            LiveDuelEntryView(
                language: manager.appLanguage,
                categoryTitle: QuizDuelEngine.playableCategory(selectedCategory).title(for: manager.appLanguage),
                onCreate: { createLiveRoom() },
                onJoin: { joinLiveRoom($0) },
                onClose: { showLiveEntry = false }
            )
        }
        .fullScreenCover(item: $liveLaunch) { launch in
            LiveDuelView(launch: launch)
        }
        .onAppear {
            if let code = pendingRoomCode {
                pendingRoomCode = nil
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
                    liveLaunch = LiveDuelLaunch(code: code, config: nil)
                }
            }
        }
        .alert(item: $activeAlert) { alertType in
            switch alertType {
            case .premiumNeeded(let text):
                return Alert(
                    title: Text(manager.appLanguage.pick(hy: "AI վիկտորինան Premium-ով է", ru: "ИИ-викторина по подписке", en: "AI quiz is a Premium feature")),
                    message: Text(text),
                    primaryButton: .default(Text(manager.appLanguage.pick(hy: "Բացել Premium-ը", ru: "Открыть Premium", en: "Open Premium")), action: {
                        isShowingPaywall = true
                    }),
                    secondaryButton: .default(Text("quiz_play_classic_button".localized(for: manager.appLanguage)), action: {
                        startOfflineQuiz()
                    })
                )
            case .noKey:
                return Alert(
                    title: Text("quiz_ai_no_key_title".localized(for: manager.appLanguage)),
                    message: Text("quiz_ai_no_key_message".localized(for: manager.appLanguage)),
                    primaryButton: .default(Text("quiz_play_classic_button".localized(for: manager.appLanguage)), action: {
                        isAIGenerationEnabled = false
                        startOfflineQuiz()
                    }),
                    secondaryButton: .cancel()
                )
            case .duelMismatch:
                return Alert(
                    title: Text(manager.appLanguage.pick(hy: "Այլ հարցաշար", ru: "Другой набор вопросов", en: "A different question set")),
                    message: Text(manager.appLanguage.pick(
                        hy: "Ընկերոջ հավելվածում հարցերը այլ են: Թարմացրեք հավելվածը երկուսի մոտ և նորից փորձեք:",
                        ru: "У друга другая версия вопросов. Обновите приложение у обоих и попробуйте снова.",
                        en: "Your friend has a different set of questions. Update the app on both phones and try again."
                    )),
                    dismissButton: .cancel(Text("close_button".localized(for: manager.appLanguage)))
                )
            case .aiFailure(let msg):
                return Alert(
                    title: Text("quiz_ai_failed_title".localized(for: manager.appLanguage)),
                    message: Text(msg.isEmpty ? "quiz_ai_failed_message".localized(for: manager.appLanguage) : "\("quiz_ai_failed_message".localized(for: manager.appLanguage))\n\n(\(msg))"),
                    primaryButton: .default(Text("quiz_play_classic_button".localized(for: manager.appLanguage)), action: {
                        startOfflineQuiz()
                    }),
                    secondaryButton: .cancel(Text("close_button".localized(for: manager.appLanguage)))
                )
            }
        }
        .onAppear {
            QuizAdaptiveDiary.shared.recordSession()
            selectedQuestionCount = manager.quizDefaultQuestionCount
            #if DEBUG || targetEnvironment(simulator)
            // Для съёмки в CI (только симулятор и отладочная сборка): -quiz_autostart YES сразу начинает офлайн-викторину,
            // -quiz_pick correct отвечает верно на первый вопрос
            if UserDefaults.standard.bool(forKey: "quiz_autostart") {
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.8) {
                    startOfflineQuiz()
                    if UserDefaults.standard.string(forKey: "quiz_pick") == "correct", let first = activeQuestions.first {
                        stopQuestionTimer()
                        selectedAnswerIndex = first.correctAnswerIndex
                        showAnswerDetails = true
                        score += 1
                    }
                }
            }
            #endif
        }
        .onDisappear {
            stopAITimer()
            stopQuestionTimer()
        }
    }
    
    // MARK: - Шапка
    private var topBar: some View {
        VStack(spacing: 0) {
            LuysSheetBar(
                title: isPlaying ? "\(currentQuestionIndex + 1) / \(activeQuestions.count)" : "",
                language: language,
                onClose: { dismiss() }
            ) {
                if isPlaying {
                    scoreMark
                }
            }
            if isPlaying {
                LuysProgressBar(fraction: Double(currentQuestionIndex + 1) / Double(activeQuestions.count))
                    .animation(PaperMotion.animation(PaperMotion.appear), value: currentQuestionIndex)
                    .padding(.horizontal, 20)
                    .padding(.bottom, 16)
            }
        }
    }

    private var scoreMark: some View {
        HStack(spacing: 5) {
            Image(systemName: "star.fill")
                .font(.system(size: 13))
                .foregroundColor(Paper.gold)
            Text("\(score)")
                .font(PaperFont.font(size: 17, weight: .semibold).monospacedDigit())
                .foregroundColor(Paper.ink)
        }
        .frame(minWidth: 44, minHeight: 44)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(language.pick(
            hy: "Ճիշտ պատասխաններ՝ \(score)",
            ru: "Верных ответов: \(score)",
            en: "Correct answers: \(score)"
        )))
    }

    // MARK: - Что сейчас на экране
    @ViewBuilder
    private var stage: some View {
        if !quizStarted, let invite = pendingInvite {
            // Друг бросил вызов
            QuizDuelInviteView(duel: invite, language: language, onAccept: { acceptInvite(invite) })
        } else if !quizStarted, let result = incomingResult {
            // Друг прислал итог дуэли
            QuizDuelResultView(
                duel: result,
                language: language,
                onRematch: {
                    selectedCategory = result.category
                    incomingResult = nil
                    startChallenge()
                },
                onClose: { dismiss() }
            )
        } else if !quizStarted {
            startScreen
        } else if quizFinished, let duel = activeDuel {
            QuizDuelFinishView(
                duel: duel,
                isResponder: isDuelResponder,
                myScore: score,
                language: language,
                onShare: { shareDuel($0) },
                onRematch: {
                    selectedCategory = duel.category
                    finishDuelSession()
                    startChallenge()
                },
                onClose: { finishDuelSession() }
            )
        } else if quizFinished {
            resultScreen
        } else if currentQuestionIndex < activeQuestions.count {
            questionScreen(activeQuestions[currentQuestionIndex])
        }
    }

    private var startScreen: some View {
        QuizStartView(
            selectedCategory: $selectedCategory,
            selectedQuestionCount: $selectedQuestionCount,
            isAIGenerationEnabled: aiModeBinding,
            isAILocked: !subscriptionManager.isPremium,
            bestScore: manager.quizBestScore,
            unlockedBadgesCount: achievements.unlockedCount,
            totalBadgesCount: achievements.badges.count,
            language: language,
            onOpenAchievements: {
                triggerHaptic(.light)
                isShowingAchievements = true
            },
            onStart: startQuiz,
            onChallenge: startChallenge,
            onLive: { showLiveEntry = true }
        )
    }

    private var resultScreen: some View {
        QuizResultView(
            score: score,
            total: activeQuestions.count,
            newlyUnlockedBadges: newlyUnlockedBadges,
            language: language,
            onOpenAchievements: {
                triggerHaptic(.light)
                isShowingAchievements = true
            },
            onRestart: {
                quizStarted = false
                quizFinished = false
                newlyUnlockedBadges = []
                categoryBreakdown = [:]
            },
            showsPremiumOffer: !subscriptionManager.isPremium,
            showsReviewAsk: Double(score) / Double(max(1, activeQuestions.count)) >= 0.7
                && !ReviewManager.shared.hasAlreadyRated,
            onOpenPremium: {
                paywallFromResult = true
                isShowingPaywall = true
            }
        )
    }

    // MARK: - Вопрос
    private func questionScreen(_ question: QuizQuestion) -> some View {
        ScrollViewReader { proxy in
            ScrollView(showsIndicators: false) {
                VStack(spacing: 20) {
                    // Время на ответ, если оно включено в Настройках
                    if manager.quizTimerDuration > 0 && !showAnswerDetails {
                        QuizTimerBar(
                            left: Double(timeRemaining),
                            total: Double(manager.quizTimerDuration),
                            isUrgent: timeRemaining <= 5
                        )
                        .transition(.opacity)
                    }

                    QuizQuestionTitle(
                        category: question.category,
                        text: question.question(for: language),
                        note: originNote(question),
                        language: language
                    )
                    .id("questionTop")

                    options(question, proxy: proxy)

                    if showAnswerDetails {
                        explanation(question)
                            .id("answerDetailsAnchor")
                            .transition(.move(edge: .bottom).combined(with: .opacity))
                    }
                }
                .padding(.horizontal, 20)
                .padding(.bottom, 20)
            }
            .safeAreaInset(edge: .bottom, spacing: 0) {
                if showAnswerDetails {
                    LuysBottomBar {
                        Button(nextTitle) {
                            triggerHaptic(.soft)
                            nextQuestion(proxy: proxy)
                        }
                        .buttonStyle(LuysButtonStyle())
                    }
                    .transition(.move(edge: .bottom).combined(with: .opacity))
                }
            }
        }
    }

    /// Откуда вопрос. Для классической викторины это и так ясно; в режиме ИИ видно, если вместо ИИ ответила база
    private func originNote(_ question: QuizQuestion) -> String? {
        if question.isAIGenerated {
            return "quiz_badge_ai_generated".localized(for: language)
        }
        return useAIQuestions && activeDuel == nil ? "quiz_badge_offline_database".localized(for: language) : nil
    }

    private var nextTitle: String {
        if currentQuestionIndex + 1 < activeQuestions.count {
            return "quiz_next_question".localized(for: language)
        }
        return language.pick(hy: "Տեսնել արդյունքը", ru: "Посмотреть итог", en: "See the result")
    }

    private func options(_ question: QuizQuestion, proxy: ScrollViewProxy) -> some View {
        let texts = question.options(for: language)
        return VStack(spacing: 10) {
            ForEach(texts.indices, id: \.self) { index in
                Button {
                    if selectedAnswerIndex == nil {
                        selectAnswer(index, question: question, proxy: proxy)
                    }
                } label: {
                    QuizOptionCard(
                        letter: letterPrefix(for: index),
                        text: texts[index],
                        look: optionLook(index, question)
                    )
                }
                .buttonStyle(FluidSpringButtonStyle(scaleDown: 0.98))
                .disabled(selectedAnswerIndex != nil)
            }
        }
    }

    private func optionLook(_ index: Int, _ question: QuizQuestion) -> QuizOptionCard.Look {
        guard let picked = selectedAnswerIndex else { return .idle }
        if index == question.correctAnswerIndex { return .correct }
        return index == picked ? .wrong : .dimmed
    }

    // MARK: - Пояснение
    private func explanation(_ question: QuizQuestion) -> some View {
        let reference = question.verseRef(for: language)
        return VStack(alignment: .leading, spacing: 4) {
            Text(question.explanation(for: language))
                .font(PaperFont.font(size: 16))
                .foregroundColor(Paper.ink)
                .lineSpacing(AIChatText.spacing(16, line: 1.45, language: language))
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)

            if let place = place(of: question) {
                Button {
                    triggerHaptic(.soft)
                    dismiss()
                    manager.openBibleReader(bookId: place.bookId, chapter: place.chapter, verse: place.verse)
                } label: {
                    HStack(spacing: 8) {
                        Image(systemName: "book")
                            .font(.system(size: 14, weight: .medium))
                        Text(reference)
                            .font(PaperFont.font(size: 15, weight: .semibold))
                        Image(systemName: "chevron.right")
                            .font(.system(size: 11, weight: .semibold))
                    }
                    .foregroundColor(Paper.gold)
                    .frame(minHeight: 44)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            } else if !reference.isEmpty {
                Text(reference)
                    .font(PaperFont.font(size: 14))
                    .foregroundColor(Paper.inkSecondary)
                    .padding(.vertical, 8)
            }
        }
        .padding(.horizontal, 16)
        .padding(.top, 16)
        .padding(.bottom, 6)
        .paperSheet(cornerRadius: 20)
    }

    /// Стих, на котором построен вопрос. У вопросов по истории Церкви его нет: тогда подпись остаётся просто текстом
    private func place(of question: QuizQuestion) -> ScriptureLocation? {
        for reference in [question.verseRefEn, question.verseRefRu, question.verseRefHy] {
            if let place = ScriptureLocator.location(inReference: reference) { return place }
        }
        return nil
    }

    // MARK: - Ожидание, пока ИИ составляет вопросы
    private var waitingOverlay: some View {
        ZStack {
            Color.black.opacity(0.55)
                .ignoresSafeArea()

            VStack(spacing: 14) {
                LuysIconNiche(symbol: "sparkles", pigment: .plum, width: 74)

                Text("quiz_generating_title".heading(for: language))
                    .font(PaperFont.font(size: 19, weight: .semibold))
                    .foregroundColor(Paper.ink)

                Text(currentAIStepText)
                    .font(PaperFont.font(size: 14))
                    .foregroundColor(Paper.inkSecondary)
                    .lineLimit(3, reservesSpace: true)
                    .animation(PaperMotion.animation(PaperMotion.swap), value: aiGenerationStep)

                ProgressView()
                    .tint(Paper.gold)
            }
            .multilineTextAlignment(.center)
            .padding(24)
            .frame(maxWidth: 320)
            .background(RoundedRectangle(cornerRadius: 24, style: .continuous).fill(Paper.sheetRaised))
            .overlay(RoundedRectangle(cornerRadius: 24, style: .continuous).strokeBorder(SanctuaryPalette.border, lineWidth: 1))
            .winterDrift(cornerRadius: 24)
            .shadow(color: Color.black.opacity(0.3), radius: 24, y: 10)
            .padding(28)
        }
    }

    private func letterPrefix(for index: Int) -> String {
        switch index {
        case 0: return "A"
        case 1: return "B"
        case 2: return "C"
        default: return "D"
        }
    }
    
    private func startAITimer() {
        aiGenerationStep = 0
        aiStepTimer?.invalidate()
        aiStepTimer = Timer.scheduledTimer(withTimeInterval: 1.2, repeats: true) { _ in
            Task { @MainActor in
                withAnimation(.easeInOut(duration: 0.3)) {
                    aiGenerationStep = (aiGenerationStep + 1) % 4
                }
            }
        }
    }
    
    private func stopAITimer() {
        aiStepTimer?.invalidate()
        aiStepTimer = nil
    }
    
    private var currentAIStepText: String {
        let providerName = QuizAIEngine.shared.currentProviderDisplayName
        switch aiGenerationStep {
        case 0:
            switch manager.appLanguage {
            case .armenian: return "Կապվում ենք \(providerName) նեյրոցանցի հետ..."
            case .russian: return "Подключение к нейросети \(providerName)..."
            case .english: return "Connecting to \(providerName)..."
            }
        case 1:
            switch manager.appLanguage {
            case .armenian: return "Աստվածաշնչի ուսումնասիրություն և յուրահատուկ թեմաների ընտրություն..."
            case .russian: return "Анализ Писания и подбор уникальных тем..."
            case .english: return "Analyzing Scripture and selecting unique themes..."
            }
        case 2:
            switch manager.appLanguage {
            case .armenian: return "Հարցերի, պատասխանների և մեկնաբանությունների կազմում..."
            case .russian: return "Формирование вариантов ответа и богословских пояснений..."
            case .english: return "Generating questions, options and biblical explanations..."
            }
        default:
            switch manager.appLanguage {
            case .armenian: return "Ստուգում օրագրով՝ կրկնությունները բացառելու համար..."
            case .russian: return "Проверка по адаптивному дневнику для исключения повторов..."
            case .english: return "Verifying with adaptive diary to prevent repetition..."
            }
        }
    }
    
    private func startQuiz() {
        triggerHaptic(.soft)
        Funnel.track("feature_used", ["feature": "quiz"])
        
        // ИИ-вопросы только у подписчиков: без Premium всегда классическая офлайн-викторина (она бесплатная)
        if useAIQuestions {
            guard QuizAIEngine.shared.isAIAvailable else {
                activeAlert = .noKey
                return
            }

            isGeneratingAI = true
            startAITimer()
            
            Task { @MainActor in
                do {
                    let questions = try await QuizAIEngine.shared.generateQuestions(
                        category: selectedCategory,
                        count: selectedQuestionCount,
                        language: manager.appLanguage
                    )
                    stopAITimer()
                    activeQuestions = questions
                    currentQuestionIndex = 0
                    score = 0
                    selectedAnswerIndex = nil
                    showAnswerDetails = false
                    quizFinished = false
                    newlyUnlockedBadges = []
                    categoryBreakdown = [:]
                    isGeneratingAI = false
                    withAnimation(.spring(response: 0.35, dampingFraction: 0.8)) {
                        quizStarted = true
                    }
                    startQuestionTimer()
                } catch {
                    stopAITimer()
                    isGeneratingAI = false
                    let code = (error as NSError).code
                    if (code == 401 || code == 403), error.localizedDescription.hasPrefix(AIProxy.messagePrefix) {
                        // Сервер не подтвердил подписку: скажем об этом человеку, а не подменим вопросы молча
                        let text = String(error.localizedDescription.dropFirst(AIProxy.messagePrefix.count))
                        activeAlert = .premiumNeeded(text)
                    } else {
                        print("[BibleQuizView] ⚠️ Сбой генерации ИИ: \(error.localizedDescription). Бесшовный переход на проверенную базу.")
                        startOfflineQuiz()
                    }
                }
            }
        } else {
            startOfflineQuiz()
        }
    }

    // MARK: - ИИ-викторина только по подписке
    /// ИИ-вопросы только у подписчиков; без Premium (даже если режим ИИ был выбран раньше) идёт классическая офлайн-база
    private var useAIQuestions: Bool {
        isAIGenerationEnabled && subscriptionManager.isPremium
    }

    /// Переключатель режима для экрана старта: без Premium выбор ИИ открывает Paywall, режим остаётся классическим.
    /// Выбор человека сохраняется: после покупки ИИ-режим включится сам.
    private var aiModeBinding: Binding<Bool> {
        Binding(
            get: { useAIQuestions },
            set: { wantsAI in
                if wantsAI && !subscriptionManager.isPremium {
                    triggerHapticNotification(.warning)
                    isShowingPaywall = true
                } else {
                    isAIGenerationEnabled = wantsAI
                }
            }
        )
    }

    // MARK: - Дуэль с другом
    /// Новая комната: свои вопросы из кураторской базы, случайный код; друг входит по коду или по ссылке
    private func createLiveRoom() {
        guard let duel = QuizDuelEngine.newDuel(category: selectedCategory, name: ManuscriptPage.rememberedName) else { return }
        presentLive(LiveDuelLaunch(code: LiveDuelCode.random(), config: LiveDuelConfig(duel)))
    }

    private func joinLiveRoom(_ code: String) {
        guard LiveDuelCode.isValid(code) else { return }
        presentLive(LiveDuelLaunch(code: code, config: nil))
    }

    /// Окно входа сначала закрывается: два экрана сразу iOS не показывает
    private func presentLive(_ launch: LiveDuelLaunch) {
        showLiveEntry = false
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) {
            liveLaunch = launch
        }
    }

    /// Принять вызов из ссылки: те же вопросы, что у друга
    private func acceptInvite(_ invite: QuizDuel) {
        guard startDuelQuestions(invite) else { return }
        Funnel.track("feature_used", ["feature": "duel_accept"])
        pendingInvite = nil
        isDuelResponder = true
        activeDuel = invite
    }

    /// Новый вызов другу: свои вопросы из кураторской базы, счёт уйдёт в ссылке
    private func startChallenge() {
        guard let duel = QuizDuelEngine.newDuel(category: selectedCategory, name: ManuscriptPage.rememberedName) else { return }
        Funnel.track("feature_used", ["feature": "duel_start"])
        pendingInvite = nil
        incomingResult = nil
        isDuelResponder = false
        activeDuel = duel
        _ = startDuelQuestions(duel)
    }

    /// Запускает партию с вопросами дуэли; false, если у игрока другая версия базы вопросов
    private func startDuelQuestions(_ duel: QuizDuel) -> Bool {
        guard let questions = QuizDuelEngine.questions(for: duel) else {
            activeAlert = .duelMismatch
            return false
        }
        triggerHaptic(.soft)
        activeQuestions = questions
        currentQuestionIndex = 0
        score = 0
        selectedAnswerIndex = nil
        showAnswerDetails = false
        quizFinished = false
        newlyUnlockedBadges = []
        categoryBreakdown = [:]
        withAnimation(.spring(response: 0.35, dampingFraction: 0.8)) {
            quizStarted = true
        }
        startQuestionTimer()
        return true
    }

    /// Отправка вызова или результата: сообщение со ссылкой
    private func shareDuel(_ duel: QuizDuel) {
        guard let url = QuizDuelLink.url(for: duel) else { return }
        Funnel.track("feature_used", ["feature": duel.q == nil ? "duel_challenge_sent" : "duel_reply_sent"])
        duelShare = PairShareItem(items: [QuizDuelText.shareMessage(for: duel, url: url, manager.appLanguage)])
    }

    private func finishDuelSession() {
        activeDuel = nil
        isDuelResponder = false
        quizStarted = false
        quizFinished = false
        newlyUnlockedBadges = []
        categoryBreakdown = [:]
    }

    private func startOfflineQuiz() {
        activeQuestions = BibleQuizGenerator.shared.fetchQuestions(
            category: selectedCategory,
            count: selectedQuestionCount,
            language: manager.appLanguage
        )
        currentQuestionIndex = 0
        score = 0
        selectedAnswerIndex = nil
        showAnswerDetails = false
        quizFinished = false
        newlyUnlockedBadges = []
        categoryBreakdown = [:]
        withAnimation(.spring(response: 0.35, dampingFraction: 0.8)) {
            quizStarted = true
        }
        startQuestionTimer()
    }
    
    private func selectAnswer(_ index: Int, question: QuizQuestion, proxy: ScrollViewProxy) {
        stopQuestionTimer()
        selectedAnswerIndex = index
        let isCorrect = (index == question.correctAnswerIndex)
        
        // Невидимая регистрация ответа в адаптивный дневник («Magic Under The Hood»)
        QuizAdaptiveDiary.shared.recordQuestionAnswer(
            questionText: question.question(for: manager.appLanguage),
            category: question.category,
            isCorrect: isCorrect
        )
        
        playQuizSound(isCorrect: isCorrect)
        
        if isCorrect {
            triggerHapticNotification(.success)
            score += 1
            categoryBreakdown[question.category, default: 0] += 1
        } else {
            triggerHapticNotification(.error)
        }
        withAnimation(.spring(response: 0.35, dampingFraction: 0.7)) {
            showAnswerDetails = true
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) {
            withAnimation(.easeInOut(duration: 0.35)) {
                proxy.scrollTo("answerDetailsAnchor", anchor: .bottom)
            }
        }
    }
    
    private func nextQuestion(proxy: ScrollViewProxy) {
        if currentQuestionIndex + 1 < activeQuestions.count {
            withAnimation(.spring(response: 0.35, dampingFraction: 0.8)) {
                selectedAnswerIndex = nil
                showAnswerDetails = false
                currentQuestionIndex += 1
            }
            startQuestionTimer()
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.05) {
                withAnimation(.easeInOut(duration: 0.25)) {
                    proxy.scrollTo("questionTop", anchor: .top)
                }
            }
        } else {
            stopQuestionTimer()
            manager.updateQuizBestScore(score)
            let unlocked = achievements.recordQuizResult(score: score, total: activeQuestions.count, categoryBreakdown: categoryBreakdown)
            newlyUnlockedBadges = unlocked
            if !unlocked.isEmpty {
                triggerHapticNotification(.success)
            }
            withAnimation(.spring(response: 0.4, dampingFraction: 0.75)) {
                quizFinished = true
            }
            // Об отзыве теперь просит сам экран итогов (спокойная строка при хорошем результате), всплывающее окно не нужно
            PomegranateTreeManager.shared.record(.quiz)
        }
    }
    
    // MARK: - Таймер на ответ и звуки
    private func startQuestionTimer() {
        stopQuestionTimer()
        guard manager.quizTimerDuration > 0 else { return }
        timeRemaining = manager.quizTimerDuration
        questionCountdownTimer = Timer.scheduledTimer(withTimeInterval: 1.0, repeats: true) { _ in
            DispatchQueue.main.async {
                if self.timeRemaining > 1 {
                    self.timeRemaining -= 1
                } else {
                    self.timeRemaining = 0
                    self.handleTimeUp()
                }
            }
        }
    }
    
    private func stopQuestionTimer() {
        questionCountdownTimer?.invalidate()
        questionCountdownTimer = nil
    }
    
    private func handleTimeUp() {
        guard !showAnswerDetails, currentQuestionIndex < activeQuestions.count else { return }
        stopQuestionTimer()
        let question = activeQuestions[currentQuestionIndex]
        selectedAnswerIndex = -1 // Время вышло, не выбран никакой ответ
        
        QuizAdaptiveDiary.shared.recordQuestionAnswer(
            questionText: question.question(for: manager.appLanguage),
            category: question.category,
            isCorrect: false
        )
        
        playQuizSound(isCorrect: false)
        triggerHapticNotification(.error)
        
        withAnimation(.spring(response: 0.35, dampingFraction: 0.7)) {
            showAnswerDetails = true
        }
    }
    
    private func playQuizSound(isCorrect: Bool) {
        guard manager.quizSoundEffectsEnabled else { return }
        // 1057: Tink/Success chime, 1053: Error/Warning tone
        AudioServicesPlaySystemSound(isCorrect ? 1057 : 1053)
    }
    
    private func triggerHaptic(_ style: UIImpactFeedbackGenerator.FeedbackStyle) {
        manager.triggerHapticImpact(style)
    }
    
    private func triggerHapticNotification(_ type: UINotificationFeedbackGenerator.FeedbackType) {
        manager.triggerHapticNotification(type)
    }
}

