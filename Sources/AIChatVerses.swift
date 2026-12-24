import Foundation

// MARK: - Стихи ответа из Библии приложения
/// ИИ только называет стих, а в чат идёт настоящий текст из офлайн-Библии, сразу на всех языках: поэтому подпись открывает главу,
/// стих сохраняется в Избранное, а при смене языка меняется и он. Какой стих назван, решает QuotedVerseFinder.swift
enum AIChatVerses {
    /// Стихи нового ответа. Если в Библии не нашлось ни одного, остаются слова самого ИИ: чат покажет их обычным текстом,
    /// без арки и без ссылки. Читает базу, вызывать не на главном потоке
    static func verses(for quotes: [AIAnswerParser.Quote], language: AppLanguage) -> [BibleVerse] {
        let bible = library(for: language)
        var places: [QuotedVerseFinder.Place] = []
        for quote in quotes {
            if let place = QuotedVerseFinder.find(quote: quote.text, code: quote.code, reference: quote.reference, in: bible),
               !places.contains(place) {
                places.append(place)
            }
        }
        let found = places.compactMap { verse(at: $0) }
        guard found.isEmpty, let quote = quotes.first else { return found }
        return [BibleVerse(
            textHy: language == .armenian ? quote.text : "",
            textRu: language == .russian ? quote.text : "",
            textEn: language == .english ? quote.text : "",
            refHy: language == .armenian ? quote.reference : "",
            refRu: language == .russian ? quote.reference : "",
            refEn: language == .english ? quote.reference : ""
        )]
    }

    /// Есть на всех языках — значит из Библии приложения. Слова ИИ записаны только на языке ответа,
    /// а в самых старых беседах одни и те же на всех трёх
    static func isFromBible(_ verse: BibleVerse) -> Bool {
        !verse.textRu.isEmpty && !verse.textEn.isEmpty && verse.textRu != verse.textEn
    }

    /// Найденное для старых ответов помнится, пока открыто приложение; сама история не переписывается
    private static var resolved: [UUID: BibleVerse] = [:]

    /// Стих сохранённого ответа. В беседах прежних версий лежат слова ИИ: настоящий стих ищется при показе.
    /// Только с главного потока
    static func shown(_ verse: BibleVerse) -> BibleVerse {
        if isFromBible(verse) { return verse }
        if let known = resolved[verse.id] { return known }
        var result = verse
        if let text = [verse.textHy, verse.textRu, verse.textEn].first(where: { !$0.isEmpty }) {
            let language = spokenLanguage(of: text)
            let quote = AIAnswerParser.Quote(text: text, reference: verse.reference(for: language), code: nil)
            if let real = verses(for: [quote], language: language).first, isFromBible(real) {
                result = real
            }
        }
        resolved[verse.id] = result
        return result
    }

    /// Слова ИИ обычной строкой: «…» (подпись). Для стиха, которого в Библии приложения не нашлось
    static func words(of verse: BibleVerse) -> String? {
        let editions = [(verse.textHy, verse.refHy), (verse.textRu, verse.refRu), (verse.textEn, verse.refEn)]
        guard let (text, reference) = editions.first(where: { !$0.0.isEmpty }) else { return nil }
        let quoted = spokenLanguage(of: text) == .english ? "\u{201C}\(text)\u{201D}" : "«\(text)»"
        return reference.isEmpty ? quoted : "\(quoted) (\(reference))"
    }

    // MARK: Библия приложения

    private static func library(for language: AppLanguage) -> QuotedVerseFinder.Library {
        QuotedVerseFinder.Library(
            texts: { bookId, chapter, verse in
                guard let row = BibleDatabase.shared.getVerseText(bookId: bookId, chapter: chapter, verse: verse) else { return [] }
                switch language {
                case .armenian: return [row.textHyArarat, row.textHy]
                case .russian: return [row.textRu]
                case .english: return [row.textEn]
                }
            },
            search: { words in
                BibleDatabase.shared.search(query: words, language: language).map {
                    QuotedVerseFinder.Place(bookId: $0.bookId, chapter: $0.chapter, verseFrom: $0.verseNumber, verseTo: $0.verseNumber)
                }
            }
        )
    }

    private static func verse(at place: QuotedVerseFinder.Place) -> BibleVerse? {
        let rows = (place.verseFrom...place.verseTo).compactMap {
            BibleDatabase.shared.getVerseText(bookId: place.bookId, chapter: place.chapter, verse: $0)
        }
        guard !rows.isEmpty else { return nil }
        let passage = PathPassage(bookId: place.bookId, chapter: place.chapter, verseFrom: place.verseFrom, verseTo: place.verseTo)
        func text(_ edition: KeyPath<BibleVerseText, String>) -> String {
            rows.map { withoutTitle($0[keyPath: edition]) }.filter { !$0.isEmpty }.joined(separator: " ")
        }
        return BibleVerse(
            textHy: text(\.textHy),
            textHyArarat: text(\.textHyArarat),
            textRu: text(\.textRu),
            textEn: text(\.textEn),
            refHy: passage.reference(for: .armenian),
            refRu: passage.reference(for: .russian),
            refEn: passage.reference(for: .english)
        )
    }

    /// Надписание псалма («[Псалом Давида.] …») к самому стиху не относится
    private static func withoutTitle(_ text: String) -> String {
        guard text.hasPrefix("[") else { return text }
        return ChapterOpening(firstVerse: text)?.body ?? text
    }

    /// Язык слов по первой букве
    private static func spokenLanguage(of text: String) -> AppLanguage {
        for scalar in text.unicodeScalars {
            switch scalar.value {
            case 0x0531...0x0587: return .armenian
            case 0x0400...0x04FF: return .russian
            case 0x0041...0x005A, 0x0061...0x007A: return .english
            default: continue
            }
        }
        return .english
    }
}
