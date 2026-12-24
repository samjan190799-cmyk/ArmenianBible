import SwiftUI

// MARK: - Детали вопроса
// Одни и те же в викторине и в дуэли онлайн: сам вопрос, вариант ответа, время.

/// Ниша темы и вопрос под ней
struct QuizQuestionTitle: View {
    let category: QuizCategory
    let text: String
    /// Откуда вопрос: составил ИИ или взят из базы
    var note: String? = nil
    let language: AppLanguage

    var body: some View {
        VStack(spacing: 14) {
            LuysIconNiche(symbol: category.symbol, pigment: category.pigment, width: 50)
            Text(text)
                .font(PaperFont.font(size: 20, weight: .semibold))
                .foregroundColor(Paper.ink)
                .lineSpacing(AIChatText.spacing(20, line: 1.32, language: language))
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)
            if let note {
                Text(note)
                    .font(PaperFont.font(size: 13))
                    .foregroundColor(Paper.inkSecondary)
            }
        }
        .multilineTextAlignment(.center)
        .frame(maxWidth: .infinity)
        .padding(.vertical, 6)
    }
}

/// Вариант ответа: буква в арке, текст и отметка. Верный и ошибочный отличаются не только цветом
struct QuizOptionCard: View {
    enum Look {
        /// Ещё не отвечали
        case idle
        /// Выбран, верный ответ пока скрыт (дуэль онлайн)
        case picked
        case correct
        case wrong
        /// Остальные, когда ответ уже показан
        case dimmed
    }

    let letter: String
    let text: String
    let look: Look

    var body: some View {
        HStack(spacing: 13) {
            LuysNumberArch(text: letter, look: archLook, width: 34)
            Text(text)
                .font(PaperFont.font(size: 16, weight: .medium))
                .foregroundColor(Paper.ink)
                .multilineTextAlignment(.leading)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
            if let mark {
                Image(systemName: mark)
                    .font(.system(size: 21))
                    .foregroundColor(tint)
                    .transition(.scale.combined(with: .opacity))
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 11)
        .frame(minHeight: 62)
        .paperSheet(cornerRadius: 18, hasSnow: false)
        .overlay(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .fill(tint.opacity(isMarked ? 0.12 : 0))
                .allowsHitTesting(false)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .strokeBorder(tint, lineWidth: 1.5)
                .opacity(isMarked ? 1 : 0)
                .allowsHitTesting(false)
        )
        .winterDrift(cornerRadius: 18)
        .opacity(look == .dimmed ? 0.6 : 1)
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
    }

    private var isMarked: Bool {
        switch look {
        case .picked, .correct, .wrong: return true
        case .idle, .dimmed: return false
        }
    }

    private var tint: Color {
        switch look {
        case .correct: return Paper.moss
        case .wrong: return Paper.cinnabar
        case .picked, .idle, .dimmed: return Paper.gold
        }
    }

    private var mark: String? {
        switch look {
        case .correct: return "checkmark.circle.fill"
        case .wrong: return "xmark.circle.fill"
        case .picked: return "circle.inset.filled"
        case .idle, .dimmed: return nil
        }
    }

    private var archLook: LuysNumberArch.Look {
        switch look {
        case .idle, .dimmed: return .empty
        case .picked: return .current
        case .correct: return .done(.moss)
        case .wrong: return .done(.garnet)
        }
    }
}

/// Сколько осталось на ответ. Последние секунды красные
struct QuizTimerBar: View {
    let left: Double
    let total: Double
    let isUrgent: Bool

    private var seconds: Int { Int(left.rounded(.up)) }

    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: "timer")
                .font(.system(size: 14, weight: .medium))
                .foregroundColor(isUrgent ? Paper.cinnabar : Paper.inkSecondary)
            GeometryReader { proxy in
                ZStack(alignment: .leading) {
                    Capsule()
                        .fill(Paper.fillMuted)
                    Capsule()
                        .fill(isUrgent ? Paper.cinnabar : Paper.goldFill)
                        .frame(width: proxy.size.width * CGFloat(min(1, max(0, left / max(total, 1)))))
                }
            }
            .frame(height: 5)
            Text("\(seconds)")
                .font(PaperFont.font(size: 15, weight: .semibold).monospacedDigit())
                .foregroundColor(isUrgent ? Paper.cinnabar : Paper.ink)
                .frame(minWidth: 26, alignment: .trailing)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("\(seconds)"))
    }
}
