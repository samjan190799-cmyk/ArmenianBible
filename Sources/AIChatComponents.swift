import SwiftUI

// MARK: - Строки беседы
// Вопрос человека, ответ (сначала стих, потом объяснение), ожидание, неудача и что спросить дальше.
// Карточка стиха: AIVerseCard.swift

/// Межстрочный промежуток, при котором строка занимает `line` размеров буквы. У армянского шрифта строка и так выше,
/// поэтому добавка у него меньше
enum AIChatText {
    static func spacing(_ size: CGFloat, line: CGFloat, language: AppLanguage) -> CGFloat {
        max(0, size * (line - (language == .armenian ? 1.362 : 1.193)))
    }
}

/// Подпись, по которой можно перейти: «Псалтирь 46:1 ›»
struct AIChatLink: View {
    let title: String
    let size: CGFloat
    let color: Color

    var body: some View {
        HStack(spacing: 6) {
            Text(title)
                .font(PaperFont.font(size: size, weight: .semibold))
                .multilineTextAlignment(.leading)
                .lineLimit(2)
                .minimumScaleFactor(0.8)
            Image(systemName: "chevron.right")
                .font(.system(size: size * 0.7, weight: .semibold))
                .accessibilityHidden(true)
        }
        .foregroundColor(color)
    }
}

/// Кнопка-таблетка: золотая (главная) или с золотым ободком
struct AIPillStyle: ButtonStyle {
    var isFilled = true

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(PaperFont.font(size: 15, weight: .semibold))
            .lineLimit(1)
            .foregroundColor(isFilled ? Paper.onGold : Paper.gold)
            .padding(.horizontal, 16)
            .frame(height: 42)
            .background(Capsule().fill(isFilled ? Paper.goldFill : Color.clear))
            .overlay(Capsule().strokeBorder(Paper.gold.opacity(isFilled ? 0 : 0.5), lineWidth: 1.1))
            .scaleEffect(configuration.isPressed ? 0.96 : 1)
            .opacity(configuration.isPressed ? 0.92 : 1)
            .animation(PaperMotion.animation(PaperMotion.press), value: configuration.isPressed)
            .padding(.vertical, 1)
            .contentShape(Rectangle())
    }
}

// MARK: - Вопрос

struct AIQuestionRow: View {
    let text: String
    let language: AppLanguage
    let onCopy: (String) -> Void

    private static let size: CGFloat = 16.5

    /// Угол у края экрана острее остальных: видно, что это слова самого человека
    private static let shape = UnevenRoundedRectangle(
        topLeadingRadius: 20, bottomLeadingRadius: 20, bottomTrailingRadius: 6, topTrailingRadius: 20, style: .continuous
    )

    var body: some View {
        Text(text)
            .font(PaperFont.font(size: Self.size, weight: .medium))
            .foregroundColor(Paper.ink)
            .lineSpacing(AIChatText.spacing(Self.size, line: 1.4, language: language))
            .multilineTextAlignment(.leading)
            .fixedSize(horizontal: false, vertical: true)
            .padding(.horizontal, 16)
            .padding(.top, 11)
            .padding(.bottom, 12)
            .background(Self.shape.fill(Paper.fillMuted))
            .contentShape([.interaction, .contextMenuPreview], Self.shape)
            .contextMenu {
                AICopyButton(language: language) { onCopy(text) }
            }
            .frame(maxWidth: 440, alignment: .trailing)
            .padding(.leading, 53)
            .frame(maxWidth: .infinity, alignment: .trailing)
    }
}

private struct AICopyButton: View {
    let language: AppLanguage
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Label("context_menu_copy".localized(for: language), systemImage: "doc.on.doc")
        }
    }
}

// MARK: - Ответ

struct AIAnswerRow: View {
    let message: AIChatMessage
    let language: AppLanguage
    let accentColor: Color
    let verseActions: AIVerseActions
    let onCopy: (String) -> Void
    let onOpenMemory: () -> Void
    let onOpenPaywall: () -> Void
    let onUndoMemory: () -> Void

    var body: some View {
        let verses = message.verses
        let real = verses.filter { AIChatVerses.isFromBible($0) }
        VStack(alignment: .leading, spacing: 18) {
            if let main = real.first {
                AIVerseCard(verse: main, language: language, accentColor: accentColor, actions: verseActions)
            }
            if real.count > 1 {
                AIVerseList(verses: Array(real.dropFirst()), language: language, accentColor: accentColor, actions: verseActions)
            }
            explanation(said: real.isEmpty ? verses.first : nil)
            if let note = message.memoryNote {
                AIMemoryNoteView(
                    note: note,
                    messageID: message.id,
                    language: language,
                    accentColor: accentColor,
                    onOpen: onOpenMemory,
                    onPremium: onOpenPaywall,
                    onUndo: onUndoMemory
                )
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    /// `said` — стих, которого в Библии приложения не нашлось. Это слова самого ИИ, поэтому они стоят обычным текстом
    private func explanation(said: BibleVerse?) -> some View {
        let quote = said.flatMap { AIChatVerses.words(of: $0) }
        let text = [quote, message.text].compactMap { $0 }.joined(separator: "\n\n")
        return AIAnswerText(text: text, language: language)
            .contentShape(Rectangle())
            .contextMenu {
                AICopyButton(language: language) { onCopy(AIAnswerParser.plain(text)) }
            }
    }
}

/// Объяснение: абзацы, заголовки и списки без разметки (AIAnswerParser.swift)
private struct AIAnswerText: View {
    let text: String
    let language: AppLanguage

    private static let size: CGFloat = 17

    var body: some View {
        let blocks = AIAnswerParser.blocks(in: text)
        VStack(alignment: .leading, spacing: 13) {
            ForEach(blocks.indices, id: \.self) { index in
                row(blocks[index])
            }
        }
        .foregroundColor(Paper.ink)
        .lineSpacing(AIChatText.spacing(Self.size, line: 1.56, language: language))
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    @ViewBuilder
    private func row(_ block: AIAnswerParser.Block) -> some View {
        switch block.kind {
        case .paragraph:
            words(block)
        case .heading:
            words(block, size: 18, isHeading: true)
                .padding(.top, 4)
                .accessibilityAddTraits(.isHeader)
        case .item(let marker):
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text(marker)
                    .font(PaperFont.font(size: Self.size, weight: .semibold))
                    .foregroundColor(Paper.gold)
                    .frame(minWidth: 18, alignment: .leading)
                words(block)
            }
        }
    }

    private func words(_ block: AIAnswerParser.Block, size: CGFloat = AIAnswerText.size, isHeading: Bool = false) -> some View {
        var result = AttributedString()
        for run in block.runs {
            var piece = AttributedString(run.text)
            piece.font = PaperFont.font(size: size, weight: isHeading || run.isStrong ? .semibold : .regular)
            result.append(piece)
        }
        return Text(result)
            .multilineTextAlignment(.leading)
            .fixedSize(horizontal: false, vertical: true)
    }
}

// MARK: - Что спросить дальше

struct AIFollowUpRow: View {
    let items: [AIFollowUp]
    let language: AppLanguage
    let onAsk: (String) -> Void

    var body: some View {
        // Кнопка на виду высотой 40, а место под палец 44: промежуток между рядами меньше на эту разницу
        FlowLayout(spacing: 9, lineSpacing: 5) {
            ForEach(items) { item in
                Button {
                    onAsk(item.title(for: language))
                } label: {
                    Text(item.title(for: language))
                        .font(PaperFont.font(size: 14.5, weight: .medium))
                        .foregroundColor(Paper.gold)
                        .lineLimit(1)
                        .padding(.horizontal, 15)
                        .frame(height: 40)
                        .overlay(Capsule().strokeBorder(Paper.gold.opacity(0.5), lineWidth: 1.1))
                        .padding(.vertical, 2)
                        .contentShape(Rectangle())
                }
                .buttonStyle(FluidSpringButtonStyle(scaleDown: 0.95))
            }
        }
    }
}

// MARK: - Ожидание и неудача

/// Лампада и слова рядом с ней
private struct AILampRow<Words: View>: View {
    let isLit: Bool
    @ViewBuilder var words: () -> Words

    var body: some View {
        HStack(spacing: 15) {
            AIGuideLamp(width: 84, isLit: isLit, isAlive: isLit)
            VStack(alignment: .leading, spacing: 4) {
                words()
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }
}

private struct AILampTitle: View {
    let text: String
    let language: AppLanguage

    var body: some View {
        Text(text)
            .font(PaperFont.font(size: 15.5, weight: .medium))
            .foregroundColor(Paper.ink)
            .lineSpacing(AIChatText.spacing(15.5, line: 1.38, language: language))
            .fixedSize(horizontal: false, vertical: true)
    }
}

private struct AILampDetail: View {
    let text: String
    let language: AppLanguage

    var body: some View {
        Text(text)
            .font(PaperFont.font(size: 13.5))
            .foregroundColor(Paper.inkSecondary)
            .lineSpacing(AIChatText.spacing(13.5, line: 1.4, language: language))
            .fixedSize(horizontal: false, vertical: true)
    }
}

struct AIWaitingRow: View {
    let language: AppLanguage

    var body: some View {
        AILampRow(isLit: true) {
            AILampTitle(text: "ai_searching_answer".localized(for: language), language: language)
            AILampDetail(
                text: language.pick(
                    hy: "Կարող եք առայժմ թերթել Աստվածաշունչը. պատասխանը կգա այստեղ։",
                    ru: "Можно пока полистать Библию: ответ придёт сюда.",
                    en: "You can leaf through the Bible meanwhile: the answer will come here."
                ),
                language: language
            )
        }
        .accessibilityElement(children: .combine)
    }
}

/// Ответ не пришёл. После перезапуска приложения причина уже неизвестна (`failure` пуст), но вопрос повторить можно
struct AIFailureRow: View {
    let failure: AIChatFailure?
    let language: AppLanguage
    let onRetry: () -> Void
    let onOpenPaywall: () -> Void

    var body: some View {
        AILampRow(isLit: false) {
            AILampTitle(text: language.pick(hy: "Պատասխանը չեկավ", ru: "Ответ не пришёл", en: "The answer didn't come"), language: language)
            if let reason = failure?.reason {
                AILampDetail(text: reason, language: language)
            }
            AILampDetail(
                text: language.pick(hy: "Հարցը չհաշվվեց։", ru: "Вопрос не засчитан.", en: "The question wasn't counted."),
                language: language
            )
            buttons
                .padding(.top, 6)
        }
    }

    private var buttons: some View {
        let needsSubscription = failure?.needsSubscription == true
        return FlowLayout(spacing: 9, lineSpacing: 7) {
            if needsSubscription {
                Button("Luys Premium", action: onOpenPaywall)
                    .buttonStyle(AIPillStyle())
            }
            Button(action: onRetry) {
                HStack(spacing: 8) {
                    Image(systemName: "arrow.clockwise")
                        .font(.system(size: 14, weight: .semibold))
                    Text(language.pick(hy: "Կրկնել", ru: "Повторить", en: "Try again"))
                }
            }
            .buttonStyle(AIPillStyle(isFilled: !needsSubscription))
        }
    }
}
