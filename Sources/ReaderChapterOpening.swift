import CoreGraphics
import Foundation

// MARK: - Начало главы по-книжному

/// Из первого стиха главы: надписание псалма, буква для буквицы и слова, которые пишутся киноварью.
/// Сам стих не меняется: буква под буквицей остаётся в тексте, только невидимой, поэтому при копировании
/// и в VoiceOver он целый.
struct ChapterOpening: Equatable {
    /// Надписание псалма без скобок. В русском и английском переводах оно стоит в начале первого стиха: «[Псалом Давида.] …»
    let superscription: String?
    /// Первый стих без надписания
    let body: String
    /// Что рисует буквица: букву и знак сразу за ней («Ո՜», «О,»). Без буквы этот знак повис бы в начале строки
    let letter: String
    /// Сколько знаков (UTF-16) в начале `body` закрывает буквица: кавычка перед буквой, сама буква, её знак и пробел за ними
    let hiddenLength: Int
    /// Сколько знаков (UTF-16) после них пишется киноварью
    let rubricLength: Int

    /// nil, если в начале стиха нет буквы: такая глава начнётся с обычного номера
    init?(firstVerse: String) {
        var text = firstVerse.trimmingCharacters(in: .whitespacesAndNewlines)
        var title: String?
        if text.hasPrefix("["), let close = text.firstIndex(of: "]") {
            let inside = text[text.index(after: text.startIndex)..<close].trimmingCharacters(in: .whitespaces)
            let rest = text[text.index(after: close)...].trimmingCharacters(in: .whitespaces)
            if !inside.isEmpty, rest.contains(where: { $0.isLetter }) {
                title = inside
                text = rest
            }
        }

        let characters = Array(text)
        // Перед буквой бывает кавычка или тире; если там что-то длиннее, буквица не нужна
        guard let first = characters.firstIndex(where: { $0.isLetter }), first <= 3 else { return nil }

        var hidden = first + 1
        while hidden < characters.count, hidden <= first + 2, Self.isMark(characters[hidden]) {
            hidden += 1
        }
        let mark = String(characters[(first + 1)..<hidden])
        let capital = String(characters[first]).uppercased()
        let initial = capital.count == 1 ? capital : String(characters[first])

        // Слово из одной буквы («В начале»): пробел прячется вместе с ней, иначе строка начнётся с отступа
        while hidden < characters.count, characters[hidden].isWhitespace {
            hidden += 1
        }
        guard hidden < characters.count else { return nil }

        superscription = title
        body = text
        letter = initial + mark
        hiddenLength = String(characters[0..<hidden]).utf16.count
        rubricLength = String(characters[hidden..<Self.rubricEnd(in: characters, from: hidden)]).utf16.count
    }

    /// Знак, который принадлежит букве: армянские ՛ ՜ ՞, апостроф, запятая
    private static func isMark(_ character: Character) -> Bool {
        !character.isLetter && !character.isNumber && !character.isWhitespace
    }

    /// Киноварью идут остаток первого слова и следующие за ним: примерно до двенадцати знаков, а если раньше
    /// встретилась запятая или точка, то до неё. Последнее слово не берётся, если с ним выходит слишком длинно
    private static func rubricEnd(in characters: [Character], from start: Int) -> Int {
        var end = start
        var cursor = start
        while cursor < characters.count {
            var wordEnd = cursor
            while wordEnd < characters.count, !characters[wordEnd].isWhitespace {
                wordEnd += 1
            }
            let length = wordEnd - start
            if end > start, length > 24 { break }
            end = wordEnd

            let last = characters[wordEnd - 1]
            // На тире не останавливаемся: «Господь — Пастырь»
            if !"—–-".contains(last) {
                if length >= 12 { break }
                if length >= 6, ",.;:!?։՝`…»)․".contains(last) { break }
            }

            cursor = wordEnd
            while cursor < characters.count, characters[cursor].isWhitespace {
                cursor += 1
            }
        }
        return end
    }
}

// MARK: - Ритм строк

/// Размеры текста главы. Всё считается от кегля, поэтому буквица при любом размере текста занимает ровно три строки
struct ReaderTypeMetrics: Equatable {
    let fontSize: CGFloat

    /// Высота строки без просвета. Задаётся жёстко: у армянского шрифта строка сама по себе выше,
    /// и переводы на разных языках шли бы с разным шагом
    var lineHeight: CGFloat { (fontSize * 1.2).rounded(.up) }
    /// От строки до строки: 28,5 при обычном размере текста (18)
    var lineStep: CGFloat { (fontSize * 3.16).rounded() / 2 }
    /// Просвет между стихами, сверх просвета между строками
    var verseGap: CGFloat { (fontSize * 0.6).rounded() }

    /// Сторона буквицы: от верха первой строки до низа третьей
    var initialSide: CGFloat { lineStep * 2 + lineHeight + 1 }
    /// Вырез в тексте под буквицу. Чуть короче её самой: строка, которая начинается у самого низа буквицы
    /// (после двух коротких стихов), должна встать под неё, а не рядом
    var initialCut: CGSize { CGSize(width: initialSide + 12, height: initialSide - 3) }

    /// На столько поле текста шире колонки с каждой стороны: иначе скруглённый край маркера срезается
    static let sideInset: CGFloat = 4
    /// Шире колонка не растёт: на iPad строка во весь экран слишком длинная для чтения
    static let columnWidth: CGFloat = 680
}
