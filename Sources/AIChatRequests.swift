import Foundation

// MARK: - Готовые вопросы чата
// На экране стоит короткий вопрос, а ИИ вместе с ним получает точное задание. Оно находится по словам самого вопроса,
// поэтому не теряется, когда неудачный вопрос повторяют, даже после перезапуска приложения.

/// Чего ждём от ИИ. Задание написано по-английски: так он понимает точнее
struct AIChatTask {
    let text: String
    /// Сколько стихов просим
    var verseCount = 1
}

enum AIChatRequest {
    /// Задание к готовому вопросу; у вопроса своими словами nil
    static func task(for question: String) -> AIChatTask? {
        for language in AppLanguage.allCases {
            if let followUp = AIFollowUp.allCases.first(where: { $0.title(for: language) == question }) {
                return followUp.task
            }
        }
        return AIVerseQuestion.task(for: question)
    }
}

// MARK: - Темы на начальном экране

enum AIChatTopic: String, CaseIterable, Identifiable {
    case fear, forgiveness, peace, hope, trials

    var id: String { rawValue }

    func title(for language: AppLanguage) -> String {
        switch self {
        case .fear: return language.pick(hy: "Վախ", ru: "Страх", en: "Fear")
        case .forgiveness: return language.pick(hy: "Ներում", ru: "Прощение", en: "Forgiveness")
        case .peace: return language.pick(hy: "Խաղաղություն", ru: "Мир", en: "Peace")
        case .hope: return language.pick(hy: "Հույս", ru: "Надежда", en: "Hope")
        case .trials: return language.pick(hy: "Փորձություն", ru: "Испытания", en: "Trials")
        }
    }

    func question(for language: AppLanguage) -> String {
        switch self {
        case .fear: return "q_fear".localized(for: language)
        case .forgiveness: return "q_forgive".localized(for: language)
        case .peace: return "q_peace".localized(for: language)
        case .hope: return "q_hope".localized(for: language)
        case .trials: return "q_trials".localized(for: language)
        }
    }

    var symbol: String {
        switch self {
        case .fear: return "shield"
        case .forgiveness: return "heart"
        case .peace: return "bird"
        case .hope: return "sunrise"
        case .trials:
            // Горы появились в iOS 16.1
            if #available(iOS 16.1, *) { return "mountain.2" }
            return "flame"
        }
    }

    /// Краска ниши вверху и внизу
    var pigment: (top: UInt32, bottom: UInt32) {
        switch self {
        case .fear: return (0x24488A, 0x15294F)
        case .forgiveness: return (0x7E2226, 0x3C1014)
        case .peace: return (0x2C5646, 0x173027)
        case .hope: return (0xA3672A, 0x5A3414)
        case .trials: return (0x5A3A5E, 0x301F35)
        }
    }
}

// MARK: - Продолжения под ответом

enum AIFollowUp: String, CaseIterable, Identifiable {
    case prayer
    case moreVerses = "more_verses"
    case today

    var id: String { rawValue }

    func title(for language: AppLanguage) -> String {
        switch self {
        case .prayer: return language.pick(hy: "Աղոթք այս մասին", ru: "Молитва об этом", en: "A prayer about this")
        case .moreVerses: return language.pick(hy: "Ուրիշ տողեր", ru: "Ещё стихи", en: "More verses")
        case .today: return language.pick(hy: "Ի՞նչ անել այսօր", ru: "Что сделать сегодня?", en: "What can I do today?")
        }
    }

    /// Что предложить под ответом. Только что выбранное не повторяем, но стихов можно просить ещё и ещё
    static func offered(after question: String?) -> [AIFollowUp] {
        allCases.filter { item in
            item == .moreVerses || !AppLanguage.allCases.contains { item.title(for: $0) == question }
        }
    }

    fileprivate var task: AIChatTask {
        switch self {
        case .prayer:
            return AIChatTask(text: "Instead of an explanation write a short prayer about the topic of the previous conversation: in the first person, 60 to 120 words, simple and warm, addressed to God, ending with Amen. Add no commentary.")
        case .moreVerses:
            return AIChatTask(text: "Give three more Bible verses about the topic of the previous conversation, none of those already quoted there. Then explain in two or three sentences what unites them.", verseCount: 3)
        case .today:
            return AIChatTask(text: "Suggest two or three small, concrete steps this person can take today, based on the previous answer: a numbered list, one or two sentences per step.")
        }
    }
}

// MARK: - Вопрос о стихе дня

enum AIVerseQuestion {
    private static func opening(for language: AppLanguage) -> String {
        language.pick(hy: "Ի՞նչ է մեզ ասում այս տողը", ru: "Что говорит нам этот стих?", en: "What does this verse tell us?")
    }

    /// Вопрос с местом по счёту Библии приложения; nil, если это молитва или строка не из Библии.
    /// Место берётся из английской подписи: в русских подписях готовых цитат псалмы идут по русскому счёту
    static func text(about verse: BibleVerse, language: AppLanguage) -> String? {
        let real = AIChatVerses.shown(verse)
        guard AIChatVerses.isFromBible(real), let place = QuotedVerseFinder.place(in: real.refEn) else { return nil }
        return "\(opening(for: language))\n\(passage(place).reference(for: language))"
    }

    /// Сам стих ИИ получает словами: по одному номеру он мог бы взять другой псалом
    fileprivate static func task(for question: String) -> AIChatTask? {
        for language in AppLanguage.allCases {
            let start = opening(for: language)
            guard question.hasPrefix(start) else { continue }
            let reference = question.dropFirst(start.count).trimmingCharacters(in: .whitespacesAndNewlines)
            guard let place = QuotedVerseFinder.place(in: reference) else { return nil }
            let verse = passage(place)
            let text = verse.text(for: language)
            guard !text.isEmpty else { return nil }
            return AIChatTask(text: "The question is about this verse: \"\(text)\" (\(verse.reference(for: .english))). Quote exactly this verse and explain it.")
        }
        return nil
    }

    private static func passage(_ place: QuotedVerseFinder.Place) -> PathPassage {
        PathPassage(bookId: place.bookId, chapter: place.chapter, verseFrom: place.verseFrom, verseTo: place.verseTo)
    }
}
