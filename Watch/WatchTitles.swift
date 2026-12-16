import Foundation

/// Подписи на часах: в приложении и в окошках циферблата.
/// Строки на трёх языках взяты из строк приложения для iPhone, а не придуманы заново
enum WatchTitles {
    static func verse(_ language: AppLanguage) -> String {
        switch language {
        case .armenian: return "Օրվա տողը"
        case .russian: return "Стих дня"
        case .english: return "Verse of the day"
        }
    }

    static func prayer(_ language: AppLanguage) -> String {
        switch language {
        case .armenian: return "Աղոթքներ"
        case .russian: return "Молитвы"
        case .english: return "Prayers"
        }
    }
}
