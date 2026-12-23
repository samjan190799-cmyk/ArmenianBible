import SwiftUI

// MARK: - Вид темы викторины
extension QuizCategory {
    /// Краска ниши: Ветхий Завет и Евангелия такие же, как арки над главами в чтении
    var pigment: LuysPigment {
        switch self {
        case .all: return .amber
        case .oldTestament: return .moss
        case .gospels: return .lapis
        case .newTestament: return .plum
        case .churchHistory: return .garnet
        case .verses: return .clay
        }
    }

    var symbol: String {
        switch self {
        case .all: return "square.grid.2x2"
        case .oldTestament: return "scroll"
        case .gospels: return "book.closed"
        case .newTestament: return "cross"
        case .churchHistory: return "building.columns"
        case .verses: return "quote.opening"
        }
    }
}

// MARK: - Экран Старта Викторины
struct QuizStartView: View {
    @Binding var selectedCategory: QuizCategory
    @Binding var selectedQuestionCount: Int
    @Binding var isAIGenerationEnabled: Bool
    /// ИИ-вопросы только по подписке: без Premium строка ИИ помечена замком, а её нажатие открывает Paywall
    var isAILocked: Bool = false
    let bestScore: Int
    let unlockedBadgesCount: Int
    let totalBadgesCount: Int
    let language: AppLanguage
    let onOpenAchievements: () -> Void
    let onStart: () -> Void
    /// Вызвать друга на дуэль; nil — строки нет
    var onChallenge: (() -> Void)? = nil
    /// Дуэль в реальном времени; nil — строки нет
    var onLive: (() -> Void)? = nil

    private let counts = [5, 10, 15, 20]

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(spacing: 26) {
                LuysScreenHeader(
                    art: .quiz,
                    title: "quiz_title".localized(for: language),
                    subtitle: "quiz_start_subtitle".localized(for: language),
                    language: language,
                    nicheWidth: 92
                )

                modeSection
                categorySection
                friendsSection
                awardsSection
            }
            .padding(.horizontal, 20)
            .padding(.bottom, 20)
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            LuysBottomBar {
                Button("quiz_button_start".localized(for: language)) {
                    onStart()
                }
                .buttonStyle(LuysButtonStyle())
            }
        }
    }

    // MARK: Откуда вопросы и сколько их
    private var modeSection: some View {
        LuysGroup(
            title: "quiz_mode_title".heading(for: language),
            text: isAILocked ? lockedText : nil,
            language: language
        ) {
            LuysChoiceRow(
                title: "quiz_mode_classic".localized(for: language),
                caption: "quiz_mode_classic_hint".localized(for: language),
                symbol: "book.closed",
                pigment: .moss,
                isSelected: !isAIGenerationEnabled
            ) {
                withAnimation(PaperMotion.animation(PaperMotion.swap)) {
                    isAIGenerationEnabled = false
                }
            }
            LuysDivider(inset: 67)
            aiRow
            LuysDivider(inset: 16)
            LuysSetting(title: "quiz_questions_count".heading(for: language)) {
                Picker("quiz_questions_count".heading(for: language), selection: $selectedQuestionCount) {
                    ForEach(counts, id: \.self) { count in
                        Text("\(count)").tag(count)
                    }
                }
                .pickerStyle(.segmented)
            }
        }
    }

    private var aiRow: some View {
        Button {
            Haptics.selection()
            withAnimation(PaperMotion.animation(PaperMotion.swap)) {
                isAIGenerationEnabled = true
            }
        } label: {
            LuysRow(
                title: "quiz_mode_ai".localized(for: language),
                caption: "quiz_mode_ai_hint".localized(for: language),
                titleSize: 16
            ) {
                LuysIconNiche(symbol: "sparkles", pigment: .plum)
            } trailing: {
                if isAILocked {
                    Image(systemName: "lock")
                        .font(.system(size: 16, weight: .medium))
                        .foregroundColor(Paper.gold)
                        .frame(width: 22)
                } else {
                    LuysCheck(isOn: isAIGenerationEnabled)
                }
            }
        }
        .buttonStyle(PaperRowButtonStyle())
        .accessibilityAddTraits(isAIGenerationEnabled ? .isSelected : [])
    }

    /// Без подписки: объясняем замок и напоминаем, что бесплатно
    private var lockedText: String {
        language.pick(
            hy: "ԱԻ հարցերը հասանելի են Premium-ով։ Դասական բազան և խաղը ընկերների հետ անվճար են։",
            ru: "ИИ-вопросы доступны с Premium. Классическая база и игра с друзьями бесплатны.",
            en: "AI questions come with Premium. The classic question base and playing with friends are free."
        )
    }

    // MARK: Тема
    private var categorySection: some View {
        LuysGroup(title: "quiz_select_category".heading(for: language), language: language) {
            ForEach(QuizCategory.allCases) { category in
                LuysChoiceRow(
                    title: category.title(for: language),
                    symbol: category.symbol,
                    pigment: category.pigment,
                    isSelected: selectedCategory == category
                ) {
                    selectedCategory = category
                }
                if category != QuizCategory.allCases.last {
                    LuysDivider(inset: 67)
                }
            }
        }
    }

    // MARK: Вдвоём
    @ViewBuilder
    private var friendsSection: some View {
        if onChallenge != nil || onLive != nil {
            LuysGroup(
                title: language.pick(hy: "Ընկերոջ հետ", ru: "Вдвоём", en: "With a friend"),
                language: language
            ) {
                if let onChallenge {
                    friendRow(
                        title: language.pick(hy: "Մենամարտ ընկերոջ հետ", ru: "Дуэль с другом", en: "Duel with a friend"),
                        caption: language.pick(
                            hy: "Հերթով. հրավերն ուղարկվում է հղումով",
                            ru: "По очереди, вызов уходит ссылкой",
                            en: "In turns, the challenge goes as a link"
                        ),
                        symbol: "flag.2.crossed",
                        pigment: .garnet,
                        action: onChallenge
                    )
                }
                if onChallenge != nil && onLive != nil {
                    LuysDivider(inset: 67)
                }
                if let onLive {
                    friendRow(
                        title: language.pick(hy: "Ուղիղ մենամարտ", ru: "Дуэль онлайн", en: "Live duel"),
                        caption: language.pick(
                            hy: "Միաժամանակ, սենյակի կոդով",
                            ru: "Одновременно, по коду комнаты",
                            en: "At the same time, by room code"
                        ),
                        symbol: "bolt.horizontal",
                        pigment: .lapis,
                        action: onLive
                    )
                }
            }
        }
    }

    private func friendRow(title: String, caption: String, symbol: String, pigment: LuysPigment, action: @escaping () -> Void) -> some View {
        Button {
            Haptics.impact(.light)
            action()
        } label: {
            LuysRow(title: title, caption: caption, titleSize: 16) {
                LuysIconNiche(symbol: symbol, pigment: pigment)
            }
        }
        .buttonStyle(PaperRowButtonStyle())
    }

    // MARK: Награды
    private var awardsSection: some View {
        LuysGroup(language: language) {
            Button(action: onOpenAchievements) {
                LuysRow(title: "achievements_title".localized(for: language), caption: awardsCaption, titleSize: 16) {
                    LuysIconNiche(symbol: "trophy", pigment: .amber)
                }
            }
            .buttonStyle(PaperRowButtonStyle())
        }
    }

    private var awardsCaption: String {
        let awards = "\(unlockedBadgesCount) / \(totalBadgesCount)"
        guard bestScore > 0 else { return awards }
        return awards + " · " + "quiz_best_score".localized(for: language) + ": \(bestScore)"
    }
}
