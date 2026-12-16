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
                header

                ScrollView(showsIndicators: false) {
                    VStack(spacing: 16) {
                        if let path = store.path {
                            pathContent(path)
                        } else {
                            chooseContent
                        }
                    }
                    .padding(.horizontal, 20)
                    .padding(.top, 8)
                    .padding(.bottom, 28)
                    .frame(maxWidth: 560)
                    .frame(maxWidth: .infinity)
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

    // MARK: Шапка
    private var header: some View {
        HStack {
            Button {
                Haptics.impact(.light)
                dismiss()
            } label: {
                Image(systemName: "xmark.circle.fill")
                    .font(.system(size: 24, weight: .medium))
                    .foregroundColor(Paper.ink.opacity(0.6))
            }
            .buttonStyle(ScaleButtonStyle())

            Spacer()

            Text(language.pick(hy: "Անձնական ճանապարհ", ru: "Личный путь", en: "Personal Path"))
                .font(PaperFont.font(size: 18, weight: .semibold))
                .foregroundColor(Paper.ink)

            Spacer()

            Color.clear.frame(width: 24, height: 24)
        }
        .padding(.horizontal, 20)
        .padding(.top, 16)
        .padding(.bottom, 12)
    }

    // MARK: Выбор темы
    private var chooseContent: some View {
        VStack(spacing: 16) {
            VStack(spacing: 10) {
                Image(systemName: "sunrise")
                    .font(.system(size: 34))
                    .foregroundColor(Paper.gold)

                Text(language.pick(
                    hy: "Յոթ օր ընթերցանություն՝ ձեր իրավիճակի համար",
                    ru: "Семь дней чтения под вашу ситуацию",
                    en: "Seven days of reading for your situation"
                ))
                .font(PaperFont.font(size: 19, weight: .semibold))
                .foregroundColor(Paper.ink)
                .multilineTextAlignment(.center)

                Text(language.pick(
                    hy: "Ընտրեք, թե ինչ կա ձեր սրտում։ Յուրաքանչյուր օրվա համար կընտրենք Գրքի հատված, կարճ խորհրդածություն և երեկոյան հարց։",
                    ru: "Выберите, что у вас на сердце. Для каждого дня мы подберём отрывок из Писания, короткую мысль и вопрос на вечер.",
                    en: "Choose what is on your heart. For each day we pick a passage of Scripture, a short reflection and an evening question."
                ))
                .font(PaperFont.font(size: 14))
                .foregroundColor(Paper.inkSecondary)
                .multilineTextAlignment(.center)

                if !subscription.isPremium && !store.freeDayUsed {
                    freeDayNote
                }
            }
            .padding(24)
            .frame(maxWidth: .infinity)
            .paperSheet(cornerRadius: 22)
            .padding(.top, 12)

            Text(language.pick(hy: "Ի՞նչ կա ձեր սրտում", ru: "Что у вас на сердце?", en: "What is on your heart?"))
                .font(PaperFont.font(size: 12, weight: .semibold))
                .foregroundColor(Paper.inkSecondary)
                .tracking(0.6)

            LazyVGrid(columns: [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)], spacing: 10) {
                ForEach(PathTopic.allCases) { topic in
                    Button {
                        Haptics.impact(.light)
                        selectedTopic = topic
                    } label: {
                        topicLabel(topic)
                    }
                    .buttonStyle(ScaleButtonStyle())
                }
            }

            if isWriting {
                writingRow
            } else if canStartNewPath {
                Button {
                    startPath()
                } label: {
                    actionLabel(
                        language.pick(hy: "Կազմել ճանապարհը", ru: "Составить путь", en: "Create my path"),
                        symbol: "sparkles",
                        prominent: true
                    )
                }
                .buttonStyle(ScaleButtonStyle())
                .disabled(selectedTopic == nil)
                .opacity(selectedTopic == nil ? 0.5 : 1)
            } else {
                Button {
                    openPaywallForNewPath()
                } label: {
                    actionLabel(
                        language.pick(hy: "Կազմել ճանապարհը", ru: "Составить путь", en: "Create my path"),
                        symbol: "crown.fill",
                        prominent: true
                    )
                }
                .buttonStyle(ScaleButtonStyle())

                HStack(spacing: 6) {
                    Image(systemName: "lock.fill")
                        .font(.system(size: 11))
                    Text(language.pick(hy: "Կբացվի Premium-ով", ru: "Откроется с Premium", en: "Opens with Premium"))
                        .font(PaperFont.font(size: 13))
                }
                .foregroundColor(Paper.inkSecondary)
            }

            errorLabel
            privacyNote
        }
    }

    /// Условия до выбора темы: что бесплатно и что по подписке. Показываем, пока бесплатный день не потрачен
    private var freeDayNote: some View {
        VStack(spacing: 8) {
            HStack(spacing: 7) {
                Image(systemName: "gift.fill")
                    .font(.system(size: 14))
                Text(language.pick(hy: "Առաջին օրն անվճար է", ru: "Первый день бесплатный", en: "The first day is free"))
                    .font(PaperFont.font(size: 15, weight: .semibold))
            }
            .foregroundColor(Paper.gold)
            .padding(.horizontal, 16)
            .padding(.vertical, 9)
            .overlay(Capsule().stroke(Paper.gold, lineWidth: 1))

            Text(language.pick(
                hy: "2-ից 7-րդ օրերը գրվում են հենց ձեզ համար և բացվում են Luys Premium-ով։",
                ru: "Со второго по седьмой дни пишутся лично для вас и открываются с Luys Premium.",
                en: "Days 2 to 7 are written for you and open with Luys Premium."
            ))
            .font(PaperFont.font(size: 12))
            .foregroundColor(Paper.inkSecondary)
            .multilineTextAlignment(.center)
            .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.top, 6)
    }

    private func topicLabel(_ topic: PathTopic) -> some View {
        let isSelected = selectedTopic == topic
        let title = topic.title(language)
        // Одно длинное слово («Շնորհակալություն») ужимаем в одну строку: на двух от него отрывается последняя буква
        let isOneWord = !title.contains(" ")
        return HStack(spacing: 8) {
            Image(systemName: topic.symbol)
                .font(.system(size: 16))
                .foregroundColor(Paper.gold)
                .frame(width: 20)
            Text(title)
                .font(PaperFont.font(size: 15, weight: .medium))
                .foregroundColor(Paper.ink)
                .lineLimit(isOneWord ? 1 : 2)
                .minimumScaleFactor(isOneWord ? 0.6 : 0.8)
                .multilineTextAlignment(.leading)
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 14)
        .frame(maxWidth: .infinity, minHeight: 54, alignment: .leading)
        .paperField(cornerRadius: 14)
        .overlay(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .stroke(Paper.gold, lineWidth: isSelected ? 1.5 : 0)
        )
    }

    // MARK: Путь
    @ViewBuilder
    private func pathContent(_ path: PersonalPath) -> some View {
        VStack(spacing: 16) {
            progressHeader(path)

            if path.isFinished {
                finishedCard
            }

            if let day = displayedDay(path) {
                dayCard(day, path: path)
            }

            daysList(path)

            if !path.isFullyWritten {
                continuationCard(path)
            }

            remindersCard
            footer
        }
        .padding(.top, 8)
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

    private func progressHeader(_ path: PersonalPath) -> some View {
        VStack(spacing: 10) {
            Text(path.topic.title(language))
                .font(PaperFont.font(size: 22, weight: .semibold))
                .foregroundColor(Paper.ink)

            HStack(spacing: 8) {
                ForEach(1...totalDays, id: \.self) { number in
                    Circle()
                        .fill(path.completed.contains(number) ? Paper.gold : Color.clear)
                        .frame(width: 12, height: 12)
                        .overlay(
                            Circle().stroke(
                                path.days.contains(where: { $0.number == number }) ? Paper.gold : Paper.inkSecondary.opacity(0.4),
                                lineWidth: 1.2
                            )
                        )
                }
            }
            .accessibilityHidden(true)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 6)
    }

    private func dayCard(_ day: PathDay, path: PersonalPath) -> some View {
        let isDone = path.completed.contains(day.number)
        return VStack(alignment: .leading, spacing: 14) {
            Text(dayLabel(day.number).uppercased())
                .font(PaperFont.font(size: 11, weight: .semibold))
                .foregroundColor(Paper.gold)
                .tracking(1.2)

            Text(day.passage.reference(for: language))
                .font(PaperFont.font(size: 20, weight: .semibold))
                .foregroundColor(Paper.ink)

            Text(day.passage.text(for: language))
                .font(PaperFont.font(size: 17))
                .foregroundColor(Paper.ink)
                .lineSpacing(4)
                .fixedSize(horizontal: false, vertical: true)

            Button {
                openInBible(day.passage)
            } label: {
                HStack(spacing: 6) {
                    Image(systemName: "book")
                    Text(language.pick(hy: "Բացել Աստվածաշնչում", ru: "Открыть в Библии", en: "Open in the Bible"))
                }
                .font(PaperFont.font(size: 14, weight: .medium))
                .foregroundColor(Paper.gold)
                .frame(minHeight: 36)
            }

            Rectangle()
                .fill(Paper.hairline)
                .frame(height: 1)

            Text(language.pick(hy: "Օրվա խորհրդածություն", ru: "Мысль дня", en: "Thought for the day").uppercased())
                .font(PaperFont.font(size: 11, weight: .semibold))
                .foregroundColor(Paper.inkSecondary)
                .tracking(1.0)

            Text(day.thought)
                .font(PaperFont.font(size: 16))
                .foregroundColor(Paper.ink)
                .lineSpacing(3)
                .fixedSize(horizontal: false, vertical: true)

            if !day.question.isEmpty {
                VStack(alignment: .leading, spacing: 6) {
                    Text(language.pick(hy: "Երեկոյան հարց", ru: "Вопрос на вечер", en: "Evening question").uppercased())
                        .font(PaperFont.font(size: 11, weight: .semibold))
                        .foregroundColor(Paper.inkSecondary)
                        .tracking(1.0)
                    Text(day.question)
                        .font(PaperFont.font(size: 15))
                        .italic()
                        .foregroundColor(Paper.ink)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(14)
                .frame(maxWidth: .infinity, alignment: .leading)
                .paperField(cornerRadius: 14)
            }

            Button {
                toggle(day)
            } label: {
                actionLabel(
                    isDone
                        ? language.pick(hy: "Կարդացված է · չեղարկել", ru: "Прочитано · отменить", en: "Read · undo")
                        : language.pick(hy: "Նշել որպես կարդացված", ru: "Отметить прочитанным", en: "Mark as read"),
                    symbol: isDone ? "checkmark.circle.fill" : "circle",
                    prominent: !isDone
                )
            }
            .buttonStyle(ScaleButtonStyle())
        }
        .padding(20)
        .frame(maxWidth: .infinity, alignment: .leading)
        .paperSheet(cornerRadius: 22)
    }

    private var finishedCard: some View {
        VStack(spacing: 10) {
            Image(systemName: "checkmark.seal")
                .font(.system(size: 32))
                .foregroundColor(Paper.gold)
            Text(language.pick(hy: "Ճանապարհն անցած է", ru: "Путь пройден", en: "Path completed"))
                .font(PaperFont.font(size: 19, weight: .semibold))
                .foregroundColor(Paper.ink)
            Text(language.pick(
                hy: "Յոթ օրը հետևում է։ Թող կարդացածը մնա ձեզ հետ։",
                ru: "Семь дней позади. Пусть прочитанное остаётся с вами.",
                en: "Seven days behind you. May what you read stay with you."
            ))
            .font(PaperFont.font(size: 14))
            .foregroundColor(Paper.inkSecondary)
            .multilineTextAlignment(.center)
        }
        .padding(22)
        .frame(maxWidth: .infinity)
        .paperSheet(cornerRadius: 22)
    }

    // MARK: Список дней
    private func daysList(_ path: PersonalPath) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(language.pick(hy: "Ամբողջ ճանապարհը", ru: "Весь путь", en: "The whole path").uppercased())
                .font(PaperFont.font(size: 11, weight: .semibold))
                .foregroundColor(Paper.inkSecondary)
                .tracking(1.0)
                .padding(.leading, 4)

            ForEach(1...totalDays, id: \.self) { number in
                dayRow(number, path: path)
            }
        }
    }

    @ViewBuilder
    private func dayRow(_ number: Int, path: PersonalPath) -> some View {
        if let day = path.days.first(where: { $0.number == number }) {
            let isDone = path.completed.contains(number)
            Button {
                Haptics.impact(.light)
                shownDay = number
            } label: {
                rowLabel(
                    number: number,
                    text: day.passage.reference(for: language),
                    symbol: isDone ? "checkmark.circle.fill" : "circle",
                    symbolColor: isDone ? Paper.gold : Paper.inkSecondary
                )
            }
            .buttonStyle(ScaleButtonStyle())
        } else {
            Button {
                if !subscription.isPremium {
                    Haptics.impact(.light)
                    isShowingPaywall = true
                    Funnel.track("feature_used", ["feature": "path_locked_tap"])
                }
            } label: {
                rowLabel(
                    number: number,
                    text: language.pick(hy: "Կբացվի Premium-ով", ru: "Откроется с Premium", en: "Opens with Premium"),
                    symbol: "lock.fill",
                    symbolColor: Paper.inkSecondary
                )
            }
            .buttonStyle(ScaleButtonStyle())
        }
    }

    private func rowLabel(number: Int, text: String, symbol: String, symbolColor: Color) -> some View {
        HStack(spacing: 12) {
            Text("\(number)")
                .font(PaperFont.font(size: 14, weight: .semibold))
                .foregroundColor(Paper.gold)
                .frame(width: 22)
            Text(text)
                .font(PaperFont.font(size: 15))
                .foregroundColor(Paper.ink)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
            Spacer(minLength: 0)
            Image(systemName: symbol)
                .font(.system(size: 17))
                .foregroundColor(symbolColor)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
        .frame(minHeight: 46)
        .paperField(cornerRadius: 14)
    }

    // MARK: Дописать путь или открыть Premium
    @ViewBuilder
    private func continuationCard(_ path: PersonalPath) -> some View {
        if subscription.isPremium {
            VStack(spacing: 10) {
                if isWriting {
                    writingRow
                } else {
                    Button {
                        errorText = nil
                        continueWriting()
                    } label: {
                        actionLabel(
                            language.pick(hy: "Ավարտել ճանապարհի կազմումը", ru: "Дописать путь", en: "Finish writing the path"),
                            symbol: "sparkles",
                            prominent: true
                        )
                    }
                    .buttonStyle(ScaleButtonStyle())
                }
                errorLabel
            }
        } else {
            VStack(spacing: 12) {
                Image(systemName: "lock.fill")
                    .font(.system(size: 22))
                    .foregroundColor(Paper.gold)
                Text(language.pick(hy: "Մնացած օրերը՝ Premium-ով", ru: "Остальные дни: с Premium", en: "The other days come with Premium"))
                    .font(PaperFont.font(size: 17, weight: .semibold))
                    .foregroundColor(Paper.ink)
                    .multilineTextAlignment(.center)
                Text(language.pick(
                    hy: "Առաջին օրն անվճար է։ 2-ից 7-րդ օրերը գրվում են հենց ձեզ համար և բացվում են Luys Premium-ով։",
                    ru: "Первый день бесплатный. Со второго по седьмой дни пишутся лично для вас и открываются с Luys Premium.",
                    en: "The first day is free. Days 2 to 7 are written for you and open with Luys Premium."
                ))
                .font(PaperFont.font(size: 14))
                .foregroundColor(Paper.inkSecondary)
                .multilineTextAlignment(.center)

                if isWriting {
                    writingRow
                } else {
                    Button {
                        Haptics.impact(.light)
                        Funnel.track("feature_used", ["feature": "path_unlock_tap"])
                        isShowingPaywall = true
                    } label: {
                        actionLabel(
                            language.pick(hy: "Բացել ամբողջ ճանապարհը", ru: "Открыть весь путь", en: "Unlock the whole path"),
                            symbol: "crown.fill",
                            prominent: true
                        )
                    }
                    .buttonStyle(ScaleButtonStyle())
                }
                errorLabel
            }
            .padding(20)
            .frame(maxWidth: .infinity)
            .paperSheet(cornerRadius: 22)
        }
    }

    // MARK: Напоминания
    private var remindersCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            Toggle(isOn: Binding(
                get: { store.remindersOn },
                set: { setReminders($0) }
            )) {
                Text(language.pick(hy: "Հիշեցնել ամեն առավոտ", ru: "Напоминать каждое утро", en: "Remind me every morning"))
                    .font(PaperFont.font(size: 15, weight: .medium))
                    .foregroundColor(Paper.ink)
            }
            .tint(Paper.gold)

            if store.remindersOn {
                HStack {
                    Text(language.pick(hy: "Ժամ", ru: "Время", en: "Time"))
                        .font(PaperFont.font(size: 14))
                        .foregroundColor(Paper.inkSecondary)
                    Spacer()
                    DatePicker(
                        "",
                        selection: Binding(
                            get: { reminderTime },
                            set: { newTime in
                                reminderTime = newTime
                                store.setReminders(on: true, minutes: Self.minutes(of: newTime))
                            }
                        ),
                        displayedComponents: .hourAndMinute
                    )
                    .labelsHidden()
                }
            }

            if let reminderNote {
                Text(reminderNote)
                    .font(PaperFont.font(size: 13))
                    .foregroundColor(Paper.inkSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .paperField(cornerRadius: 16)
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
    private var footer: some View {
        VStack(spacing: 10) {
            Button {
                // Без подписки прежний путь не стираем: взамен него нового было бы не составить
                guard canStartNewPath else {
                    openPaywallForNewPath()
                    return
                }
                Haptics.impact(.light)
                isConfirmingReset = true
            } label: {
                HStack(spacing: 6) {
                    if !canStartNewPath {
                        Image(systemName: "crown.fill")
                            .font(.system(size: 12))
                            .foregroundColor(Paper.gold)
                    }
                    Text(language.pick(hy: "Սկսել այլ ճանապարհ", ru: "Начать другой путь", en: "Start another path"))
                        .font(PaperFont.font(size: 14, weight: .medium))
                        .foregroundColor(Paper.inkSecondary)
                }
                .frame(maxWidth: .infinity, minHeight: 44)
            }
            privacyNote
        }
    }

    private var privacyNote: some View {
        HStack(spacing: 6) {
            Image(systemName: "lock.fill")
                .font(.system(size: 11))
            Text(language.pick(
                hy: "Թեման ուղարկվում է մեր սերվերի միջոցով Google Gemini-ին՝ ճանապարհը կազմելու համար։ Ձեր նշումները մնում են հեռախոսում։",
                ru: "Тема уходит через наш сервер к Google Gemini, чтобы составить путь. Ваши отметки остаются на телефоне.",
                en: "The topic is sent through our server to Google Gemini to write the path. Your progress stays on your phone."
            ))
            .font(PaperFont.font(size: 12))
            .multilineTextAlignment(.leading)
        }
        .foregroundColor(Paper.inkSecondary)
        .padding(.top, 4)
    }

    private var writingRow: some View {
        HStack(spacing: 12) {
            ProgressView()
                .progressViewStyle(.circular)
                .tint(Paper.gold)
            Text(language.pick(hy: "Կազմում եմ ձեր ճանապարհը…", ru: "Пишу ваш путь…", en: "Writing your path…"))
                .font(PaperFont.font(size: 15))
                .foregroundColor(Paper.inkSecondary)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 16)
    }

    @ViewBuilder
    private var errorLabel: some View {
        if let errorText {
            Text(errorText)
                .font(PaperFont.font(size: 13))
                .foregroundColor(Paper.cinnabar)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    /// Кнопка: главная (залитая) или обычная (в рамке)
    @ViewBuilder
    private func actionLabel(_ text: String, symbol: String, prominent: Bool = false) -> some View {
        let content = HStack(spacing: 8) {
            Image(systemName: symbol)
            Text(text)
                .font(PaperFont.font(size: 15, weight: .semibold))
                .lineLimit(1)
                .minimumScaleFactor(0.8)
        }
        .foregroundColor(prominent ? Paper.onAccent : Paper.ink)
        .frame(maxWidth: .infinity)
        .padding(.vertical, 15)

        if prominent {
            content
                .background(Paper.accentFill)
                .cornerRadius(16)
        } else {
            content
                .paperField(cornerRadius: 16)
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

    private var subtitle: String {
        let total = PersonalPathLogic.daysPerPath
        if let path = store.path {
            if path.isFinished {
                return language.pick(hy: "Ճանապարհն անցած է", ru: "Путь пройден", en: "Path completed")
            }
            if let day = path.nextDay {
                return language.pick(
                    hy: "Այսօր՝ օր \(day.number)՝ \(total)-ից",
                    ru: "Сегодня: день \(day.number) из \(total)",
                    en: "Today: day \(day.number) of \(total)"
                )
            }
        }
        return language.pick(
            hy: "Յոթ օր ընթերցանություն՝ ձեր իրավիճակի համար",
            ru: "Семь дней чтения под вашу ситуацию",
            en: "Seven days of reading for your situation"
        )
    }

    var body: some View {
        HomeFeatureCard(
            symbol: "sunrise",
            label: language.pick(hy: "ՃԱՆԱՊԱՐՀ", ru: "ПУТЬ", en: "PATH"),
            labelColor: Paper.gold,
            title: language.pick(hy: "Անձնական ճանապարհ", ru: "Личный путь", en: "Personal Path"),
            subtitle: subtitle,
            primaryTextColor: primaryTextColor,
            secondaryTextColor: secondaryAccentColor,
            onOpen: onOpen
        )
    }
}
