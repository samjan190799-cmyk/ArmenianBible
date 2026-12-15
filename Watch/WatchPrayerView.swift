import SwiftUI

/// Экран молитвы на часах: открывается кнопкой на экране стиха и окошком «Молитвы» на циферблате
struct WatchPrayerView: View {
    /// Язык тот же, что на экране стиха: выбор хранится в одних и тех же настройках часов
    @AppStorage("app_language") private var languageRaw = AppLanguage.fromSystemSettings.rawValue

    private var language: AppLanguage {
        AppLanguage(rawValue: languageRaw) ?? .fromSystemSettings
    }

    var body: some View {
        // Раз в минуту перечитываем дату: после полуночи молитва сменится без перезапуска
        TimelineView(.everyMinute) { context in
            prayerScroll(WatchDailyPrayer.prayer(on: context.date))
        }
        .navigationTitle(WatchTitles.prayer(language))
    }

    private func prayerScroll(_ prayer: BibleVerse) -> some View {
        ScrollView {
            VStack(spacing: 10) {
                Text(prayer.text(for: language))
                    .font(WatchStyle.textFont(language))
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)

                Text(prayer.reference(for: language))
                    .font(WatchStyle.referenceFont(language))
                    .foregroundStyle(WatchStyle.gold)
                    .multilineTextAlignment(.center)

                Button {
                    languageRaw = WatchStyle.next(after: language).rawValue
                } label: {
                    Label(language.displayName, systemImage: "globe")
                        .font(.footnote)
                }
                .padding(.top, 6)
            }
            .frame(maxWidth: .infinity)
            .padding(.horizontal, 4)
        }
    }
}
