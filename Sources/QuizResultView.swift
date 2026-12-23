import SwiftUI

// MARK: - Экран Результатов Викторины
struct QuizResultView: View {
    let score: Int
    let total: Int
    let newlyUnlockedBadges: [AchievementBadge]
    let language: AppLanguage
    let onOpenAchievements: () -> Void
    let onRestart: () -> Void
    /// Предложение Premium (ИИ-вопросы): показывается только тем, у кого подписки нет
    var showsPremiumOffer: Bool = false
    /// Просьба об отзыве в App Store: вызывающий решает, когда она уместна (хороший результат, ещё не оценили)
    var showsReviewAsk: Bool = false
    var onOpenPremium: () -> Void = {}

    @State private var reviewAsked = false

    private var share: Double { Double(score) / Double(max(1, total)) }

    private var resultTitle: String {
        if share >= 0.9 {
            return "quiz_result_expert".localized(for: language)
        } else if share >= 0.6 {
            return "quiz_result_good".localized(for: language)
        } else {
            return "quiz_result_try_again".localized(for: language)
        }
    }

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(spacing: 26) {
                VStack(spacing: 18) {
                    QuizScoreNiche(score: score, total: total)
                    LuysScreenTitle(
                        title: resultTitle,
                        subtitle: "quiz_result_subtitle".localized(for: language),
                        language: language
                    )
                }

                if !newlyUnlockedBadges.isEmpty {
                    newAwards
                }

                VStack(spacing: 12) {
                    Button("quiz_button_play_again".localized(for: language)) {
                        Haptics.impact(.soft)
                        onRestart()
                    }
                    .buttonStyle(LuysButtonStyle())

                    ShareLink(item: String(format: "quiz_share_text".localized(for: language), score, total)) {
                        LuysButtonLabel(title: "quiz_share_result".localized(for: language), symbol: "square.and.arrow.up")
                    }
                    .buttonStyle(LuysButtonStyle(kind: .secondary))
                }

                LuysGroup(language: language) {
                    awardsRow
                    if showsPremiumOffer {
                        LuysDivider(inset: 67)
                        premiumOfferRow
                    }
                    if showsReviewAsk {
                        LuysDivider(inset: 67)
                        reviewAskRow
                    }
                }
            }
            .padding(.horizontal, 20)
            .padding(.bottom, 28)
        }
        .overlay {
            if share >= 0.8 {
                QuizConfettiView()
                    .allowsHitTesting(false)
            }
        }
    }

    // MARK: - Новые награды
    private var newAwards: some View {
        LuysGroup(title: "new_badge_unlocked".localized(for: language), language: language) {
            ForEach(newlyUnlockedBadges) { badge in
                LuysRow(title: badge.title(for: language), caption: badge.description(for: language), titleSize: 16) {
                    LuysIconNiche(symbol: badge.symbol, pigment: badge.pigment, width: 44)
                } trailing: {
                    EmptyView()
                }
                if badge.id != newlyUnlockedBadges.last?.id {
                    LuysDivider(inset: 73)
                }
            }
        }
    }

    private var awardsRow: some View {
        Button {
            Haptics.impact(.light)
            onOpenAchievements()
        } label: {
            LuysRow(title: "view_all_badges".localized(for: language), titleSize: 16) {
                LuysIconNiche(symbol: "trophy", pigment: .amber)
            }
        }
        .buttonStyle(PaperRowButtonStyle())
    }

    // MARK: - Предложение Premium
    /// Человек только что доиграл; в классической базе вопросы ограничены, а ИИ составляет новые без повторов
    private var premiumOfferRow: some View {
        Button {
            Haptics.impact(.medium)
            Funnel.track("feature_used", ["feature": "quiz_offer_tapped"])
            onOpenPremium()
        } label: {
            LuysRow(
                title: language.pick(
                    hy: "Ցանկանո՞ւմ եք նոր հարցեր",
                    ru: "Хотите новые вопросы?",
                    en: "Want fresh questions?"
                ),
                caption: language.pick(
                    hy: "Premium-ով ԱԻ-ն կազմում է նոր հարցեր՝ առանց կրկնությունների",
                    ru: "С Premium ИИ составляет новые вопросы без повторов",
                    en: "With Premium, AI writes new questions with no repeats"
                ),
                titleSize: 16
            ) {
                LuysIconNiche(symbol: "sparkles", pigment: .plum)
            }
        }
        .buttonStyle(PaperRowButtonStyle())
        .onAppear { Funnel.track("feature_used", ["feature": "quiz_offer_shown"]) }
    }

    // MARK: - Просьба об отзыве
    /// Спокойная строка на экране итогов, без всплывающих окон: человек сам решает, нажимать ли
    @ViewBuilder
    private var reviewAskRow: some View {
        if reviewAsked {
            Text(language.pick(
                hy: "Շնորհակալություն աջակցության համար",
                ru: "Спасибо за поддержку!",
                en: "Thank you for your support!"
            ))
            .font(PaperFont.font(size: 14.5))
            .foregroundColor(Paper.inkSecondary)
            .frame(maxWidth: .infinity, minHeight: 60)
            .transition(.opacity)
        } else {
            Button {
                Haptics.impact(.medium)
                Funnel.track("feature_used", ["feature": "quiz_review_tapped"])
                ReviewManager.shared.openAppStoreReviewDirectly()
                withAnimation(PaperMotion.animation(PaperMotion.swap)) { reviewAsked = true }
            } label: {
                LuysRow(
                    title: language.pick(
                        hy: "Գնահատել Luys-ը App Store-ում",
                        ru: "Оценить Luys в App Store",
                        en: "Rate Luys on the App Store"
                    ),
                    caption: language.pick(
                        hy: "Ձեր կարծիքն օգնում է ուրիշներին գտնել Luys-ը",
                        ru: "Ваш отзыв помогает другим найти Luys",
                        en: "Your review helps others find Luys"
                    ),
                    titleSize: 16
                ) {
                    LuysIconNiche(symbol: "star", pigment: .lapis)
                }
            }
            .buttonStyle(PaperRowButtonStyle())
        }
    }
}

// MARK: - Счёт в арке
/// Сколько верных ответов из скольких: так заканчивается и викторина, и дуэль
struct QuizScoreNiche: View {
    let score: Int
    let total: Int
    var width: CGFloat = 124

    var body: some View {
        LuysNiche(pigment: .garnet, width: width) {
            VStack(spacing: 0) {
                Text("\(score)")
                    .font(PaperFont.font(size: width * 0.4, weight: .semibold).monospacedDigit())
                Text("/ \(total)")
                    .font(PaperFont.font(size: width * 0.15, weight: .medium).monospacedDigit())
                    .opacity(0.75)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("\(score) / \(total)"))
    }
}
