import SwiftUI
import StoreKit

// MARK: - Премиальный Экран Подписки (Paywall View)
// Разработан по стандартам Apple HIG 2026 с Glassmorphism, Haptics и анимациями
struct PaywallView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var colorScheme
    @ObservedObject private var subscriptionManager = SubscriptionManager.shared
    @ObservedObject private var bibleManager = BibleManager.shared
    
    @State private var selectedPlan: SubscriptionPlan = .yearly
    @State private var isPurchasing: Bool = false
    @State private var showErrorAlert: Bool = false
    @State private var errorMessage: String = ""
    @State private var showSuccessAlert: Bool = false
    @State private var animateGlow: Bool = false
    /// Преимущество из списка, описание которого раскрыто нажатием
    @State private var expandedFeatureID: String? = nil
    /// Лист «Что помешало?» после отменённой покупки (PurchaseHelpView.swift)
    @State private var isAskingObstacle = false
    /// Что сделать, когда этот лист уедет: пока он открыт, ни окно Apple, ни сообщение поверх него не показать
    @State private var afterQuestion: AfterQuestion? = nil
    /// Кнопку покупки на этом экране уже нажимали
    @State private var hasTriedToBuy = false

    private enum AfterQuestion {
        case buyAgain, congratulate
    }

    private var language: AppLanguage {
        bibleManager.appLanguage
    }
    
    /// Откуда открыт экран: попадает в воронку, чтобы видеть, какие замки приводят к подписке
    private let source: String
    @State private var appearedAt = Date()

    init(source: String = "unknown") {
        self.source = source
    }

    /// Экран открылся сам (после знакомства или после первого дня пути), а не по нажатию на замок:
    /// показываем бесплатную неделю крупно и даём кнопку «Позже»
    private var isSelfOffered: Bool {
        source == "onboarding" || source == "path_day1"
    }

    /// Бесплатная неделя крупно над тарифами: и там, где экран открылся сам, и после подсказки в шапке Главной, которая её обещала
    private var showsTrialBadge: Bool {
        isSelfOffered || source == "home_header"
    }

    private func planCode(_ plan: SubscriptionPlan) -> String {
        switch plan {
        case .monthly: return "monthly"
        case .yearly: return "yearly"
        case .lifetime: return "lifetime"
        }
    }

    /// Тарифы на экране. Пожизненная покупка показывается, только когда App Store отдал товар: пока он не заведён
    /// или не загрузился, карточки нет (нажимать было бы нечего)
    private var visiblePlans: [SubscriptionPlan] {
        SubscriptionPlan.allCases.filter { $0 != .lifetime || product(for: .lifetime) != nil }
    }

    /// Есть ли у годового тарифа бесплатный пробный период в App Store (пока тарифы не загрузились, неизвестно)
    private var trialStatus: String {
        guard let yearly = product(for: .yearly) else { return "unknown" }
        return subscriptionManager.trialDays(for: yearly) != nil ? "yes" : "no"
    }

    private func product(for plan: SubscriptionPlan) -> Product? {
        subscriptionManager.products.first(where: { $0.id == plan.rawValue })
    }

    /// Дни бесплатного пробного периода у выбранного тарифа, если он доступен этому человеку
    private var selectedTrialDays: Int? {
        product(for: selectedPlan).flatMap { subscriptionManager.trialDays(for: $0) }
    }
    
    var body: some View {
        ZStack(alignment: .topLeading) {
            // MARK: - Фон: тёплая бумага
            PaperBackground()

            // Порядок сверху вниз: то, за чем человек пришёл, тарифы, остальные преимущества, ссылки.
            // Кнопка покупки закреплена внизу (purchaseBar), поэтому цена и кнопка видны без прокрутки
            ScrollView(showsIndicators: true) {
                VStack(spacing: 18) {
                    header

                    if let feature = highlightedFeature {
                        if source == "path_day1" {
                            Text(language.pick(
                                hy: "2-ից 7-րդ օրերը գրվում են հենց ձեզ համար և բացվում են Luys Premium-ով։",
                                ru: "Со второго по седьмой дни пишутся лично для вас и открываются с Luys Premium.",
                                en: "Days 2 to 7 are written for you and open with Luys Premium."
                            ))
                            .font(PaperFont.font(size: 15))
                            .foregroundColor(Paper.ink)
                            .multilineTextAlignment(.center)
                            .fixedSize(horizontal: false, vertical: true)
                            .padding(.horizontal, 24)
                        }
                        highlightCard(feature)
                    } else {
                        Text(headerSubtitle)
                            .font(PaperFont.font(size: 14))
                            .foregroundColor(Paper.inkSecondary)
                            .multilineTextAlignment(.center)
                            .padding(.horizontal, 24)
                    }

                    // MARK: - Выбор Тарифного Плана
                    VStack(spacing: 12) {
                        ForEach(visiblePlans) { plan in
                            planCard(plan: plan)
                        }
                    }
                    .animation(.spring(response: 0.3, dampingFraction: 0.72), value: selectedPlan)
                    .padding(.horizontal, 20)

                    otherFeatures

                    legalLinks
                }
                .padding(.top, 20)
                .frame(maxWidth: 560)
                .frame(maxWidth: .infinity)
            }
            .safeAreaInset(edge: .bottom, spacing: 0) { purchaseBar }
            // Окно ошибки висит на прокрутке, а окно успеха — на всём экране. Два старых .alert(isPresented:) на одном
            // элементе не уживаются: показывается только последний, и сообщение об ошибке покупки могло не появиться
            .alert(isPresented: $showErrorAlert) {
                Alert(
                    title: Text("alert_error_title".localized(for: language)),
                    message: Text(errorMessage),
                    dismissButton: .default(Text("OK"))
                )
            }
            
            // MARK: - Всегда фиксированная кнопка закрытия (Apple HIG / 2.1.0 App Completeness)
            LuysRoundButton(symbol: "xmark", label: language.pick(hy: "Փակել", ru: "Закрыть", en: "Close")) {
                dismiss()
            }
            .padding(.top, 14)
            .padding(.leading, 16)
            .zIndex(999)
        }
        .onAppear {
            withAnimation(.easeInOut(duration: 3).loops(autoreverses: true)) {
                animateGlow = true
            }
            appearedAt = Date()
            Funnel.track("paywall_shown", ["source": source, "trial": trialStatus])
            Task {
                await subscriptionManager.requestProducts()
                Funnel.track("products_loaded", ["result": subscriptionManager.products.isEmpty ? "none" : "ok"])
            }
        }
        .onDisappear {
            Funnel.track("paywall_closed", ["source": source, "secs": Funnel.secondsBucket(Date().timeIntervalSince(appearedAt))])
        }
        .background(questionAnchor)
        .onChange(of: subscriptionManager.isPremium) { isPremium in
            if isPremium { welcomeLatePurchase() }
        }
        .alert(isPresented: $showSuccessAlert) {
            Alert(
                title: Text("alert_success_title".localized(for: language)),
                message: Text(successMessage),
                dismissButton: .default(Text("alert_amen".localized(for: language)), action: {
                    dismiss()
                })
            )
        }
    }
    
    // MARK: - Компоненты интерфейса

    // MARK: - Заголовок и Золотой Венец
    private var header: some View {
        VStack(spacing: 8) {
            HomeNiche(art: .premium, width: 62)
                .padding(.bottom, 4)

            Text(headerTitle)
                .font(PaperFont.font(size: 24, weight: .semibold))
                .foregroundColor(Paper.ink)
                .multilineTextAlignment(.center)

            if showsTrialBadge, let days = subscriptionManager.yearlyTrialDays {
                HStack(spacing: 7) {
                    Image(systemName: "gift.fill")
                        .font(.system(size: 14))
                    Text(Self.freeDaysText(days, language: language))
                    .font(PaperFont.font(size: 16, weight: .semibold))
                }
                .foregroundColor(Paper.gold)
                .padding(.horizontal, 16)
                .padding(.vertical, 9)
                .overlay(Capsule().stroke(Paper.gold, lineWidth: 1))
                .padding(.top, 2)
            }
        }
    }

    /// Пункт списка, за которым человек пришёл (по `source`): он стоит над тарифами. Из настроек и с Главной такого нет
    private var highlightedFeature: Feature? {
        let id: String
        switch source {
        case "narek_audio", "consolation": id = "narek"
        case "candle": id = "candles"
        case "map": id = "map"
        case "ai", "ai_explanation", "quiz", "quiz_result": id = "ai"
        case "path", "path_day1": id = "path"
        case "manuscript_pen", "manuscript_surface", "manuscript_video", "codex_pdf": id = "manuscript"
        case "wallpaper", "wallpaper_auto": id = "widgets"
        default: return nil
        }
        return features.first(where: { $0.id == id })
    }

    private func highlightCard(_ feature: Feature) -> some View {
        featureRow(feature)
            .padding(16)
            .paperSheet(cornerRadius: 18, hasSnow: false)
            .overlay(
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .stroke(Paper.gold.opacity(0.6), lineWidth: 1)
            )
            .winterDrift(cornerRadius: 18)
            .padding(.horizontal, 20)
    }

    // MARK: - Остальные преимущества: по одной строке, описание открывается нажатием
    private var otherFeatures: some View {
        let highlighted = highlightedFeature?.id
        let others = features.filter { $0.id != highlighted }
        return VStack(spacing: 0) {
            ForEach(others) { feature in
                compactRow(feature)
                if feature.id != others.last?.id {
                    Rectangle().fill(Paper.hairline).frame(height: 1)
                }
            }
        }
        .padding(.horizontal, 16)
        .paperSheet(cornerRadius: 18)
        .padding(.horizontal, 20)
    }

    private func compactRow(_ feature: Feature) -> some View {
        let isOpen = expandedFeatureID == feature.id
        return Button {
            triggerHaptic(.selection)
            withAnimation(.easeInOut(duration: 0.2)) {
                expandedFeatureID = isOpen ? nil : feature.id
            }
        } label: {
            VStack(alignment: .leading, spacing: 6) {
                HStack(spacing: 12) {
                    Image(systemName: feature.icon)
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundColor(feature.color)
                        .frame(width: 22)

                    Text(feature.title)
                        .font(PaperFont.font(size: 14, weight: .medium))
                        .foregroundColor(Paper.ink)
                        .multilineTextAlignment(.leading)

                    Spacer(minLength: 8)

                    Image(systemName: "chevron.down")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundColor(Paper.inkTertiary)
                        .rotationEffect(.degrees(isOpen ? 180 : 0))
                }

                if isOpen {
                    Text(feature.subtitle)
                        .font(PaperFont.font(size: 12))
                        .foregroundColor(Paper.inkSecondary)
                        .multilineTextAlignment(.leading)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.leading, 34)
                }
            }
            .padding(.vertical, 12)
            .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    // MARK: - Главная Кнопка Покупки (CTA), закреплена внизу экрана
    private var purchaseBar: some View {
        VStack(spacing: 8) {
            Button {
                triggerHaptic(.medium)
                executePurchase()
            } label: {
                LuysButtonLabel(title: ctaButtonTitle, isBusy: isPurchasing)
            }
            .buttonStyle(LuysButtonStyle())
            .disabled(isPurchasing)

            Text(trialDisclaimer)
                .font(PaperFont.font(size: 11))
                .foregroundColor(Paper.inkTertiary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)

            if isSelfOffered {
                Button {
                    triggerHaptic(.light)
                    dismiss()
                } label: {
                    Text(language.pick(hy: "Հետո", ru: "Позже", en: "Later"))
                        .font(PaperFont.font(size: 15, weight: .medium))
                        .foregroundColor(Paper.inkSecondary)
                        .frame(maxWidth: .infinity, minHeight: 44)
                        .contentShape(Rectangle())
                }
                .disabled(isPurchasing)
            }
        }
        .padding(.horizontal, 20)
        .padding(.top, 10)
        .padding(.bottom, 8)
        .frame(maxWidth: 560)
        .frame(maxWidth: .infinity)
        .background(Paper.page.ignoresSafeArea(edges: .bottom))
        .overlay(alignment: .top) {
            Rectangle().fill(Paper.hairline).frame(height: 1)
        }
    }

    // MARK: - Восстановление и Ссылки (Apple Guidelines)
    /// Армянские названия в одну строку не помещаются: тогда «Восстановить» встаёт отдельной строкой над ссылками
    private var legalLinks: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 16) {
                restoreButton
                linkDot
                termsLink
                linkDot
                privacyLink
            }
            VStack(spacing: 10) {
                restoreButton
                HStack(spacing: 16) {
                    termsLink
                    linkDot
                    privacyLink
                }
            }
        }
        .padding(.horizontal, 20)
        .padding(.top, 2)
        .padding(.bottom, 20)
    }

    private var restoreButton: some View {
        Button {
            triggerHaptic(.light)
            executeRestore()
        } label: {
            Text(restoreTitle)
                .font(PaperFont.font(size: 12, weight: .medium))
                .foregroundColor(Paper.inkSecondary)
        }
    }

    private var linkDot: some View {
        Text("•")
            .foregroundColor(Paper.inkTertiary)
    }

    private var termsLink: some View {
        Link(termsTitle, destination: URL(string: "https://www.apple.com/legal/internet-services/itunes/dev/stdeula/")!)
            .font(PaperFont.font(size: 12, weight: .medium))
            .foregroundColor(Paper.inkSecondary)
    }

    private var privacyLink: some View {
        Link(privacyTitle, destination: URL(string: "https://samjan190799-cmyk.github.io/ArmenianBible/privacy.html")!)
            .font(PaperFont.font(size: 12, weight: .medium))
            .foregroundColor(Paper.inkSecondary)
    }

    private func featureRow(_ feature: Feature) -> some View {
        HStack(spacing: 14) {
            LuysIconNiche(symbol: feature.icon.replacingOccurrences(of: ".fill", with: ""), pigment: feature.pigment, width: 40)

            VStack(alignment: .leading, spacing: 2) {
                Text(feature.title)
                    .font(PaperFont.font(size: 16, weight: .semibold))
                    .foregroundColor(Paper.ink)

                Text(feature.subtitle)
                    .font(PaperFont.font(size: 13.5))
                    .foregroundColor(Paper.inkSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }

            Spacer()
        }
    }
    
    private func planCard(plan: SubscriptionPlan) -> some View {
        let isSelected = selectedPlan == plan
        
        return Button {
            triggerHaptic(.selection)
            Funnel.track("paywall_plan", ["plan": planCode(plan)])
            withAnimation(.spring(response: 0.3, dampingFraction: 0.72)) {
                selectedPlan = plan
            }
        } label: {
            HStack(spacing: 14) {
                ZStack {
                    Circle()
                        .stroke(isSelected ? Paper.gold : Paper.inkTertiary, lineWidth: 1.5)
                        .frame(width: 22, height: 22)
                    
                    if isSelected {
                        Circle()
                            .fill(Paper.gold)
                            .frame(width: 12, height: 12)
                            .transition(.scale.combined(with: .opacity))
                    }
                }
                
                // «Скидка 50% • 7 дней бесплатно» рядом с названием помещается не на каждом телефоне.
                // Тогда подпись встаёт строкой ниже, а где и там тесно (узкий экран, длинная цена),
                // делится на две строки по точке: сама она рвалась между «7» и «дней»
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: 8) { planLabels(plan) }
                    VStack(alignment: .leading, spacing: 5) { planLabels(plan) }
                    VStack(alignment: .leading, spacing: 5) { planLabels(plan, separator: "\n") }
                }
                
                Spacer(minLength: 0)
                
                VStack(alignment: .trailing, spacing: 2) {
                    Text(displayPrice(for: plan))
                        .font(PaperFont.font(size: 15, weight: .semibold).monospacedDigit())
                        .foregroundColor(isSelected ? Paper.gold : Paper.ink)
                    if let perMonth = perMonthText(for: plan) {
                        Text(perMonth)
                            .font(PaperFont.font(size: 11).monospacedDigit())
                            .foregroundColor(Paper.inkTertiary)
                    }
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 14)
            .scaleEffect(isSelected ? 1.02 : 1.0)
            .background(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .fill(isSelected ? Paper.gold.opacity(0.10) : Paper.sheet)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .stroke(isSelected ? Paper.gold : Paper.hairline, lineWidth: isSelected ? 1.5 : 1)
            )
            .winterDrift(cornerRadius: 16)
        }
        .buttonStyle(ScaleButtonStyle())
    }
    
    /// Название тарифа и подпись к нему: рядом или друг под другом, решает карточка
    @ViewBuilder
    private func planLabels(_ plan: SubscriptionPlan, separator: String = " • ") -> some View {
        Text(plan.localizedTitle(for: language))
            .font(PaperFont.font(size: 16, weight: .semibold))
            .foregroundColor(Paper.ink)

        if let badge = badgeText(for: plan, separator: separator) {
            Text(badge)
                .font(PaperFont.font(size: 10, weight: .semibold))
                .foregroundColor(Paper.gold)
                .padding(.horizontal, 8)
                .padding(.vertical, 3)
                .background(Paper.gold.opacity(0.18))
                .cornerRadius(8)
        }
    }

    /// «Экономия 17% · 7 дней бесплатно»: только то, что подтверждено настоящими ценами и правом на пробный период
    private func badgeText(for plan: SubscriptionPlan, separator: String) -> String? {
        if plan == .lifetime {
            return language.pick(hy: "Մեկ վճարում", ru: "Один раз", en: "Pay once")
        }
        guard plan == .yearly else { return nil }
        var parts: [String] = []
        if let percent = subscriptionManager.yearlySavingsPercent {
            parts.append(language.pick(hy: "Խնայեք \(percent)%", ru: "Скидка \(percent)%", en: "Save \(percent)%"))
        }
        if let days = product(for: .yearly).flatMap({ subscriptionManager.trialDays(for: $0) }) {
            parts.append(Self.freeDaysText(days, language: language))
        }
        return parts.isEmpty ? nil : parts.joined(separator: separator)
    }

    /// Цена годовой подписки в пересчёте на месяц: так её легче сравнить с месячной
    private func perMonthText(for plan: SubscriptionPlan) -> String? {
        guard plan == .yearly, let yearly = product(for: .yearly) else { return nil }
        let monthly = (yearly.price / 12).formatted(yearly.priceFormatStyle)
        return language.pick(hy: "≈ \(monthly) / ամիս", ru: "≈ \(monthly) / мес", en: "≈ \(monthly) / mo")
    }

    private func daysText(_ days: Int) -> String {
        Self.daysText(days, language: language)
    }

    /// «7 дней бесплатно»: на экране подписки, на карточке Luys Premium и в подсказке на Главной
    static func freeDaysText(_ days: Int, language: AppLanguage) -> String {
        let period = daysText(days, language: language)
        return language.pick(hy: "\(period) անվճար", ru: "\(period) бесплатно", en: "\(period) free")
    }

    /// «7 дней», «3 дня», «1 день». Нужно и новогоднему отсчёту на Главной (WinterSeason.swift)
    static func daysText(_ days: Int, language: AppLanguage) -> String {
        switch language {
        case .armenian:
            return "\(days) օր"
        case .english:
            return days == 1 ? "1 day" : "\(days) days"
        case .russian:
            let lastTwo = days % 100
            let last = days % 10
            let word: String
            if (11...14).contains(lastTwo) { word = "дней" }
            else if last == 1 { word = "день" }
            else if (2...4).contains(last) { word = "дня" }
            else { word = "дней" }
            return "\(days) \(word)"
        }
    }

    private func displayPrice(for plan: SubscriptionPlan) -> String {
        if let p = subscriptionManager.products.first(where: { $0.id == plan.rawValue }) {
            return p.displayPrice
        }
        return plan.fallbackPrice(for: language)
    }
    
    // MARK: - Логика покупок
    
    private func executePurchase() {
        isPurchasing = true
        hasTriedToBuy = true
        Funnel.track("purchase_started", ["plan": planCode(selectedPlan), "source": source])
        Task {
            let success = await subscriptionManager.purchase(plan: selectedPlan)
            isPurchasing = false
            let outcome = success ? "success" : (subscriptionManager.wasCancelled ? "cancelled" : (subscriptionManager.products.isEmpty ? "unavailable" : "failed"))
            Funnel.track("purchase_result", ["result": outcome, "plan": planCode(selectedPlan)])
            if success {
                triggerHaptic(.success)
                showSuccessAlert = true
            } else if subscriptionManager.wasCancelled {
                askWhatStopped()
            } else {
                triggerHaptic(.error)
                let fallbackError: String = {
                    switch language {
                    case .armenian: return "Բաժանորդագրության տվյալները հասանելի չեն App Store-ում: Խնդրում ենք ստուգել կապը և փորձել կրկին:"
                    case .russian: return "Не удалось связаться с App Store. Пожалуйста, проверьте подключение и повторите попытку."
                    case .english: return "Unable to connect to the App Store. Please check your connection and try again."
                    }
                }()
                errorMessage = subscriptionManager.purchaseErrorMessage ?? fallbackError
                showErrorAlert = true
            }
        }
    }
    
    /// Лист «Что помешало?» висит на своём фоне: на самом экране уже есть сообщение об успехе
    private var questionAnchor: some View {
        Color.clear.sheet(isPresented: $isAskingObstacle, onDismiss: { finishQuestion() }) {
            PurchaseHelpView(
                language: language,
                hasFreeDays: selectedTrialDays != nil,
                monthlyPrice: selectedPlan == .monthly ? nil : product(for: .monthly)?.displayPrice,
                onPickMonthly: { selectedPlan = .monthly },
                onRetry: { afterQuestion = .buyAgain }
            )
            .preferredColorScheme(bibleManager.appearanceMode.colorScheme)
            .presentationDetents([.height(580), .large])
            .presentationDragIndicator(.visible)
        }
    }

    /// Окно Apple закрыли без покупки. Почему, оно не говорит, поэтому спрашиваем самого человека
    private func askWhatStopped() {
        guard PurchaseQuestion.isDue() else { return }
        // Окно Apple ещё уезжает вниз
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) {
            isAskingObstacle = true
        }
    }

    /// Банк или семья могли подтвердить оплату уже после того, как окно Apple закрылось: подписка приходит сама
    /// (Transaction.updates). Обычную покупку и восстановление здесь не трогаем, о них экран говорит сам
    private func welcomeLatePurchase() {
        guard hasTriedToBuy, !isPurchasing, !showSuccessAlert, !showErrorAlert else { return }
        Funnel.track("purchase_result", ["result": "success", "plan": planCode(selectedPlan)])
        if isAskingObstacle {
            afterQuestion = .congratulate
            isAskingObstacle = false
        } else {
            showSuccessAlert = true
        }
    }

    private func finishQuestion() {
        let next = afterQuestion
        afterQuestion = nil
        switch next {
        case .some(.buyAgain): executePurchase()
        case .some(.congratulate): showSuccessAlert = true
        case .none: break
        }
    }

    private func executeRestore() {
        isPurchasing = true
        Task {
            let success = await subscriptionManager.restorePurchases()
            isPurchasing = false
            Funnel.track("restore_result", ["result": success ? "success" : "none"])
            if success {
                triggerHaptic(.success)
                showSuccessAlert = true
            } else {
                triggerHaptic(.warning)
                errorMessage = subscriptionManager.purchaseErrorMessage ?? language.pick(
                    hy: "Գնումներ չեն գտնվել",
                    ru: "Покупки не найдены",
                    en: "No purchases found"
                )
                showErrorAlert = true
            }
        }
    }
    
    private func triggerHaptic(_ type: UINotificationFeedbackGenerator.FeedbackType) {
        Haptics.notify(type)
    }
    
    private func triggerHaptic(_ style: UIImpactFeedbackGenerator.FeedbackStyle) {
        Haptics.impact(style)
    }
    
    private func triggerHaptic(_ type: SelectionHapticTag) {
        Haptics.selection()
    }
    
    private enum SelectionHapticTag {
        case selection
    }
    
    // MARK: - Локализация текстов
    
    /// Название подписки одно на всех языках
    private var headerTitle: String {
        "Luys Premium"
    }
    
    private var headerSubtitle: String {
        language.pick(
            hy: "Ձեռագիր և կոդեքս, Նարեկացին ֆոնում, սրբավայրերի քարտեզ և անսահմանափակ AI",
            ru: "Рукопись и кодекс, Нарекаци в фоне, карта святынь и безлимитный ИИ",
            en: "Manuscript & codex, Narekatsi in the background, the map of sanctuaries and unlimited AI"
        )
    }

    // MARK: - Что входит в Premium
    private struct Feature: Identifiable {
        let id: String
        let icon: String
        let color: Color
        let title: String
        let subtitle: String

        /// Краска ниши, когда преимущество стоит отдельной карточкой над тарифами
        var pigment: LuysPigment {
            switch id {
            case "candles": return .garnet
            case "map": return .moss
            case "ai", "mission": return .plum
            case "manuscript", "path": return .amber
            case "widgets": return .clay
            default: return .lapis
            }
        }
    }

    /// Список повторяет то, что на самом деле закрыто подпиской: добавляя платную функцию, добавляйте её и сюда
    private var features: [Feature] {
        // Про «без ключей» пишем, только когда сервер ИИ подключён (AIProxy.baseURL задан)
        let aiTail = AIProxy.isConfigured
            ? language.pick(hy: "։ Աշխատում է անմիջապես՝ առանց բանալիների", ru: ". Работает сразу, без ключей", en: ". Works right away, no keys needed")
            : ""
        // Память о человеке между беседами только по подписке (указания о том, как отвечать, бесплатны)
        let memoryTail = language.pick(
            hy: "։ Հիշողություն՝ օգնականը հիշում է նախորդ զրույցները և այն, ինչ խնդրել եք հիշել ձեր մասին",
            ru: ". Память: наставник помнит прошлые беседы и то, что вы просили запомнить о себе",
            en: ". Memory: the guide remembers earlier conversations and what you ask it to remember about you"
        )
        return [
            Feature(
                id: "manuscript",
                icon: "scroll.fill",
                color: Paper.gold,
                title: language.pick(hy: "«Ձեռագիր» և Մատենադարան", ru: "«Рукопись» и Матенадаран", en: "Manuscript & Matenadaran"),
                subtitle: language.pick(
                    hy: "Բոլոր գրիչները և էջի հիմքերը, հատորները PDF-ով՝ տպելու կամ նվիրելու համար",
                    ru: "Все перья и основы листа, тома кодекса в PDF для печати и подарка",
                    en: "Every pen and page surface, codex volumes as PDF to print or give"
                )
            ),
            Feature(
                id: "candles",
                icon: "flame.fill",
                color: Paper.cinnabar,
                title: language.pick(hy: "Անսահմանափակ աղոթքի մոմեր", ru: "Молитвенные свечи без ограничений", en: "Unlimited Prayer Candles"),
                subtitle: language.pick(
                    hy: "Վառեք մոմեր 24 ժամով՝ նաև Dynamic Island-ում և կողպէկրանին",
                    ru: "Сколько угодно свечей на 24 часа, в том числе в Dynamic Island и на экране блокировки",
                    en: "Light as many 24-hour candles as you wish, including in the Dynamic Island and on the Lock Screen"
                )
            ),
            Feature(
                id: "narek",
                icon: "headphones",
                color: Paper.lapis,
                // Сами 95 глав открыты всем: подпиской закрыто только прослушивание в фоне и при выключенном экране
                title: language.pick(hy: "Նարեկացին՝ անջատված էկրանով", ru: "Нарекаци с выключенным экраном", en: "Narekatsi with the screen off"),
                subtitle: language.pick(
                    hy: "Սոս Սարգսյանի և Օլեգ Մոլենկոյի ձայնագրությունները հնչում են ֆոնում և անջատված էկրանով: «Նարեկը մխիթարում է»՝ առանց օրական սահմանի",
                    ru: "Записи Соса Саргсяна и о. Моленко играют в фоне и при выключенном экране. «Нарек утешает» без дневного лимита",
                    en: "Sos Sargsyan & Oleg Molenko keep playing in the background and with the screen off. “Narek Consoles” without a daily limit"
                )
            ),
            Feature(
                id: "map",
                icon: "map.fill",
                color: Paper.moss,
                title: language.pick(hy: "Սրբավայրերի քարտեզ", ru: "Карта святынь Армении", en: "Map of Sanctuaries"),
                subtitle: language.pick(
                    hy: "Բոլոր 16 վանքերն ու եկեղեցիները՝ պատմությամբ, տեղի համարով և հեռավորությամբ",
                    ru: "Все 16 монастырей и храмов: история, стих места и расстояние до вас",
                    en: "All 16 monasteries and churches: history, the place's verse and the distance to you"
                )
            ),
            Feature(
                id: "ai",
                icon: "sparkles",
                color: Paper.plum,
                // ИИ-викторина только по подписке (классическая офлайн-викторина и игра с друзьями бесплатны)
                title: language.pick(hy: "AI վիկտորինա և անսահմանափակ օգնական", ru: "ИИ-викторина и безлимитный наставник", en: "AI quiz & unlimited guide"),
                subtitle: language.pick(
                    hy: "AI վիկտորինայի նոր հարցեր առանց կրկնությունների, մեկնաբանություններ Եկեղեցու Հայրերի ավանդությամբ",
                    ru: "Новые ИИ-вопросы викторины без повторов, толкования в традиции Святых Отцов ААЦ",
                    en: "New AI quiz questions without repeats, explanations in the Armenian Church tradition"
                ) + memoryTail + aiTail
            ),
            Feature(
                id: "path",
                icon: "sunrise.fill",
                color: Paper.gold,
                // Первый день пути бесплатный, дни со второго по седьмой пишутся и открываются подпиской (PersonalPathView.swift)
                title: language.pick(hy: "Յոթօրյա անձնական ճանապարհ", ru: "Личный путь на семь дней", en: "Seven-day Personal Path"),
                subtitle: language.pick(
                    hy: "ԱԲ-ն կազմում է ընթերցանության ճանապարհ ձեր իրավիճակի համար. ամեն օրվա համար հատված, խորհրդածություն և հարց, առավոտյան հիշեցումով։ Առաջին օրն անվճար է",
                    ru: "ИИ составляет путь чтения под вашу ситуацию: отрывок, мысль и вопрос на каждый день, с утренним напоминанием. Первый день бесплатно",
                    en: "AI writes a reading path for your situation: a passage, a reflection and a question for each day, with a morning reminder. The first day is free"
                )
            ),
            Feature(
                id: "widgets",
                icon: "paintpalette.fill",
                color: Paper.gold,
                // С версии 4.2 постеров виджетов нет (остались виды «Кадр» и «Святилище»), а обои стали фотографиями:
                // подпиской закрыты темы стихов для виджетов и экрана блокировки и три темы фото-обоев
                title: language.pick(hy: "Վիջեթներ և պաստառներ PRO", ru: "Виджеты и обои PRO", en: "Widgets & wallpapers PRO"),
                subtitle: language.pick(
                    hy: "Համարների թեմաներ վիջեթների և կողպէկրանի համար՝ Սաղմոսներ, Իմաստություն, Նարեկացի, «Սեր և Խաղաղություն», «Հավատք և Քաջություն»: «Խաչքար», «Բեթղեհեմ» և «Ծիրանի» լուսանկարներով պաստառներ",
                    ru: "Темы стихов для виджетов и экрана блокировки: Псалмы, Притчи, Нарекаци, «Любовь и Мир», «Вера и Мужество». Фото-обои «Хачкар», «Вифлеем» и «Пурпур»",
                    en: "Verse themes for widgets and the Lock Screen: Psalms, Proverbs, Narekatsi, Love & Peace, Faith & Courage. “Khachkar”, “Bethlehem” and “Royal” photo wallpapers"
                )
            ),
            Feature(
                id: "icons",
                icon: "app.dashed",
                color: Paper.gold,
                title: language.pick(hy: "Հավելվածի բացառիկ պատկերակներ", ru: "Эксклюзивные иконки приложения", en: "Exclusive App Icons"),
                subtitle: language.pick(
                    hy: "Ոսկեգույն Փայլ, Արքայական Ինդիգո, Արքայական Նուռ, Սրբազան Զմրուխտ, Ձեռագիր և Մատյան",
                    ru: "Золотое сияние, Королевский Индиго, Королевский Гранат, Священный Изумруд, Рукопись и Кодекс",
                    en: "Golden Glow, Royal Indigo, Royal Pomegranate, Sacred Emerald, Manuscript & Codex"
                )
            ),
            Feature(
                id: "mission",
                icon: "heart.fill",
                color: Paper.plum,
                title: language.pick(hy: "Աջակցություն հավելվածին", ru: "Поддержка Христианской Миссии", en: "Support the Mission"),
                subtitle: language.pick(
                    hy: "Նպաստեք հայկական հոգևոր ժառանգության տարածմանը",
                    ru: "Вклад в развитие армянского духовного наследия",
                    en: "Help spread the Armenian Christian heritage"
                )
            )
        ]
    }

    private var ctaButtonTitle: String {
        if selectedPlan == .lifetime {
            return language.pick(hy: "Գնել ընդմիշտ", ru: "Купить навсегда", en: "Buy lifetime access")
        }
        if let days = selectedTrialDays {
            return language.pick(
                hy: "Փորձել \(daysText(days)) անվճար",
                ru: "Попробовать \(daysText(days)) бесплатно",
                en: "Try \(daysText(days)) free"
            )
        }
        switch language {
        case .armenian: return "Շարունակել"
        case .russian: return "Продолжить"
        case .english: return "Continue"
        }
    }

    /// Под кнопкой: сколько и когда будет списано, и что отмена в любой момент возможна
    private var trialDisclaimer: String {
        let cancel = language.pick(
            hy: "Կարող եք չեղարկել ցանկացած պահի App Store-ի կարգավորումներում:",
            ru: "Отмена в любой момент в настройках учётной записи Apple ID.",
            en: "Cancel anytime in your Apple ID Subscription Settings."
        )
        guard let selected = product(for: selectedPlan) else { return cancel }
        // Пожизненная покупка: платёж один раз, ни продления, ни отмены не бывает
        if selectedPlan == .lifetime {
            return language.pick(
                hy: "\(selected.displayPrice)՝ մեկանգամյա վճարում, առանց բաժանորդագրության և ավտոմատ երկարաձգման:",
                ru: "\(selected.displayPrice) один раз, без подписки и автопродления.",
                en: "\(selected.displayPrice) one-time payment. No subscription, no renewals."
            )
        }
        let period = selectedPlan == .yearly
            ? language.pick(hy: "տարեկան", ru: "в год", en: "per year")
            : language.pick(hy: "ամսական", ru: "в месяц", en: "per month")
        let price = "\(selected.displayPrice) \(period)"
        if let days = selectedTrialDays {
            let lead = language.pick(
                hy: "\(daysText(days)) անվճար, ապա \(price):",
                ru: "\(daysText(days)) бесплатно, затем \(price).",
                en: "\(daysText(days)) free, then \(price)."
            )
            return lead + " " + cancel
        }
        return price + " · " + cancel
    }
    
    private var restoreTitle: String {
        switch language {
        case .armenian: return "Վերականգնել գնումները"
        case .russian: return "Восстановить"
        case .english: return "Restore Purchases"
        }
    }
    
    private var termsTitle: String {
        switch language {
        case .armenian: return "Պայմաններ"
        case .russian: return "Условия"
        case .english: return "Terms"
        }
    }
    
    private var privacyTitle: String {
        switch language {
        case .armenian: return "Գաղտնիություն"
        case .russian: return "Конфиденциальность"
        case .english: return "Privacy"
        }
    }
    
    private var successMessage: String {
        switch language {
        case .armenian: return "Դուք հաջողությամբ ակտիվացրել եք Luys Premium-ը: Շնորհակալություն աջակցության համար!"
        case .russian: return "Вы успешно активировали Luys Premium! Благодарим за вашу поддержку!"
        case .english: return "You have successfully activated Luys Premium! Thank you for your support!"
        }
    }
}
