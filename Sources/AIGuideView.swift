import SwiftUI

// MARK: - Экран помощника
/// Чат «Духовный Проводник»: шапка, беседа, отправка вопросов и память. Остальное в своих файлах: начало чата
/// (AIGuideWelcome.swift), строки беседы (AIChatComponents.swift, AIVerseCard.swift), поле вопроса (AIGuideInputBar.swift),
/// история бесед (AIChatHistoryPanel.swift)
struct AIGuideView: View {
    @ObservedObject var manager = BibleManager.shared
    @ObservedObject private var subscriptionManager = SubscriptionManager.shared
    /// История бесед: каждая беседа хранится отдельно, открытая показывается на экране
    @ObservedObject private var store = AIChatStore.shared
    /// Вопрос, который ждёт в поле ввода: его кладёт сюда экран «Стих по фото» (PhotoVerseCard.swift)
    @ObservedObject private var prefill = AIQuestionPrefill.shared
    /// Набранный текст. Именно @State: за каждой буквой следит само поле, а не весь экран
    @State private var draft = AIQuestionDraft()
    @State private var isShowingPaywall = false
    @State private var isHistoryOpen = false
    @State private var isShowingMemory = false
    @State private var showingNoKeyAlert = false

    // Экспорт и Toast
    @State private var shareItem: ShareItem? = nil
    @State private var showCopiedToast = false
    @State private var toastMessage = ""

    @Environment(\.colorScheme) private var colorScheme

    private var language: AppLanguage { manager.appLanguage }
    private var accentColor: Color { manager.accentTheme.color }

    /// Ждём ответ в открытой беседе (в других беседах ответ может ждать независимо)
    private var isAskingAI: Bool {
        store.isPending(store.currentID)
    }

    var body: some View {
        ZStack {
            PaperBackground()

            VStack(spacing: 0) {
                header
                AIConversationScroll(store: store) {
                    conversation
                }
                AIGuideInputBar(
                    draft: draft,
                    language: language,
                    isWaiting: isAskingAI,
                    onSend: { ask($0) },
                    onOpenPaywall: { openPaywall() }
                )
            }
            .frame(maxWidth: 680)
            .frame(maxWidth: .infinity)
            // Свайп от левого края открывает историю чатов
            .simultaneousGesture(
                DragGesture(minimumDistance: 24)
                    .onEnded { value in
                        if value.startLocation.x < 28 && value.translation.width > 70 && abs(value.translation.height) < 60 {
                            openHistory()
                        }
                    }
            )

            historyDrawer
            copiedToast
        }
        .modifier(AIFreshChatOnOpen(store: store))
        .onAppear { applyPrefill() }
        .onChange(of: prefill.text) { _ in applyPrefill() }
        .sheet(isPresented: $isShowingPaywall) {
            PaywallView(source: "ai")
        }
        .sheet(item: $shareItem) { item in
            ActivityView(activityItems: [item.image])
        }
        .sheet(isPresented: $isShowingMemory) {
            AIMemoryView()
        }
        .alert("alert_empty_key_title".localized(for: language), isPresented: $showingNoKeyAlert) {
            Button("alert_ok_button".localized(for: language), role: .cancel) {}
        } message: {
            Text(String(format: "alert_empty_key_message".localized(for: language), manager.activeProvider.displayName))
        }
    }
}

extension AIGuideView {
    // MARK: - Шапка
    private var header: some View {
        ZStack {
            Text("ai_guide_title".localized(for: language))
                .font(PaperFont.font(size: 17, weight: .semibold))
                .foregroundColor(Paper.ink)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
                .padding(.horizontal, 52)
                .accessibilityAddTraits(.isHeader)

            HStack {
                roundButton("clock.arrow.circlepath", label: "ai_history_title") {
                    openHistory()
                }
                Spacer()
                // Новый чат: пустая беседа сохраняется только после первого вопроса
                if !store.messages.isEmpty {
                    roundButton("square.and.pencil", label: "ai_new_chat") {
                        startNewChat()
                    }
                    .transition(.opacity)
                }
            }
        }
        .frame(height: 44)
        .padding(.horizontal, 20)
        .padding(.top, 4)
    }

    private func roundButton(_ symbol: String, label: String, action: @escaping () -> Void) -> some View {
        Button {
            triggerHaptic(.light)
            action()
        } label: {
            Image(systemName: symbol)
                .font(.system(size: 17, weight: .regular))
                .foregroundColor(Paper.inkSecondary)
                .frame(width: 44, height: 44)
                .background(Circle().fill(SanctuaryPalette.surface))
                .overlay(Circle().strokeBorder(SanctuaryPalette.border, lineWidth: 1))
        }
        .buttonStyle(FluidSpringButtonStyle(scaleDown: 0.90))
        .accessibilityLabel(Text(label.localized(for: language)))
    }

    // MARK: - Беседа

    @ViewBuilder
    private var conversation: some View {
        if store.messages.isEmpty {
            AIGuideWelcome(
                language: language,
                accentColor: accentColor,
                latest: store.latest,
                onAsk: { ask($0) },
                onContinue: { store.select($0) }
            )
            .padding(.top, 11)
        } else {
            ForEach(store.messages) { message in
                row(message)
                    .padding(.horizontal, 20)
                    .padding(.top, 18)
                    .id(message.id)
            }
            whatIsNext
                .padding(.horizontal, 20)
                .padding(.top, 18)
        }
    }

    @ViewBuilder
    private func row(_ message: AIChatMessage) -> some View {
        if message.isUser {
            AIQuestionRow(text: message.text, language: language, onCopy: { copyText($0) })
        } else {
            AIAnswerRow(
                message: message,
                language: language,
                accentColor: accentColor,
                verseActions: AIVerseActions(
                    open: { openVerse($0) },
                    copy: { copyText("\($0.text(for: language))\n— \($0.reference(for: language))") },
                    share: { shareVerse($0) }
                ),
                onCopy: { copyText($0) },
                onOpenMemory: { openMemory() },
                onOpenPaywall: { openPaywall() },
                onUndoMemory: { undoMemory(message) }
            )
        }
    }

    /// Под последней репликой: лампада, пока ждём ответ; «Повторить», если он не пришёл; что спросить дальше, если пришёл
    @ViewBuilder
    private var whatIsNext: some View {
        if isAskingAI {
            AIWaitingRow(language: language)
        } else if let last = store.messages.last {
            if last.isUser {
                AIFailureRow(
                    failure: store.currentID.flatMap { store.failures[$0] },
                    language: language,
                    onRetry: { askAgain() },
                    onOpenPaywall: { openPaywall() }
                )
            } else if last.verse != nil && subscriptionManager.canAskAI() {
                AIFollowUpRow(
                    items: AIFollowUp.offered(after: store.messages.last(where: { $0.isUser })?.text),
                    language: language,
                    onAsk: { title in
                        Funnel.track("feature_used", ["feature": "ai_follow_up"])
                        ask(title)
                    }
                )
            }
        }
    }

    /// Открывает главу Библии на этом стихе. Вернутся на вкладку — беседа будет на месте
    private func openVerse(_ verse: BibleVerse) {
        triggerHaptic(.light)
        store.keepsChatOnReturn = ScriptureLocator.open(verse)
    }

    // MARK: - Отправка вопроса

    /// true — вопрос ушёл
    @discardableResult
    private func ask(_ rawQuestion: String) -> Bool {
        let question = rawQuestion.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !question.isEmpty, !isAskingAI, isAllowedToAsk() else { return false }
        triggerHaptic(.soft)
        hideKeyboard()
        Funnel.track("feature_used", ["feature": "ai_question"])

        // Прошлые реплики этой беседы уходят ИИ как контекст, чтобы он понимал уточняющие вопросы
        let history = store.messages
        // Добавляем вопрос в открытую беседу (новый чат создаётся здесь, с названием по вопросу)
        var chatID = UUID()
        withAnimation(PaperMotion.animation(PaperMotion.appear)) {
            chatID = store.addMessage(AIChatMessage(isUser: true, text: question))
            store.setPending(true, for: chatID)
        }
        send(question, history: history, chatID: chatID)
        return true
    }

    /// «Повторить»: вопрос уже стоит в беседе последним, второй раз его не добавляем
    private func askAgain() {
        guard let question = store.messages.last, question.isUser, let chatID = store.currentID,
              !isAskingAI, isAllowedToAsk() else { return }
        triggerHaptic(.soft)
        Funnel.track("feature_used", ["feature": "ai_ask_again"])
        withAnimation(PaperMotion.animation(PaperMotion.swap)) {
            store.setPending(true, for: chatID)
        }
        send(question.text, history: Array(store.messages.dropLast()), chatID: chatID)
    }

    private func isAllowedToAsk() -> Bool {
        if !subscriptionManager.canAskAI() {
            triggerHaptic(.medium)
            openPaywall()
            return false
        }
        if manager.effectiveAPIKey(for: manager.activeProvider).isEmpty {
            // Ключ пуст только пока не задан адрес сервера ИИ: тогда остаётся ввести свой ключ
            triggerHaptic(.medium)
            showingNoKeyAlert = true
            return false
        }
        return true
    }

    private func send(_ question: String, history: [AIChatMessage], chatID: UUID) {
        let task = AIChatRequest.task(for: question)
        Task { @MainActor in
            // Что вспомнить из других бесед (и, в первый раз, спросить об этом согласие).
            // Готовый вопрос говорит об этой беседе или о самом стихе, прошлые к нему не прикладываем
            var past = AIRecallResult.empty
            if task == nil {
                past = await recallPastChats(question: question, excluding: chatID)
            }
            sendToAI(question, task: task, history: history, past: past, chatID: chatID)
        }
    }

    /// Сам запрос к ИИ и всё, что делается с ответом
    private func sendToAI(_ question: String, task: AIChatTask?, history: [AIChatMessage], past: AIRecallResult, chatID: UUID) {
        manager.askBibleAI(question: question, task: task, history: history, pastContext: past.block) { result in
            DispatchQueue.main.async {
                switch result {
                case .success(let answer):
                    self.show(answer, past: past, chatID: chatID)
                case .failure(let error):
                    withAnimation(PaperMotion.animation(PaperMotion.swap)) {
                        self.store.setFailure(self.failure(from: error), for: chatID)
                        self.store.setPending(false, for: chatID)
                    }
                }
            }
        }
    }

    private func show(_ answer: BibleAnswer, past: AIRecallResult, chatID: UUID) {
        subscriptionManager.recordAiQuestionUsed()
        var message = AIChatMessage(isUser: false, text: answer.answerText, verses: answer.verses)
        // Под ответом названы беседы, места из которых приложены к вопросу
        if !past.usedChatIDs.isEmpty {
            message.memoryNote = AIMemoryNote(recalledIDs: past.usedChatIDs)
            Funnel.track("feature_used", ["feature": "ai_recall_used"])
        }
        // Ответ возвращается в ту беседу, где задан вопрос, даже если человек уже открыл другую
        withAnimation(PaperMotion.animation(PaperMotion.appear)) {
            _ = store.addMessage(message, to: chatID)
            store.setPending(false, for: chatID)
        }
        if let reply = answer.memory {
            let messageID = message.id
            Task { @MainActor in
                await applyMemory(reply, messageID: messageID, chatID: chatID, recalled: past.usedChatIDs)
            }
        }
    }

    /// Причину называем, только если по ней понятно, что делать: появиться в сети, подождать или открыть подписку
    private func failure(from error: Error) -> AIChatFailure {
        let code = (error as NSError).code
        let isRefused = code == 401 || code == 403
        let isUsedUp = code == 429
        let isClear = isRefused || isUsedUp || code == 451 || code == 503 || BibleManager.offlineCodes.contains(code)
        return AIChatFailure(
            reason: isClear ? error.localizedDescription : nil,
            needsSubscription: isRefused || (isUsedUp && !subscriptionManager.isPremium)
        )
    }

    // MARK: - Прошлые беседы
    /// Подходящие места из других бесед: только по подписке, при включённой памяти и после согласия.
    /// Поиск идёт на телефоне и вне главного потока (AIChatRecall.swift)
    @MainActor
    private func recallPastChats(question: String, excluding chatID: UUID) async -> AIRecallResult {
        let memory = AIMemoryStore.shared
        let limit = AIChatRecall.limit(forQuestionLength: question.utf16.count)
        guard limit > 0, SubscriptionManager.premiumSnapshot, memory.isEnabled, memory.recall != false else { return .empty }
        let sources = store.recallSources(excluding: chatID)
        guard !sources.isEmpty else { return .empty }

        if memory.recall == nil {
            // Спрашиваем один раз; без «да» прошлые беседы не отправляются. Пока человек не согласился на сам ИИ,
            // не спрашиваем: два окна подряд на один вопрос ни к чему, спросим со следующего
            guard AIServerConsent.isGiven else { return .empty }
            if let agreed = await AIServerConsent.askRecall() {
                memory.setRecall(agreed)
            }
        }
        guard memory.recall == true else { return .empty }

        return await Task.detached(priority: .userInitiated) {
            AIChatRecall.result(question: question, chats: AIChatRecall.load(sources), now: Date(), limit: limit)
        }.value
    }
    
    // MARK: - Память и указания
    /// Выполняет то, о чём человек попросил в сообщении: «отвечай короче», «запомни, что…», «забудь…»
    @MainActor
    private func applyMemory(_ reply: AIMemoryReply, messageID: UUID, chatID: UUID, recalled: [UUID]) async {
        var commands = reply.commands
        var isDeclined = false
        // Без согласия хранить и отправлять ничего не запоминаем; забыть можно и без него
        let wantsToSave = !commands.rules.isEmpty || (reply.canUseFacts && !commands.facts.isEmpty)
        if wantsToSave {
            let agreed = await AIServerConsent.ensureMemory()
            if !agreed {
                commands.rules = []
                if reply.canUseFacts {
                    commands.facts = []
                }
                isDeclined = true
            }
        }

        let memory = AIMemoryStore.shared
        let outcome = memory.apply(commands, numbered: reply.numbered, canUseFacts: reply.canUseFacts)
        memory.remember(forgotten: outcome.removed, for: messageID)

        let note = AIMemoryNote(
            addedIDs: outcome.added.map { $0.id },
            removedCount: outcome.removed.count,
            needsPremium: outcome.needsPremium,
            isFull: outcome.isFull,
            isDeclined: isDeclined,
            recalledIDs: recalled
        )
        guard !note.isEmpty else { return }
        store.setMemoryNote(note, messageID: messageID, chatID: chatID)

        if !outcome.added.isEmpty {
            Funnel.track("feature_used", ["feature": "ai_memory_saved"])
        }
        if outcome.needsPremium {
            Funnel.track("feature_used", ["feature": "ai_memory_premium"])
        }
    }

    private func undoMemory(_ message: AIChatMessage) {
        guard var note = message.memoryNote, let chatID = store.currentID else { return }
        triggerHaptic(.light)
        AIMemoryStore.shared.undo(addedIDs: note.addedIDs, messageID: message.id)
        note.isUndone = true
        store.setMemoryNote(note, messageID: message.id, chatID: chatID)
    }

    private func openMemory() {
        hideKeyboard()
        isShowingMemory = true
    }

    private func openPaywall() {
        hideKeyboard()
        isShowingPaywall = true
    }

    // MARK: - История чатов (боковая панель)
    private var historyDrawer: some View {
        GeometryReader { proxy in
            let width = min(proxy.size.width * 0.86, 340)
            ZStack(alignment: .leading) {
                if isHistoryOpen {
                    // Затемнение: нажатие или свайп влево закрывают панель
                    Color.black.opacity(0.35)
                        .ignoresSafeArea()
                        .onTapGesture { closeHistory() }
                        .gesture(
                            DragGesture(minimumDistance: 24)
                                .onEnded { value in
                                    if value.translation.width < -50 && abs(value.translation.height) < 80 {
                                        closeHistory()
                                    }
                                }
                        )
                        .transition(.opacity)

                    AIChatHistoryPanel(
                        store: store,
                        language: language,
                        accentColor: accentColor,
                        onNewChat: {
                            startNewChat()
                            closeHistory()
                        },
                        onSelect: { id in
                            Funnel.track("feature_used", ["feature": "ai_chat_switch"])
                            store.select(id)
                            closeHistory()
                        },
                        onOpenMemory: {
                            triggerHaptic(.light)
                            closeHistory()
                            openMemory()
                        },
                        onClose: { closeHistory() }
                    )
                    .frame(width: width)
                    .frame(maxHeight: .infinity)
                    .shadow(color: Color.black.opacity(0.25), radius: 14, x: 4, y: 0)
                    .transition(.move(edge: .leading))
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        }
        .allowsHitTesting(isHistoryOpen)
        .animation(.spring(response: 0.34, dampingFraction: 0.86), value: isHistoryOpen)
    }

    private func openHistory() {
        guard !isHistoryOpen else { return }
        hideKeyboard()
        Funnel.track("feature_used", ["feature": "ai_history_open"])
        isHistoryOpen = true
    }

    private func closeHistory() {
        isHistoryOpen = false
    }

    /// Вопрос, присланный из другого экрана, ложится в поле ввода. Сам он не отправляется:
    /// человек читает его и отправляет сам, поэтому бесплатные вопросы не тратятся втихую
    private func applyPrefill() {
        guard let text = prefill.text, !text.isEmpty else { return }
        draft.text = text
        prefill.text = nil
    }

    private func startNewChat() {
        guard !store.messages.isEmpty else { return }
        Funnel.track("feature_used", ["feature": "ai_new_chat"])
        withAnimation(PaperMotion.animation(PaperMotion.swap)) {
            store.startNewChat()
        }
        draft.text = ""
    }

    // MARK: - Копирование и открытка

    @ViewBuilder
    private var copiedToast: some View {
        if showCopiedToast {
            VStack {
                Spacer()
                HStack(spacing: 8) {
                    Image(systemName: "checkmark.circle.fill")
                        .foregroundColor(Paper.moss)
                    Text(toastMessage)
                        .font(PaperFont.font(size: 14, weight: .medium))
                        .foregroundColor(Paper.page)
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 12)
                .background(Paper.ink.opacity(0.92))
                .cornerRadius(25)
                .shadow(radius: 10)
                .padding(.bottom, 104)
                .transition(.move(edge: .bottom).combined(with: .opacity))
            }
            .animation(.spring(response: 0.3, dampingFraction: 0.7), value: showCopiedToast)
        }
    }

    private func showToastMessage(_ text: String) {
        triggerHaptic(.soft)
        toastMessage = text
        withAnimation(.spring(response: 0.3, dampingFraction: 0.7)) {
            showCopiedToast = true
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 2.5) {
            withAnimation(.spring(response: 0.3, dampingFraction: 0.7)) {
                showCopiedToast = false
            }
        }
    }
    
    private func copyText(_ text: String) {
        UIPasteboard.general.string = text
        showToastMessage("copied_to_clipboard".localized(for: language))
    }
    
    @MainActor
    private func shareVerse(_ verse: BibleVerse) {
        let exportView = VerseCardExportView(
            verse: verse,
            theme: manager.accentTheme,
            colorScheme: colorScheme
        )
        let hostingController = UIHostingController(rootView: exportView)
        hostingController.view.frame = CGRect(x: 0, y: 0, width: 1080, height: 1080)
        hostingController.view.backgroundColor = UIColor.clear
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

// MARK: - Прокрутка беседы
/// Вопрос ждёт ответа или остался без него: виден конец беседы, где лампада или «Повторить». Пришёл ответ: экран встаёт
/// на вопрос, и читать начинают со стиха, а не с конца. Так же открывается прежняя беседа
private struct AIConversationScroll<Content: View>: View {
    @ObservedObject var store: AIChatStore
    @ViewBuilder var content: () -> Content

    private enum Marker: Hashable {
        case start, end
    }

    /// Беседа, её последняя реплика и ждёт ли она ответа: по их перемене видно, что произошло
    private struct Place: Equatable {
        let chatID: UUID?
        let lastID: UUID?
        let isWaiting: Bool
    }

    @State private var shown: Place? = nil
    /// Пока открыта другая вкладка, не прокручиваем: сделаем это, когда человек вернётся
    @State private var isOnScreen = false

    private var current: Place {
        Place(chatID: store.currentID, lastID: store.messages.last?.id, isWaiting: store.isPending(store.currentID))
    }

    var body: some View {
        ScrollViewReader { proxy in
            ScrollView {
                LazyVStack(spacing: 0) {
                    Color.clear
                        .frame(height: 1)
                        .id(Marker.start)
                    content()
                    // Последняя строка останавливается выше полосы, на которой текст гаснет
                    Color.clear
                        .frame(height: AIConversationFade.bottomHeight)
                        .id(Marker.end)
                }
            }
            .scrollDismissesKeyboard(.interactively)
            .mask { AIConversationFade() }
            .onAppear {
                isOnScreen = true
                follow(with: proxy)
            }
            .onDisappear {
                isOnScreen = false
            }
            .onChange(of: current) { _ in
                if isOnScreen {
                    follow(with: proxy)
                }
            }
        }
    }

    private func follow(with proxy: ScrollViewProxy) {
        let now = current
        guard now != shown else { return }
        // Плавно едем только внутри беседы; первый вопрос нового чата тоже здесь
        let isSmooth = shown?.chatID == now.chatID || now.isWaiting
        shown = now
        guard let last = store.messages.last else {
            scroll(to: Marker.start, .top, isSmooth: false, with: proxy)
            return
        }
        if last.isUser {
            scroll(to: Marker.end, .bottom, isSmooth: isSmooth, with: proxy)
        } else if let question = store.messages.last(where: { $0.isUser }) {
            scroll(to: question.id, .top, isSmooth: isSmooth, with: proxy)
        }
    }

    /// На следующем шаге: новая строка сначала должна лечь на место
    private func scroll<ID: Hashable>(to id: ID, _ anchor: UnitPoint, isSmooth: Bool, with proxy: ScrollViewProxy) {
        DispatchQueue.main.async {
            if isSmooth {
                withAnimation(PaperMotion.animation(PaperMotion.appear)) {
                    proxy.scrollTo(id, anchor: anchor)
                }
            } else {
                proxy.scrollTo(id, anchor: anchor)
            }
        }
        guard !isSmooth else { return }
        // Настоящая высота строк длинной беседы известна, только когда они появились: уточняем место
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.12) {
            proxy.scrollTo(id, anchor: anchor)
        }
    }
}

/// Беседа гаснет под шапкой и над полем вопроса
private struct AIConversationFade: View {
    static let bottomHeight: CGFloat = 28

    var body: some View {
        VStack(spacing: 0) {
            LinearGradient(colors: [Color.black.opacity(0), Color.black], startPoint: .top, endPoint: .bottom)
                .frame(height: 10)
            Color.black
            LinearGradient(colors: [Color.black, Color.black.opacity(0)], startPoint: .top, endPoint: .bottom)
                .frame(height: Self.bottomHeight)
        }
    }
}

// MARK: - Чистый чат при открытии
/// Вкладка помощника открывается с новым чатом, прежние беседы остаются в истории. Так же после возвращения
/// в приложение, если человека не было дольше десяти минут (на короткий выход за цитатой чат не теряется).
/// Исключения: ответ ещё идёт, пришёл, пока человека не было, или не пришёл совсем; из беседы открывали стих в Библии
private struct AIFreshChatOnOpen: ViewModifier {
    @ObservedObject var store: AIChatStore
    @Environment(\.scenePhase) private var scenePhase
    @State private var leftTabAt: Date? = nil
    @State private var backgroundedAt: Date? = nil

    func body(content: Content) -> some View {
        content
            .onAppear {
                startFresh(leftAt: leftTabAt)
            }
            .onDisappear {
                leftTabAt = Date()
            }
            .onChange(of: scenePhase) { phase in
                if phase == .background {
                    backgroundedAt = Date()
                } else if phase == .active, let since = backgroundedAt {
                    backgroundedAt = nil
                    if Date().timeIntervalSince(since) > 600 {
                        store.keepsChatOnReturn = false
                        startFresh(leftAt: since)
                    }
                }
            }
    }

    private func startFresh(leftAt: Date?) {
        let keepsChat = store.keepsChatOnReturn
        store.keepsChatOnReturn = false
        guard !keepsChat, !store.isPending(store.currentID) else { return }
        if let last = store.messages.last {
            // Вопрос остался без ответа: под ним кнопка «Повторить»
            if last.isUser { return }
            // Ответ пришёл, пока человека не было: сначала даём его прочитать
            if let leftAt, last.timestamp > leftAt { return }
        }
        store.startNewChat()
    }
}
