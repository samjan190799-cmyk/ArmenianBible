import SwiftUI

extension SettingsView {
    // MARK: - Настройки: викторина
    var quizRoundSection: some View {
        let language = selectedLanguage
        return LuysGroup(text: note("quiz_settings_section_desc"), language: language) {
            // 1. Количество вопросов по умолчанию
            LuysSetting(title: "quiz_default_count_title".localized(for: language)) {
                Picker("quiz_default_count_title", selection: Binding(
                    get: { quizDefaultCount },
                    set: { count in
                        Haptics.impact(.light)
                        quizDefaultCount = count
                        manager.setQuizDefaultQuestionCount(count)
                    }
                )) {
                    ForEach([5, 10, 15, 20], id: \.self) { count in
                        Text("\(count)").tag(count)
                    }
                }
                .pickerStyle(.segmented)
            }
            LuysDivider(inset: 16)

            // 2. Таймер на ответ
            LuysSetting(title: "quiz_timer_setting_title".localized(for: language)) {
                Picker("quiz_timer_setting_title", selection: Binding(
                    get: { quizTimerDuration },
                    set: { seconds in
                        Haptics.impact(.light)
                        quizTimerDuration = seconds
                        manager.setQuizTimerDuration(seconds)
                    }
                )) {
                    Text("quiz_timer_none".localized(for: language)).tag(0)
                    Text("quiz_timer_15s".localized(for: language)).tag(15)
                    Text("quiz_timer_30s".localized(for: language)).tag(30)
                }
                .pickerStyle(.segmented)
            }
            LuysDivider(inset: 16)

            // 3. Звуковые эффекты
            LuysToggleRow(
                symbol: "speaker.wave.2",
                pigment: .moss,
                title: "quiz_sound_title".localized(for: language),
                caption: "quiz_sound_desc".localized(for: language),
                isOn: Binding(
                    get: { quizSoundEnabled },
                    set: { newValue in
                        Haptics.impact(.light)
                        quizSoundEnabled = newValue
                        manager.setQuizSoundEffectsEnabled(newValue)
                    }
                )
            )
        }
    }

    /// Сброс статистики: отдельно от остального, чтобы не нажать случайно
    var quizStatsSection: some View {
        let language = selectedLanguage
        return LuysGroup(language: language) {
            Button {
                Haptics.impact(.soft)
                isShowingResetQuizAlert = true
            } label: {
                LuysRow(
                    title: "quiz_reset_stats_title".localized(for: language),
                    caption: "quiz_reset_stats_desc".localized(for: language),
                    titleSize: 16
                ) {
                    LuysIconNiche(symbol: "arrow.counterclockwise", pigment: .garnet)
                }
            }
            .buttonStyle(PaperRowButtonStyle())
        }
    }
}
