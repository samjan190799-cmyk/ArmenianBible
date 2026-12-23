import SwiftUI

// MARK: - Знакомство при первом запуске
/// Решает, показывать ли знакомство. Флаг ставит BibleManager при самом первом запуске (когда язык ещё не записан),
/// поэтому у тех, кто уже пользуется приложением, знакомства не будет.
enum OnboardingState {
    static let pendingKey = "onboarding_pending_v1"
    /// Знакомство пройдено до конца, и ContentView ещё не предлагал после него бесплатную неделю
    private static let trialOfferKey = "onboarding_trial_offer_pending_v1"

    static var shouldShow: Bool {
        guard UserDefaults.standard.bool(forKey: pendingKey) else { return false }
        #if DEBUG || targetEnvironment(simulator)
        // Снимки экрана в CI запускают приложение на чистом симуляторе: знакомство им не нужно (если не попросить -show_onboarding)
        if !ProcessInfo.processInfo.arguments.contains("-show_onboarding") { return false }
        #endif
        return true
    }

    /// Тому, кто нажал «Пропустить», подписку не предлагаем: он хочет сразу в приложение
    static func finish(skipped: Bool) {
        UserDefaults.standard.set(false, forKey: pendingKey)
        UserDefaults.standard.set(!skipped, forKey: trialOfferKey)
    }

    /// true один раз: сразу после знакомства, пройденного до конца
    static func takeTrialOffer() -> Bool {
        guard UserDefaults.standard.bool(forKey: trialOfferKey) else { return false }
        UserDefaults.standard.set(false, forKey: trialOfferKey)
        return true
    }
}

// MARK: - Три коротких экрана: язык, виджет, утренний стих
struct OnboardingView: View {
    @ObservedObject private var manager = BibleManager.shared
    @Environment(\.dismiss) private var dismiss

    @State private var page = 0
    @State private var notificationsRequested = false

    private let lastPage = 2

    private var language: AppLanguage { manager.appLanguage }

    var body: some View {
        ZStack {
            PaperBackground()

            VStack(spacing: 0) {
                HStack {
                    Spacer()
                    Button {
                        finish(skipped: true)
                    } label: {
                        Text(language.pick(hy: "Բաց թողնել", ru: "Пропустить", en: "Skip"))
                            .font(PaperFont.font(size: 16, weight: .medium))
                            .foregroundColor(Paper.inkSecondary)
                            .padding(.horizontal, 20)
                            .frame(minHeight: 48)
                            .contentShape(Rectangle())
                    }
                    .opacity(page < lastPage ? 1 : 0)
                    .disabled(page >= lastPage)
                }

                TabView(selection: $page) {
                    languagePage.tag(0)
                    widgetPage.tag(1)
                    versePage.tag(2)
                }
                .tabViewStyle(.page(indexDisplayMode: .never))

                HStack(spacing: 8) {
                    ForEach(0...lastPage, id: \.self) { index in
                        Capsule()
                            .fill(index == page ? Paper.goldFill : Paper.inkTertiary.opacity(0.4))
                            .frame(width: index == page ? 22 : 7, height: 7)
                    }
                }
                .padding(.bottom, 18)
                .animation(PaperMotion.animation(PaperMotion.swap), value: page)
                .accessibilityHidden(true)

                Button(primaryTitle) {
                    advance()
                }
                .buttonStyle(LuysButtonStyle())
                .padding(.horizontal, 24)
                .padding(.bottom, 20)
            }
            .frame(maxWidth: 560)
        }
        .onAppear { Funnel.track("feature_used", ["feature": "onboarding_shown"]) }
    }

    /// Страница стоит посередине, а на маленьком экране листается
    private func pageLayout<Niche: View, Content: View>(
        title: String,
        text: String,
        @ViewBuilder niche: @escaping () -> Niche,
        @ViewBuilder content: @escaping () -> Content
    ) -> some View {
        GeometryReader { geo in
            ScrollView(showsIndicators: false) {
                VStack(spacing: 26) {
                    VStack(spacing: 18) {
                        niche()
                        VStack(spacing: 10) {
                            Text(title)
                                .font(PaperFont.font(size: 28, weight: .semibold))
                                .foregroundColor(Paper.ink)
                                .accessibilityAddTraits(.isHeader)
                            Text(text)
                                .font(PaperFont.font(size: 16))
                                .foregroundColor(Paper.inkSecondary)
                                .lineSpacing(AIChatText.spacing(16, line: 1.42, language: language))
                        }
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.horizontal, 6)
                    }
                    content()
                }
                .padding(.horizontal, 24)
                .padding(.vertical, 12)
                .frame(maxWidth: .infinity, minHeight: geo.size.height)
            }
        }
    }

    // MARK: Страница 1: язык
    private var languagePage: some View {
        pageLayout(
            title: language.pick(hy: "Ընտրեք լեզուն", ru: "Выберите язык", en: "Choose your language"),
            text: language.pick(
                hy: "Աստվածաշունչը, Նարեկացին և օգնականը կխոսեն ձեր լեզվով: Լեզուն կարելի է փոխել Կարգավորումներում:",
                ru: "Библия, Нарекаци и помощник будут на вашем языке. Язык можно сменить в «Настройках».",
                en: "The Bible, Narekatsi and the guide will speak your language. You can change it later in Settings."
            )
        ) {
            LuysIconNiche(symbol: "cross", pigment: .lapis, width: 112)
        } content: {
            LuysGroup(language: language) {
                ForEach(AppLanguage.allCases) { option in
                    LuysChoiceRow(title: option.displayName, isSelected: option == language) {
                        manager.setAppLanguage(option)
                    }
                    if option != AppLanguage.allCases.last {
                        LuysDivider(inset: 16)
                    }
                }
            }
        }
    }

    // MARK: Страница 2: виджет
    private var widgetPage: some View {
        pageLayout(
            title: language.pick(hy: "Խոսքը՝ ձեր էկրանին", ru: "Слово на вашем экране", en: "Scripture on your screen"),
            text: language.pick(
                hy: "Վիջեթը ամեն օր նոր համար է ցույց տալիս գլխավոր էկրանին և կողպէկրանին:",
                ru: "Виджет каждый день показывает новый стих на главном экране и на экране блокировки.",
                en: "A widget shows a new verse every day on your Home Screen and Lock Screen."
            )
        ) {
            LuysIconNiche(symbol: "rectangle.3.group", pigment: .moss, width: 112)
        } content: {
            VStack(spacing: 16) {
                LuysGroup(language: language) {
                    stepRow(1, language.pick(
                        hy: "Երկար սեղմեք գլխավոր էկրանի դատարկ տեղին",
                        ru: "Нажмите и удерживайте пустое место на экране «Домой»",
                        en: "Touch and hold an empty spot on the Home Screen"))
                    LuysDivider(inset: 65)
                    stepRow(2, language.pick(
                        hy: "Սեղմեք «+» վերևի անկյունում",
                        ru: "Нажмите «+» в верхнем углу",
                        en: "Tap “+” in the top corner"))
                    LuysDivider(inset: 65)
                    stepRow(3, language.pick(
                        hy: "Գտեք Luys-ը և ընտրեք չափը",
                        ru: "Найдите Luys и выберите размер",
                        en: "Find Luys and pick a size"))
                }

                Text(language.pick(
                    hy: "Կողպէկրանի համար՝ երկար սեղմեք կողպէկրանին → Հարմարեցնել",
                    ru: "Для экрана блокировки: удерживайте его → «Настроить»",
                    en: "For the Lock Screen: touch and hold it → Customize"))
                    .font(PaperFont.font(size: 13.5))
                    .foregroundColor(Paper.inkSecondary)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private func stepRow(_ number: Int, _ text: String) -> some View {
        HStack(spacing: 13) {
            LuysNiche(pigment: .moss, width: 36) {
                Text("\(number)")
                    .font(PaperFont.font(size: 15, weight: .semibold))
            }
            Text(text)
                .font(PaperFont.font(size: 16))
                .foregroundColor(Paper.ink)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
        .frame(minHeight: 60)
        .accessibilityElement(children: .combine)
    }

    // MARK: Страница 3: утренний стих
    private var versePage: some View {
        pageLayout(
            title: language.pick(hy: "Առավոտյան համար", ru: "Утренний стих", en: "A morning verse"),
            text: language.pick(
                hy: "Ամեն առավոտ ժամը 8:00-ին մեկ համար՝ օրը սկսելու համար: Ժամը կարելի է փոխել Կարգավորումներում:",
                ru: "Один стих каждое утро в 8:00, чтобы начать день. Время можно поменять в «Настройках».",
                en: "One verse every morning at 8:00 to start the day. You can change the time in Settings."
            )
        ) {
            LuysIconNiche(symbol: "sunrise", pigment: .amber, width: 112)
        } content: {
            if notificationsRequested {
                HStack(spacing: 8) {
                    Image(systemName: "checkmark")
                        .font(.system(size: 15, weight: .semibold))
                    Text(language.pick(hy: "Պատրաստ է", ru: "Готово", en: "All set"))
                        .font(PaperFont.font(size: 16.5, weight: .semibold))
                }
                .foregroundColor(Paper.gold)
                .frame(minHeight: 52)
            } else {
                Button {
                    enableMorningVerse()
                } label: {
                    LuysButtonLabel(
                        title: language.pick(hy: "Միացնել առավոտյան համարը", ru: "Включить утренний стих", en: "Turn on the morning verse"),
                        symbol: "bell"
                    )
                }
                .buttonStyle(LuysButtonStyle(kind: .secondary))
            }
        }
    }

    // MARK: Действия
    private var primaryTitle: String {
        if page < lastPage {
            return language.pick(hy: "Շարունակել", ru: "Дальше", en: "Next")
        }
        return language.pick(hy: "Սկսել", ru: "Начать", en: "Get started")
    }

    private func advance() {
        Haptics.impact(.light)
        if page < lastPage {
            withAnimation(PaperMotion.animation(PaperMotion.swap)) { page += 1 }
        } else {
            finish(skipped: false)
        }
    }

    private func enableMorningVerse() {
        Haptics.impact(.light)
        manager.enableMorningVerseAtEight()
        notificationsRequested = true
        Funnel.track("feature_used", ["feature": "onboarding_notify"])
    }

    private func finish(skipped: Bool) {
        OnboardingState.finish(skipped: skipped)
        Funnel.track("feature_used", ["feature": skipped ? "onboarding_skipped" : "onboarding_done"])
        dismiss()
    }
}
