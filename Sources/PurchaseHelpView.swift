import StoreKit
import SwiftUI
import UIKit

// MARK: - Вопрос после отменённой покупки

/// Apple сообщает приложению только «отменено», без причины. Причину знает сам человек, поэтому спрашиваем его:
/// одним касанием и не чаще раза в месяц
enum PurchaseQuestion {
    private static let askedKey = "purchase_question_asked_at_v1"
    private static let pause: TimeInterval = 30 * 86_400

    static func isDue(at now: Date = Date()) -> Bool {
        // Тестировщику вопрос нужен после каждой отмены
        if SubscriptionManager.devToolsAvailable { return true }
        guard let asked = UserDefaults.standard.object(forKey: askedKey) as? Date else { return true }
        // Отметка из будущего: часы на телефоне переводили. Отключить вопрос навсегда она не должна
        return asked > now || now.timeIntervalSince(asked) >= pause
    }

    static func markAsked(at now: Date = Date()) {
        UserDefaults.standard.set(now, forKey: askedKey)
    }

    /// Слова «buy_why_…» и «buy_help_…» собраны в таблицу «Что помешало купить» на странице статистики
    /// (cloudflare/ai-proxy/src/dashboard.js)
    static func track(_ word: String) {
        Funnel.track("feature_used", ["feature": "buy_" + word])
    }
}

/// Что могло помешать. `rawValue` уходит в статистику
enum PurchaseObstacle: String, CaseIterable, Identifiable {
    case card, price, look, broke

    var id: String { rawValue }

    var symbol: String {
        switch self {
        case .card: return "creditcard"
        case .price: return "tag"
        case .look: return "eye"
        case .broke: return "arrow.clockwise"
        }
    }

    var pigment: LuysPigment {
        switch self {
        case .card: return .lapis
        case .price: return .amber
        case .look: return .moss
        case .broke: return .garnet
        }
    }

    func title(_ language: AppLanguage) -> String {
        switch self {
        case .card:
            return language.pick(hy: "Վճարման քարտ չունեմ", ru: "Нет карты для оплаты", en: "No payment card")
        case .price:
            return language.pick(hy: "Թանկ է", ru: "Дорого", en: "Too expensive")
        case .look:
            return language.pick(hy: "Պարզապես նայում եմ", ru: "Просто смотрю", en: "Just looking")
        case .broke:
            return language.pick(hy: "Չստացվեց վճարել", ru: "Не получилось оплатить", en: "The payment didn't work")
        }
    }
}

// MARK: - Лист «Что помешало?»

/// Сначала четыре ответа, после ответа помощь: как добавить карту, месяц вместо года, повтор и связь с автором.
/// Кто просто смотрел, того больше не держим
struct PurchaseHelpView: View {
    let language: AppLanguage
    /// App Store даёт этому человеку бесплатные дни
    let hasFreeDays: Bool
    /// Цена месяца из App Store. nil: она не загрузилась или месяц и покупали
    let monthlyPrice: String?
    let onPickMonthly: () -> Void
    let onRetry: () -> Void

    @Environment(\.dismiss) private var dismiss
    /// Чью помощь показываем. nil: сам вопрос
    @State private var answer: PurchaseObstacle? = nil
    @State private var hasAnswered = false
    /// Российский App Store: с 1 апреля 2026 года Apple берёт там деньги только с баланса Аккаунта Apple
    /// (support.apple.com/126891), поэтому совет добавить карту не поможет
    @State private var isRussianStore = false

    /// Способы оплаты Аккаунта Apple: эта ссылка стоит в статье Apple о добавлении карты (support.apple.com/118429)
    private static let paymentPage = URL(string: "https://apps.apple.com/account/billing")

    var body: some View {
        VStack(spacing: 0) {
            LuysSheetBar(title: "Luys Premium", isBack: answer != nil, language: language) {
                if answer == nil {
                    dismiss()
                } else {
                    show(nil)
                }
            }
            ScrollView {
                page
                    .padding(.horizontal, 20)
                    .padding(.top, 6)
                    .padding(.bottom, 30)
                    .frame(maxWidth: 560)
                    .frame(maxWidth: .infinity)
            }
        }
        .background(PaperBackground())
        .onAppear {
            PurchaseQuestion.markAsked()
            PurchaseQuestion.track("why_shown")
        }
        .onDisappear {
            if !hasAnswered { PurchaseQuestion.track("why_closed") }
        }
        .task {
            isRussianStore = await Storefront.current?.countryCode == "RUS"
        }
    }

    @ViewBuilder
    private var page: some View {
        switch answer {
        case .some(.card):
            if isRussianStore { russianHelp(.card) } else { cardHelp }
        case .some(.broke):
            if isRussianStore { russianHelp(.broke) } else { retryHelp }
        case .some(.price): priceHelp
        case .some(.look), .none: question
        }
    }

    // MARK: Вопрос

    private var question: some View {
        VStack(spacing: 20) {
            LuysScreenTitle(
                title: language.pick(hy: "Ի՞նչը խանգարեց", ru: "Что помешало?", en: "What got in the way?"),
                subtitle: language.pick(
                    hy: "Մեկ հպումը բավական է՝ կօգնենք կամ կուղղենք։ Պատասխանն անանուն է։",
                    ru: "Достаточно одного касания: поможем или исправим. Ответ анонимный.",
                    en: "One tap is enough: we will help or fix it. Your answer is anonymous."
                ),
                language: language
            )
            LuysGroup(language: language) {
                ForEach(PurchaseObstacle.allCases) { obstacle in
                    Button {
                        choose(obstacle)
                    } label: {
                        LuysRow(title: obstacle.title(language)) {
                            LuysIconNiche(symbol: obstacle.symbol, pigment: obstacle.pigment)
                        }
                    }
                    .buttonStyle(PaperRowButtonStyle())
                    if obstacle != PurchaseObstacle.allCases.last {
                        LuysDivider(inset: 67)
                    }
                }
            }
        }
    }

    private func choose(_ obstacle: PurchaseObstacle) {
        Haptics.selection()
        hasAnswered = true
        PurchaseQuestion.track("why_" + obstacle.rawValue)
        // Помочь нечем: человек просто смотрел или месяц ему и показался дорогим
        if obstacle == .look || (obstacle == .price && monthlyPrice == nil) {
            dismiss()
        } else {
            show(obstacle)
        }
    }

    private func show(_ next: PurchaseObstacle?) {
        withAnimation(PaperMotion.animation(PaperMotion.swap)) { answer = next }
    }

    // MARK: Помощь

    private func help<Buttons: View>(
        _ obstacle: PurchaseObstacle,
        title: String,
        text: String,
        @ViewBuilder buttons: () -> Buttons
    ) -> some View {
        VStack(spacing: 20) {
            LuysIconNiche(symbol: obstacle.symbol, pigment: obstacle.pigment, width: 68)
            LuysScreenTitle(title: title, subtitle: text, language: language)
            VStack(spacing: 12) {
                buttons()
            }
        }
    }

    private var cardHelp: some View {
        help(
            .card,
            title: language.pick(hy: "Ինչպես ավելացնել քարտը", ru: "Как добавить карту", en: "How to add a card"),
            text: cardText
        ) {
            Button(language.pick(hy: "Ավելացնել քարտ", ru: "Добавить карту", en: "Add a card")) {
                Haptics.impact(.light)
                PurchaseQuestion.track("help_card")
                if let url = Self.paymentPage { UIApplication.shared.open(url) }
            }
            .buttonStyle(LuysButtonStyle())
            retryButton(kind: .secondary)
        }
    }

    private var cardText: String {
        let need = hasFreeDays
            ? language.pick(
                hy: "Վճարումն ընդունում է Apple-ը, և քարտը պետք է նույնիսկ անվճար օրերի համար։ Գումարը կգանձվի միայն դրանցից հետո, իսկ չեղարկել կարող եք ավելի շուտ։",
                ru: "Оплату принимает Apple, и карта нужна даже для бесплатных дней. Деньги спишутся только после них, а отменить можно раньше.",
                en: "Apple takes the payment and needs a card even for the free days. You are charged only after they end, and you can cancel before that."
            )
            : language.pick(
                hy: "Վճարումն ընդունում է Apple-ը, և դրա համար բանկային քարտ է պետք։",
                ru: "Оплату принимает Apple, и для неё нужна банковская карта.",
                en: "Apple takes the payment and needs a bank card for it."
            )
        let step = language.pick(
            hy: "Կոճակը կբացի Apple-ի վճարման էջը։ Ավելացրեք քարտը և վերադարձեք այստեղ։",
            ru: "Кнопка откроет страницу оплаты Apple. Добавьте карту и вернитесь сюда.",
            en: "The button opens Apple's payment page. Add a card, then come back here."
        )
        return need + "\n\n" + step
    }

    private func russianHelp(_ obstacle: PurchaseObstacle) -> some View {
        help(
            obstacle,
            title: language.pick(hy: "Վճարումը Ռուսաստանում", ru: "Оплата в России", en: "Paying in Russia"),
            text: language.pick(
                hy: "Ռուսաստանի App Store-ում Apple-ը քարտեր չի ընդունում. վճարել կարելի է միայն Apple-ի հաշվի մնացորդից։",
                ru: "В российском App Store Apple не принимает карты: оплатить можно только с баланса Аккаунта Apple.",
                en: "In the Russian App Store Apple doesn't accept cards: you can only pay from your Apple Account balance."
            )
        ) {
            retryButton(kind: .primary)
        }
    }

    private var priceHelp: some View {
        let price = monthlyPrice ?? ""
        return help(
            .price,
            title: language.pick(hy: "Կարող եք սկսել մեկ ամսից", ru: "Можно начать с месяца", en: "Start with one month"),
            text: language.pick(
                hy: "Մեկ ամիսն արժե \(price)։ Չեղարկել կարող եք ցանկացած պահի։",
                ru: "Месяц стоит \(price). Отменить можно в любой момент.",
                en: "One month costs \(price). Cancel anytime."
            )
        ) {
            Button(language.pick(hy: "Ընտրել մեկ ամիսը", ru: "Выбрать месяц", en: "Choose one month")) {
                Haptics.impact(.light)
                PurchaseQuestion.track("help_month")
                onPickMonthly()
                dismiss()
            }
            .buttonStyle(LuysButtonStyle())
        }
    }

    private var retryHelp: some View {
        help(
            .broke,
            title: language.pick(hy: "Փորձենք նորից", ru: "Попробуем ещё раз", en: "Let's try again"),
            text: language.pick(
                hy: "Եթե վճարման պատուհանն ինքն իրեն փակվեց, կրկնեք։ Եթե նորից չստացվի, գրեք հեղինակին։",
                ru: "Если окно оплаты закрылось само, повторите. Если снова не получится, напишите автору.",
                en: "If the payment window closed by itself, try again. If it still fails, write to the author."
            )
        ) {
            retryButton(kind: .primary)
            AuthorContactButtons(onOpen: { PurchaseQuestion.track("help_author") })
                .padding(.top, 6)
        }
    }

    private func retryButton(kind: LuysButtonStyle.Kind) -> some View {
        Button(language.pick(hy: "Կրկնել", ru: "Повторить", en: "Try again")) {
            Haptics.impact(.light)
            PurchaseQuestion.track("help_retry")
            onRetry()
            dismiss()
        }
        .buttonStyle(LuysButtonStyle(kind: kind))
    }
}
