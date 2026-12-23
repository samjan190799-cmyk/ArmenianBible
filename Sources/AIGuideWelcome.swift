import SwiftUI

// MARK: - Начало чата
/// Пустая беседа: лампада, вопрос «Что у вас на сердце?», темы, стих дня и последняя беседа.
/// Тема и стих отправляют готовый вопрос сразу
struct AIGuideWelcome: View {
    let language: AppLanguage
    let accentColor: Color
    /// Беседа, которую можно продолжить
    let latest: AIChatSummary?
    let onAsk: (String) -> Void
    let onContinue: (UUID) -> Void

    @ObservedObject private var manager = BibleManager.shared

    var body: some View {
        VStack(spacing: 0) {
            AIGuideLamp(width: 122)
            Text(language.pick(hy: "Ի՞նչ կա ձեր սրտում", ru: "Что у вас на сердце?", en: "What is on your heart?"))
                .font(PaperFont.font(size: 26, weight: .semibold))
                .foregroundColor(Paper.ink)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.horizontal, 20)
                .padding(.top, 14)
                .accessibilityAddTraits(.isHeader)
            Text("ai_guide_subtitle".localized(for: language))
                .font(PaperFont.font(size: 14))
                .foregroundColor(Paper.inkSecondary)
                .lineSpacing(AIChatText.spacing(14, line: 1.42, language: language))
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: 330)
                .padding(.horizontal, 20)
                .padding(.top, 7)

            AITopicsRow(language: language) { topic in
                // Какая тема выбрана, в статистику не уходит: это личное
                Funnel.track("feature_used", ["feature": "ai_topic"])
                onAsk(topic.question(for: language))
            }
            .padding(.top, 18)

            VStack(spacing: 10) {
                verseOfTheDay
                if let latest {
                    continueRow(latest)
                }
            }
            .padding(.horizontal, 20)
            .padding(.top, 18)
        }
        .frame(maxWidth: .infinity)
    }

    // MARK: Стих дня

    /// Молитву или строку не из Библии спрашивать не о чем: карточки нет
    @ViewBuilder
    private var verseOfTheDay: some View {
        let verse = manager.currentVerse
        if let question = AIVerseQuestion.text(about: verse, language: language) {
            Button {
                Funnel.track("feature_used", ["feature": "ai_verse_question"])
                onAsk(question)
            } label: {
                VStack(alignment: .leading, spacing: 0) {
                    eyebrow(language.pick(hy: "Օրվա տողը", ru: "Стих дня", en: "Verse of the day"))
                    Text(verse.text(for: language))
                        .font(PaperFont.font(size: 16, weight: .medium))
                        .foregroundColor(Paper.ink)
                        .lineSpacing(AIChatText.spacing(16, line: 1.42, language: language))
                        .multilineTextAlignment(.leading)
                        .lineLimit(4)
                        .padding(.top, 6)
                    AIChatLink(
                        title: language.pick(hy: "Հարցնել այս տողի մասին", ru: "Спросить об этом стихе", en: "Ask about this verse"),
                        size: 13.5,
                        color: accentColor
                    )
                    .padding(.top, 9)
                }
                .padding(.horizontal, 16)
                .padding(.top, 14)
                .padding(.bottom, 13)
                .frame(maxWidth: .infinity, alignment: .leading)
                .paperSheet(cornerRadius: 20)
                .contentShape(Rectangle())
            }
            .buttonStyle(ScaleButtonStyle())
        }
    }

    // MARK: Последняя беседа

    private func continueRow(_ chat: AIChatSummary) -> some View {
        Button {
            Funnel.track("feature_used", ["feature": "ai_continue"])
            onContinue(chat.id)
        } label: {
            HStack(spacing: 12) {
                Image(systemName: "clock.arrow.circlepath")
                    .font(.system(size: 18, weight: .regular))
                    .foregroundColor(Paper.gold)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 3) {
                    eyebrow(language.pick(hy: "Շարունակել", ru: "Продолжить", en: "Continue"))
                    Text(chat.title)
                        .font(PaperFont.font(size: 14.5, weight: .medium))
                        .foregroundColor(Paper.ink)
                        .lineLimit(1)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                Text(dayText(chat.updatedAt))
                    .font(PaperFont.font(size: 12))
                    .foregroundColor(Paper.inkTertiary)
                    .lineLimit(1)
                    .fixedSize()
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 12)
            .paperSheet(cornerRadius: 20)
            .contentShape(Rectangle())
        }
        .buttonStyle(ScaleButtonStyle())
    }

    private func dayText(_ date: Date) -> String {
        if Calendar.current.isDateInToday(date) { return "ai_history_today".localized(for: language) }
        if Calendar.current.isDateInYesterday(date) { return "ai_history_yesterday".localized(for: language) }
        return date.formatted(.dateTime.day().month(.wide).locale(Locale(identifier: language.localeCode)))
    }

    private func eyebrow(_ text: String) -> some View {
        Text(language.capitals(text))
            .font(PaperFont.font(size: 10.5, weight: .semibold))
            .tracking(1)
            .foregroundColor(Paper.gold)
    }
}

// MARK: - Темы

/// Цветные ниши с золотыми значками. На телефоне ряд уходит за край и листается, на iPad помещается целиком
private struct AITopicsRow: View {
    let language: AppLanguage
    let onChoose: (AIChatTopic) -> Void

    private static let niche = CGSize(width: 51, height: 60)
    private static let cellWidth: CGFloat = 84

    var body: some View {
        ViewThatFits(in: .horizontal) {
            row
            ScrollView(.horizontal, showsIndicators: false) {
                row
            }
        }
    }

    private var row: some View {
        HStack(spacing: 0) {
            ForEach(AIChatTopic.allCases) { topic in
                Button {
                    onChoose(topic)
                } label: {
                    cell(topic)
                }
                .buttonStyle(FluidSpringButtonStyle(scaleDown: 0.94))
                .accessibilityLabel(Text(topic.title(for: language)))
                .accessibilityHint(Text(topic.question(for: language)))
            }
        }
        .padding(.horizontal, 12)
    }

    private func cell(_ topic: AIChatTopic) -> some View {
        VStack(spacing: 7) {
            Canvas { context, size in
                HomeNichePainter.drawSmall(pigment: topic.pigment, size: size, rim: 1.8, in: context)
            }
            .frame(width: Self.niche.width, height: Self.niche.height)
            .overlay {
                Image(systemName: topic.symbol)
                    .font(.system(size: 21, weight: .regular))
                    .foregroundColor(HomeNichePainter.gilt)
                    .offset(y: 3)
            }
            Text(topic.title(for: language))
                .font(PaperFont.font(size: 12, weight: .semibold))
                .foregroundColor(Paper.ink)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
                .padding(.horizontal, 1.5)
        }
        .frame(width: Self.cellWidth)
        .contentShape(Rectangle())
    }
}
