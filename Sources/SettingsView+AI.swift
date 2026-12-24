import SwiftUI

extension SettingsView {
    // MARK: - Настройки: Духовный Проводник
    // ИИ работает только через сервер приложения (cloudflare/ai-proxy): личные ключи и выбор провайдера убраны.
    // Здесь остаются богословский тон ответов, память и очистка истории бесед.

    var aiTheologicalToneSection: some View {
        let language = selectedLanguage
        return LuysGroup(
            title: "ai_theological_tone_title".localized(for: language),
            text: note("ai_theological_tone_desc"),
            language: language
        ) {
            ForEach(AITheologicalTone.allCases) { tone in
                LuysChoiceRow(
                    title: tone.localizedTitle(for: language),
                    caption: tone.localizedDesc(for: language),
                    symbol: tone.icon,
                    pigment: tone.pigment,
                    isSelected: selectedTheologicalTone == tone
                ) {
                    selectedTheologicalTone = tone
                    manager.setAITheologicalTone(tone)
                }
                if tone != AITheologicalTone.allCases.last {
                    LuysDivider(inset: 67)
                }
            }
        }
    }

    /// Память и указания (сам экран в AIMemoryView.swift) и очистка бесед
    var aiHistorySection: some View {
        let language = selectedLanguage
        let isEmpty = AIChatStore.shared.summaries.isEmpty
        return LuysGroup(language: language) {
            Button {
                Haptics.impact(.light)
                isShowingAIMemory = true
            } label: {
                LuysRow(title: "ai_memory_title".localized(for: language), caption: "ai_memory_settings_desc".localized(for: language), titleSize: 16) {
                    LuysIconNiche(symbol: "bookmark", pigment: .plum)
                }
            }
            .buttonStyle(PaperRowButtonStyle())
            LuysDivider(inset: 67)
            LuysRow(
                title: "ai_clear_chat_title".localized(for: language),
                caption: isEmpty ? "ai_clear_chat_desc".localized(for: language) : messagesText(AIChatStore.shared.totalMessageCount),
                titleSize: 16
            ) {
                LuysIconNiche(symbol: "bubble.left.and.bubble.right", pigment: .lapis)
            } trailing: {
                settingsAction("ai_clear_chat_btn".localized(for: language), isDanger: true) {
                    Haptics.impact(.soft)
                    isShowingClearAIChatAlert = true
                }
                .disabled(isEmpty)
            }
        }
    }

    private func messagesText(_ count: Int) -> String {
        let word = selectedLanguage == .russian
            ? LuysCount.russian(count, "сообщение", "сообщения", "сообщений")
            : "ai_chat_messages_count".localized(for: selectedLanguage)
        return "\(count) \(word)"
    }

    /// Кнопка-слово в конце строки: «Очистить», «Сбросить»
    func settingsAction(_ title: String, isDanger: Bool = false, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            SettingsActionLabel(title: title, isDanger: isDanger)
        }
        .buttonStyle(.plain)
    }
}

private struct SettingsActionLabel: View {
    let title: String
    let isDanger: Bool

    @Environment(\.isEnabled) private var isEnabled

    var body: some View {
        Text(title)
            .font(PaperFont.font(size: 14, weight: .semibold))
            .foregroundColor(isEnabled ? (isDanger ? Paper.cinnabar : Paper.gold) : Paper.inkTertiary)
            .multilineTextAlignment(.trailing)
            .lineLimit(2)
            .minimumScaleFactor(0.85)
            .frame(maxWidth: 110, minHeight: 44, alignment: .trailing)
            .contentShape(Rectangle())
    }
}

private extension AITheologicalTone {
    var pigment: LuysPigment {
        switch self {
        case .patristic: return .amber
        case .pastoral: return .garnet
        case .historical: return .lapis
        case .simple: return .moss
        }
    }
}
