import SwiftUI

// MARK: - Настройки: какой армянский текст молитвы показывать
// Блок стоит в «Духовных напоминаниях» и виден только при армянском интерфейсе (в русском и английском молитва на языке интерфейса),
// как и выбор перевода Библии в настройках языка. Два пункта: «современный армянский» и «грабар» (PrayerHoursTexts.swift).
struct PrayerTextRegisterCard: View {
    let language: AppLanguage

    @ObservedObject private var settings = PrayerTextSettings.shared

    private var selection: Binding<PrayerTextRegister> {
        Binding(
            get: { settings.register },
            set: { newValue in
                Haptics.impact(.soft)
                settings.select(newValue)
            }
        )
    }

    var body: some View {
        LuysGroup(
            title: "prayer_text_title".localized(for: language),
            text: "prayer_text_desc".localized(for: language),
            language: language,
            isSheet: false
        ) {
            Picker("prayer_text_title", selection: selection) {
                ForEach(PrayerTextRegister.allCases) { option in
                    Text(option.title(for: language)).tag(option)
                }
            }
            .pickerStyle(.segmented)
        }
    }
}
