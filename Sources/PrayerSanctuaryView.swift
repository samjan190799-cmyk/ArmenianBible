import SwiftUI

// MARK: - Главный экран Виртуального Притвора Храма (PrayerSanctuaryView)
/// Место благоговейной тишины, где верующий может зажечь свечу за близких,
/// помолиться о здравии, мире или упокоении, и поддержать развитие армянской Библии.
struct PrayerSanctuaryView: View {
    @ObservedObject private var candleManager = CandleManager.shared
    @ObservedObject private var manager = BibleManager.shared
    @Environment(\.dismiss) private var dismiss
    
    @State private var isShowingLightSheet: Bool = false
    @State private var selectedCandleForPrayer: PrayerCandle? = nil

    private var language: AppLanguage { manager.appLanguage }

    init() {}

    var body: some View {
        NavigationStack {
            ZStack {
                // Глубокий благоговейный фон храма
                PaperBackground()
                
                // Теплое фоновое свечение лампады
                DivineBreathingGlow(color: Paper.candleGlow)
                    .offset(y: -120)
                
                ScrollView(showsIndicators: false) {
                    VStack(spacing: 24) {
                        LuysScreenHeader(art: .candles, title: titleText, subtitle: subtitleText, language: language)
                            .padding(.top, 4)

                        Button {
                            triggerHaptic(.soft)
                            isShowingLightSheet = true
                        } label: {
                            LuysButtonLabel(title: lightCandleButtonText, symbol: "flame")
                        }
                        .buttonStyle(LuysButtonStyle())

                        // Подсвечник
                        VStack(spacing: 12) {
                            LuysSectionTitle(
                                text: activeCandlesTitle,
                                language: language,
                                note: candleManager.activeCandles.isEmpty ? nil : "\(candleManager.activeCandles.count)"
                            )
                            .padding(.horizontal, 6)

                            if candleManager.activeCandles.isEmpty {
                                Text(emptyCandlesText)
                                    .font(PaperFont.font(size: 15))
                                    .foregroundColor(Paper.inkSecondary)
                                    .lineSpacing(AIChatText.spacing(15, line: 1.45, language: language))
                                    .multilineTextAlignment(.center)
                                    .fixedSize(horizontal: false, vertical: true)
                                    .padding(22)
                                    .frame(maxWidth: .infinity)
                                    .paperSheet(cornerRadius: 20)
                            } else {
                                LazyVGrid(columns: [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)], spacing: 12) {
                                    ForEach(candleManager.activeCandles) { candle in
                                        let isSelected = candleManager.selectedWidgetCandleId == candle.id.uuidString
                                        CandleStandCellView(candle: candle, language: language, isSelectedForWidget: isSelected) {
                                            triggerHaptic(.light)
                                            selectedCandleForPrayer = candle
                                        }
                                    }
                                }
                            }
                        }

                        // Духовная записка
                        Text(spiritualNoteText)
                            .font(PaperFont.font(size: 12.5))
                            .foregroundColor(Paper.inkSecondary)
                            .lineSpacing(AIChatText.spacing(12.5, line: 1.42, language: language))
                            .multilineTextAlignment(.center)
                            .fixedSize(horizontal: false, vertical: true)
                            .padding(.horizontal, 12)
                    }
                    .padding(.horizontal, 20)
                    .padding(.bottom, 28)
                    .frame(maxWidth: 640)
                    .frame(maxWidth: .infinity)
                }
            }
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                LuysCloseItem(language: language) {
                    triggerHaptic(.light)
                    dismiss()
                }
            }
            .sheet(isPresented: $isShowingLightSheet) {
                LightCandleFormSheetView(language: manager.appLanguage)
            }
            .sheet(item: $selectedCandleForPrayer) { candle in
                CandleDetailPrayerSheetView(candle: candle, language: manager.appLanguage)
            }
            .onAppear {
                candleManager.cleanExpiredCandles()
                #if DEBUG || targetEnvironment(simulator)
                candleManager.seedDemoCandlesIfRequested()
                // -candle_island_demo YES: сразу показать первую свечу в острове
                if UserDefaults.standard.bool(forKey: "candle_island_demo"), let first = candleManager.activeCandles.first {
                    CandleIslandManager.shared.show(first, language: manager.appLanguage)
                }
                // -candle_detail 1: сразу открыть лист свечи с этим номером
                if let raw = UserDefaults.standard.string(forKey: "candle_detail"), let index = Int(raw) {
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.7) {
                        if candleManager.activeCandles.indices.contains(index) {
                            selectedCandleForPrayer = candleManager.activeCandles[index]
                        }
                    }
                }
                #endif
            }
            .onReceive(NotificationCenter.default.publisher(for: UIApplication.willEnterForegroundNotification)) { _ in
                candleManager.cleanExpiredCandles()
            }
        }
    }
    
    // MARK: - Локализованные тексты
    private var titleText: String {
        switch manager.appLanguage {
        case .armenian: return "Տաճարային մոմավառություն"
        case .russian: return "Храмовая молитва и свечи"
        case .english: return "Sanctuary and candles"
        }
    }
    
    private var subtitleText: String {
        switch manager.appLanguage {
        case .armenian: return "Վառեք մոմ սրտի լռության մեջ՝ աղոթելով հարազատների առողջության, խաղաղության կամ ննջեցյալների հոգիների համար:"
        case .russian: return "Зажгите свечу в благоговейной тишине сердца — о здравии и защите близких, о мире или об упокоении душ."
        case .english: return "Light a vigil candle in quiet prayer for the health of loved ones, peace, or in loving memory of departed souls."
        }
    }
    
    private var lightCandleButtonText: String {
        switch manager.appLanguage {
        case .armenian: return "Վառել մոմ աղոթքով"
        case .russian: return "Зажечь свечу с молитвой"
        case .english: return "Light a Prayer Candle"
        }
    }
    
    private var activeCandlesTitle: String {
        switch manager.appLanguage {
        case .armenian: return "Վառվող մոմերը"
        case .russian: return "Горящие свечи в притворе"
        case .english: return "Burning candles"
        }
    }
    
    private var emptyCandlesText: String {
        switch manager.appLanguage {
        case .armenian: return "Դեռևս վառված մոմեր չկան: Եղեք առաջինը, ով մոմ կվառի այսօր:"
        case .russian: return "В притворе пока нет горящих свечей. Будьте первыми, кто вознесет молитву сегодня."
        case .english: return "No active candles right now. Be the first to light a candle in prayer today."
        }
    }
    
    private var spiritualNoteText: String {
        switch manager.appLanguage {
        case .armenian: return "Ձեր նվիրատվությունն ուղղվում է Հայերեն Աստվածաշնչի պահպանմանը, աուդիո ձայնագրություններին և սերվերների աշխատանքին:"
        case .russian: return "Каждая зажженная свеча — это ваша добрая поддержка развития армянской Библии, сохранения аудиозаписей и работы серверов."
        case .english: return "Every lit candle supports the preservation of the Armenian Bible, sacred audio recordings, and server maintenance."
        }
    }
    
    private func triggerHaptic(_ style: UIImpactFeedbackGenerator.FeedbackStyle) {
        Haptics.impact(style)
    }
}

// MARK: - Ячейка отдельной горящей свечи в подсвечнике
struct CandleStandCellView: View {
    let candle: PrayerCandle
    let language: AppLanguage
    var isSelectedForWidget: Bool = false
    let onTap: () -> Void
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        Button {
            onTap()
        } label: {
            VStack(spacing: 0) {
                // Свеча в тёмной нише: живое пламя, таящий воск, латунный подсвечник
                RealisticArmenianCandleView(
                    tier: candle.tier,
                    burnProgress: candle.burnProgress(),
                    isLit: candle.isLit,
                    randomSeed: Double(abs(candle.id.hashValue % 100_000))
                )
                .frame(height: 158)
                .frame(maxWidth: .infinity)
                .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .strokeBorder(Paper.goldFill.opacity(colorScheme == .light ? 0.7 : 0.35), lineWidth: 1)
                )
                .padding(8)

                // Имя близкого или название намерения
                Text(candle.personName.isEmpty ? candle.intention.title(for: language) : candle.personName)
                    .font(PaperFont.font(size: 15, weight: .semibold))
                    .foregroundColor(Paper.ink)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)

                if !candle.personName.isEmpty {
                    HStack(spacing: 5) {
                        Image(appSymbol: candle.intention.icon, size: 11)
                            .font(.system(size: 11))
                        Text(candle.intention.title(for: language))
                            .font(PaperFont.font(size: 12.5))
                    }
                    .foregroundColor(Paper.gold)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                    .padding(.top, 2)
                }

                Text(candle.remainingTimeText(for: language))
                    .font(PaperFont.font(size: 12.5).monospacedDigit())
                    .foregroundColor(Paper.inkSecondary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                    .padding(.top, 3)

                if isSelectedForWidget {
                    HStack(spacing: 5) {
                        Image(systemName: "checkmark")
                            .font(.system(size: 9.5, weight: .bold))
                        Text(language.pick(hy: "Վիջեթում", ru: "На виджете", en: "On widget"))
                            .font(PaperFont.font(size: 12, weight: .medium))
                    }
                    .foregroundColor(Paper.gold)
                    .padding(.top, 5)
                }
            }
            .padding(.horizontal, 6)
            .padding(.bottom, 14)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            .contentShape(Rectangle())
        }
        .buttonStyle(FluidSpringButtonStyle(scaleDown: 0.94))
        .paperSheet(cornerRadius: 20, hasSnow: false)
        .overlay(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .strokeBorder(isSelectedForWidget ? Paper.gold.opacity(0.7) : Color.clear, lineWidth: 1.2)
                .allowsHitTesting(false)
        )
        .winterDrift(cornerRadius: 20)
    }
}

// MARK: - Лист возжжения новой свечи (LightCandleFormSheetView)
struct LightCandleFormSheetView: View {
    let language: AppLanguage
    var initialTier: CandleTier? = nil
    @Environment(\.dismiss) private var dismiss
    @ObservedObject private var candleManager = CandleManager.shared
    
    @State private var personName: String = ""
    @State private var selectedIntention: CandleIntention = .health
    @State private var selectedTier: CandleTier = .rewarded
    @State private var customPrayer: String = ""
    @State private var isShowingSuccessAnimation: Bool = false
    @State private var isShowingWriter: Bool = false
    /// Рамка свечи в оверлее успеха (экранные координаты): отсюда она взлетает в остров
    @State private var successCandleFrame: CGRect = .zero
    @State private var hideSuccessCandle: Bool = false
    /// Человек нажал «Зажечь свечу» на листе: свеча зажигается, когда лист закроется
    @State private var pendingLight: Bool = false
    /// Свеча сверх дара дня доступна только с Premium: без него вместо молитвы открывается подписка
    @State private var isShowingPaywall: Bool = false

    var body: some View {
        NavigationStack {
            ZStack {
                PaperBackground()
                
                ScrollView(showsIndicators: false) {
                    VStack(spacing: 26) {
                        // Духовное намерение
                        VStack(spacing: 8) {
                            LuysSectionTitle(text: intentionSectionTitle, language: language)
                                .padding(.horizontal, 6)
                            FlowLayout(spacing: 8, lineSpacing: 0) {
                                ForEach(CandleIntention.allCases) { intent in
                                    LuysChip(title: intent.title(for: language), symbol: intent.icon, isSelected: selectedIntention == intent) {
                                        selectedIntention = intent
                                        customPrayer = intent.defaultPrayer(for: language)
                                    }
                                }
                            }
                        }
                        .padding(.top, 10)
                        
                        // Имя близкого человека
                        VStack(spacing: 12) {
                            LuysSectionTitle(text: nameSectionTitle, language: language)
                                .padding(.horizontal, 6)
                            TextField("", text: $personName, prompt: Text.fieldPrompt(namePlaceholder))
                                .font(PaperFont.font(size: 16))
                                .foregroundColor(Paper.ink)
                                .submitLabel(.done)
                                .padding(16)
                                .paperSheet(cornerRadius: 20)
                        }
                        
                        // Свеча: дар дня или на 24 часа с Premium
                        VStack(spacing: 12) {
                            LuysSectionTitle(text: tierSectionTitle, language: language)
                                .padding(.horizontal, 6)
                            VStack(spacing: 0) {
                                if !candleManager.hasUsedDailyFreeCandle {
                                    candleTierRow(tier: .freeDaily)
                                    LuysDivider(inset: 50)
                                }
                                candleTierRow(tier: .rewarded)
                            }
                            .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
                            .paperSheet(cornerRadius: 20)
                        }
                        
                        // Приватность: показывать ли начало молитвы без разблокировки
                        CandleLockPrayerRow(language: language)
                            .paperSheet(cornerRadius: 20)
                        
                        // Кнопка совершения молитвы и возжжения
                        VStack(spacing: 10) {
                            Button {
                                // Молитва пишется на пергаменте; свеча зажигается кнопкой на листе.
                                // Свеча сверх дара дня только с Premium: без него открываем подписку
                                if selectedTier == .rewarded && !SubscriptionManager.shared.isPremium {
                                    triggerHaptic(.medium)
                                    isShowingPaywall = true
                                    return
                                }
                                triggerHaptic(.soft)
                                isShowingWriter = true
                            } label: {
                                LuysButtonLabel(
                                    title: candleManager.isPurchasing ? loadingText : continueToPrayerTitle,
                                    symbol: "pencil.and.outline",
                                    isBusy: candleManager.isPurchasing
                                )
                            }
                            .buttonStyle(LuysButtonStyle())
                            .disabled(candleManager.isPurchasing)
                            
                            // Сообщение об ошибке
                            if let error = candleManager.errorMessage {
                                Text(error)
                                    .font(PaperFont.font(size: 13.5))
                                    .foregroundColor(Paper.cinnabar)
                                    .multilineTextAlignment(.center)
                                    .fixedSize(horizontal: false, vertical: true)
                                    .transition(.opacity)
                            }
                        }
                    }
                    .padding(.horizontal, 20)
                    .padding(.bottom, 28)
                    .frame(maxWidth: 640)
                    .frame(maxWidth: .infinity)
                }
                .scrollDismissesKeyboard(.interactively)
                
                // Оверлей благословения при успешном зажжении
                if isShowingSuccessAnimation {
                    ZStack {
                        Paper.scrim.ignoresSafeArea()
                        VStack(spacing: 18) {
                            RealisticArmenianCandleView(
                                tier: selectedTier,
                                burnProgress: 0,
                                isLit: true,
                                randomSeed: 3,
                                quality: .hero,
                                ignitesOnAppear: true
                            )
                            .frame(width: 180, height: 240)
                            .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
                            .overlay(
                                RoundedRectangle(cornerRadius: 22, style: .continuous)
                                    .strokeBorder(Paper.gold.opacity(0.4), lineWidth: 1)
                            )
                            .opacity(hideSuccessCandle ? 0 : 1)
                            .background(
                                GeometryReader { geo in
                                    Color.clear.onAppear { successCandleFrame = geo.frame(in: .global) }
                                }
                            )
                            GoldenSparkBurstView(isTriggered: true)
                            Text(successTitle)
                                .font(PaperFont.font(size: 20, weight: .semibold))
                                .foregroundColor(Paper.ink)
                            Text(successSubtitle)
                                .font(PaperFont.font(size: 14))
                                .foregroundColor(Paper.inkSecondary)
                                .multilineTextAlignment(.center)
                                .padding(.horizontal, 30)
                        }
                    }
                    .transition(.opacity)
                }
            }
            .navigationTitle(sheetTitle)
            .navigationBarTitleDisplayMode(.inline)
            .sheet(isPresented: $isShowingPaywall) {
                PaywallView(source: "candle")
            }
            .fullScreenCover(isPresented: $isShowingWriter, onDismiss: {
                if pendingLight {
                    pendingLight = false
                    lightCandle()
                }
            }) {
                PrayerManuscriptWriterView(
                    language: language,
                    reference: parchmentReference,
                    canonicalPrayer: selectedIntention.defaultPrayer(for: language),
                    lightTitle: submitButtonText,
                    onLight: { pendingLight = true },
                    text: $customPrayer
                )
            }
            .toolbar {
                LuysCloseItem(language: language) {
                    triggerHaptic(.light)
                    dismiss()
                }
            }
            .onAppear {
                if let initialTier {
                    if initialTier == .freeDaily && candleManager.hasUsedDailyFreeCandle {
                        selectedTier = .rewarded
                    } else if initialTier == .small || initialTier == .temple || initialTier == .generous {
                        selectedTier = .rewarded
                    } else {
                        selectedTier = initialTier
                    }
                } else if !candleManager.hasUsedDailyFreeCandle {
                    selectedTier = .freeDaily
                } else {
                    selectedTier = .rewarded
                }
                if customPrayer.isEmpty {
                    customPrayer = selectedIntention.defaultPrayer(for: language)
                }
            }
        }
    }
    
    private func candleTierRow(tier: CandleTier) -> some View {
        let isSelected = selectedTier == tier
        return Button {
            triggerHaptic(.light)
            selectedTier = tier
        } label: {
            HStack(spacing: 14) {
                Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                    .font(.system(size: 20))
                    .foregroundColor(isSelected ? Paper.gold : Paper.inkTertiary)
                
                VStack(alignment: .leading, spacing: 2) {
                    Text(tier.title(for: language))
                        .font(PaperFont.font(size: 16, weight: .medium))
                        .foregroundColor(Paper.ink)
                    Text(tier == .rewarded ? rewardedCaption : dailyFreeCaption)
                        .font(PaperFont.font(size: 13))
                        .foregroundColor(Paper.inkSecondary)
                }
                .multilineTextAlignment(.leading)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
                
                Text(tier.priceDisplay(for: language))
                    .font(PaperFont.font(size: 14, weight: .semibold))
                    .foregroundColor(Paper.gold)
                    .fixedSize()
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 12)
            .frame(minHeight: 62)
            .background(isSelected ? Paper.goldFill.opacity(0.12) : Color.clear)
            .contentShape(Rectangle())
        }
        .buttonStyle(PaperRowButtonStyle())
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
    
    // Локализации формы
    private var sheetTitle: String {
        switch language {
        case .armenian: return "Մոմավառություն"
        case .russian: return "Зажжение свечи"
        case .english: return "Light Candle"
        }
    }
    private var intentionSectionTitle: String {
        switch language {
        case .armenian: return "Ընտրեք աղոթքի նպատակը"
        case .russian: return "Выберите намерение молитвы"
        case .english: return "Select prayer intention"
        }
    }
    private var nameSectionTitle: String {
        switch language {
        case .armenian: return "Հարազատի անունը (կամ անունները)"
        case .russian: return "Имя близкого человека (или семьи)"
        case .english: return "Name of loved one (or family)"
        }
    }
    /// Строка над молитвой на листе: намерение и, если есть, имя
    private var parchmentReference: String {
        let intent = selectedIntention.title(for: language)
        let name = personName.trimmingCharacters(in: .whitespacesAndNewlines)
        return name.isEmpty ? intent : "\(intent) · \(name)"
    }

    private var continueToPrayerTitle: String {
        language == .armenian ? "Շարունակել՝ գրել աղոթքը" : (language == .russian ? "Далее: написать молитву" : "Next: write the prayer")
    }

    /// Зажигает свечу с молитвой с листа; лист попадает в большой виджет и в «Мой Матенадаран»
    private func lightCandle() {
        Task {
            let name = personName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                ? selectedIntention.title(for: language)
                : personName
            let prayer = customPrayer.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                ? selectedIntention.defaultPrayer(for: language)
                : customPrayer

            // Остров запускается, когда свеча до него долетит
            candleManager.defersIslandStart = true
            let success = await candleManager.purchaseAndLightCandle(
                tier: selectedTier,
                name: name,
                intention: selectedIntention,
                customPrayer: prayer
            )
            candleManager.defersIslandStart = false
            guard success else { return }

            let page = ManuscriptPage(
                text: prayer,
                reference: parchmentReference,
                language: language,
                style: ManuscriptPage.preferredStyle,
                name: ManuscriptPage.rememberedName
            )
            if let lit = candleManager.activeCandles.first {
                candleManager.attachParchment(to: lit.id, page: page)
            }
            ManuscriptLibrary.shared.save(page)
            withAnimation(.spring()) {
                isShowingSuccessAnimation = true
            }
            let lit = candleManager.activeCandles.first
            let appLanguage = language
            // Свеча успела зажечься на листе благословения; дальше она взлетает в остров, а лист закрывается
            try? await Task.sleep(nanoseconds: 1_000_000_000)
            guard let lit else {
                dismiss()
                return
            }
            if CandleIslandFlight.canFly, successCandleFrame != .zero {
                hideSuccessCandle = true
                CandleIslandFlight.play(tier: lit.tier, from: successCandleFrame) {
                    CandleIslandManager.shared.show(lit, language: appLanguage)
                }
            } else {
                CandleIslandManager.shared.show(lit, language: appLanguage)
            }
            dismiss()
        }
    }

    private var namePlaceholder: String {
        switch language {
        case .armenian: return "Օրինակ՝ Աննա, Արամ, ընտանիք..."
        case .russian: return "Например: Анна, Георгий, семья..."
        case .english: return "E.g. Anna, George, family..."
        }
    }
    private var tierSectionTitle: String {
        switch language {
        case .armenian: return "Ընտրեք մոմը"
        case .russian: return "Выберите свечу"
        case .english: return "Select candle"
        }
    }
    private var dailyFreeCaption: String {
        language.pick(hy: "Օրվա պարգև, վառվում է 12 ժամ", ru: "Дар дня, горит 12 часов", en: "Daily gift, burns 12 hours")
    }
    private var rewardedCaption: String {
        language.pick(hy: "Վառվում է 24 ժամ", ru: "Горит 24 часа", en: "Burns 24 hours")
    }
    private var loadingText: String {
        switch language {
        case .armenian: return "Բեռնում..."
        case .russian: return "Загрузка..."
        case .english: return "Loading..."
        }
    }
    private var submitButtonText: String {
        if selectedTier == .rewarded {
            if SubscriptionManager.shared.isPremium {
                switch language {
                case .armenian: return "Վառել մոմը (PRO)"
                case .russian: return "Зажечь свечу (PRO)"
                case .english: return "Light Candle (PRO)"
                }
            } else {
                switch language {
                case .armenian: return "Ակտիվացնել Premium"
                case .russian: return "Оформить Premium"
                case .english: return "Get Premium"
                }
            }
        } else {
            switch language {
            case .armenian: return "Վառել օրվա մոմը"
            case .russian: return "Зажечь ежедневную свечу"
            case .english: return "Light Daily Candle"
            }
        }
    }
    private var successTitle: String {
        switch language {
        case .armenian: return "Մոմը վառվեց"
        case .russian: return "Свеча возжена"
        case .english: return "Candle is Lit"
        }
    }
    private var successSubtitle: String {
        switch language {
        case .armenian: return "Ձեր աղոթքը բարձրացավ Աստծուն: Թող Տերը լսի և օրհնի ձեզ:"
        case .russian: return "Ваша молитва вознесена к Богу. Да благословит Господь вас и ваших близких!"
        case .english: return "Your prayer is lifted to God. May the Lord bless and protect you and your loved ones!"
        }
    }
    private func triggerHaptic(_ style: UIImpactFeedbackGenerator.FeedbackStyle) {
        Haptics.impact(style)
    }
}

// MARK: - Карточка деталей молитвы отдельной свечи с симуляцией таяния
struct CandleDetailPrayerSheetView: View {
    let candle: PrayerCandle
    let language: AppLanguage
    /// Лист открыт кнопкой «Помолиться»: только свеча, имя, молитва и «Аминь», без настроек свечи
    let isPrayerMode: Bool
    /// Закрытие, когда лист показан поверх приложения (CandlePrayerRouter)
    let onClose: (() -> Void)?
    @Environment(\.dismiss) private var dismiss
    @ObservedObject private var candleManager = CandleManager.shared
    @ObservedObject private var islandManager = CandleIslandManager.shared

    @State private var previewBurnProgress: Double? = nil
    @State private var isSimulatingMelting: Bool = false
    @State private var selectedDuration: Double = 4.0 // 4 секунды по умолчанию
    
    init(candle: PrayerCandle, language: AppLanguage, isPrayerMode: Bool = false, onClose: (() -> Void)? = nil) {
        self.candle = candle
        self.language = language
        self.isPrayerMode = isPrayerMode
        self.onClose = onClose
    }

    private var currentBurnProgress: Double {
        #if DEBUG || targetEnvironment(simulator)
        // -candle_burn 0.5: показать свечу на этой стадии горения (для скриншотов в CI)
        if let raw = UserDefaults.standard.string(forKey: "candle_burn"), let value = Double(raw) {
            return value
        }
        #endif
        return previewBurnProgress ?? candle.burnProgress()
    }
    
    var body: some View {
        NavigationStack {
            ZStack {
                PaperBackground()
                DivineBreathingGlow(color: Paper.candleGlow).offset(y: -50)
                
                ScrollView(showsIndicators: false) {
                    VStack(spacing: 16) {
                        // Интерактивная свеча с живым пламенем и физическим таянием
                        RealisticArmenianCandleView(
                            tier: candle.tier,
                            burnProgress: currentBurnProgress,
                            isLit: currentBurnProgress < 0.99,
                            randomSeed: Double(abs(candle.id.hashValue % 100_000)),
                            quality: .hero
                        )
                        .frame(height: isPrayerMode ? 280 : 340)
                        .frame(maxWidth: .infinity)
                        .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
                        .overlay(
                            RoundedRectangle(cornerRadius: 24, style: .continuous)
                                .strokeBorder(Paper.gold.opacity(0.35), lineWidth: 1)
                        )
                        .shadow(color: Paper.shadow, radius: 14, y: 6)
                        .padding(.horizontal, 20)
                        .padding(.top, 12)
                        .animation(.easeInOut(duration: isSimulatingMelting ? selectedDuration : 0.25), value: currentBurnProgress)
                        
                        VStack(spacing: 6) {
                            Text(candle.personName.isEmpty ? candle.intention.title(for: language) : candle.personName)
                                .font(PaperFont.font(size: 26, weight: .semibold))
                                .foregroundColor(Paper.ink)
                                .multilineTextAlignment(.center)
                                .accessibilityAddTraits(.isHeader)

                            if !candle.personName.isEmpty {
                                HStack(spacing: 6) {
                                    Image(appSymbol: candle.intention.icon, size: 14)
                                        .font(.system(size: 14))
                                    Text(candle.intention.title(for: language))
                                        .font(PaperFont.font(size: 15, weight: .medium))
                                }
                                .foregroundColor(Paper.gold)
                            }

                            Text(burningTimeRemainingText)
                                .font(PaperFont.font(size: 14).monospacedDigit())
                                .foregroundColor(Paper.inkSecondary)
                                .multilineTextAlignment(.center)
                        }
                        .padding(.horizontal, 24)
                        
                        // Панель таяния свечи
                        if !isPrayerMode {
                            meltingPanel
                        }
                        
                        if let prayer = shownPrayer {
                            Text(prayer)
                                .font(PaperFont.font(size: isPrayerMode ? 18.5 : 17, weight: .medium))
                                .foregroundColor(Paper.ink)
                                .multilineTextAlignment(.center)
                                .lineSpacing(AIChatText.spacing(isPrayerMode ? 18.5 : 17, line: 1.5, language: language))
                                .fixedSize(horizontal: false, vertical: true)
                                .padding(20)
                                .frame(maxWidth: .infinity)
                                .paperSheet(cornerRadius: 20)
                                .padding(.horizontal, 20)
                        }
                        
                        if !isPrayerMode {
                            placementButtons
                        }

                        Button {
                            Haptics.notify(.success)
                            close()
                        } label: {
                            Text(language.pick(hy: "Ամէն", ru: "Аминь", en: "Amen"))
                        }
                        .buttonStyle(LuysButtonStyle())
                        .padding(.horizontal, 20)
                        .padding(.top, 6)
                        .padding(.bottom, 24)
                    }
                }
            }
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                LuysCloseItem(language: language) { close() }
            }
        }
    }
    
    /// Панель таяния свечи
    private var meltingPanel: some View {
        VStack(spacing: 12) {
            HStack(alignment: .firstTextBaseline) {
                Text(meltingTitleText)
                    .font(PaperFont.font(size: 15, weight: .medium))
                    .foregroundColor(Paper.ink)
                Spacer()
                let remainingPercent = Int(round((1.0 - currentBurnProgress) * 100))
                Text("\(remainingPercent)% \(waxRemainingText)")
                    .font(PaperFont.font(size: 13.5).monospacedDigit())
                    .foregroundColor(Paper.inkSecondary)
            }
            
            // Шкала расхода воска
            LuysProgressBar(fraction: 1.0 - currentBurnProgress, height: 5)
            
            // Посмотреть, как свеча тает: длительность и возврат к настоящему времени
            HStack(spacing: 8) {
                Button {
                    startMeltingSimulation()
                } label: {
                    LuysButtonLabel(title: watchMeltingText, symbol: isSimulatingMelting ? "sparkles" : "play.fill")
                }
                .buttonStyle(LuysButtonStyle(kind: .secondary, isWide: false))
                .disabled(isSimulatingMelting)
                
                Spacer(minLength: 0)

                if previewBurnProgress != nil {
                    LuysRoundButton(symbol: "arrow.counterclockwise", label: resetText) {
                        withAnimation(.easeInOut(duration: 0.3)) {
                            previewBurnProgress = nil
                            isSimulatingMelting = false
                        }
                    }
                }
                
                // Длительность: 3, 4 или 8 секунд
                Menu {
                    ForEach([3.0, 4.0, 8.0], id: \.self) { seconds in
                        Button("\(Int(seconds)) \(secondsUnitText)") { selectedDuration = seconds }
                    }
                } label: {
                    LuysRoundIcon(symbol: "timer")
                }
                .accessibilityLabel(Text("\(Int(selectedDuration)) \(secondsUnitText)"))
            }
        }
        .padding(16)
        .paperSheet(cornerRadius: 20)
        .padding(.horizontal, 20)
    }

    /// «Поставить на виджет» и «Показать в острове»
    @ViewBuilder
    private var placementButtons: some View {
        let isCurrentWidgetCandle = candleManager.selectedWidgetCandleId == candle.id.uuidString
        let canUseIsland = candle.isLit && (islandManager.isAvailable || islandManager.isShowing(candle))
        VStack(spacing: 0) {
            // Эта свеча на виджетах экрана блокировки и домашнего экрана. Без выбора виджет берёт последнюю свечу
            LuysToggleRow(
                symbol: "apps.iphone",
                pigment: .lapis,
                title: language.pick(hy: "Տեղադրել վիջեթում", ru: "Поставить на виджет", en: "Set for Widget"),
                isOn: Binding(
                    get: { isCurrentWidgetCandle },
                    set: { candleManager.setSelectedWidgetCandle(id: $0 ? candle.id.uuidString : nil) }
                )
            )
            // Эта свеча в Dynamic Island и на экране блокировки
            if canUseIsland {
                LuysDivider(inset: 67)
                LuysToggleRow(
                    symbol: "flame",
                    pigment: .garnet,
                    title: language.pick(hy: "Ցուցադրել Dynamic Island-ում", ru: "Показать в острове", en: "Show in Dynamic Island"),
                    isOn: Binding(
                        get: { islandManager.isShowing(candle) },
                        set: { isOn in
                            Haptics.notify(.success)
                            if isOn {
                                islandManager.show(candle, language: language)
                            } else {
                                islandManager.hide()
                            }
                        }
                    )
                )
            }
        }
        .paperSheet(cornerRadius: 20)
        .padding(.horizontal, 20)
    }

    /// Текст под свечой. По кнопке «Помолиться» он есть всегда: свой или молитва намерения
    private var shownPrayer: String? {
        if let own = candle.customPrayer, !own.isEmpty { return own }
        return isPrayerMode ? candle.intention.defaultPrayer(for: language) : nil
    }

    private func close() {
        if let onClose {
            onClose()
        } else {
            dismiss()
        }
    }

    private func startMeltingSimulation() {
        triggerHaptic(.soft)
        isSimulatingMelting = true
        previewBurnProgress = 0.0
        
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
            withAnimation(.easeInOut(duration: selectedDuration)) {
                previewBurnProgress = 1.0
            }
        }
        
        DispatchQueue.main.asyncAfter(deadline: .now() + selectedDuration + 0.15) {
            Haptics.notify(.success)
            isSimulatingMelting = false
        }
    }
    
    private func triggerHaptic(_ style: UIImpactFeedbackGenerator.FeedbackStyle) {
        Haptics.impact(style)
    }
    
    private var meltingTitleText: String {
        switch language {
        case .armenian: return "Մոմի հալվելը"
        case .russian: return "Таяние свечи"
        case .english: return "Wax Melting"
        }
    }
    
    private var waxRemainingText: String {
        switch language {
        case .armenian: return "մոմ"
        case .russian: return "воска"
        case .english: return "wax"
        }
    }
    
    private var watchMeltingText: String {
        switch language {
        case .armenian: return "Դիտել հալվելը (\(Int(selectedDuration))վ)"
        case .russian: return "Таяние за \(Int(selectedDuration)) сек"
        case .english: return "Melt in \(Int(selectedDuration))s"
        }
    }
    
    private var resetText: String {
        switch language {
        case .armenian: return "Իրական"
        case .russian: return "Реальное"
        case .english: return "Real time"
        }
    }
    
    private var secondsUnitText: String {
        switch language {
        case .armenian: return "վ"
        case .russian: return "с"
        case .english: return "s"
        }
    }
    
    private var burningTimeRemainingText: String {
        switch language {
        case .armenian: return "Կվառվի ևս \(candle.remainingTimeText(for: language))"
        case .russian: return "Горит еще \(candle.remainingTimeText(for: language))"
        case .english: return "Burns for \(candle.remainingTimeText(for: language))"
        }
    }
}
