import SwiftUI

// MARK: - Экран «Нарек утешает»
struct NarekConsolationView: View {
    @ObservedObject private var manager = BibleManager.shared
    @ObservedObject private var subscription = SubscriptionManager.shared
    @Environment(\.dismiss) private var dismiss

    @State private var selectedThemes: Set<ConsolationTheme> = []
    @State private var text = ""
    @State private var matches: [NarekMatch] = []
    @State private var matchIndex = 0
    @State private var showsFullText = false
    @State private var showsCareNote = false
    @State private var isLimitReached = false
    @State private var isShowingPaywall = false
    @State private var manuscriptLaunch: ManuscriptLaunch?
    @State private var aiWord: String?
    @State private var isAskingAI = false
    @State private var aiFailed = false
    @FocusState private var isTextFocused: Bool

    private static let feature = "narek_consolation"
    private var language: AppLanguage { manager.appLanguage }
    private var isPremium: Bool { subscription.isPremium }
    private var current: NarekMatch? { matches.indices.contains(matchIndex) ? matches[matchIndex] : nil }

    private var hasAIKey: Bool {
        !manager.effectiveAPIKey(for: manager.activeProvider).isEmpty
    }

    var body: some View {
        NavigationStack {
            ZStack {
                PaperBackground()
                ScrollView {
                    VStack(spacing: 20) {
                        header
                        moodChips
                        inputField
                        findButton
                        if showsCareNote { careNote }
                        if isLimitReached { limitCard }
                        if let match = current {
                            resultCard(match)
                                .transition(.opacity.combined(with: .move(edge: .bottom)))
                        }
                        if !isPremium { footerNote }
                    }
                    .padding(.horizontal, 20)
                    .padding(.top, 8)
                    .padding(.bottom, 40)
                    .frame(maxWidth: 640)
                    .frame(maxWidth: .infinity)
                }
                .scrollDismissesKeyboard(.interactively)
            }
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                LuysCloseItem(language: language) { dismiss() }
            }
        }
        .onAppear { Funnel.track("feature_used", ["feature": "consolation"]) }
        .sheet(isPresented: $isShowingPaywall) {
            PaywallView(source: "consolation")
        }
        .fullScreenCover(item: $manuscriptLaunch) { launch in
            ManuscriptStudioView(source: launch.source)
        }
        .onAppear { runLaunchArguments() }
    }

    // MARK: Шапка
    private var header: some View {
        LuysScreenHeader(
            art: .consolation,
            title: language.pick(hy: "Նարեկը մխիթարում է", ru: "Нарек утешает", en: "Narek Consoles"),
            subtitle: language.pick(
                hy: "Մեկ նախադասությամբ ասեք՝ ինչ կա սրտում: Հավելվածը կգտնի ձեզ համար աղոթք Գրիգոր Նարեկացու ոգով:",
                ru: "Скажите одной фразой, что на сердце. Приложение найдёт для вас молитву в духе Григора Нарекаци.",
                en: "Say in a single sentence what is on your heart. The app will find a prayer in the spirit of Grigor Narekatsi for you."
            ),
            language: language
        )
    }

    // MARK: Состояния души
    private var moodChips: some View {
        FlowLayout(spacing: 8, lineSpacing: 0) {
            ForEach(ConsolationTheme.allCases) { theme in
                let isSelected = selectedThemes.contains(theme)
                LuysChip(title: theme.title(for: language), symbol: theme.symbol, isSelected: isSelected) {
                    if isSelected { selectedThemes.remove(theme) } else { selectedThemes.insert(theme) }
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var inputField: some View {
        TextField(
            "",
            text: $text,
            prompt: Text.fieldPrompt(language.pick(
                hy: "Ինչ կա սրտում: Օրինակ՝ «Վախենում եմ մերձավորիս համար»",
                ru: "Что на сердце? Например: «Мне страшно за близкого»",
                en: "What is on your heart? For example: \"I am afraid for someone I love\""
            )),
            axis: .vertical
        )
        .lineLimit(2...5)
        .font(PaperFont.font(size: 16))
        .foregroundColor(Paper.ink)
        .padding(16)
        .paperSheet(cornerRadius: 20)
        .focused($isTextFocused)
        .submitLabel(.done)
    }

    private var findButton: some View {
        Button {
            search()
        } label: {
            LuysButtonLabel(
                title: language.pick(hy: "Գտնել մխիթարանքի խոսք", ru: "Найти слово утешения", en: "Find a word of comfort"),
                symbol: "leaf"
            )
        }
        .buttonStyle(LuysButtonStyle())
        .disabled(selectedThemes.isEmpty && text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
    }

    // MARK: Бережное слово
    private var careNote: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 8) {
                Image(systemName: "heart")
                    .foregroundColor(Paper.cinnabar)
                Text(language.pick(hy: "Դուք մենակ չեք", ru: "Вы не одни", en: "You are not alone"))
                    .font(PaperFont.font(size: 17, weight: .semibold))
                    .foregroundColor(Paper.ink)
            }
            Text(language.pick(
                hy: "Խոսեք մտերիմ մարդու հետ հենց հիմա: Վտանգի դեպքում զանգահարեք շտապ օգնության ծառայություն՝ 112:",
                ru: "Поговорите с близким человеком прямо сейчас. Если вам грозит опасность, позвоните в службу экстренной помощи: 112.",
                en: "Please talk to someone close to you right now. If you are in danger, call your local emergency number (112 in Armenia and across Europe)."
            ))
            .font(PaperFont.font(size: 15))
            .foregroundColor(Paper.inkSecondary)
            .lineSpacing(AIChatText.spacing(15, line: 1.45, language: language))
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .paperSheet(cornerRadius: 20)
    }

    // MARK: Дневной лимит
    private var limitCard: some View {
        LuysPremiumNote(
            title: language.pick(
                hy: "Այսօրվա անվճար խոսքը արդեն ստացել եք",
                ru: "Бесплатное слово на сегодня уже получено",
                en: "You have already received today's free word"
            ),
            text: language.pick(
                hy: "Premium-ով՝ անսահմանափակ խոսքեր և այլ աղոթքներ:",
                ru: "С Premium — без ограничений и с подбором других молитв.",
                en: "With Premium: unlimited words and other prayers."
            ),
            language: language
        ) {
            isShowingPaywall = true
        }
    }

    private var footerNote: some View {
        Text(language.pick(
            hy: "Անվճար՝ օրը մեկ խոսք: Premium՝ առանց սահմանափակման:",
            ru: "Бесплатно — одно слово в день. Premium — без ограничений.",
            en: "Free: one word a day. Premium: unlimited."
        ))
        .font(PaperFont.font(size: 12.5))
        .foregroundColor(Paper.inkSecondary)
        .multilineTextAlignment(.center)
    }

    // MARK: Найденная глава
    private func resultCard(_ match: NarekMatch) -> some View {
        let stanza = match.firstStanza(for: language)
        let rest = match.restOfText(for: language)
        return VStack(alignment: .leading, spacing: 14) {
            LuysSectionTitle(
                text: language.pick(hy: "Աղոթք Նարեկացու ոգով", ru: "Молитва в духе Нарекаци", en: "A prayer in the spirit of Narekatsi"),
                language: language
            )

            Text(match.prayer.inspiredTitle(for: language))
                .font(PaperFont.font(size: 20, weight: .semibold))
                .foregroundColor(Paper.ink)
                .fixedSize(horizontal: false, vertical: true)

            Text(stanza)
                .font(PaperFont.font(size: 17))
                .foregroundColor(Paper.ink)
                .lineSpacing(5)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.leading, 14)
                .overlay(alignment: .leading) {
                    Capsule()
                        .fill(Paper.goldFill)
                        .frame(width: 3)
                }

            if !rest.isEmpty {
                if showsFullText {
                    Text(rest)
                        .font(PaperFont.font(size: 16))
                        .foregroundColor(Paper.ink.opacity(0.9))
                        .lineSpacing(5)
                        .fixedSize(horizontal: false, vertical: true)
                        .transition(.opacity)
                }
                Button {
                    Haptics.selection()
                    withAnimation(PaperMotion.swap) { showsFullText.toggle() }
                } label: {
                    Text(showsFullText
                         ? language.pick(hy: "Թաքցնել", ru: "Свернуть", en: "Collapse")
                         : language.pick(hy: "Կարդալ ամբողջ աղոթքը", ru: "Читать молитву целиком", en: "Read the whole prayer"))
                        .font(PaperFont.font(size: 14.5, weight: .semibold))
                        .foregroundColor(Paper.gold)
                        .frame(minHeight: 36)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }

            if let aiWord {
                VStack(alignment: .leading, spacing: 6) {
                    LuysSectionTitle(text: language.pick(hy: "Խոսք ձեզ համար", ru: "Слово для вас", en: "A word for you"), language: language)
                    Text(aiWord)
                        .font(PaperFont.font(size: 16))
                        .foregroundColor(Paper.ink)
                        .lineSpacing(4)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(14)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(Paper.fillSubtle))
            }

            actionButtons(match)
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .paperSheet(cornerRadius: 20)
    }

    private func actionButtons(_ match: NarekMatch) -> some View {
        VStack(spacing: 10) {
            Button {
                nextMatch()
            } label: {
                LuysButtonLabel(
                    title: language.pick(hy: "Այլ աղոթք", ru: "Другая молитва", en: "Another prayer"),
                    symbol: isPremium ? "arrow.triangle.2.circlepath" : "lock"
                )
            }
            .buttonStyle(LuysButtonStyle())
            Button {
                openManuscript(match)
            } label: {
                LuysButtonLabel(title: language.pick(hy: "Ձեռագրի վրա", ru: "На рукопись", en: "To manuscript"), symbol: "scroll")
            }
            .buttonStyle(LuysButtonStyle(kind: .secondary))
            if hasAIKey {
                Button {
                    askAI(match)
                } label: {
                    LuysButtonLabel(
                        title: language.pick(hy: "Անձնական խոսք", ru: "Личное слово", en: "Personal word"),
                        symbol: "sparkles",
                        isBusy: isAskingAI
                    )
                }
                .buttonStyle(LuysButtonStyle(kind: .secondary))
                .disabled(isAskingAI)
            }
            if aiFailed {
                Text(language.pick(
                    hy: "ԱԲ-ն հիմա չպատասխանեց: Փորձեք ավելի ուշ:",
                    ru: "ИИ сейчас не ответил. Попробуйте позже.",
                    en: "The AI did not answer right now. Please try again later."
                ))
                .font(PaperFont.font(size: 13))
                .foregroundColor(Paper.inkSecondary)
                .multilineTextAlignment(.center)
            }
        }
        .padding(.top, 4)
    }

    // MARK: Логика
    private func search() {
        isTextFocused = false
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        // Бережная заметка не зависит от дневного лимита: человеку, которому плохо, она нужна и во второй раз за день
        let needsCare = NarekConsolationEngine.needsGentleCare(trimmed)
        showsCareNote = needsCare
        guard PremiumTaste.isAllowed(Self.feature, freePerDay: 1) else {
            if needsCare {
                // Рядом с заметкой «Вы не одни» не предлагаем купить подписку
                isLimitReached = false
            } else {
                Haptics.notify(.warning)
                withAnimation(PaperMotion.appear) { isLimitReached = true }
            }
            return
        }
        isLimitReached = false
        let ranked = NarekConsolationEngine.rank(text: trimmed, chips: selectedThemes, language: language)
        guard !ranked.isEmpty else { return }
        PremiumTaste.record(Self.feature)
        Haptics.notify(.success)
        aiWord = nil
        aiFailed = false
        showsFullText = false
        withAnimation(PaperMotion.appear) {
            matches = ranked
            matchIndex = 0
        }
    }

    private func nextMatch() {
        guard isPremium else {
            Haptics.impact(.soft)
            isShowingPaywall = true
            return
        }
        guard !matches.isEmpty else { return }
        Haptics.selection()
        aiWord = nil
        aiFailed = false
        showsFullText = false
        withAnimation(PaperMotion.appear) {
            matchIndex = (matchIndex + 1) % matches.count
        }
    }

    private func openManuscript(_ match: NarekMatch) {
        Haptics.impact(.soft)
        let line = match.firstStanza(for: language)
            .components(separatedBy: .newlines)
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty }
            .joined(separator: " ")
        let page = ManuscriptPage(
            text: line,
            reference: language.pick(hy: "Նարեկացու ոգով", ru: "В духе Нарекаци", en: "In the spirit of Narekatsi"),
            language: language,
            style: ManuscriptPage.preferredStyle,
            name: ManuscriptPage.rememberedName
        )
        manuscriptLaunch = ManuscriptLaunch(source: .curated(first: page))
    }

    /// Личное слово пишет ИИ по ключу самого человека и только по нажатию кнопки
    private func askAI(_ match: NarekMatch) {
        guard !isAskingAI else { return }
        guard subscription.canAskAI() else {
            isShowingPaywall = true
            return
        }
        isAskingAI = true
        aiFailed = false
        let prompt = Self.aiPrompt(
            language: language,
            feeling: text.trimmingCharacters(in: .whitespacesAndNewlines),
            themes: selectedThemes.map { $0.title(for: language) },
            chapterTitle: match.prayer.inspiredTitle(for: language)
        )
        manager.generateTextFromAI(prompt: prompt, task: .consolation) { result in
            isAskingAI = false
            switch result {
            case .success(let answer):
                let cleaned = answer.trimmingCharacters(in: .whitespacesAndNewlines)
                if cleaned.isEmpty {
                    aiFailed = true
                } else {
                    subscription.recordAiQuestionUsed()
                    withAnimation(PaperMotion.appear) { aiWord = cleaned }
                    Haptics.notify(.success)
                }
            case .failure:
                aiFailed = true
            }
        }
    }

    private static func aiPrompt(language: AppLanguage, feeling: String, themes: [String], chapterTitle: String) -> String {
        let state = ([feeling] + themes).filter { !$0.isEmpty }.joined(separator: "; ")
        switch language {
        case .russian:
            return "Ты тихий духовный собеседник в духе святого Григора Нарекаци. Человек говорит о себе: «\(state)». Ему предложена молитва «\(chapterTitle)». Напиши два коротких тёплых предложения утешения на русском: без цитат, без медицинских советов, без обещаний чудес и без поучений. Если в словах человека слышна мысль о самоубийстве, мягко посоветуй поговорить с близким человеком и обратиться в службу экстренной помощи. Больше ничего не пиши."
        case .armenian:
            return "Դու լուռ հոգևոր զրուցակից ես՝ Գրիգոր Նարեկացու ոգով: Մարդը ասում է իր մասին՝ «\(state)»: Նրան առաջարկվել է «\(chapterTitle)» աղոթքը: Գրիր մխիթարանքի երկու կարճ, ջերմ նախադասություն հայերենով՝ առանց մեջբերումների, բժշկական խորհուրդների, հրաշքների խոստումների և խրատների: Եթե խոսքերում ինքնասպանության միտք է զգացվում, մեղմորեն խորհուրդ տուր խոսել մտերիմի հետ և դիմել շտապ օգնության: Ուրիշ ոչինչ մի գրիր:"
        case .english:
            return "You are a quiet spiritual companion in the spirit of St. Grigor Narekatsi. A person says about themselves: \"\(state)\". The prayer \"\(chapterTitle)\" has been offered to them. Write two short, warm sentences of consolation in English: no quotations, no medical advice, no promises of miracles and no moralizing. If the words hint at suicide, gently suggest talking to someone close and contacting emergency services. Write nothing else."
        }
    }

    /// Аргументы запуска для скриншотов в CI: -consolation_text "..." -consolation_chips sorrow,fear
    private func runLaunchArguments() {
        let defaults = UserDefaults.standard
        if defaults.bool(forKey: "consolation_reset") { PremiumTaste.reset(Self.feature) }
        let launchText = defaults.string(forKey: "consolation_text")
        let launchChips = defaults.string(forKey: "consolation_chips")
        guard launchText != nil || launchChips != nil else { return }
        if let launchText { text = launchText }
        if let launchChips {
            selectedThemes = Set(launchChips.split(separator: ",").compactMap { ConsolationTheme(rawValue: String($0)) })
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) {
            search()
            if defaults.bool(forKey: "consolation_full") { showsFullText = true }
        }
    }
}

// MARK: - Карточка на главном экране
struct NarekConsolationBannerCardView: View {
    let language: AppLanguage
    let accentColor: Color
    let secondaryAccentColor: Color
    let primaryTextColor: Color
    let onOpen: () -> Void

    @ObservedObject private var subscription = SubscriptionManager.shared

    private var eyebrowText: String {
        language.pick(hy: "ՆԱՐԵԿԸ ՄԽԻԹԱՐՈՒՄ Է", ru: "НАРЕК УТЕШАЕТ", en: "NAREK CONSOLES")
    }

    private var titleText: String {
        language.pick(hy: "Ասացեք, ինչ կա սրտում", ru: "Скажите, что на сердце", en: "Tell what is on your heart")
    }

    private var subtitleText: String {
        language.pick(
                        hy: "Կգտնենք ձեզ համար աղոթք Նարեկացու ոգով",
                        ru: "Найдём для вас молитву в духе Нарекаци",
                        en: "We will find a prayer in the spirit of Narekatsi for you"
                    )
    }

    var body: some View {
        HomeSectionCard(
            art: .consolation,
            eyebrow: eyebrowText,
            title: titleText,
            subtitle: subtitleText,
            badge: subscription.isPremium ? nil : HomeCardBadge(text: "PREMIUM"),
            onOpen: onOpen
        )
    }
}
