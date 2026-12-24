import SwiftUI

// MARK: - Экран «Личный путь»
/// Человек выбирает тему, ИИ составляет путь на семь дней (PersonalPathService.swift): отрывок, мысль и вопрос на вечер.
/// Первый день бесплатный, дни со второго по седьмой пишутся и открываются с Luys Premium.
/// Бесплатный первый день даётся один раз: любой следующий путь составляется по подписке.
/// Отметки и сам путь хранятся на телефоне (PersonalPathStore.swift).
struct PersonalPathView: View {
    @Environment(\.dismiss) private var dismiss
    @ObservedObject private var manager = BibleManager.shared
    @ObservedObject private var store = PersonalPathStore.shared
    @ObservedObject private var subscription = SubscriptionManager.shared

    @State private var selectedTopic: PathTopic? = nil
    @State private var isWriting = false
    @State private var errorText: String? = nil
    /// День, который человек выбрал в списке; пусто: показываем ближайший непрочитанный
    @State private var shownDay: Int? = nil
    @State private var isShowingPaywall = false
    /// Экран подписки, который открывается сам после первого прочитанного дня (один раз)
    @State private var isShowingDayOneOffer = false
    @State private var isOnScreen = false
    @State private var isConfirmingReset = false
    @State private var reminderTime = Date()
    @State private var reminderNote: String? = nil

    private static let dayOneOfferKey = "personal_path_day1_offer_shown_v1"

    private var language: AppLanguage { manager.appLanguage }
    private var totalDays: Int { PersonalPathLogic.daysPerPath }
    /// Новый путь: с подпиской или пока бесплатный первый день ещё не потрачен
    private var canStartNewPath: Bool { subscription.isPremium || !store.freeDayUsed }

    var body: some View {
        ZStack {
            PaperBackground()

            VStack(spacing: 0) {
                LuysSheetBar(title: "", language: language) {
                    dismiss()
                }

                ScrollView(showsIndicators: false) {
                    VStack(spacing: 24) {
                        if let path = store.path {
                            pathContent(path)
                        } else {
                            chooseContent
                        }
                    }
                    .padding(.horizontal, 20)
                    .padding(.bottom, 20)
                    .frame(maxWidth: 640)
                    .frame(maxWidth: .infinity)
                }
                .safeAreaInset(edge: .bottom, spacing: 0) {
                    LuysBottomBar {
                        mainButton
                    }
                }
            }
        }
        .onAppear {
            isOnScreen = true
            reminderTime = Self.date(fromMinutes: store.reminderMinutes)
            Funnel.track("feature_used", ["feature": "path_opened"])
            resumeWritingIfNeeded()
        }
        .onDisappear {
            isOnScreen = false
        }
        .onChange(of: subscription.isPremium) { _ in
            resumeWritingIfNeeded()
        }
        .sheet(isPresented: $isShowingPaywall, onDismiss: { resumeWritingIfNeeded() }) {
            PaywallView(source: "path")
        }
        // Отдельным окном на своём фоне: у него свой источник для статистики
        .background(
            Color.clear.sheet(isPresented: $isShowingDayOneOffer, onDismiss: { resumeWritingIfNeeded() }) {
                PaywallView(source: "path_day1")
            }
        )
        .confirmationDialog(
            language.pick(
                hy: "Ընթացիկ ճանապարհն ու նշումները կջնջվեն այս հեռախոսից։",
                ru: "Текущий путь и отметки будут удалены с этого телефона.",
                en: "The current path and its marks will be removed from this phone."
            ),
            isPresented: $isConfirmingReset,
            titleVisibility: .visible
        ) {
            Button(language.pick(hy: "Սկսել նոր ճանապարհ", ru: "Начать новый путь", en: "Start a new path"), role: .destructive) {
                store.reset()
                shownDay = nil
                errorText = nil
            }
            Button(language.pick(hy: "Ոչ հիմա", ru: "Не сейчас", en: "Not now"), role: .cancel) {}
        }
    }

    // MARK: Главная кнопка внизу экрана
    /// Составить путь, отметить день или начать новый путь: на экране всегда что-то одно
    @ViewBuilder
    private var mainButton: some View {
        if let path = store.path {
            if let day = displayedDay(path) {
                let isDone = path.completed.contains(day.number)
                Button {
                    toggle(day)
                } label: {
                    LuysButtonLabel(
                        title: isDone
                            ? language.pick(hy: "Կարդացված է · չեղարկել", ru: "Прочитано · отменить", en: "Read · undo")
                            : language.pick(hy: "Նշել որպես կարդացված", ru: "Отметить прочитанным", en: "Mark as read"),
                        symbol: isDone ? "checkmark" : nil
                    )
                }
                .buttonStyle(LuysButtonStyle(kind: isDone ? .secondary : .primary))
            } else {
                Button(language.pick(hy: "Սկսել այլ ճանապարհ", ru: "Начать другой путь", en: "Start another path")) {
                    askForNewPath()
                }
                .buttonStyle(LuysButtonStyle())
            }
        } else {
            createButton
        }
    }

    private var createButton: some View {
        VStack(spacing: 8) {
            Button {
                startPath()
            } label: {
                LuysButtonLabel(
                    title: isWriting
                        ? language.pick(hy: "Կազմում եմ ձեր ճանապարհը…", ru: "Пишу ваш путь…", en: "Writing your path…")
                        : language.pick(hy: "Կազմել ճանապարհը", ru: "Составить путь", en: "Create my path"),
                    isBusy: isWriting
                )
            }
            .buttonStyle(LuysButtonStyle())
            .disabled(isWriting || (canStartNewPath && selectedTopic == nil))

            if !canStartNewPath {
                Text(language.pick(hy: "Կբացվի Premium-ով", ru: "Откроется с Premium", en: "Opens with Premium"))
                    .font(PaperFont.font(size: 13.5))
                    .foregroundColor(Paper.inkSecondary)
            }
        }
    }

    // MARK: Выбор темы
    private var chooseContent: some View {
        VStack(spacing: 24) {
            LuysScreenHeader(
                art: .personalPath,
                title: language.pick(hy: "Անձնական ճանապարհ", ru: "Личный путь", en: "Personal Path"),
                subtitle: language.pick(
                    hy: "Յոթ օր ընթերցանություն՝ ձեր իրավիճակի համար",
                    ru: "Семь дней чтения под вашу ситуацию",
                    en: "Seven days of reading for your situation"
                ),
                language: language
            )

            LuysGroup(
                title: language.pick(hy: "Ի՞նչ կա ձեր սրտում", ru: "Что у вас на сердце?", en: "What is on your heart?"),
                text: language.pick(
                    hy: "Ընտրեք, թե ինչ կա ձեր սրտում։ Յուրաքանչյուր օրվա համար կընտրենք Գրքի հատված, կարճ խորհրդածություն և երեկոյան հարց։",
                    ru: "Выберите, что у вас на сердце. Для каждого дня мы подберём отрывок из Писания, короткую мысль и вопрос на вечер.",
                    en: "Choose what is on your heart. For each day we pick a passage of Scripture, a short reflection and an evening question."
                ),
                language: language,
                isSheet: false
            ) {
                LazyVGrid(columns: [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)], spacing: 10) {
                    ForEach(PathTopic.allCases) { topic in
                        Button {
                            Haptics.selection()
                            withAnimation(PaperMotion.animation(PaperMotion.swap)) {
                                selectedTopic = topic
                            }
                        } label: {
                            topicLabel(topic)
                        }
                        .buttonStyle(FluidSpringButtonStyle(scaleDown: 0.97))
                        .accessibilityAddTraits(selectedTopic == topic ? .isSelected : [])
                    }
                }
            }

            if !subscription.isPremium && !store.freeDayUsed {
                freeDayNote
            }

            errorLabel
            privacyNote
        }
    }

    /// Условия до выбора темы: что бесплатно и что по подписке. Показываем, пока бесплатный день не потрачен
    private var freeDayNote: some View {
        LuysGroup(language: language) {
            LuysRow(
                title: language.pick(hy: "Առաջին օրն անվճար է", ru: "Первый день бесплатный", en: "The first day is free"),
                caption: language.pick(
                    hy: "2-ից 7-րդ օրերը գրվում են հենց ձեզ համար և բացվում են Luys Premium-ով։",
                    ru: "Со второго по седьмой дни пишутся лично для вас и открываются с Luys Premium.",
                    en: "Days 2 to 7 are written for you and open with Luys Premium."
                )
            ) {
                LuysIconNiche(symbol: "gift", pigment: .garnet)
            } trailing: {
                EmptyView()
            }
        }
    }

    private func topicLabel(_ topic: PathTopic) -> some View {
        let isSelected = selectedTopic == topic
        let title = topic.title(language)
        // Одно длинное слово («Շնորհակալություն») ужимаем в одну строку: на двух от него отрывается последняя буква
        let isOneWord = !title.contains(" ")
        return HStack(spacing: 10) {
            LuysIconNiche(symbol: topic.symbol, pigment: isSelected ? .garnet : .lapis, width: 32)
            Text(title)
                .font(PaperFont.font(size: 15.5, weight: .medium))
                .foregroundColor(Paper.ink)
                .lineLimit(isOneWord ? 1 : 2)
                .minimumScaleFactor(isOneWord ? 0.6 : 0.8)
                .multilineTextAlignment(.leading)
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .frame(maxWidth: .infinity, minHeight: 60, alignment: .leading)
        .paperSheet(cornerRadius: 18, hasSnow: false)
        .overlay(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .strokeBorder(Paper.gold, lineWidth: 1.5)
                .opacity(isSelected ? 1 : 0)
        )
        .winterDrift(cornerRadius: 18)
        .contentShape(Rectangle())
    }

    // MARK: Путь
    @ViewBuilder
    private func pathContent(_ path: PersonalPath) -> some View {
        VStack(spacing: 18) {
            VStack(spacing: 5) {
                Text(language.pick(hy: "Անձնական ճանապարհ", ru: "Личный путь", en: "Personal Path"))
                    .font(PaperFont.font(size: 14.5))
                    .foregroundColor(Paper.gold)
                LuysScreenTitle(title: path.topic.title(language), language: language)
            }

            dayArches(path)

            if path.isFinished && displayedDay(path) == nil {
                finishedCard
            }

            if let day = displayedDay(path) {
                dayCard(day)
            }
        }

        if !path.isFullyWritten {
            continuationCard(path)
        }

        remindersCard
        footer(path)
    }

    /// Выбранный в списке день или ближайший непрочитанный; у пройденного пути день показываем только по выбору
    private func displayedDay(_ path: PersonalPath) -> PathDay? {
        if let number = shownDay, let chosen = path.days.first(where: { $0.number == number }) {
            return chosen
        }
        if path.isFinished { return nil }
        return path.nextDay ?? path.days.last
    }

    private func dayLabel(_ number: Int) -> String {
        language.pick(
            hy: "Օր \(number)՝ \(totalDays)-ից",
            ru: "День \(number) из \(totalDays)",
            en: "Day \(number) of \(totalDays)"
        )
    }

    // MARK: Семь арок: весь путь и выбор дня
    private func dayArches(_ path: PersonalPath) -> some View {
        let shown = displayedDay(path)?.number
        return HStack(spacing: 4) {
            ForEach(1...totalDays, id: \.self) { number in
                dayArch(number, path: path, isShown: number == shown)
            }
        }
    }

    private func dayArch(_ number: Int, path: PersonalPath, isShown: Bool) -> some View {
        let isWritten = path.days.contains { $0.number == number }
        let look: LuysNumberArch.Look
        if path.completed.contains(number) {
            look = .done(.lapis)
        } else if isWritten {
            look = number == path.nextDay?.number ? .current : .empty
        } else {
            look = subscription.isPremium ? .empty : .locked
        }
        return Button {
            if isWritten {
                Haptics.selection()
                withAnimation(PaperMotion.animation(PaperMotion.swap)) {
                    shownDay = number
                }
            } else if !subscription.isPremium {
                Haptics.impact(.light)
                isShowingPaywall = true
                Funnel.track("feature_used", ["feature": "path_locked_tap"])
            }
        } label: {
            VStack(spacing: 6) {
                LuysNumberArch(text: "\(number)", look: look, width: 40)
                    .winterCap()
                Circle()
                    .fill(Paper.goldFill)
                    .frame(width: 5, height: 5)
                    .opacity(isShown ? 1 : 0)
            }
            .frame(maxWidth: .infinity)
            .contentShape(Rectangle())
        }
        .buttonStyle(FluidSpringButtonStyle(scaleDown: 0.92))
        .disabled(!isWritten && subscription.isPremium)
        .accessibilityLabel(Text(dayLabel(number)))
        .accessibilityAddTraits(isShown ? .isSelected : [])
    }

    // MARK: День: отрывок, мысль и вопрос
    private func dayCard(_ day: PathDay) -> some View {
        VStack(alignment: .leading, spacing: 18) {
            VStack(alignment: .leading, spacing: 10) {
                Text(dayLabel(day.number))
                    .font(PaperFont.font(size: 14))
                    .foregroundColor(Paper.gold)
                Text(day.passage.reference(for: language))
                    .font(PaperFont.font(size: 21, weight: .semibold))
                    .foregroundColor(Paper.ink)
                Text(day.passage.text(for: language))
                    .font(PaperFont.font(size: 18))
                    .foregroundColor(Paper.ink)
                    .lineSpacing(AIChatText.spacing(18, line: 1.5, language: language))
                Button {
                    openInBible(day.passage)
                } label: {
                    HStack(spacing: 7) {
                        Image(systemName: "book")
                            .font(.system(size: 14, weight: .medium))
                        Text(language.pick(hy: "Բացել Աստվածաշնչում", ru: "Открыть в Библии", en: "Open in the Bible"))
                            .font(PaperFont.font(size: 15, weight: .semibold))
                    }
                    .foregroundColor(Paper.gold)
                    .frame(minHeight: 40)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }

            LuysDivider()

            VStack(alignment: .leading, spacing: 8) {
                LuysSectionTitle(
                    text: language.pick(hy: "Օրվա խորհրդածություն", ru: "Мысль дня", en: "Thought for the day"),
                    language: language
                )
                Text(day.thought)
                    .font(PaperFont.font(size: 16.5))
                    .foregroundColor(Paper.ink)
                    .lineSpacing(AIChatText.spacing(16.5, line: 1.46, language: language))
            }

            if !day.question.isEmpty {
                HStack(alignment: .top, spacing: 14) {
                    Capsule()
                        .fill(Paper.goldFill)
                        .frame(width: 3)
                    VStack(alignment: .leading, spacing: 5) {
                        Text(language.pick(hy: "Երեկոյան հարց", ru: "Вопрос на вечер", en: "Evening question"))
                            .font(PaperFont.font(size: 14))
                            .foregroundColor(Paper.inkSecondary)
                        Text(day.question)
                            .font(PaperFont.font(size: 17, weight: .medium))
                            .foregroundColor(Paper.ink)
                            .lineSpacing(AIChatText.spacing(17, line: 1.42, language: language))
                    }
                }
            }
        }
        .fixedSize(horizontal: false, vertical: true)
        .padding(20)
        .frame(maxWidth: .infinity, alignment: .leading)
        .paperSheet(cornerRadius: 22)
        .id(day.number)
        .transition(.opacity)
    }

    private var finishedCard: some View {
        VStack(spacing: 12) {
            LuysIconNiche(symbol: "checkmark", pigment: .lapis, width: 62)
            Text(language.pick(hy: "Ճանապարհն անցած է", ru: "Путь пройден", en: "Path completed"))
                .font(PaperFont.font(size: 20, weight: .semibold))
                .foregroundColor(Paper.ink)
            Text(language.pick(
                hy: "Յոթ օրը հետևում է։ Թող կարդացածը մնա ձեզ հետ։",
                ru: "Семь дней позади. Пусть прочитанное остаётся с вами.",
                en: "Seven days behind you. May what you read stay with you."
            ))
            .font(PaperFont.font(size: 15))
            .foregroundColor(Paper.inkSecondary)
            .lineSpacing(AIChatText.spacing(15, line: 1.42, language: language))
            .fixedSize(horizontal: false, vertical: true)
        }
        .multilineTextAlignment(.center)
        .padding(22)
        .frame(maxWidth: .infinity)
        .paperSheet(cornerRadius: 22)
    }

    // MARK: Дописать путь или открыть Premium
    @ViewBuilder
    private func continuationCard(_ path: PersonalPath) -> some View {
        VStack(spacing: 12) {
            if isWriting {
                writingRow
            } else if subscription.isPremium {
                Button(language.pick(hy: "Ավարտել ճանապարհի կազմումը", ru: "Дописать путь", en: "Finish writing the path")) {
                    errorText = nil
                    continueWriting()
                }
                .buttonStyle(LuysButtonStyle(kind: .secondary))
            } else {
                LuysPremiumNote(
                    title: language.pick(hy: "Մնացած օրերը՝ Premium-ով", ru: "Остальные дни: с Premium", en: "The other days come with Premium"),
                    text: language.pick(
                        hy: "Առաջին օրն անվճար է։ 2-ից 7-րդ օրերը գրվում են հենց ձեզ համար և բացվում են Luys Premium-ով։",
                        ru: "Первый день бесплатный. Со второго по седьмой дни пишутся лично для вас и открываются с Luys Premium.",
                        en: "The first day is free. Days 2 to 7 are written for you and open with Luys Premium."
                    ),
                    language: language
                ) {
                    Funnel.track("feature_used", ["feature": "path_unlock_tap"])
                    isShowingPaywall = true
                }
            }
            errorLabel
        }
    }

    // MARK: Напоминания
    private var remindersCard: some View {
        LuysGroup(language: language) {
            LuysToggleRow(
                symbol: "bell",
                pigment: .amber,
                title: language.pick(hy: "Հիշեցնել ամեն առավոտ", ru: "Напоминать каждое утро", en: "Remind me every morning"),
                caption: reminderNote,
                isOn: Binding(
                    get: { store.remindersOn },
                    set: { setReminders($0) }
                )
            )

            if store.remindersOn {
                LuysDivider(inset: 67)
                DatePicker(
                    selection: Binding(
                        get: { reminderTime },
                        set: { newTime in
                            reminderTime = newTime
                            store.setReminders(on: true, minutes: Self.minutes(of: newTime))
                        }
                    ),
                    displayedComponents: .hourAndMinute
                ) {
                    Text(language.pick(hy: "Ժամ", ru: "Время", en: "Time"))
                        .font(PaperFont.font(size: 16))
                        .foregroundColor(Paper.inkSecondary)
                }
                .tint(Paper.gold)
                .padding(.leading, 67)
                .padding(.trailing, 16)
                .padding(.vertical, 10)
            }
        }
    }

    private func setReminders(_ on: Bool) {
        reminderNote = nil
        guard on else {
            store.setReminders(on: false, minutes: store.reminderMinutes)
            return
        }
        let minutes = Self.minutes(of: reminderTime)
        manager.requestNotificationPermission { granted in
            if granted {
                store.setReminders(on: true, minutes: minutes)
                Funnel.track("feature_used", ["feature": "path_reminder_on"])
            } else {
                reminderNote = language.pick(
                    hy: "Միացրեք Luys-ի ծանուցումները հեռախոսի Կարգավորումներում։",
                    ru: "Включите уведомления для Luys в Настройках телефона.",
                    en: "Turn on notifications for Luys in the phone Settings."
                )
            }
        }
    }

    // MARK: Низ экрана
    /// Пока путь идёт, начать другой можно здесь. У пройденного пути это главная кнопка внизу экрана
    private func footer(_ path: PersonalPath) -> some View {
        VStack(spacing: 6) {
            if displayedDay(path) != nil {
                Button {
                    askForNewPath()
                } label: {
                    Text(language.pick(hy: "Սկսել այլ ճանապարհ", ru: "Начать другой путь", en: "Start another path"))
                        .font(PaperFont.font(size: 15.5, weight: .medium))
                        .foregroundColor(Paper.inkSecondary)
                        .frame(maxWidth: .infinity, minHeight: 44)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
            privacyNote
        }
    }

    private func askForNewPath() {
        // Без подписки прежний путь не стираем: взамен него нового было бы не составить
        guard canStartNewPath else {
            openPaywallForNewPath()
            return
        }
        Haptics.impact(.light)
        isConfirmingReset = true
    }

    private var privacyNote: some View {
        Text(language.pick(
            hy: "Թեման ուղարկվում է մեր սերվերի միջոցով Google Gemini-ին՝ ճանապարհը կազմելու համար։ Ձեր նշումները մնում են հեռախոսում։",
            ru: "Тема уходит через наш сервер к Google Gemini, чтобы составить путь. Ваши отметки остаются на телефоне.",
            en: "The topic is sent through our server to Google Gemini to write the path. Your progress stays on your phone."
        ))
        .font(PaperFont.font(size: 13))
        .foregroundColor(Paper.inkSecondary)
        .lineSpacing(AIChatText.spacing(13, line: 1.4, language: language))
        .multilineTextAlignment(.center)
        .fixedSize(horizontal: false, vertical: true)
        .padding(.horizontal, 10)
    }

    private var writingRow: some View {
        HStack(spacing: 12) {
            ProgressView()
                .tint(Paper.gold)
            Text(language.pick(hy: "Կազմում եմ ձեր ճանապարհը…", ru: "Пишу ваш путь…", en: "Writing your path…"))
                .font(PaperFont.font(size: 16))
                .foregroundColor(Paper.inkSecondary)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 14)
    }

    @ViewBuilder
    private var errorLabel: some View {
        if let errorText {
            Text(errorText)
                .font(PaperFont.font(size: 14.5))
                .foregroundColor(Paper.cinnabar)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    // MARK: Действия
    private func openPaywallForNewPath() {
        Haptics.impact(.light)
        Funnel.track("feature_used", ["feature": "path_new_locked_tap"])
        isShowingPaywall = true
    }

    private func startPath() {
        guard canStartNewPath else {
            openPaywallForNewPath()
            return
        }
        guard let topic = selectedTopic, !isWriting else { return }
        Haptics.impact(.light)
        Funnel.track("feature_used", ["feature": "path_started"])
        // Без подписки пишем только первый день: остальные ИИ напишет после покупки
        let count = subscription.isPremium ? totalDays : 1
        beginWriting(topic: topic, startDay: 1, count: count, avoiding: [])
    }

    /// Дописывает недостающие дни (только по подписке)
    private func continueWriting() {
        guard let path = store.path, !isWriting, !path.isFullyWritten, subscription.isPremium else { return }
        let start = (path.days.map { $0.number }.max() ?? 0) + 1
        guard start <= totalDays else { return }
        beginWriting(topic: path.topic, startDay: start, count: totalDays - start + 1, avoiding: path.passages)
    }

    /// После покупки или при открытии экрана подписчик получает недостающие дни сам; после ошибки ждём нажатия человека
    private func resumeWritingIfNeeded() {
        guard errorText == nil else { return }
        continueWriting()
    }

    private func beginWriting(topic: PathTopic, startDay: Int, count: Int, avoiding: [PathPassage]) {
        isWriting = true
        errorText = nil
        let writtenIn = language
        Task { @MainActor in
            defer { isWriting = false }
            do {
                let days = try await PersonalPathService.writeDays(
                    topic: topic,
                    startDay: startDay,
                    count: count,
                    avoiding: avoiding,
                    language: writtenIn
                )
                if startDay <= 1 {
                    // Окно можно закрыть, пока ИИ пишет, и запустить второй запрос: бесплатно сохраняется только первый ответ
                    guard canStartNewPath else { return }
                    store.start(topic: topic, days: days)
                    selectedTopic = nil
                    shownDay = nil
                } else {
                    store.append(days)
                }
                Haptics.notify(.success)
            } catch {
                errorText = PersonalPathService.message(for: error, language: writtenIn)
            }
        }
    }

    private func toggle(_ day: PathDay) {
        let isNew = store.toggle(day: day.number)
        guard isNew else {
            Haptics.impact(.light)
            return
        }
        // Прочитанный день засчитывается как чтение: серия дней и древо, как у планов чтения
        ReadingPlanManager.shared.recordStreakForToday()
        Haptics.notify(.success)
        shownDay = nil
        trackProgress()
        if day.number == 1 {
            offerPremiumAfterFirstDay()
        }
    }

    /// Первый день прочитан, остальные ещё закрыты: один раз предлагаем подписку. Пауза, чтобы человек увидел свою отметку
    private func offerPremiumAfterFirstDay() {
        guard !subscription.isPremium,
              let path = store.path, !path.isFullyWritten,
              !UserDefaults.standard.bool(forKey: Self.dayOneOfferKey) else { return }
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: 1_200_000_000)
            // Окно закрыли, отметку сняли или открыто что-то ещё: предложим в другой раз
            guard isOnScreen, !isShowingPaywall, !isShowingDayOneOffer, !isConfirmingReset,
                  !subscription.isPremium,
                  store.path?.completed.contains(1) == true,
                  !UserDefaults.standard.bool(forKey: Self.dayOneOfferKey) else { return }
            UserDefaults.standard.set(true, forKey: Self.dayOneOfferKey)
            isShowingDayOneOffer = true
        }
    }

    /// Сколько дней отмечено: по порогам статистика видит, на каком дне бросают путь. Тема не передаётся
    private func trackProgress() {
        guard let path = store.path else { return }
        let done = path.completed.count
        if [1, 3, 7].contains(done) {
            Funnel.track("feature_used", ["feature": "path_day_\(done)"])
        }
        if path.isFinished {
            Funnel.track("feature_used", ["feature": "path_done"])
            ReviewManager.shared.recordPositiveAction()
        }
    }

    /// Окно закрывается, Библия открывается на отрывке
    private func openInBible(_ passage: PathPassage) {
        Haptics.impact(.light)
        dismiss()
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) {
            manager.openBibleReader(bookId: passage.bookId, chapter: passage.chapter, verse: passage.verseFrom)
        }
    }

    // MARK: Время напоминания
    private static func minutes(of date: Date) -> Int {
        let parts = Calendar.current.dateComponents([.hour, .minute], from: date)
        return (parts.hour ?? 8) * 60 + (parts.minute ?? 0)
    }

    private static func date(fromMinutes minutes: Int) -> Date {
        Calendar.current.date(bySettingHour: minutes / 60, minute: minutes % 60, second: 0, of: Date()) ?? Date()
    }
}

// MARK: - Окно на главном экране
/// Отдельным модификатором: цепочка модификаторов главного экрана и так длинная (как HomeNewFeatureSheets).
/// Здесь же ловим нажатие на напоминание: NotificationRouter выставляет флаг, окно открывается
struct PersonalPathSheet: ViewModifier {
    @Binding var isPresented: Bool
    let colorScheme: ColorScheme?
    @ObservedObject private var launcher = PersonalPathLauncher.shared

    func body(content: Content) -> some View {
        content
            .sheet(isPresented: $isPresented) {
                PersonalPathView()
                    .preferredColorScheme(colorScheme)
            }
            .onReceive(launcher.$isRequested) { requested in
                guard requested else { return }
                DispatchQueue.main.async {
                    launcher.isRequested = false
                    isPresented = true
                }
            }
    }
}

// MARK: - Карточка на главном экране
struct PersonalPathBannerCardView: View {
    let language: AppLanguage
    let primaryTextColor: Color
    let secondaryAccentColor: Color
    let onOpen: () -> Void

    @ObservedObject private var store = PersonalPathStore.shared

    /// На каком дне человек; пока путь не выбран, ничего
    private var status: String? {
        guard let path = store.path else { return nil }
        if path.isFinished {
            return language.pick(hy: "Ճանապարհն անցած է", ru: "Путь пройден", en: "Path completed")
        }
        guard let day = path.nextDay else { return nil }
        let total = PersonalPathLogic.daysPerPath
        return language.pick(
            hy: "Այսօր՝ օր \(day.number)՝ \(total)-ից",
            ru: "Сегодня: день \(day.number) из \(total)",
            en: "Today: day \(day.number) of \(total)"
        )
    }

    private var subtitle: String {
        status ?? language.pick(
            hy: "Յոթ օր ընթերցանություն՝ ձեր իրավիճակի համար",
            ru: "Семь дней чтения под вашу ситуацию",
            en: "Seven days of reading for your situation"
        )
    }

    var body: some View {
        HomeSectionCard(
            art: .personalPath,
            eyebrow: language.pick(hy: "ՃԱՆԱՊԱՐՀ", ru: "ПУТЬ", en: "PATH"),
            title: language.pick(hy: "Անձնական ճանապարհ", ru: "Личный путь", en: "Personal Path"),
            subtitle: subtitle,
            status: status,
            onOpen: onOpen
        )
    }
}
