import SwiftUI

// MARK: - Настройки: какой армянский текст молитвы показывать
// Блок стоит в «Духовных напоминаниях» и виден только при армянском интерфейсе (в русском и английском молитва на языке интерфейса),
// как и выбор перевода Библии в настройках языка. Два пункта: «современный армянский» и «грабар» (PrayerHoursTexts.swift).
struct PrayerTextRegisterCard: View {
    let language: AppLanguage
    let accentColor: Color
    let titleColor: Color
    let cardColor: Color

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
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 6) {
                Image(systemName: "text.book.closed")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundColor(accentColor)
                Text("prayer_text_title".localized(for: language))
                    .font(PaperFont.font(size: 13, weight: .semibold))
                    .foregroundColor(titleColor)
            }

            Text("prayer_text_desc".localized(for: language))
                .font(PaperFont.font(size: 11.5))
                .foregroundColor(Paper.inkSecondary)
                .lineSpacing(3)

            Picker("prayer_text_title", selection: selection) {
                ForEach(PrayerTextRegister.allCases) { option in
                    Text(option.title(for: language)).tag(option)
                }
            }
            .pickerStyle(.segmented)
            .tint(accentColor)
        }
        .padding(12)
        .background(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(cardColor)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .stroke(Paper.ink.opacity(0.08), lineWidth: 1)
        )
    }
}
