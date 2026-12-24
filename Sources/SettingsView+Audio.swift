import SwiftUI

extension SettingsView {
    // MARK: - Настройки: аудиоплеер Нарекаци
    var narekAudioSection: some View {
        let language = selectedLanguage
        return LuysGroup(text: note("narek_audio_settings_desc"), language: language) {
            // 1. Скорость воспроизведения
            LuysSetting(
                title: "narek_playback_rate_title".localized(for: language),
                text: "narek_playback_rate_desc".localized(for: language)
            ) {
                Picker("narek_playback_rate_title", selection: Binding(
                    get: { narekPlayer.playbackRate },
                    set: { rate in
                        Haptics.impact(.light)
                        narekPlayer.setPlaybackRate(rate)
                    }
                )) {
                    Text("narek_playback_rate_08".localized(for: language)).tag(0.8)
                    Text("narek_playback_rate_10".localized(for: language)).tag(1.0)
                    Text("narek_playback_rate_125".localized(for: language)).tag(1.25)
                }
                .pickerStyle(.segmented)
            }
            LuysDivider(inset: 16)

            // 2. Таймер сна
            LuysSetting(
                title: sleepTimerTitle,
                text: "narek_sleep_timer_desc".localized(for: language)
            ) {
                FlowLayout(spacing: 8, lineSpacing: 0) {
                    ForEach(NarekSleepTimerOption.allCases) { option in
                        LuysChip(title: option.title(for: language), isSelected: narekPlayer.sleepTimerOption == option) {
                            narekPlayer.setSleepTimer(option)
                        }
                    }
                }
            }
            LuysDivider(inset: 16)

            // 3. Автопереход к следующей главе
            LuysToggleRow(
                symbol: "repeat",
                pigment: .moss,
                title: "narek_autoplay_next_title".localized(for: language),
                caption: "narek_autoplay_next_desc".localized(for: language),
                isOn: Binding(
                    get: { narekPlayer.autoPlayNextChapter },
                    set: { newValue in
                        Haptics.impact(.light)
                        narekPlayer.setAutoPlayNextChapter(newValue)
                    }
                )
            )
        }
    }

    /// Пока таймер идёт, рядом с названием видно, сколько осталось
    private var sleepTimerTitle: String {
        let title = "narek_sleep_timer_title".localized(for: selectedLanguage)
        let remaining = narekPlayer.sleepTimerRemainingSeconds
        guard remaining > 0 else { return title }
        return title + " · " + String(format: "%02d:%02d", remaining / 60, remaining % 60)
    }
}
