import SwiftUI

// MARK: - Вид награды
extension AchievementBadge {
    /// Краска ниши: у наград за темы та же, что у самих тем в викторине
    var pigment: LuysPigment {
        switch id {
        case "old_testament_scholar": return .moss
        case "gospels_scholar", "first_quiz": return .lapis
        case "apostolic_student", "quiz_veteran_10": return .plum
        case "church_history_guardian": return .garnet
        case "master_of_verses", "bible_sage_50": return .clay
        case "perfect_round", "theologian_100": return .amber
        default: return .lapis
        }
    }

    /// Тот же значок без заливки: внутри ниши он тоньше
    var symbol: String {
        icon.replacingOccurrences(of: ".fill", with: "")
    }
}

// MARK: - Экран Наград и Достижений
struct BibleAchievementsView: View {
    @ObservedObject var manager = BibleManager.shared
    @ObservedObject var achievements = AchievementsManager.shared
    @Environment(\.dismiss) private var dismiss

    @State private var selectedBadge: AchievementBadge? = nil

    private var language: AppLanguage { manager.appLanguage }

    private let columns = [
        GridItem(.flexible(), spacing: 12),
        GridItem(.flexible(), spacing: 12)
    ]

    var body: some View {
        VStack(spacing: 0) {
            LuysSheetBar(title: "achievements_title".localized(for: language), language: language) {
                dismiss()
            }

            ScrollView(showsIndicators: false) {
                VStack(spacing: 26) {
                    rank

                    LazyVGrid(columns: columns, spacing: 12) {
                        ForEach(achievements.badges) { badge in
                            Button {
                                Haptics.impact(.light)
                                selectedBadge = badge
                            } label: {
                                BadgeCardView(badge: badge, language: language)
                            }
                            .buttonStyle(FluidSpringButtonStyle(scaleDown: 0.97))
                        }
                    }
                }
                .padding(.horizontal, 20)
                .padding(.top, 6)
                .padding(.bottom, 30)
                .frame(maxWidth: 640)
                .frame(maxWidth: .infinity)
            }
        }
        .background(PaperBackground())
        .sheet(item: $selectedBadge) { badge in
            BadgeDetailSheet(badge: badge, language: language)
                .presentationDetents([.medium])
                .presentationDragIndicator(.visible)
        }
    }

    // MARK: Ранг и сколько собрано
    private var rank: some View {
        VStack(spacing: 14) {
            LuysIconNiche(symbol: "trophy", pigment: .amber, width: 84)

            VStack(spacing: 4) {
                Text("your_rank".heading(for: language))
                    .font(PaperFont.font(size: 14))
                    .foregroundColor(Paper.inkSecondary)
                Text(achievements.userRankTitle(for: language))
                    .font(PaperFont.font(size: 24, weight: .semibold))
                    .foregroundColor(Paper.ink)
            }
            .multilineTextAlignment(.center)
            .fixedSize(horizontal: false, vertical: true)

            VStack(spacing: 7) {
                LuysProgressBar(
                    fraction: Double(achievements.unlockedCount) / Double(max(1, achievements.badges.count)),
                    height: 5
                )
                Text("\(achievements.unlockedCount) / \(achievements.badges.count) " + "unlocked_count".localized(for: language))
                    .font(PaperFont.font(size: 13.5).monospacedDigit())
                    .foregroundColor(Paper.inkSecondary)
            }
            .frame(maxWidth: 220)
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .combine)
    }
}

// MARK: - Ниша награды: открытая цветная, закрытая с замком
private struct BadgeNiche: View {
    let badge: AchievementBadge
    let width: CGFloat

    var body: some View {
        if badge.isUnlocked {
            LuysIconNiche(symbol: badge.symbol, pigment: badge.pigment, width: width)
        } else {
            LuysNumberArch(text: "", look: .locked, width: width)
        }
    }
}

// MARK: - Карточка награды в сетке
struct BadgeCardView: View {
    let badge: AchievementBadge
    let language: AppLanguage

    var body: some View {
        VStack(spacing: 10) {
            BadgeNiche(badge: badge, width: 60)

            Text(badge.title(for: language))
                .font(PaperFont.font(size: 14.5, weight: .semibold))
                .foregroundColor(badge.isUnlocked ? Paper.ink : Paper.inkSecondary)
                .multilineTextAlignment(.center)
                .lineLimit(2, reservesSpace: true)
                .minimumScaleFactor(0.85)

            status
                .frame(height: 30)
        }
        .padding(.horizontal, 12)
        .padding(.top, 16)
        .padding(.bottom, 12)
        .frame(maxWidth: .infinity)
        .paperSheet(cornerRadius: 20)
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
    }

    @ViewBuilder
    private var status: some View {
        if badge.isUnlocked {
            HStack(spacing: 5) {
                Image(systemName: "checkmark")
                    .font(.system(size: 11, weight: .bold))
                Text("unlocked_status".localized(for: language))
                    .font(PaperFont.font(size: 13, weight: .medium))
            }
            .foregroundColor(Paper.gold)
        } else {
            VStack(spacing: 6) {
                Text("\(badge.currentProgress) / \(badge.requiredCount)")
                    .font(PaperFont.font(size: 13, weight: .medium).monospacedDigit())
                    .foregroundColor(Paper.inkSecondary)
                LuysProgressBar(fraction: badge.progressRatio)
                    .padding(.horizontal, 14)
            }
        }
    }
}

// MARK: - Подробности награды
struct BadgeDetailSheet: View {
    let badge: AchievementBadge
    let language: AppLanguage

    var body: some View {
        VStack(spacing: 18) {
            BadgeNiche(badge: badge, width: 96)

            LuysScreenTitle(
                title: badge.title(for: language),
                subtitle: badge.description(for: language),
                language: language
            )

            if badge.isUnlocked {
                Text("badge_unlocked_message".localized(for: language))
                    .font(PaperFont.font(size: 14.5, weight: .medium))
                    .foregroundColor(Paper.gold)
                    .multilineTextAlignment(.center)
            } else {
                VStack(spacing: 8) {
                    Text("\(badge.currentProgress) / \(badge.requiredCount)")
                        .font(PaperFont.font(size: 16, weight: .semibold).monospacedDigit())
                        .foregroundColor(Paper.ink)
                    LuysProgressBar(fraction: badge.progressRatio, height: 5)
                }
                .frame(maxWidth: 220)
            }

            Spacer(minLength: 0)
        }
        .padding(.horizontal, 24)
        .padding(.top, 34)
        .frame(maxWidth: .infinity)
        .background(PaperBackground())
    }
}
