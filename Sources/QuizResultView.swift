import SwiftUI

// MARK: - Экран Результатов Викторины
struct QuizResultView: View {
    let score: Int
    let total: Int
    let bestScore: Int
    let newlyUnlockedBadges: [AchievementBadge]
    let language: AppLanguage
    let accentColor: Color
    let secondaryAccentColor: Color
    let cardBackgroundColor: Color
    let cardBorderColor: LinearGradient
    let primaryTextColor: Color
    let onOpenAchievements: () -> Void
    let onRestart: () -> Void
    /// Предложение Premium (ИИ-вопросы): показывается только тем, у кого подписки нет
    var showsPremiumOffer: Bool = false
    /// Просьба об отзыве в App Store: вызывающий решает, когда она уместна (хороший результат, ещё не оценили)
    var showsReviewAsk: Bool = false
    var onOpenPremium: () -> Void = {}

    @State private var reviewAsked = false

    private var resultTitle: String {
        let percentage = Double(score) / Double(total)
        if percentage >= 0.9 {
            return "quiz_result_expert".localized(for: language)
        } else if percentage >= 0.6 {
            return "quiz_result_good".localized(for: language)
        } else {
            return "quiz_result_try_again".localized(for: language)
        }
    }
    
    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(spacing: 20) {
                // Если разблокированы новые награды
                if !newlyUnlockedBadges.isEmpty {
                    VStack(spacing: 10) {
                        HStack(spacing: 8) {
                            Image(systemName: "sparkles")
                                .foregroundColor(Paper.gold)
                            Text("new_badge_unlocked".localized(for: language))
                                .font(PaperFont.font(size: 15, weight: .semibold))
                                .foregroundColor(Paper.gold)
                            Image(systemName: "sparkles")
                                .foregroundColor(Paper.gold)
                        }
                        
                        ForEach(newlyUnlockedBadges) { badge in
                            HStack(spacing: 12) {
                                Image(appSymbol: badge.icon, size: 20)
                                    .font(.system(size: 20, weight: .semibold))
                                    .foregroundColor(Paper.gold)
                                
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(badge.title(for: language))
                                        .font(PaperFont.font(size: 14, weight: .semibold))
                                        .foregroundColor(primaryTextColor)
                                    Text(badge.description(for: language))
                                        .font(PaperFont.font(size: 12))
                                        .foregroundColor(Paper.inkSecondary)
                                }
                                Spacer()
                            }
                            .padding(12)
                            .background(Paper.gold.opacity(0.12))
                            .cornerRadius(14)
                        }
                    }
                    .padding(16)
                    .background(
                        RoundedRectangle(cornerRadius: 20)
                            .fill(Paper.gold.opacity(0.1))
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 20)
                            .stroke(Paper.gold.opacity(0.3), lineWidth: 1.2)
                    )
                    .padding(.horizontal, 20)
                    .padding(.top, 10)
                }
                
                VStack(spacing: 14) {
                    ZStack {
                        Circle()
                            .fill(accentColor.opacity(0.15))
                            .frame(width: 80, height: 80)
                        
                        Image(systemName: score >= 6 ? "sparkles" : "book.closed")
                            .font(.system(size: 38))
                            .foregroundColor(accentColor)
                    }
                    
                    Text(resultTitle)
                        .font(PaperFont.font(size: 22, weight: .semibold))
                        .foregroundColor(primaryTextColor)
                    
                    Text("\(score) / \(total)")
                        .font(PaperFont.font(size: 36, weight: .semibold).monospacedDigit())
                        .foregroundColor(accentColor)
                    
                    Text("quiz_result_subtitle".localized(for: language))
                        .font(PaperFont.font(size: 13))
                        .foregroundColor(Paper.inkSecondary)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 20)
                }
                .padding(22)
                .frame(maxWidth: .infinity)
                .paperSheet(cornerRadius: 24)
                .padding(.horizontal, 20)
                
                // Кнопка просмотра всех наград
                Button {
                    triggerHaptic(.light)
                    onOpenAchievements()
                } label: {
                    HStack(spacing: 8) {
                        Image(systemName: "medal.fill")
                            .foregroundColor(Paper.gold)
                        Text("view_all_badges".localized(for: language))
                            .font(PaperFont.font(size: 15, weight: .semibold))
                            .foregroundColor(primaryTextColor)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 14)
                    .paperField(cornerRadius: 16)
                }
                .buttonStyle(ScaleButtonStyle())
                .padding(.horizontal, 20)
                
                // Кнопка Поделиться Результатом
                let shareText = String(format: "quiz_share_text".localized(for: language), score, total)
                ShareLink(item: shareText) {
                    HStack(spacing: 8) {
                        Image(systemName: "square.and.arrow.up.fill")
                            .foregroundColor(secondaryAccentColor)
                        Text("quiz_share_result".localized(for: language))
                            .font(PaperFont.font(size: 15, weight: .semibold))
                            .foregroundColor(primaryTextColor)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 14)
                    .paperField(cornerRadius: 16)
                }
                .buttonStyle(ScaleButtonStyle())
                .padding(.horizontal, 20)

                if showsPremiumOffer {
                    premiumOfferRow
                }

                if showsReviewAsk {
                    reviewAskRow
                }

                Button {
                    triggerHaptic(.soft)
                    onRestart()
                } label: {
                    Text("quiz_button_play_again".localized(for: language))
                        .font(PaperFont.font(size: 16, weight: .semibold))
                        .foregroundColor(Paper.onAccent)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 16)
                        .background(Paper.accentFill)
                        .cornerRadius(16)
                        .shadow(color: Paper.shadow, radius: 8, y: 4)
                }
                .buttonStyle(ScaleButtonStyle())
                .padding(.horizontal, 20)
                .padding(.bottom, 24)
            }
        }
        .overlay(
            Group {
                if Double(score) / Double(max(1, total)) >= 0.8 {
                    QuizConfettiView()
                        .allowsHitTesting(false)
                }
            }
        )
    }
    
    // MARK: - Предложение Premium
    /// Человек только что доиграл; в классической базе вопросы ограничены, а ИИ составляет новые без повторов
    private var premiumOfferRow: some View {
        Button {
            triggerHaptic(.medium)
            Funnel.track("feature_used", ["feature": "quiz_offer_tapped"])
            onOpenPremium()
        } label: {
            HStack(spacing: 12) {
                Image(systemName: "sparkles")
                    .font(.system(size: 20, weight: .semibold))
                    .foregroundColor(Paper.gold)

                VStack(alignment: .leading, spacing: 2) {
                    Text(language.pick(
                        hy: "Ցանկանո՞ւմ եք նոր հարցեր",
                        ru: "Хотите новые вопросы?",
                        en: "Want fresh questions?"
                    ))
                    .font(PaperFont.font(size: 15, weight: .semibold))
                    .foregroundColor(primaryTextColor)

                    Text(language.pick(
                        hy: "Premium-ով ԱԻ-ն կազմում է նոր հարցեր՝ առանց կրկնությունների",
                        ru: "С Premium ИИ составляет новые вопросы без повторов",
                        en: "With Premium, AI writes new questions with no repeats"
                    ))
                    .font(PaperFont.font(size: 12))
                    .foregroundColor(Paper.inkSecondary)
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)
                }

                Spacer(minLength: 8)

                Image(systemName: "chevron.right")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundColor(Paper.gold.opacity(0.7))
            }
            .padding(14)
            .background(
                RoundedRectangle(cornerRadius: 16)
                    .fill(Paper.gold.opacity(0.1))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 16)
                    .stroke(Paper.gold.opacity(0.3), lineWidth: 1.2)
            )
        }
        .buttonStyle(ScaleButtonStyle())
        .padding(.horizontal, 20)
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
            .font(PaperFont.font(size: 13, weight: .medium))
            .foregroundColor(Paper.inkSecondary)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 6)
            .transition(.opacity)
        } else {
            Button {
                triggerHaptic(.medium)
                Funnel.track("feature_used", ["feature": "quiz_review_tapped"])
                ReviewManager.shared.openAppStoreReviewDirectly()
                withAnimation(.easeInOut(duration: 0.25)) { reviewAsked = true }
            } label: {
                HStack(spacing: 12) {
                    Image(systemName: "star.fill")
                        .font(.system(size: 20, weight: .semibold))
                        .foregroundColor(Paper.gold)

                    VStack(alignment: .leading, spacing: 2) {
                        Text(language.pick(
                            hy: "Գնահատել Luys-ը App Store-ում",
                            ru: "Оценить Luys в App Store",
                            en: "Rate Luys on the App Store"
                        ))
                        .font(PaperFont.font(size: 15, weight: .semibold))
                        .foregroundColor(primaryTextColor)

                        Text(language.pick(
                            hy: "Ձեր կարծիքն օգնում է ուրիշներին գտնել Luys-ը",
                            ru: "Ваш отзыв помогает другим найти Luys",
                            en: "Your review helps others find Luys"
                        ))
                        .font(PaperFont.font(size: 12))
                        .foregroundColor(Paper.inkSecondary)
                        .multilineTextAlignment(.leading)
                        .fixedSize(horizontal: false, vertical: true)
                    }

                    Spacer(minLength: 8)

                    Image(systemName: "chevron.right")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundColor(Paper.inkSecondary.opacity(0.7))
                }
                .padding(14)
                .paperField(cornerRadius: 16)
            }
            .buttonStyle(ScaleButtonStyle())
            .padding(.horizontal, 20)
        }
    }

    private func triggerHaptic(_ style: UIImpactFeedbackGenerator.FeedbackStyle) {
        Haptics.impact(style)
    }
}

