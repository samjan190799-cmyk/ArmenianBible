import Foundation

// MARK: - Что человек ввёл в строку поиска: ссылка на место Писания или слова из стиха
// Чистая логика без базы и без интерфейса: её гоняют тесты в Tests/ScriptureSearchTests (CI «Scripture Search»).
// Названия книг для разбора записаны здесь (все три языка, сокращения, написания старого армянского),
// а не читаются из bible.db: так разбор можно проверить без приложения. Тест сверяет их с названиями из базы.

/// Место в Писании, разобранное из записи вроде «Ин 3:16-18», «1 Кор 13», «Быт 1»
struct ParsedScriptureReference: Equatable {
    /// Номер книги в bible.db (1…66)
    let bookId: Int
    let chapter: Int
    /// Первый стих; nil — записана только глава
    let verse: Int?
    /// Конец диапазона: глава («Быт 1-3», «Ин 3:16-4:2»)
    let endChapter: Int?
    /// Конец диапазона: стих («Ин 3:16-18»)
    let endVerse: Int?

    /// «Иоанна 3:16–18», «Бытие 1–3», «Бытие 1:1–2:3»
    func label(bookName: String) -> String {
        var text = "\(bookName) \(chapter)"
        if let verse = verse {
            text += ":\(verse)"
            if let endChapter = endChapter {
                text += "–\(endChapter)"
                if let endVerse = endVerse { text += ":\(endVerse)" }
            } else if let endVerse = endVerse {
                text += "–\(endVerse)"
            }
        } else if let endChapter = endChapter {
            text += "–\(endChapter)"
        }
        return text
    }
}

/// Как понята запись в поле поиска
enum ScriptureQuery: Equatable {
    /// Не ссылка: искать по тексту стихов
    case text
    /// Полная ссылка: книга и глава (стих и конец диапазона по желанию)
    case reference(ParsedScriptureReference)
    /// Книга понятна, но такой главы в ней нет («Ин 30»)
    case chapterOutOfRange(bookId: Int, chapter: Int)
    /// Название книги записано не целиком или подходит нескольким книгам: подсказки.
    /// chapter и verse — числа, которые человек уже ввёл после названия («Ио 3»)
    case books(ids: [Int], chapter: Int?, verse: Int?)
}

enum ScriptureQueryParser {
    /// Сколько подсказок книг показывать
    static let maxSuggestions = 8

    // MARK: Данные

    /// Число глав в каждой книге (по порядку книг 1…66). Тест сверяет с bible.db.
    static let chaptersCounts: [Int] = [
        50, 40, 27, 36, 34, 24, 21, 4, 31, 24, 22, 25, 29, 36, 10, 13, 10, 42, 150, 31, 12, 8,
        66, 52, 5, 48, 12, 14, 3, 9, 1, 4, 7, 3, 3, 3, 2, 14, 4,
        28, 16, 24, 21, 28, 16, 16, 13, 6, 6, 4, 4, 5, 3, 6, 4, 3, 1, 13, 5, 5, 3, 5, 1, 1, 1, 22
    ]

    static func chaptersCount(bookId: Int) -> Int? {
        guard bookId >= 1, bookId <= chaptersCounts.count else { return nil }
        return chaptersCounts[bookId - 1]
    }

    /// Названия книг: «номер | русские | английские | армянские». Число перед названием («1 Кор», «2 Թագ») — номер книги в серии.
    /// Номера по Синодальной нумерации, как в bible.db: 1–4 Царств это 1–2 Самуила и 1–2 Царей.
    private static let aliasText = """
    1|Бытие,Быт,Бт|Genesis,Gen,Ge,Gn|Ծննդոց,Ծն,Ծննդ
    2|Исход,Исх|Exodus,Ex,Exod,Exo|Ելք,Ելից
    3|Левит,Лев,Лв|Leviticus,Lev,Le,Lv|Ղևտական,Ղև,Ղևտ,Ղեւտացոց,Ղեւ
    4|Числа,Числ,Чис,Чс|Numbers,Num,Nu,Nm,Nb|Թվեր,Թվ,Թիվ,Թուոց
    5|Второзаконие,Втор,Вт|Deuteronomy,Deut,Dt,De|Երկրորդ Օրենք,Երկրորդ Օրինաց,2 Օր,2 Օրենք,2 Օրինաց
    6|Иисус Навин,Иисуса Навина,Навин,Нав|Joshua,Josh,Jos,Jsh|Հեսու,Հես,Յեսու
    7|Судьи,Суд,Сд|Judges,Judg,Jdg,Jg|Դատավորներ,Դատ,Դատաւորաց
    8|Руфь,Руф,Рф|Ruth,Ru,Rth|Հռութ,Հռ
    9|1 Царств,1 Цар,1 Царей|1 Samuel,1 Sam,1 Sm,1 Sa|1 Թագավորներ,1 Թագ,1 Թագաւորաց
    10|2 Царств,2 Цар,2 Царей|2 Samuel,2 Sam,2 Sm,2 Sa|2 Թագավորներ,2 Թագ,2 Թագաւորաց
    11|3 Царств,3 Цар,3 Царей|1 Kings,1 Kgs,1 Ki|3 Թագավորներ,3 Թագ,3 Թագաւորաց
    12|4 Царств,4 Цар,4 Царей|2 Kings,2 Kgs,2 Ki|4 Թագավորներ,4 Թագ,4 Թագաւորաց
    13|1 Паралипоменон,1 Пар,1 Паралип,1 Хроник|1 Chronicles,1 Chron,1 Chr,1 Ch|1 Մնացորդաց,1 Մն,1 Մնաց
    14|2 Паралипоменон,2 Пар,2 Паралип,2 Хроник|2 Chronicles,2 Chron,2 Chr,2 Ch|2 Մնացորդաց,2 Մն,2 Մնաց
    15|Ездра,Ездр,Езд|Ezra,Ezr|Եզրաս,Եզր
    16|Неемия,Неем|Nehemiah,Neh,Ne|Նեեմիա,Նեե,Նէեմիա
    17|Есфирь,Есф|Esther,Esth,Est|Եսթեր,Եսթ
    18|Иов|Job,Jb|Հոբ,Յոբ
    19|Псалтирь,Псалом,Псалмы,Пс,Псл|Psalms,Psalm,Ps,Psa,Pss|Սաղմոսներ,Սաղմոս,Սաղ,Սաղմոսք
    20|Притчи,Притч,Прит,Пр|Proverbs,Prov,Pr,Prv|Առակներ,Առակաց,Առ,Առակք
    21|Екклесиаст,Экклесиаст,Эккл,Еккл|Ecclesiastes,Eccl,Eccles,Ecc,Qoh|Ժողովող,Ժող
    22|Песнь Песней,Песня Песней,Песн,Песни|Song of Solomon,Song of Songs,Song,SoS,Cant,Canticles|Երգ Երգոց,Երգ
    23|Исаия,Исайя,Ис,Иса|Isaiah,Isa|Եսայի,Ես,Եսայիա
    24|Иеремия,Иер,Иерем|Jeremiah,Jer,Je|Երեմիա,Եր
    25|Плач Иеремии,Плач,Пл|Lamentations,Lam,La|Ողբ,Ողբք
    26|Иезекииль,Иез,Иезек|Ezekiel,Ezek,Eze,Ez|Եզեկիել,Եզ,Եզեկիէլ
    27|Даниил,Дан|Daniel,Dan,Dn|Դանիել,Դան,Դանիէլ
    28|Осия,Ос|Hosea,Hos,Ho|Օսեե,Օս,Ովսէ,Ովսե
    29|Иоиль,Иоил|Joel,Jl|Հովել,Հով,Յովէլ
    30|Амос,Ам|Amos|Ամովս,Ամ
    31|Авдий,Авд|Obadiah,Obad,Ob|Աբդիու,Աբդ
    32|Иона|Jonah,Jon,Jnh|Հովնան,Հովն,Յովնան
    33|Михей,Мих|Micah,Mic,Mc|Միքիա,Միք
    34|Наум|Nahum,Nah,Na|Նավում,Նավ,Նաւում
    35|Аввакум,Авв|Habakkuk,Hab,Hb|Ամբակում,Ամբ
    36|Софония,Соф|Zephaniah,Zeph,Zep,Zp|Սոփոնիա,Սոփ
    37|Аггей,Агг|Haggai,Hag,Hg|Անգեե,Անգ,Անգէ
    38|Захария,Зах|Zechariah,Zech,Zec,Zc|Զաքարիա,Զաք
    39|Малахия,Мал|Malachi,Mal,Ml|Մաղաքիա,Մաղ
    40|Матфея,Матфей,Мф,Мат,Матф|Matthew,Matt,Mt|Մատթեոս,Մատթ,Մատթէոս,Մտ
    41|Марка,Марк,Мк,Мр|Mark,Mk,Mr,Mrk|Մարկոս,Մարկ,Մկ
    42|Луки,Лука,Лк,Лук|Luke,Lk,Lu|Ղուկաս,Ղուկ,Ղկ
    43|Иоанна,Иоанн,Ин|John,Jn,Jhn|Հովհաննես,Հովհ,Հովհաննէս,Յովհաննէս
    44|Деяния,Деян,Деяния апостолов,Деяния святых апостолов|Acts,Ac|Գործք Առաքելոց,Գործք,Գործ
    45|Римлянам,Рим,Римл|Romans,Rom,Ro,Rm|Հռոմեացիներ,Հռոմ,Հռոմեացիս,Հռովմայեցիս
    46|1 Коринфянам,1 Кор,1 Коринф|1 Corinthians,1 Cor,1 Co|1 Կորնթացիներ,1 Կոր,1 Կորնթացիս
    47|2 Коринфянам,2 Кор,2 Коринф|2 Corinthians,2 Cor,2 Co|2 Կորնթացիներ,2 Կոր,2 Կորնթացիս
    48|Галатам,Гал|Galatians,Gal,Ga|Գաղատացիներ,Գաղ,Գաղատացիս
    49|Ефесянам,Еф,Ефес|Ephesians,Eph,Ep|Եփեսացիներ,Եփ,Եփեսացիս
    50|Филиппийцам,Флп,Фил,Филип|Philippians,Phil,Php|Փիլիպպեցիներ,Փիլ,Փիլիպպեցիս
    51|Колоссянам,Кол,Колос|Colossians,Col|Կողոսացիներ,Կող,Կողոսացիս
    52|1 Фессалоникийцам,1 Фес,1 Фесс|1 Thessalonians,1 Thess,1 Thes,1 Th|1 Թեսաղոնիկեցիներ,1 Թես,1 Թեսաղոնիկեցիս
    53|2 Фессалоникийцам,2 Фес,2 Фесс|2 Thessalonians,2 Thess,2 Thes,2 Th|2 Թեսաղոնիկեցիներ,2 Թես,2 Թեսաղոնիկեցիս
    54|1 Тимофею,1 Тим|1 Timothy,1 Tim,1 Ti|1 Տիմոթեոս,1 Տիմ,1 Տիմոթէոս
    55|2 Тимофею,2 Тим|2 Timothy,2 Tim,2 Ti|2 Տիմոթեոս,2 Տիմ,2 Տիմոթէոս
    56|Титу,Тит|Titus,Tit|Տիտոս,Տիտ
    57|Филимону,Флм,Филим|Philemon,Phlm,Phm,Philem|Փիլիմոն,Փիլիմ
    58|Евреям,Евр|Hebrews,Heb|Եբրայեցիներ,Եբր,Եբրայեցիս
    59|Иакова,Иаков,Иак|James,Jas,Jm|Հակոբոս,Հակ,Յակոբոս
    60|1 Петра,1 Пет,1 Петр|1 Peter,1 Pet,1 Pe,1 Pt|1 Պետրոս,1 Պետ
    61|2 Петра,2 Пет,2 Петр|2 Peter,2 Pet,2 Pe,2 Pt|2 Պետրոս,2 Պետ
    62|1 Иоанна,1 Ин,1 Иоанн,1 Иоан|1 John,1 Jn,1 Jhn|1 Հովհաննես,1 Հովհ
    63|2 Иоанна,2 Ин,2 Иоанн,2 Иоан|2 John,2 Jn,2 Jhn|2 Հովհաննես,2 Հովհ
    64|3 Иоанна,3 Ин,3 Иоанн,3 Иоан|3 John,3 Jn,3 Jhn|3 Հովհաննես,3 Հովհ
    65|Иуды,Иуда,Иуд|Jude|Հուդա,Հուդ
    66|Откровение,Откр,Апокалипсис,Апок|Revelation,Rev,Re,Apocalypse|Հայտնություն,Հայտ,Յայտնութիւն,Հայտնության
    """

    /// Слова перед названием, которые отбрасываются: «Евангелие от Иоанна», «Gospel of John», «Первое послание Петра»
    private static let fillerWords: Set<String> = [
        "евангелие", "от", "книга", "кн", "послание", "к", "пророка", "пророк",
        "gospel", "of", "according", "to", "the", "book", "epistle", "letter", "st", "saint", "holy"
    ]

    /// Номер книги словом или буквой: «Первое Иоанна», «Second Peter», «Ա Կոր»
    private static let wordOrdinals: [String: Int] = [
        "первое": 1, "первая": 1, "первый": 1,
        "второе": 2, "вторая": 2, "второй": 2,
        "третье": 3, "третья": 3, "третий": 3,
        "четвертое": 4, "четвертая": 4, "четвертый": 4,
        "first": 1, "second": 2, "third": 3, "fourth": 4,
        "ա": 1, "բ": 2, "գ": 3, "դ": 4
    ]
    private static let romanOrdinals: [String: Int] = ["i": 1, "ii": 2, "iii": 3, "iv": 4]
    /// Окончания после цифры: «1-е Кор», «2-я Кор», «1st Cor»
    private static let ordinalSuffixes: [String] = ["ое", "ая", "ый", "е", "я", "й", "st", "nd", "rd"]

    // MARK: Индекс названий

    private struct AliasEntry {
        let ordinal: Int
        let name: String
        let id: Int
    }

    private struct AliasIndex {
        var entries: [AliasEntry] = []
        /// «номер|название» → книга
        var exact: [String: Int] = [:]
        /// Одно написание у двух разных книг (должно быть пусто, проверяет тест)
        var conflicts: [String] = []
    }

    private static let index: AliasIndex = {
        var result = AliasIndex()
        for line in ScriptureQueryParser.aliasText.split(separator: "\n") {
            let parts = line.split(separator: "|", omittingEmptySubsequences: false).map { String($0) }
            guard parts.count >= 2, let id = Int(parts[0].trimmingCharacters(in: .whitespaces)) else { continue }
            for group in parts.dropFirst() {
                for alias in group.split(separator: ",") {
                    let split = ScriptureQueryParser.splitOrdinal(Array(alias))
                    let name = ScriptureQueryParser.normalizeName(String(split.rest))
                    guard !name.isEmpty else { continue }
                    result.entries.append(AliasEntry(ordinal: split.ordinal, name: name, id: id))
                    let key = "\(split.ordinal)|\(name)"
                    if let existing = result.exact[key] {
                        if existing != id { result.conflicts.append("\(key): \(existing) и \(id)") }
                    } else {
                        result.exact[key] = id
                    }
                }
            }
        }
        return result
    }()

    /// Написания, которые отданы двум книгам сразу (для теста)
    static var aliasConflicts: [String] { index.conflicts }

    // MARK: Разбор

    /// Название без регистра, знаков и пробелов; «ё» как «е»: «Иисус Навин» → «иисуснавин»
    static func normalizeName(_ text: String) -> String {
        var result = ""
        for ch in text.lowercased() {
            if ch == "ё" {
                result.append("е")
            } else if ch.isLetter || ch.isNumber {
                result.append(ch)
            }
        }
        return result
    }

    /// Приводит запись к простому виду: разные тире — «-», армянская «։» и полноширинное двоеточие — «:», неразрывные пробелы — пробелы
    private static func prepare(_ raw: String) -> [Character] {
        var out: [Character] = []
        for ch in raw.trimmingCharacters(in: .whitespacesAndNewlines) {
            switch ch {
            case "\u{2010}", "\u{2011}", "\u{2012}", "\u{2013}", "\u{2014}", "\u{2212}", "\u{058A}":
                out.append("-")
            case "\u{0589}", "\u{FF1A}":
                out.append(":")
            case "\u{00A0}", "\u{202F}", "\u{2009}":
                out.append(" ")
            default:
                out.append(ch)
            }
        }
        return out
    }

    /// Отделяет номер книги в начале записи: «1 Кор» → (1, «Кор»), «1Ин» → (1, «Ин»), «Ա Կոր» → (1, «Կոր»), «Первое Иоанна» → (1, «Иоанна»).
    /// Если номера нет, возвращает 0 и запись без изменений.
    static func splitOrdinal(_ text: [Character]) -> (ordinal: Int, rest: [Character]) {
        var i = 0
        while i < text.count, text[i].isWhitespace { i += 1 }
        guard i < text.count else { return (0, text) }

        // Цифра 1–4: «1 Кор», «1Кор», «1-е Кор», «1st Cor». «12 …» номером не считается.
        if text[i].isASCII, let digit = text[i].wholeNumberValue, digit >= 1, digit <= 4 {
            var j = i + 1
            if j < text.count, text[j].isASCII, text[j].isNumber { return (0, text) }
            if j < text.count, text[j] == "-" { j += 1 }
            for suffix in ordinalSuffixes {
                let length = suffix.count
                guard j + length <= text.count else { continue }
                if String(text[j..<(j + length)]).lowercased() == suffix {
                    let after = j + length
                    // «1Еф»: «Е» здесь начало названия, а не окончание, потому что за ней идёт буква
                    if after >= text.count || text[after].isWhitespace || text[after] == "." {
                        j = after
                        break
                    }
                }
            }
            while j < text.count, text[j].isWhitespace || text[j] == "." { j += 1 }
            if j < text.count, text[j].isLetter { return (digit, Array(text[j...])) }
            return (0, text)
        }

        // Римская цифра, слово или армянская буква отдельным словом: «II Кор», «Первое Иоанна», «Ա Կոր»
        var end = i
        while end < text.count, text[end].isLetter { end += 1 }
        guard end > i else { return (0, text) }
        let token = String(text[i..<end]).lowercased().replacingOccurrences(of: "ё", with: "е")
        if let ordinal = romanOrdinals[token] ?? wordOrdinals[token],
           end < text.count, text[end].isWhitespace || text[end] == "." {
            var j = end
            while j < text.count, text[j].isWhitespace || text[j] == "." { j += 1 }
            if j < text.count, text[j].isLetter { return (ordinal, Array(text[j...])) }
        }
        return (0, text)
    }

    /// Убирает слова перед названием: «Евангелие от Иоанна» → «Иоанна»
    private static func dropFillers(_ text: String) -> String {
        var words = text.split(whereSeparator: { $0.isWhitespace }).map { String($0) }
        while words.count > 1, fillerWords.contains(normalizeName(words[0])) {
            words.removeFirst()
        }
        return words.joined(separator: " ")
    }

    /// Книги, чьё название начинается с набранного (с тем же номером, если он набран). По порядку книг.
    private static func candidates(ordinal: Int, name: String) -> [Int] {
        var ids: [Int] = []
        for entry in index.entries where entry.name.hasPrefix(name) && (ordinal == 0 || entry.ordinal == ordinal) {
            if !ids.contains(entry.id) { ids.append(entry.id) }
        }
        return ids.sorted()
    }

    /// Книга по названию целиком («Ин», «1 Corinthians», «Ա Թագ», «Song of Solomon»); nil — такого написания нет. Для тестов.
    static func exactBookId(for name: String) -> Int? {
        let split = splitOrdinal(prepare(name))
        let normalized = normalizeName(dropFillers(String(split.rest)))
        return index.exact["\(split.ordinal)|\(normalized)"]
    }

    private struct ParsedNumbers {
        var chapter: Int
        var verse: Int? = nil
        var endChapter: Int? = nil
        var endVerse: Int? = nil
    }

    /// Числа после названия: «3», «3:16», «3.16», «3,16», «3 16», «3:16-18», «3:16-4:2», «1-3»; в конце могут остаться лишние знаки («3:»).
    private static func parseNumbers(_ chars: [Character]) -> ParsedNumbers? {
        var scan = NumberScanner(chars: chars)
        guard let chapter = scan.number(), chapter >= 1 else { return nil }
        var result = ParsedNumbers(chapter: chapter)
        scan.skipSpaces()

        if let next = scan.peek {
            let isDigit = next.isASCII && next.isNumber
            if next == "-" {
                // Диапазон глав: «Быт 1-3»
                scan.advance()
                scan.skipSpaces()
                if let end = scan.number(), end > chapter { result.endChapter = end }
            } else if next == ":" || next == "." || next == "," || isDigit {
                if !isDigit {
                    scan.advance()
                    scan.skipSpaces()
                }
                if let verse = scan.number() {
                    guard verse >= 1 else { return nil }
                    result.verse = verse
                    scan.skipSpaces()
                    if scan.peek == "-" {
                        scan.advance()
                        scan.skipSpaces()
                        if let second = scan.number() {
                            scan.skipSpaces()
                            var crossChapter = false
                            if let sep = scan.peek, sep == ":" || sep == "." || sep == "," {
                                // «3:16-4:2»: второе число — глава конца, если за знаком идёт ещё число.
                                // Знак без числа («Ин 3:16-18.») — просто знак после ссылки.
                                var lookahead = scan
                                lookahead.advance()
                                lookahead.skipSpaces()
                                if let endVerse = lookahead.number() {
                                    crossChapter = true
                                    scan = lookahead
                                    if second > chapter {
                                        result.endChapter = second
                                        result.endVerse = endVerse
                                    } else if second == chapter {
                                        if endVerse >= verse { result.endVerse = endVerse }
                                    } else {
                                        return nil
                                    }
                                }
                            }
                            if !crossChapter, second >= verse {
                                result.endVerse = second
                            }
                        }
                    }
                }
            } else {
                return nil
            }
        }

        // Дальше могут остаться только пробелы и знаки, оставшиеся от набора
        scan.skipSpaces()
        while let ch = scan.peek {
            if ch.isWhitespace || ":.,;-".contains(ch) {
                scan.advance()
            } else {
                return nil
            }
        }
        return scan.overflow ? nil : result
    }

    /// Что человек ввёл. Не ссылка → `.text`.
    static func interpret(_ raw: String) -> ScriptureQuery {
        let chars = prepare(raw)
        guard chars.contains(where: { $0.isLetter }) else { return .text }

        // Числа начинаются с первой цифры после букв (цифра в самом начале — номер книги: «1 Кор 13»)
        var tailStart = chars.count
        var sawLetter = false
        for (position, ch) in chars.enumerated() {
            if ch.isLetter {
                sawLetter = true
            } else if sawLetter, ch.isASCII, ch.isNumber {
                tailStart = position
                break
            }
        }
        let head = Array(chars[0..<tailStart])
        let tail = Array(chars[tailStart...])

        let split = splitOrdinal(head)
        let name = normalizeName(dropFillers(String(split.rest)))
        guard name.count >= 2 else { return .text }

        let exactId = index.exact["\(split.ordinal)|\(name)"]

        if tail.isEmpty {
            // Только название: подсказки (само точное совпадение первым)
            var found = candidates(ordinal: split.ordinal, name: name)
            if let id = exactId {
                found.removeAll { $0 == id }
                found.insert(id, at: 0)
            }
            guard !found.isEmpty else { return .text }
            return .books(ids: Array(found.prefix(maxSuggestions)), chapter: nil, verse: nil)
        }

        guard let numbers = parseNumbers(tail) else { return .text }

        var bookId = exactId
        if bookId == nil {
            let found = candidates(ordinal: split.ordinal, name: name)
            if found.count == 1, name.count >= 3 {
                bookId = found[0]
            } else if found.count >= 2 {
                return .books(ids: Array(found.prefix(maxSuggestions)), chapter: numbers.chapter, verse: numbers.verse)
            }
        }
        guard let id = bookId else { return .text }

        if let count = chaptersCount(bookId: id), numbers.chapter > count {
            return .chapterOutOfRange(bookId: id, chapter: numbers.chapter)
        }
        return .reference(ParsedScriptureReference(
            bookId: id,
            chapter: numbers.chapter,
            verse: numbers.verse,
            endChapter: numbers.endChapter,
            endVerse: numbers.endVerse
        ))
    }
}

/// Читает числа по порядку (не Foundation.Scanner: тому нужны свои правила чисел и локали)
private struct NumberScanner {
    let chars: [Character]
    var pos = 0
    /// Встретилось число длиннее трёх цифр
    var overflow = false

    init(chars: [Character]) {
        self.chars = chars
    }

    var peek: Character? { pos < chars.count ? chars[pos] : nil }

    mutating func advance() { pos += 1 }

    mutating func skipSpaces() {
        while pos < chars.count, chars[pos].isWhitespace { pos += 1 }
    }

    mutating func number() -> Int? {
        let start = pos
        while pos < chars.count, chars[pos].isASCII, chars[pos].isNumber { pos += 1 }
        guard pos > start else { return nil }
        if pos - start > 3 {
            overflow = true
            return nil
        }
        return Int(String(chars[start..<pos]))
    }
}
