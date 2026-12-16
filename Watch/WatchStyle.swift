import SwiftUI

/// Общий вид текста на экранах часов: стих и молитва выглядят одинаково
enum WatchStyle {
    static let gold = Color(red: 0.83, green: 0.69, blue: 0.43)

    static func textFont(_ language: AppLanguage) -> Font {
        language == .armenian
            ? .custom("NotoSerifArmenian-Regular", size: 17, relativeTo: .body)
            : .system(.body, design: .serif)
    }

    static func referenceFont(_ language: AppLanguage) -> Font {
        language == .armenian
            ? .custom("NotoSerifArmenian-Medium", size: 13, relativeTo: .footnote)
            : .system(.footnote, design: .serif)
    }

    /// Нажатие по кнопке языка перебирает языки по кругу
    static func next(after language: AppLanguage) -> AppLanguage {
        let all = AppLanguage.allCases
        let index = all.firstIndex(of: language) ?? 0
        return all[(index + 1) % all.count]
    }
}
