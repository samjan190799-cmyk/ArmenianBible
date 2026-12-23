import SwiftUI

// MARK: - Тексты дуэли онлайн
enum LiveDuelText {
    static func shareMessage(code: String, url: URL, _ language: AppLanguage) -> String {
        let text = language.pick(
            hy: "Խաղանք Աստվածաշնչի վիկտորինա ուղիղ եթերում: Սենյակի կոդը՝ \(code)",
            ru: "Сыграем в библейскую викторину онлайн! Код комнаты: \(code)",
            en: "Let's play a live Bible quiz! Room code: \(code)"
        )
        return text + "\n" + url.absoluteString
    }

    static func error(_ code: String, _ language: AppLanguage) -> String {
        switch code {
        case "not_found":
            return language.pick(hy: "Այդպիսի սենյակ չկա կամ այն արդեն փակվել է", ru: "Такой комнаты нет или она уже закрыта", en: "There is no such room, or it has already closed")
        case "full":
            return language.pick(hy: "Սենյակում արդեն երկու խաղացող կա", ru: "В комнате уже двое игроков", en: "The room already has two players")
        case "exists":
            return language.pick(hy: "Այս կոդը զբաղված է. փորձեք նորից", ru: "Этот код уже занят: попробуйте ещё раз", en: "That code is taken, please try again")
        case "network":
            return language.pick(hy: "Չհաջողվեց միանալ. ստուգեք ինտերնետը", ru: "Не удалось подключиться: проверьте интернет", en: "Could not connect. Check your internet")
        case "mismatch":
            return language.pick(
                hy: "Հարցերի շտեմարանները տարբեր են. երկուսն էլ թող թարմացնեն հավելվածը",
                ru: "У вас разные версии базы вопросов: обновите приложение у обоих",
                en: "The question banks differ: both of you should update the app"
            )
        default:
            return language.pick(hy: "Սխալ տեղի ունեցավ", ru: "Что-то пошло не так", en: "Something went wrong")
        }
    }
}

// MARK: - Вход: создать комнату или войти по коду
struct LiveDuelEntryView: View {
    let language: AppLanguage
    let categoryTitle: String
    let onCreate: () -> Void
    let onJoin: (String) -> Void
    let onClose: () -> Void

    @AppStorage("luys_manuscript_name") private var name = ""
    @State private var codeText = ""

    var body: some View {
        VStack(spacing: 0) {
            LuysSheetBar(title: "", language: language, onClose: onClose)

            ScrollView(showsIndicators: false) {
                VStack(spacing: 24) {
                    LuysIconNiche(symbol: "bolt.horizontal", pigment: .lapis, width: 92)

                    LuysScreenTitle(
                        title: language.pick(hy: "Ուղիղ մենամարտ", ru: "Дуэль онлайн", en: "Live duel"),
                        subtitle: language.pick(
                            hy: "Երկուսով միաժամանակ պատասխանեք նույն հարցերին. ով ավելի շատ ճիշտ պատասխան տա՝ հաղթում է:",
                            ru: "Вдвоём одновременно отвечайте на одни и те же вопросы: побеждает тот, у кого больше верных ответов.",
                            en: "You both answer the same questions at the same time: whoever gets more right wins."
                        ),
                        language: language
                    )

                    TextField(
                        "",
                        text: $name,
                        prompt: Text.fieldPrompt(language.pick(hy: "Ձեր անունը", ru: "Ваше имя", en: "Your name"))
                    )
                    .submitLabel(.done)
                    .luysField()

                    VStack(spacing: 8) {
                        Button(language.pick(hy: "Ստեղծել սենյակ", ru: "Создать комнату", en: "Create a room")) {
                            Haptics.impact(.soft)
                            onCreate()
                        }
                        .buttonStyle(LuysButtonStyle())
                        Text(categoryTitle)
                            .font(PaperFont.font(size: 13.5))
                            .foregroundColor(Paper.inkSecondary)
                    }

                    HStack(spacing: 12) {
                        LuysDivider()
                        Text(language.pick(hy: "կամ", ru: "или", en: "or"))
                            .font(PaperFont.font(size: 14))
                            .foregroundColor(Paper.inkSecondary)
                        LuysDivider()
                    }

                    joinForm
                }
                .padding(.horizontal, 20)
                .padding(.bottom, 28)
                .frame(maxWidth: 640)
                .frame(maxWidth: .infinity)
            }
        }
        .background(PaperBackground())
    }

    private var joinForm: some View {
        VStack(spacing: 12) {
            TextField(
                "",
                text: $codeText,
                prompt: Text.fieldPrompt(language.pick(hy: "Սենյակի կոդ", ru: "Код комнаты", en: "Room code"))
            )
            .multilineTextAlignment(.center)
            .textInputAutocapitalization(.characters)
            .autocorrectionDisabled(true)
            .submitLabel(.done)
            .luysField()
            .onChange(of: codeText) { value in
                let normalized = LiveDuelCode.normalize(value)
                if normalized != value { codeText = normalized }
            }

            Button(language.pick(hy: "Միանալ", ru: "Войти", en: "Join")) {
                Haptics.impact(.soft)
                onJoin(codeText)
            }
            .buttonStyle(LuysButtonStyle(kind: .secondary))
            .disabled(!LiveDuelCode.isValid(codeText))
        }
    }
}

// MARK: - Экран дуэли онлайн
struct LiveDuelView: View {
    let launch: LiveDuelLaunch

    @ObservedObject private var manager = BibleManager.shared
    @StateObject private var client: LiveDuelClient
    @Environment(\.dismiss) private var dismiss

    @State private var questions: [QuizQuestion] = []
    @State private var questionsSeed = 0
    @State private var mismatch = false
    @State private var share: PairShareItem?
    @State private var reported = false

    init(launch: LiveDuelLaunch) {
        self.launch = launch
        _client = StateObject(wrappedValue: LiveDuelClient(
            code: launch.code,
            name: ManuscriptPage.rememberedName,
            config: launch.config
        ))
    }

    private var language: AppLanguage { manager.appLanguage }

    var body: some View {
        ZStack {
            PaperBackground()
            VStack(spacing: 0) {
                topBar
                content
            }
            .frame(maxWidth: 640)
            .frame(maxWidth: .infinity)
        }
        .onAppear {
            Funnel.track("feature_used", ["feature": launch.config == nil ? "live_join" : "live_create"])
            client.connect()
        }
        .onReceive(client.$state) { syncQuestions($0) }
        .onReceive(NotificationCenter.default.publisher(for: UIApplication.willEnterForegroundNotification)) { _ in
            client.reconnectNow()
        }
        .sheet(item: $share) { item in
            ActivityView(activityItems: item.items)
        }
    }

    // MARK: Верхняя полоса
    private var topBar: some View {
        LuysSheetBar(
            title: language.pick(hy: "Ուղիղ մենամարտ", ru: "Дуэль онлайн", en: "Live duel"),
            language: language,
            onClose: { leaveAndClose() }
        ) {
            if client.link != .online && client.failure == nil {
                ProgressView()
                    .tint(Paper.gold)
                    .frame(width: 44, height: 44)
            }
        }
    }

    // MARK: Содержимое по фазам
    @ViewBuilder
    private var content: some View {
        if let failure = client.failure {
            messageView(symbol: "wifi.exclamationmark", text: LiveDuelText.error(failure, language))
        } else if mismatch {
            messageView(symbol: "exclamationmark.triangle", text: LiveDuelText.error("mismatch", language))
        } else if let state = client.state {
            switch state.phase {
            case "lobby":
                lobby(state)
            case "countdown":
                countdown(state)
            case "playing":
                LiveDuelPlayView(
                    state: state,
                    questions: questions,
                    language: language,
                    serverNow: { client.serverNow() },
                    onAnswer: { q, correct, ms in client.answer(q: q, correct: correct, ms: ms) }
                )
            default:
                finished(state)
            }
        } else {
            VStack(spacing: 14) {
                Spacer()
                ProgressView()
                    .tint(Paper.gold)
                Text(language.pick(hy: "Միանում ենք սենյակին…", ru: "Подключаемся к комнате…", en: "Connecting to the room…"))
                    .font(PaperFont.font(size: 15))
                    .foregroundColor(Paper.inkSecondary)
                Spacer()
            }
        }
    }

    private func messageView(symbol: String, text: String) -> some View {
        VStack {
            Spacer()
            LuysEmptyState(symbol: symbol, pigment: .garnet, title: text, language: language) {
                Button(language.pick(hy: "Փակել", ru: "Закрыть", en: "Close")) {
                    leaveAndClose()
                }
                .buttonStyle(LuysButtonStyle(kind: .secondary, isWide: false))
                .padding(.top, 20)
            }
            Spacer()
        }
    }

    // MARK: Лобби
    private func lobby(_ state: LiveDuelState) -> some View {
        ScrollView(showsIndicators: false) {
            VStack(spacing: 24) {
                VStack(spacing: 6) {
                    Text(language.pick(hy: "Սենյակի կոդ", ru: "Код комнаты", en: "Room code"))
                        .font(PaperFont.font(size: 14.5))
                        .foregroundColor(Paper.inkSecondary)
                    Text(state.code)
                        .font(PaperFont.font(size: 46, weight: .semibold).monospaced())
                        .tracking(6)
                        .lineLimit(1)
                        .minimumScaleFactor(0.6)
                        .foregroundColor(Paper.gold)
                    if let config = state.config {
                        Text(QuizDuelText.categoryLine(config.asDuel, language))
                            .font(PaperFont.font(size: 14))
                            .foregroundColor(Paper.inkSecondary)
                    }
                }
                .multilineTextAlignment(.center)
                .padding(.top, 10)

                Button {
                    Haptics.impact(.soft)
                    shareRoom(code: state.code)
                } label: {
                    LuysButtonLabel(
                        title: language.pick(hy: "Ուղարկել հրավերը", ru: "Отправить приглашение", en: "Send the invite"),
                        symbol: "square.and.arrow.up"
                    )
                }
                .buttonStyle(LuysButtonStyle(kind: .secondary))

                players(state)

                if !state.isHost {
                    Text(language.pick(
                        hy: "Սպասում ենք, որ սենյակը ստեղծողը սկսի խաղը",
                        ru: "Ждём, пока создатель комнаты начнёт игру",
                        en: "Waiting for the room's host to start the game"
                    ))
                    .font(PaperFont.font(size: 15))
                    .foregroundColor(Paper.inkSecondary)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                }
            }
            .padding(.horizontal, 20)
            .padding(.bottom, 24)
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            if state.isHost {
                LuysBottomBar {
                    Button(language.pick(hy: "Սկսել", ru: "Начать", en: "Start")) {
                        Haptics.impact(.medium)
                        client.startGame()
                    }
                    .buttonStyle(LuysButtonStyle())
                    .disabled(!(state.players.count == 2 && state.players.allSatisfy { $0.connected }))
                }
            }
        }
    }

    private func players(_ state: LiveDuelState) -> some View {
        LuysGroup(language: language) {
            ForEach(Array(state.players.enumerated()), id: \.offset) { index, player in
                if index > 0 {
                    LuysDivider(inset: 67)
                }
                LuysRow(
                    title: displayName(player),
                    caption: player.connected ? nil : language.pick(hy: "կապից դուրս է", ru: "не в сети", en: "offline"),
                    titleSize: 16
                ) {
                    LuysIconNiche(symbol: "person", pigment: index == 0 ? .garnet : .lapis)
                } trailing: {
                    Circle()
                        .fill(player.connected ? Paper.moss : Paper.fillMuted)
                        .frame(width: 10, height: 10)
                }
            }
            if state.players.count < 2 {
                LuysDivider(inset: 67)
                HStack(spacing: 13) {
                    ProgressView()
                        .tint(Paper.gold)
                        .frame(width: 38, height: 45)
                    Text(language.pick(hy: "Սպասում ենք ընկերոջը…", ru: "Ждём друга…", en: "Waiting for your friend…"))
                        .font(PaperFont.font(size: 16))
                        .foregroundColor(Paper.inkSecondary)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 10)
            }
        }
    }

    // MARK: Обратный отсчёт
    private func countdown(_ state: LiveDuelState) -> some View {
        TimelineView(.periodic(from: .now, by: 0.1)) { _ in
            let remaining = max(0, ((state.startsAt ?? 0) - client.serverNow()) / 1000)
            VStack(spacing: 20) {
                Spacer()
                Text(language.pick(hy: "Պատրաստվեք", ru: "Приготовьтесь", en: "Get ready"))
                    .font(PaperFont.font(size: 22, weight: .semibold))
                    .foregroundColor(Paper.ink)
                LuysNiche(pigment: .garnet, width: 150) {
                    Text("\(max(1, Int(remaining.rounded(.up))))")
                        .font(PaperFont.font(size: 84, weight: .semibold).monospacedDigit())
                }
                if let config = state.config {
                    Text(QuizDuelText.categoryLine(config.asDuel, language))
                        .font(PaperFont.font(size: 14.5))
                        .foregroundColor(Paper.inkSecondary)
                }
                Spacer()
            }
            .frame(maxWidth: .infinity)
        }
    }

    // MARK: Итог
    private func finished(_ state: LiveDuelState) -> some View {
        let mine = state.me?.score ?? 0
        let theirs = state.opponent?.score ?? 0
        let opponentName = state.opponent.map { displayName($0) } ?? QuizDuelText.opponent(nil, language)
        let verdict = state.abandoned == "opponent"
            ? language.pick(hy: "Մրցակիցը դուրս եկավ խաղից", ru: "Соперник вышел из игры", en: "Your opponent left the game")
            : QuizDuelText.verdict(mine: mine, theirs: theirs, language)
        return ScrollView(showsIndicators: false) {
            VStack(spacing: 24) {
                LuysIconNiche(symbol: "trophy", pigment: .amber, width: 92)

                LuysScreenTitle(title: verdict, language: language)

                QuizDuelScores(
                    mine: mine,
                    theirs: theirs,
                    total: state.config?.n ?? 0,
                    opponent: opponentName,
                    language: language
                )
                .onAppear { reportFinish() }

                VStack(spacing: 12) {
                    if state.opponent != nil && state.abandoned == nil {
                        rematch(state)
                    }
                    QuizCloseLink(language: language) {
                        leaveAndClose()
                    }
                }
            }
            .padding(.horizontal, 20)
            .padding(.top, 8)
            .padding(.bottom, 24)
        }
    }

    @ViewBuilder
    private func rematch(_ state: LiveDuelState) -> some View {
        let iAsked = state.me?.rematch ?? false
        if state.opponent?.rematch == true && !iAsked {
            Text(language.pick(hy: "Մրցակիցը ռեվանշ է ուզում", ru: "Соперник хочет реванш", en: "Your opponent wants a rematch"))
                .font(PaperFont.font(size: 14.5))
                .foregroundColor(Paper.gold)
        }
        Button(iAsked
               ? language.pick(hy: "Սպասում ենք մրցակցին…", ru: "Ждём соперника…", en: "Waiting for your opponent…")
               : language.pick(hy: "Ռեվանշ", ru: "Реванш", en: "Rematch")) {
            Haptics.impact(.soft)
            client.rematch()
        }
        .buttonStyle(LuysButtonStyle())
        .disabled(iAsked)
    }

    // MARK: Помощники
    private func displayName(_ player: LiveDuelPlayer) -> String {
        if player.you {
            let suffix = language.pick(hy: " (Դուք)", ru: " (вы)", en: " (you)")
            return (player.name.isEmpty ? language.pick(hy: "Դուք", ru: "Вы", en: "You") : player.name + suffix)
        }
        return player.name.isEmpty ? QuizDuelText.opponent(nil, language) : player.name
    }

    private func shareRoom(code: String) {
        guard let url = LiveDuelCode.inviteURL(code) else { return }
        share = PairShareItem(items: [LiveDuelText.shareMessage(code: code, url: url, language)])
    }

    private func reportFinish() {
        guard !reported else { return }
        reported = true
        Funnel.track("feature_used", ["feature": "live_finish"])
    }

    /// Вопросы получаются из «семени» комнаты; при реванше «семя» новое, и вопросы собираются заново
    private func syncQuestions(_ state: LiveDuelState?) {
        guard let config = state?.config else { return }
        guard config.s != questionsSeed || questions.isEmpty else { return }
        questionsSeed = config.s
        if let ready = QuizDuelEngine.questions(for: config.asDuel) {
            questions = ready
            mismatch = false
        } else {
            questions = []
            mismatch = true
        }
    }

    private func leaveAndClose() {
        client.leave()
        dismiss()
    }
}

// MARK: - Сам вопрос: оба отвечают одновременно
struct LiveDuelPlayView: View {
    let state: LiveDuelState
    let questions: [QuizQuestion]
    let language: AppLanguage
    let serverNow: () -> Double
    /// Номер вопроса, верен ли ответ, сколько миллисекунд ушло на ответ
    let onAnswer: (Int, Bool, Int) -> Void

    @State private var picked: [Int: Int] = [:]

    var body: some View {
        if state.q < questions.count {
            let question = questions[state.q]
            ScrollView(showsIndicators: false) {
                VStack(spacing: 18) {
                    scoreboard
                    timerBar

                    QuizQuestionTitle(
                        category: question.category,
                        text: question.question(for: language),
                        language: language
                    )

                    let options = question.options(for: language)
                    VStack(spacing: 10) {
                        ForEach(options.indices, id: \.self) { index in
                            optionButton(index: index, text: options[index], question: question)
                        }
                    }

                    opponentLine
                }
                .padding(.horizontal, 20)
                .padding(.bottom, 30)
            }
        } else {
            VStack {
                Spacer()
                ProgressView()
                    .tint(Paper.gold)
                Spacer()
            }
        }
    }

    // MARK: Счёт
    private var scoreboard: some View {
        HStack(alignment: .firstTextBaseline) {
            scoreCell(name: language.pick(hy: "Դուք", ru: "Вы", en: "You"), score: state.me?.score ?? 0, alignment: .leading)
            Text("\(state.q + 1) / \(state.config?.n ?? questions.count)")
                .font(PaperFont.font(size: 14, weight: .medium).monospacedDigit())
                .foregroundColor(Paper.inkSecondary)
                .fixedSize()
            scoreCell(
                name: (state.opponent?.name.isEmpty ?? true) ? QuizDuelText.opponent(nil, language) : (state.opponent?.name ?? ""),
                score: state.opponent?.score ?? 0,
                alignment: .trailing
            )
        }
    }

    private func scoreCell(name: String, score: Int, alignment: HorizontalAlignment) -> some View {
        VStack(alignment: alignment, spacing: 0) {
            Text("\(score)")
                .font(PaperFont.font(size: 28, weight: .semibold).monospacedDigit())
                .foregroundColor(Paper.ink)
            Text(name)
                .font(PaperFont.font(size: 13.5))
                .foregroundColor(Paper.inkSecondary)
                .lineLimit(1)
        }
        .frame(maxWidth: .infinity, alignment: Alignment(horizontal: alignment, vertical: .center))
        .accessibilityElement(children: .combine)
    }

    // MARK: Время вопроса
    private var timerBar: some View {
        TimelineView(.periodic(from: .now, by: 0.1)) { _ in
            let left = state.isRevealing
                ? 0
                : max(0, ((state.qStart ?? 0) + state.questionMs - serverNow()) / 1000)
            QuizTimerBar(
                left: left,
                total: max(1, state.questionMs / 1000),
                isUrgent: left <= 5 && !state.isRevealing
            )
        }
    }

    // MARK: Варианты ответа
    private func optionButton(index: Int, text: String, question: QuizQuestion) -> some View {
        Button {
            choose(index, question: question)
        } label: {
            QuizOptionCard(
                letter: ["A", "B", "C", "D"][min(index, 3)],
                text: text,
                look: look(index, question)
            )
        }
        .buttonStyle(FluidSpringButtonStyle(scaleDown: 0.98))
        .disabled(picked[state.q] != nil || state.isRevealing)
    }

    /// Верный ответ виден, только когда время вопроса вышло или ответили оба
    private func look(_ index: Int, _ question: QuizQuestion) -> QuizOptionCard.Look {
        let isMine = picked[state.q] == index
        if state.isRevealing {
            if index == question.correctAnswerIndex { return .correct }
            return isMine ? .wrong : .dimmed
        }
        return isMine ? .picked : .idle
    }

    private func choose(_ index: Int, question: QuizQuestion) {
        guard picked[state.q] == nil, !state.isRevealing else { return }
        picked[state.q] = index
        Haptics.impact(.soft)
        let now = serverNow()
        let spent = Int(max(0, now - (state.qStart ?? now)))
        onAnswer(state.q, index == question.correctAnswerIndex, spent)
    }

    // MARK: Что делает соперник
    private var opponentLine: some View {
        let opponent = state.opponent
        let text: String
        if opponent?.connected == false {
            text = language.pick(hy: "Մրցակիցը կապից դուրս է…", ru: "Соперник потерял связь…", en: "Your opponent lost connection…")
        } else if state.isRevealing {
            if opponent?.answered != true {
                text = language.pick(hy: "Մրցակիցը չհասցրեց պատասխանել", ru: "Соперник не успел ответить", en: "Your opponent ran out of time")
            } else if opponent?.correct == true {
                text = language.pick(hy: "Մրցակիցը ճիշտ պատասխանեց", ru: "Соперник ответил верно", en: "Your opponent got it right")
            } else {
                text = language.pick(hy: "Մրցակիցը սխալվեց", ru: "Соперник ошибся", en: "Your opponent got it wrong")
            }
        } else if opponent?.answered == true {
            text = language.pick(hy: "Մրցակիցը պատասխանել է", ru: "Соперник уже ответил", en: "Your opponent has answered")
        } else {
            text = language.pick(hy: "Մրցակիցը մտածում է…", ru: "Соперник думает…", en: "Your opponent is thinking…")
        }
        return Text(text)
            .font(PaperFont.font(size: 14.5))
            .foregroundColor(Paper.inkSecondary)
    }
}
