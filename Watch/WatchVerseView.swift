import SwiftUI

struct WatchVerseView: View {
    /// Язык стиха на часах. Пока человек не выбрал сам, берётся из настроек системы.
    /// Настройки телефона сюда не приходят: у часов своё хранилище
    @AppStorage("app_language") private var languageRaw = AppLanguage.fromSystemSettings.rawValue

    /// Экран молитвы открыт: кнопкой под стихом или нажатием на окошко «Молитвы» на циферблате
    @State private var isShowingPrayer = false

    private var language: AppLanguage {
        AppLanguage(rawValue: languageRaw) ?? .fromSystemSettings
    }

    var body: some View {
        NavigationStack {
            // Раз в минуту перечитываем дату: после полуночи стих сменится без перезапуска
            TimelineView(.everyMinute) { context in
                verseScroll(WatchDailyVerse.verse(on: context.date))
            }
            .navigationTitle("Luys")
            .navigationDestination(isPresented: $isShowingPrayer) {
                WatchPrayerView()
            }
        }
        // Окошки циферблата открывают приложение ссылкой luys://prayer или luys://verse
        .onOpenURL { url in
            isShowingPrayer = (url.host == "prayer")
        }
    }

    private func verseScroll(_ verse: BibleVerse) -> some View {
        ScrollView {
            VStack(spacing: 10) {
                Text(verse.text(for: language))
                    .font(WatchStyle.textFont(language))
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)

                Text(verse.reference(for: language))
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

                Button {
                    isShowingPrayer = true
                } label: {
                    Label(WatchTitles.prayer(language), systemImage: "hands.sparkles.fill")
                        .font(.footnote)
                }
            }
            .frame(maxWidth: .infinity)
            .padding(.horizontal, 4)
        }
    }
}
