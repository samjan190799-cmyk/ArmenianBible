import SwiftUI

/// Вопрос, который сейчас набирают. Живёт отдельно от экрана: от каждой буквы не должна перерисовываться вся беседа
final class AIQuestionDraft: ObservableObject {
    @Published var text = ""
}

// MARK: - Поле вопроса
/// Внизу экрана: поле с кнопкой, над ним у бесплатных пользователей остаток вопросов. Закончились вопросы — вместо поля
/// карточка, которая говорит, когда будут новые
struct AIGuideInputBar: View {
    @ObservedObject var draft: AIQuestionDraft
    let language: AppLanguage
    /// Ответ ещё идёт: следующий вопрос можно набирать, но не отправить
    let isWaiting: Bool
    /// true — вопрос ушёл, поле можно очистить
    let onSend: (String) -> Bool
    let onOpenPaywall: () -> Void

    @ObservedObject private var subscription = SubscriptionManager.shared
    @FocusState private var isFocused: Bool

    private var canSend: Bool {
        !isWaiting && !draft.text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    var body: some View {
        VStack(spacing: 8) {
            if !subscription.isPremium && subscription.remainingFreeAiQuestions == 0 && !isWaiting {
                usedUpCard
            } else {
                if !subscription.isPremium {
                    remainingLine
                }
                field
            }
        }
        .padding(.horizontal, 20)
        .padding(.top, 4)
        .padding(.bottom, 10)
    }

    // MARK: Поле и кнопка

    private var field: some View {
        HStack(alignment: .bottom, spacing: 6) {
            TextField("ai_placeholder_prompt".localized(for: language), text: $draft.text, axis: .vertical)
                .lineLimit(1...5)
                .font(PaperFont.font(size: 16))
                .foregroundColor(Paper.ink)
                .focused($isFocused)
                .keyboardDismissToolbar()
                .padding(.vertical, 12)
                .frame(minHeight: 50)
            sendButton
        }
        .padding(.leading, 18)
        .padding(.trailing, 6)
        .paperField(cornerRadius: 25, stroke: isFocused ? Paper.gold.opacity(0.55) : Paper.hairline)
        .contentShape(RoundedRectangle(cornerRadius: 25, style: .continuous))
        .onTapGesture {
            isFocused = true
        }
    }

    private var sendButton: some View {
        Button {
            if onSend(draft.text) {
                draft.text = ""
                isFocused = false
            }
        } label: {
            Image(systemName: "arrow.up")
                .font(.system(size: 17, weight: .semibold))
                .foregroundColor(canSend ? Paper.onGold : Paper.inkTertiary)
                .frame(width: 38, height: 38)
                .background(Circle().fill(canSend ? Paper.goldFill : Paper.fillMuted))
                .frame(width: 44, height: 50)
                .contentShape(Rectangle())
        }
        .buttonStyle(ScaleButtonStyle())
        .disabled(!canSend)
        .accessibilityLabel(Text(language.pick(hy: "Ուղարկել", ru: "Отправить", en: "Send")))
        .padding(.trailing, -3)
    }

    // MARK: Сколько вопросов осталось

    private var remainingLine: some View {
        HStack(spacing: 12) {
            Text(remainingText)
                .font(PaperFont.font(size: 12.5, weight: .medium))
                .foregroundColor(Paper.inkSecondary)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
            Spacer(minLength: 0)
            Button(action: onOpenPaywall) {
                AIChatLink(title: "Luys Premium", size: 12.5, color: Paper.gold)
                    .fixedSize()
                    // Место под палец больше самой строки; до поля не доходит
                    .padding(.top, 20)
                    .padding(.bottom, 8)
                    .padding(.leading, 16)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .padding(.top, -20)
            .padding(.bottom, -8)
        }
        .padding(.horizontal, 6)
    }

    private var remainingText: String {
        let total = subscription.remainingFreeAiQuestions
        let banked = subscription.accumulatedBonusAiQuestions
        let left = language.pick(
            hy: "Մնացել է \(total) հարց",
            ru: Self.russianLeft(total),
            en: total == 1 ? "1 question left" : "\(total) questions left"
        )
        guard banked > 0 else { return left }
        return left + language.pick(hy: " (\(banked) կուտակված)", ru: " (\(banked) в копилке)", en: " (\(banked) banked)")
    }

    /// «Остался 1 вопрос», «Осталось 3 вопроса», «Осталось 5 вопросов»
    private static func russianLeft(_ count: Int) -> String {
        let ones = count % 10
        let tens = count % 100
        if ones == 1 && tens != 11 { return "Остался \(count) вопрос" }
        if (2...4).contains(ones) && !(12...14).contains(tens) { return "Осталось \(count) вопроса" }
        return "Осталось \(count) вопросов"
    }

    // MARK: Вопросы закончились

    private var usedUpCard: some View {
        let daily = subscription.maxFreeDailyAiQueries
        return HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 3) {
                Text(language.pick(hy: "Այսօրվա հարցերը սպառվել են", ru: "Вопросы на сегодня закончились", en: "Today's questions are used up"))
                    .font(PaperFont.font(size: 15, weight: .semibold))
                    .foregroundColor(Paper.ink)
                    .fixedSize(horizontal: false, vertical: true)
                Text(language.pick(
                    hy: "Վաղը կլինի ևս \(daily)-ը։ Luys Premium-ով հարցերը շատ ավելի շատ են։",
                    ru: "Завтра будет ещё \(daily). С Luys Premium их гораздо больше.",
                    en: "\(daily) more tomorrow. Many more with Luys Premium."
                ))
                    .font(PaperFont.font(size: 13))
                    .foregroundColor(Paper.inkSecondary)
                    .lineSpacing(AIChatText.spacing(13, line: 1.4, language: language))
                    .fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityElement(children: .combine)
            Button(language.pick(hy: "Բացել", ru: "Открыть", en: "Open"), action: onOpenPaywall)
                .buttonStyle(LuysButtonStyle(isWide: false))
        }
        .padding(.vertical, 12)
        .padding(.leading, 17)
        .padding(.trailing, 13)
        .paperSheet(cornerRadius: 22, hasSnow: false)
        .overlay(
            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .strokeBorder(Paper.gold.opacity(0.5), lineWidth: 1)
                .allowsHitTesting(false)
        )
        .winterDrift(cornerRadius: 22)
    }
}
