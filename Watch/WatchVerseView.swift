import SwiftUI

struct WatchVerseView: View {
    /// Язык стиха на часах. Пока человек не выбрал сам, берётся из настроек системы.
    /// Настройки телефона сюда не приходят: у часов своё хранилище
    @AppStorage("app_language") private var languageRaw = AppLanguage.fromSystemSettings.rawValue

    private var language: AppLanguage {
        AppLanguage(rawValue: languageRaw) ?? .fromSystemSettings
    }

    private static let gold = Color(red: 0.83, green: 0.69, blue: 0.43)

    var body: some View {
        NavigationStack {
            // Раз в минуту перечитываем дату: после полуночи стих сменится без перезапуска
            TimelineView(.everyMinute) { context in
                verseScroll(WatchDailyVerse.verse(on: context.date))
            }
            .navigationTitle("Luys")
        }
    }

    private func verseScroll(_ verse: BibleVerse) -> some View {
        ScrollView {
            VStack(spacing: 10) {
                Text(verse.text(for: language))
                    .font(textFont)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)

                Text(verse.reference(for: language))
                    .font(referenceFont)
                    .foregroundStyle(Self.gold)
                    .multilineTextAlignment(.center)

                Button {
                    languageRaw = next(after: language).rawValue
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

    private var textFont: Font {
        language == .armenian
            ? .custom("NotoSerifArmenian-Regular", size: 17, relativeTo: .body)
            : .system(.body, design: .serif)
    }

    private var referenceFont: Font {
        language == .armenian
            ? .custom("NotoSerifArmenian-Medium", size: 13, relativeTo: .footnote)
            : .system(.footnote, design: .serif)
    }

    /// Нажатие по кнопке языка перебирает языки по кругу
    private func next(after language: AppLanguage) -> AppLanguage {
        let all = AppLanguage.allCases
        let index = all.firstIndex(of: language) ?? 0
        return all[(index + 1) % all.count]
    }
}
