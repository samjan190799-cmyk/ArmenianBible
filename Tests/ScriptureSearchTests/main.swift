import Foundation
import SQLite3

// Проверка поиска по Библии: настоящий код Sources/ScriptureQueryParser.swift, BibleTextSearch.swift и BibleTextSearchEngine.swift
// без приложения и без интерфейса. Запуск: scripture-search-tests <путь к bible.db> (CI «Scripture Search», .github/workflows/scripture-search.yml).
//
// 1. Разбор ссылок: таблица «запись → что понято» (ниже) и все названия книг из bible.db на трёх языках.
// 2. Слова запроса, запросы к FTS5 и подсветка (чистые функции).
// 3. Поиск по тексту на настоящей базе: русский («е» и «ё»), английский, армянский (оба издания), знаки препинания, порядок результатов.
// 4. Ответы ИИ в чате: стих отделяется от объяснения и находится в базе, даже если слова из другого перевода, а псалом по русскому счёту.

var failures: [String] = []
var checks = 0

func check(_ ok: Bool, _ message: @autoclosure () -> String) {
    checks += 1
    if !ok {
        let text = message()
        failures.append(text)
        print("✗ \(text)")
    }
}

// MARK: - 1. Таблица разбора ссылок
// Формат строки: «запись => ответ». Ответ:
//   text                         — не ссылка, искать по тексту
//   ref книга глава [стих|-] [eC=глава конца] [eV=стих конца]
//   range книга глава            — такой главы в книге нет
//   books номера,через,запятую глава|- стих|-   — подсказки книг
// Номера книг как в bible.db: 1 Бытие … 43 Иоанн, 46 1 Кор, 62 1 Ин, 66 Откровение.
// CASES_BEGIN
let cases = """
# --- русский: книга, глава, стих
Ин 3:16 => ref 43 3 16
ин 3:16 => ref 43 3 16
ИН 3:16 => ref 43 3 16
Ин3:16 => ref 43 3 16
Ин.3:16 => ref 43 3 16
Ин. 3:16 => ref 43 3 16
Ин 3 16 => ref 43 3 16
Ин 3,16 => ref 43 3 16
Ин 3, 16 => ref 43 3 16
Ин 3.16 => ref 43 3 16
Ин 3:16 => ref 43 3 16
  Ин 3:16   => ref 43 3 16
Иоанн 3:16 => ref 43 3 16
Иоанна 3:16 => ref 43 3 16
Иоанн 3:16-18 => ref 43 3 16 eV=18
Иоанн 3:16–18 => ref 43 3 16 eV=18
Иоанн 3:16—18 => ref 43 3 16 eV=18
Иоанн 3:16 - 18 => ref 43 3 16 eV=18
Иоанн 3 16-18 => ref 43 3 16 eV=18
Иоанн 3:16-18: => ref 43 3 16 eV=18
Иоанн 3: => ref 43 3 -
Иоанн 3 => ref 43 3 -
Ин 3 => ref 43 3 -
Евангелие от Иоанна 3:16 => ref 43 3 16
Быт 1 => ref 1 1 -
Бытие 1 => ref 1 1 -
Быт 1:1 => ref 1 1 1
Быт 1:1-2:3 => ref 1 1 1 eC=2 eV=3
Быт 1-3 => ref 1 1 - eC=3
Быт 1:31-2:1 => ref 1 1 31 eC=2 eV=1
Пс 23 => ref 19 23 -
Псалом 22:1 => ref 19 22 1
Псалтирь 118:105 => ref 19 118 105
Пс 118:176 => ref 19 118 176
Мф 5:3-12 => ref 40 5 3 eV=12
Матфея 5 => ref 40 5 -
Матф 5:3 => ref 40 5 3
Мк 16:15 => ref 41 16 15
Лк 2:11 => ref 42 2 11
Деян 2:38 => ref 44 2 38
Рим 8:28 => ref 45 8 28
Откр 22:21 => ref 66 22 21
Откровение 21:4 => ref 66 21 4
Иисус Навин 1:9 => ref 6 1 9
Песнь Песней 2:4 => ref 22 2 4
Плач Иеремии 3:22 => ref 25 3 22
Исх 20:1-17 => ref 2 20 1 eV=17
Втор 6:4 => ref 5 6 4
Евр 11:1 => ref 58 11 1
Иак 1:5 => ref 59 1 5
Иуд 1:3 => ref 65 1 3
Иов 1:1 => ref 18 1 1
Ис 53:5 => ref 23 53 5
Иер 29:11 => ref 24 29 11
Флп 4:13 => ref 50 4 13
Фил 4:13 => ref 50 4 13
Флм 1:6 => ref 57 1 6
Эккл 3:1 => ref 21 3 1
Екклесиаст 3:1 => ref 21 3 1
# --- русский: книги с цифрой
1 Кор 13 => ref 46 13 -
1Кор 13 => ref 46 13 -
1 Кор. 13 => ref 46 13 -
1-е Кор 13 => ref 46 13 -
1-е Коринфянам 13:4-7 => ref 46 13 4 eV=7
I Кор 13 => ref 46 13 -
i кор 13 => ref 46 13 -
Первое Коринфянам 13 => ref 46 13 -
Первое послание Коринфянам 13 => ref 46 13 -
1 Коринфянам 13:4-7 => ref 46 13 4 eV=7
1Кор13:4 => ref 46 13 4
2 Кор 5:17 => ref 47 5 17
II Кор 5:17 => ref 47 5 17
1 Фес 5:16 => ref 52 5 16
2 Тим 3:16 => ref 55 3 16
1 Петра 1:3 => ref 60 1 3
1 Ин 4:8 => ref 62 4 8
1Ин 4:8 => ref 62 4 8
1 Ин 4 8 => ref 62 4 8
Первое послание Иоанна 4:8 => ref 62 4 8
2 Ин 1:6 => ref 63 1 6
3 Ин 1:4 => ref 64 1 4
3 Ин 1 => ref 64 1 -
1 Царств 3:5 => ref 9 3 5
1Цар 3:5 => ref 9 3 5
2 Цар 7:12 => ref 10 7 12
3 Царств 3:5 => ref 11 3 5
4 Цар 2:11 => ref 12 2 11
1 Пар 16:34 => ref 13 16 34
2 Паралипоменон 7:14 => ref 14 7 14
# --- русский: нет такой главы
Ин 30 => range 43 30
Ин 22 => range 43 22
Иуд 2 => range 65 2
Пс 151 => range 19 151
1 Ин 6 => range 62 6
# --- английский
John 3:16 => ref 43 3 16
john 3:16 => ref 43 3 16
JOHN 3:16 => ref 43 3 16
John 3:16-18 => ref 43 3 16 eV=18
John 3 => ref 43 3 -
Jn 3:16 => ref 43 3 16
Gen 1:1 => ref 1 1 1
Genesis 1 => ref 1 1 -
Exodus 20:3 => ref 2 20 3
Ps 23 => ref 19 23 -
Psalm 23:1 => ref 19 23 1
Psalms 23 => ref 19 23 -
Matt 5:3 => ref 40 5 3
Mat 5:3 => ref 40 5 3
Matthew 28:19 => ref 40 28 19
Rom 8:28 => ref 45 8 28
Rev 21:4 => ref 66 21 4
Revelation 22:21 => ref 66 22 21
Gospel of John 3:16 => ref 43 3 16
The Gospel according to John 3:16 => ref 43 3 16
Song of Solomon 2:4 => ref 22 2 4
Song of Songs 2:4 => ref 22 2 4
Phil 4:13 => ref 50 4 13
Philippians 4:13 => ref 50 4 13
Philem 1:6 => ref 57 1 6
Heb 11:1 => ref 58 11 1
James 1:5 => ref 59 1 5
Jude 1:3 => ref 65 1 3
1 John 4:8 => ref 62 4 8
1John 4:8 => ref 62 4 8
I John 4:8 => ref 62 4 8
First John 4:8 => ref 62 4 8
1st John 4:8 => ref 62 4 8
2 John 1:6 => ref 63 1 6
3 John 1:4 => ref 64 1 4
1 Corinthians 13 => ref 46 13 -
1 Corinthians 13:4-7 => ref 46 13 4 eV=7
1 Cor 13 => ref 46 13 -
1Cor 13 => ref 46 13 -
2 Corinthians 5:17 => ref 47 5 17
II Corinthians 5:17 => ref 47 5 17
1 Samuel 3:10 => ref 9 3 10
2 Samuel 7:12 => ref 10 7 12
1 Kings 3:5 => ref 11 3 5
2 Kings 2:11 => ref 12 2 11
Second Kings 2:11 => ref 12 2 11
1 Chronicles 16:34 => ref 13 16 34
1 Thess 5:16 => ref 52 5 16
1 Timothy 2:5 => ref 54 2 5
2 Tim 3:16 => ref 55 3 16
1 Peter 1:3 => ref 60 1 3
John 30 => range 43 30
# --- подсказки книг (название не целиком или подходит нескольким)
Ин => books 43,62,63,64 - -
Иоанн => books 43,62,63,64 - -
1 Ин => books 62 - -
Кор => books 46,47 - -
Кор 13 => books 46,47 13 -
Кор 13:4 => books 46,47 13 4
John => books 43,62,63,64 - -
1 John => books 62 - -
Cor => books 46,47 - -
Ио 3 => books 18,29,32,43,62,63,64 3 -
Иоан 3:16 => books 43,62,63,64 3 16
Иисус => books 6 - -
Genes => books 1 - -
Мат => books 40 - -
Бытие => books 1 - -
Пс => books 19 - -
# --- не ссылка: искать по тексту
 => text
   => text
Господи помилуй => text
Господи, помилуй! => text
в начале сотворил Бог => text
возлюби ближнего твоего => text
Ин 3:16 возлюбил => text
3:16 => text
16 => text
3 => text
1 2 3 => text
In the beginning => text
For God so loved the world => text
the Lord => text
I am => text
Ин 3:1600 => text
Ин 0 => text
Ин 3:0 => text
Ин 3:16-4:2-5 => text
Иоанн 3:16-18. => ref 43 3 16 eV=18
Иоанн 3:16-18, => ref 43 3 16 eV=18
Иоанн 3:16-4: => ref 43 3 16
Ин 3 глава => text
Бог мир => text
хлеб => text
"""
// CASES_END

func parseExpected(_ spec: String) -> ScriptureQuery? {
    let parts = spec.split(separator: " ").map { String($0) }
    guard let kind = parts.first else { return nil }

    func optionalNumber(_ text: String) -> Int? {
        text == "-" ? nil : Int(text)
    }

    switch kind {
    case "text":
        return .text
    case "ref":
        guard parts.count >= 3, let book = Int(parts[1]), let chapter = Int(parts[2]) else { return nil }
        var verse: Int? = nil
        var endChapter: Int? = nil
        var endVerse: Int? = nil
        for part in parts.dropFirst(3) {
            if part.hasPrefix("eC=") {
                endChapter = Int(part.dropFirst(3))
            } else if part.hasPrefix("eV=") {
                endVerse = Int(part.dropFirst(3))
            } else {
                verse = optionalNumber(part)
            }
        }
        return .reference(ParsedScriptureReference(bookId: book, chapter: chapter, verse: verse, endChapter: endChapter, endVerse: endVerse))
    case "range":
        guard parts.count >= 3, let book = Int(parts[1]), let chapter = Int(parts[2]) else { return nil }
        return .chapterOutOfRange(bookId: book, chapter: chapter)
    case "books":
        guard parts.count >= 4 else { return nil }
        let ids = parts[1].split(separator: ",").compactMap { Int($0) }
        return .books(ids: ids, chapter: optionalNumber(parts[2]), verse: optionalNumber(parts[3]))
    default:
        return nil
    }
}

func describe(_ query: ScriptureQuery) -> String {
    switch query {
    case .text:
        return "text"
    case .reference(let ref):
        return "ref \(ref.bookId) \(ref.chapter) \(ref.verse.map { String($0) } ?? "-") eC=\(ref.endChapter.map { String($0) } ?? "-") eV=\(ref.endVerse.map { String($0) } ?? "-")"
    case .chapterOutOfRange(let bookId, let chapter):
        return "range \(bookId) \(chapter)"
    case .books(let ids, let chapter, let verse):
        return "books \(ids.map { String($0) }.joined(separator: ",")) \(chapter.map { String($0) } ?? "-") \(verse.map { String($0) } ?? "-")"
    }
}

for line in cases.split(separator: "\n", omittingEmptySubsequences: false) {
    let text = String(line)
    if text.hasPrefix("#") { continue }
    guard let arrow = text.range(of: "=>") else {
        check(false, "строка без «=>»: «\(text)»")
        continue
    }
    let input = String(text[text.startIndex..<arrow.lowerBound])
    let spec = String(text[arrow.upperBound...]).trimmingCharacters(in: .whitespaces)
    guard let expected = parseExpected(spec) else {
        check(false, "не разобран ответ в таблице: «\(text)»")
        continue
    }
    let got = ScriptureQueryParser.interpret(input)
    check(got == expected, "«\(input)»: ожидалось \(describe(expected)), получилось \(describe(got))")
}

// Подпись места
func label(_ book: Int, _ chapter: Int, _ verse: Int?, eC: Int? = nil, eV: Int? = nil) -> String {
    ParsedScriptureReference(bookId: book, chapter: chapter, verse: verse, endChapter: eC, endVerse: eV).label(bookName: "Иоанна")
}
check(label(43, 3, 16) == "Иоанна 3:16", "подпись: Иоанна 3:16, получилось «\(label(43, 3, 16))»")
check(label(43, 3, 16, eV: 18) == "Иоанна 3:16–18", "подпись: диапазон стихов")
check(label(43, 3, nil) == "Иоанна 3", "подпись: только глава")
check(label(43, 1, 1, eC: 2, eV: 3) == "Иоанна 1:1–2:3", "подпись: диапазон через главу")
check(label(43, 1, nil, eC: 3) == "Иоанна 1–3", "подпись: диапазон глав")

check(ScriptureQueryParser.aliasConflicts.isEmpty, "одно написание отдано двум книгам: \(ScriptureQueryParser.aliasConflicts)")
check(ScriptureQueryParser.chaptersCounts.count == 66, "в таблице глав должно быть 66 книг, а их \(ScriptureQueryParser.chaptersCounts.count)")

// MARK: - 2. Слова запроса, запросы FTS5, подсветка
check(BibleTextSearch.queryWords("Господи, помилуй!") == ["господи", "помилуй"], "слова запроса: «Господи, помилуй!»")
check(BibleTextSearch.queryWords("ЕЩЁ") == ["еще"], "слова запроса: «ё» как «е» и нижний регистр")
check(BibleTextSearch.queryWords("  ...  ").isEmpty, "слова запроса: одни знаки")
check(BibleTextSearch.queryWords("не убий").count == 2, "слова запроса: два слова")

let noYo = YoVocabulary(words: [])
let oneWord = BibleTextSearch.ftsQueries(words: ["бог"], yo: noYo)
check(oneWord?.phrase == nil && oneWord?.allWords == "\"бог\"*", "FTS: одно слово, получилось \(String(describing: oneWord))")
let twoWords = BibleTextSearch.ftsQueries(words: ["бог", "мир"], yo: noYo)
check(twoWords?.phrase == "\"бог мир\" *", "FTS: фраза, получилось \(String(describing: twoWords?.phrase))")
check(twoWords?.allWords == "\"бог\" AND \"мир\"*", "FTS: все слова, получилось \(String(describing: twoWords?.allWords))")
check(BibleTextSearch.ftsQueries(words: [], yo: noYo) == nil, "FTS: пустой набор слов")

let yo = YoVocabulary(words: ["ещё", "Ещё", "всё"])
check(yo.count == 2, "словарь «ё»: два слова без повторов, а их \(yo.count)")
let yoSingle = BibleTextSearch.ftsQueries(words: ["еще"], yo: yo)
check(yoSingle?.allWords == "(\"еще\"* OR \"ещё\"*)", "FTS с «ё»: одно слово, получилось \(String(describing: yoSingle?.allWords))")
let yoPair = BibleTextSearch.ftsQueries(words: ["еще", "раз"], yo: yo)
check(yoPair?.allWords == "(\"еще\" OR \"ещё\") AND \"раз\"*", "FTS с «ё»: все слова, получилось \(String(describing: yoPair?.allWords))")
check(yoPair?.phrase == "\"еще раз\" * OR \"ещё раз\" *", "FTS с «ё»: фраза, получилось \(String(describing: yoPair?.phrase))")
check(yo.prefixForms(of: "ещ").isEmpty, "словарь «ё»: «ещ» не требует второго написания")

func highlighted(_ text: String, _ query: String) -> [String] {
    BibleTextSearch.highlightRanges(in: text, words: BibleTextSearch.queryWords(query)).map { String(text[$0]) }
}
check(highlighted("Ибо так возлюбил Бог мир, что отдал Сына", "бог мир") == ["Бог", "мир"], "подсветка: два слова")
check(highlighted("Ещё сказал: чему уподоблю", "еще") == ["Ещё"], "подсветка: «е» находит «Ещё»")
check(highlighted("Ещё сказал: чему уподоблю", "ЕЩЁ") == ["Ещё"], "подсветка: «Ё» находит «Ещё»")
check(highlighted("Ибо так возлюбил Бог мир", "возлюб") == ["возлюбил"], "подсветка: начало слова")
check(highlighted("Бог и богатство", "бог") == ["Бог", "богатство"] || highlighted("Бог и богатство", "бог") == ["Бог"], "подсветка: слово и его продолжение")
check(highlighted("Ибо так возлюбил Бог мир", "хлеб").isEmpty, "подсветка: нет совпадений")
check(highlighted("And God said", "GOD").first == "God", "подсветка: регистр английского")
check(highlighted("Господи, помилуй!", "господи, помилуй").count == 2, "подсветка: знаки препинания не мешают")

// MARK: - 3. Настоящая база
let path = CommandLine.arguments.count > 1 ? CommandLine.arguments[1] : "Sources/bible.db"
var db: OpaquePointer?
guard sqlite3_open_v2(path, &db, SQLITE_OPEN_READONLY, nil) == SQLITE_OK else {
    print("Не удалось открыть базу: \(path)")
    exit(2)
}

func columnString(_ statement: OpaquePointer?, _ index: Int32) -> String {
    guard let c = sqlite3_column_text(statement, index) else { return "" }
    return String(cString: c)
}

struct BookRow {
    let id: Int
    let names: [String]
    let chapters: Int
}

var books: [BookRow] = []
var bookStatement: OpaquePointer?
if sqlite3_prepare_v2(db, "SELECT id, name_hy, name_ru, name_en, short_name_hy, short_name_ru, short_name_en, chapters_count FROM books ORDER BY id;", -1, &bookStatement, nil) == SQLITE_OK {
    while sqlite3_step(bookStatement) == SQLITE_ROW {
        var names: [String] = []
        for column in 1...6 { names.append(columnString(bookStatement, Int32(column))) }
        books.append(BookRow(id: Int(sqlite3_column_int(bookStatement, 0)), names: names, chapters: Int(sqlite3_column_int(bookStatement, 7))))
    }
}
sqlite3_finalize(bookStatement)
check(books.count == 66, "в базе должно быть 66 книг, а их \(books.count)")

for book in books {
    check(ScriptureQueryParser.chaptersCount(bookId: book.id) == book.chapters,
          "книга \(book.id): глав в таблице \(String(describing: ScriptureQueryParser.chaptersCount(bookId: book.id))), в базе \(book.chapters)")
    for name in book.names where !name.isEmpty {
        check(ScriptureQueryParser.exactBookId(for: name) == book.id,
              "название «\(name)» (книга \(book.id)) не узнано: \(String(describing: ScriptureQueryParser.exactBookId(for: name)))")
        let reference = ScriptureQueryParser.interpret("\(name) 1:1")
        check(reference == .reference(ParsedScriptureReference(bookId: book.id, chapter: 1, verse: 1, endChapter: nil, endVerse: nil)),
              "«\(name) 1:1» (книга \(book.id)): получилось \(describe(reference))")
        if case .books(let ids, _, _) = ScriptureQueryParser.interpret(name) {
            check(ids.first == book.id, "подсказки для «\(name)»: первой должна быть книга \(book.id), а \(ids)")
        } else {
            check(false, "подсказки для «\(name)» (книга \(book.id)) не показаны")
        }
        // Последняя глава книги читается, следующая нет
        let last = ScriptureQueryParser.interpret("\(name) \(book.chapters)")
        check(last == .reference(ParsedScriptureReference(bookId: book.id, chapter: book.chapters, verse: nil, endChapter: nil, endVerse: nil)),
              "«\(name) \(book.chapters)» (последняя глава): получилось \(describe(last))")
        let beyond = ScriptureQueryParser.interpret("\(name) \(book.chapters + 1)")
        check(beyond == .chapterOutOfRange(bookId: book.id, chapter: book.chapters + 1),
              "«\(name) \(book.chapters + 1)» (глав нет): получилось \(describe(beyond))")
    }
    // Армянское название с буквой вместо номера («Ա Կորնթացիներ») понимается и с цифрой («1 Կորնթացիներ»)
    let armenian = book.names[0]
    let letters: [Character: Int] = ["Ա": 1, "Բ": 2, "Գ": 3, "Դ": 4]
    let parts = armenian.split(separator: " ", maxSplits: 1).map { String($0) }
    if parts.count == 2, parts[0].count == 1, let first = parts[0].first, let number = letters[first] {
        check(ScriptureQueryParser.exactBookId(for: "\(number) \(parts[1])") == book.id,
              "армянское название с цифрой: «\(number) \(parts[1])» (книга \(book.id))")
    }
}

// Поиск по тексту
let engine = BibleTextSearchEngine()

func hits(_ column: String, _ query: String, limit: Int = 150) -> [BibleTextHit] {
    let result = engine.search(db: db, query: query, column: column, limit: limit)
    check(engine.lastError == nil, "ошибка SQLite на запросе «\(query)» (\(column)): \(engine.lastError ?? "")")
    return result
}

func hasHit(_ list: [BibleTextHit], _ book: Int, _ chapter: Int, _ verse: Int) -> Bool {
    list.contains { $0.bookId == book && $0.chapter == chapter && $0.verse == verse }
}

// Русский
let johnRu = hits("text_ru", "так возлюбил Бог мир")
check(!johnRu.isEmpty && johnRu[0].bookId == 43 && johnRu[0].chapter == 3 && johnRu[0].verse == 16,
      "русский: «так возлюбил Бог мир» должен давать Ин 3:16 первым, а дал \(johnRu.prefix(2).map { "\($0.bookId):\($0.chapter):\($0.verse)" })")
check(hasHit(hits("text_ru", "ТАК ВОЗЛЮБИЛ, БОГ — МИР!"), 43, 3, 16), "русский: регистр и знаки препинания не мешают")
check(hasHit(hits("text_ru", "возлюб", limit: 3000), 43, 3, 16), "русский: начало слова («возлюб») находит «возлюбил»")
let neighbour = hits("text_ru", "возлюби ближнего твоего")
check(hasHit(neighbour, 40, 22, 39), "русский: «возлюби ближнего твоего» находит Мф 22:39")
check(neighbour.first.map { BibleTextSearch.fold($0.text).contains("возлюби ближнего твоего") } == true, "русский: стих со словами подряд идёт первым")
let godWorld = hits("text_ru", "Бог мир")
check(godWorld.first.map { BibleTextSearch.fold($0.text).contains("бог мир") } == true, "русский: «Бог мир» — первым стих со словами подряд")
check(!hits("text_ru", "Господи, помилуй!").isEmpty, "русский: «Господи, помилуй!» находит стихи")
check(!hits("text_ru", "не убий!").isEmpty, "русский: «не убий!» находит стихи")
check(hits("text_ru", "...").isEmpty, "русский: одни знаки ничего не ищут")

// «е» и «ё» одна буква
let withE = hits("text_ru", "еще", limit: 3000)
let withYo = hits("text_ru", "ещё", limit: 3000)
let withYoUpper = hits("text_ru", "ЕЩЁ", limit: 3000)
check(withE.count > 100, "русский: «еще» должно найти много стихов, нашло \(withE.count)")
check(hasHit(withE, 42, 13, 20), "русский: «еще» находит Лк 13:20, где написано «Ещё»")
check(hasHit(withYo, 42, 13, 20), "русский: «ещё» находит Лк 13:20")
check(hasHit(withYoUpper, 42, 13, 20), "русский: «ЕЩЁ» находит Лк 13:20")
check(withE.count == withYo.count && withE.count == withYoUpper.count, "русский: «еще», «ещё» и «ЕЩЁ» дают одно и то же: \(withE.count), \(withYo.count), \(withYoUpper.count)")
check(hasHit(hits("text_ru", "ещё сказал", limit: 3000), 42, 13, 20), "русский: «ещё сказал» находит Лк 13:20")
check(hasHit(hits("text_ru", "еще сказал", limit: 3000), 42, 13, 20), "русский: «еще сказал» находит Лк 13:20")

// Английский
let loved = hits("text_en", "For God so loved the world")
check(!loved.isEmpty && loved[0].bookId == 43 && loved[0].chapter == 3 && loved[0].verse == 16, "английский: «For God so loved the world» первым даёт John 3:16")
check(hasHit(hits("text_en", "FOR GOD SO LOVED, THE WORLD!"), 43, 3, 16), "английский: регистр и знаки препинания не мешают")
check(!hits("text_en", "Lord, have mercy").isEmpty, "английский: запятая в запросе не ломает поиск")
check(!hits("text_en", "God's").isEmpty, "английский: апостроф в запросе не ломает поиск")

// Армянский: слова берём из самой базы (стих Быт 1:1 в двух изданиях), армянский текст не набираем
func firstVerseWords(_ column: String) -> [String] {
    var statement: OpaquePointer?
    var words: [String] = []
    if sqlite3_prepare_v2(db, "SELECT \(column) FROM verses WHERE book_id = 1 AND chapter = 1 AND verse = 1;", -1, &statement, nil) == SQLITE_OK,
       sqlite3_step(statement) == SQLITE_ROW {
        words = BibleTextSearch.rawWords(VerseTextCleaner.clean(columnString(statement, 0)))
    }
    sqlite3_finalize(statement)
    return words
}
for column in ["text_hy_ararat", "text_hy"] {
    let words = firstVerseWords(column)
    check(words.count >= 3, "армянский (\(column)): в Быт 1:1 должно быть не меньше трёх слов, а \(words.count)")
    if words.count >= 3 {
        let word = words[1]
        let plain = hits(column, word)
        check(hasHit(plain, 1, 1, 1), "армянский (\(column)): слово «\(word)» находит Быт 1:1")
        let upper = hits(column, word.uppercased())
        check(upper.count == plain.count && hasHit(upper, 1, 1, 1), "армянский (\(column)): прописные буквы дают тот же результат (\(upper.count) и \(plain.count))")
        check(hasHit(hits(column, "\(words[0]) \(words[1]) \(words[2])"), 1, 1, 1), "армянский (\(column)): три слова подряд находят Быт 1:1")
        check(hasHit(hits(column, "\(words[0])։ «\(words[1])», \(words[2])!"), 1, 1, 1), "армянский (\(column)): знаки препинания не мешают")
    }
}

// MARK: - 4. Стихи в ответах ИИ (AIAnswerParser.swift, QuotedVerseFinder.swift)

func checkAnswer(_ name: String, _ answer: String, text: String, quotes: [AIAnswerParser.Quote]) {
    let result = AIAnswerParser.split(answer)
    check(result.text == text, "ответ ИИ, \(name): объяснение «\(result.text)», а нужно «\(text)»")
    check(result.quotes == quotes, "ответ ИИ, \(name): стихи \(result.quotes), а нужно \(quotes)")
}

let refuge = AIAnswerParser.Quote(text: "Бог нам прибежище и сила", reference: "Псалом 45:2", code: "Psalms 46:1")
let love = AIAnswerParser.Quote(text: "Бог есть любовь", reference: "1 Иоанна 4:8", code: "1 John 4:8")
let loveLine = "Бог есть любовь | 1 Иоанна 4:8 | 1 John 4:8"

checkAnswer("стих первым", "VERSE_START\nБог нам прибежище и сила | Псалом 45:2 | Psalms 46:1\nVERSE_END\n\nСтрах знаком каждому.",
            text: "Страх знаком каждому.", quotes: [refuge])
checkAnswer("три стиха", """
VERSE_START
1. «Бог нам прибежище и сила» | Псалом 45:2 | Psalms 46:1
- **Бог есть любовь** | 1 Иоанна 4:8 | 1 John 4:8
[Не бойся, ибо Я с тобою] | [Исаия 41:10] | [Isaiah 41:10]
VERSE_END
Все три об одном.
""", text: "Все три об одном.", quotes: [
    refuge, love, AIAnswerParser.Quote(text: "Не бойся, ибо Я с тобою", reference: "Исаия 41:10", code: "Isaiah 41:10")
])
checkAnswer("стих в конце, без английской подписи", "Вот объяснение.\n\nVERSE_START\nГосподь — Пастырь мой | Псалом 22:1\nVERSE_END\n",
            text: "Вот объяснение.", quotes: [AIAnswerParser.Quote(text: "Господь — Пастырь мой", reference: "Псалом 22:1", code: nil)])
checkAnswer("нет закрывающей метки", "VERSE_START\n\(loveLine)\n\nЛюбовь изгоняет страх.\nИ ещё строка.",
            text: "Любовь изгоняет страх.\nИ ещё строка.", quotes: [love])
checkAnswer("подпись в скобках", "VERSE_START\nБог есть любовь (1 Иоанна 4:8)\nVERSE_END\nОбъяснение.",
            text: "Объяснение.", quotes: [AIAnswerParser.Quote(text: "Бог есть любовь", reference: "1 Иоанна 4:8", code: nil)])
checkAnswer("стих на две строки", "VERSE_START\nБог нам прибежище\nи сила | Псалом 45:2 | Psalms 46:1\nVERSE_END\nДальше.",
            text: "Дальше.", quotes: [refuge])
checkAnswer("всё в одной строке", "VERSE_START \(loveLine) VERSE_END Любовь изгоняет страх.", text: "Любовь изгоняет страх.", quotes: [love])
checkAnswer("метки в звёздочках", "**VERSE_START**\n\(loveLine)\n**VERSE_END**\nЛюбовь изгоняет страх.",
            text: "Любовь изгоняет страх.", quotes: [love])
checkAnswer("стих без подписи не теряется", "VERSE_START\nСлова без подписи\nVERSE_END\nОтвет.", text: "Слова без подписи\n\nОтвет.", quotes: [])
checkAnswer("без стиха", "Пожалуйста!", text: "Пожалуйста!", quotes: [])

/// Абзацы одной строкой: жирное в <>, заголовок с «#»
func outline(_ text: String) -> [String] {
    AIAnswerParser.blocks(in: text).map { block -> String in
        let words = block.runs.map { $0.isStrong ? "<\($0.text)>" : $0.text }.joined()
        switch block.kind {
        case .paragraph: return words
        case .heading: return "# \(words)"
        case .item(let marker): return "\(marker) \(words)"
        }
    }
}
let marked = """
### 1. Вера

Первый абзац, **важное** слово.
Вторая строка.

---
1. **Молитва.** Говорите с Богом.
2) Чтение
* Тишина
> Цитата
Конец*
"""
check(outline(marked) == ["# 1. Вера", "Первый абзац, <важное> слово.\nВторая строка.", "1. <Молитва.> Говорите с Богом.", "2. Чтение", "• Тишина", "Цитата\nКонец"],
      "разметка ответа ИИ: \(outline(marked))")
check(outline("Слово **без пары") == ["Слово без пары"], "разметка ответа ИИ: звёздочки без пары \(outline("Слово **без пары"))")
check(AIAnswerParser.plain("**Вера.** Первое\n- второе") == "Вера. Первое\n\n• второе", "ответ ИИ без разметки: \(AIAnswerParser.plain("**Вера.** Первое\n- второе"))")

// Подписи: все книги базы на трёх языках и то, как их пишет ИИ
for book in books {
    for name in book.names.prefix(3) {
        let place = QuotedVerseFinder.place(in: "\(name) 1:1–2")
        check(place == QuotedVerseFinder.Place(bookId: book.id, chapter: 1, verseFrom: 1, verseTo: 2), "подпись «\(name) 1:1–2»: \(String(describing: place))")
    }
}
let signatures: [(String, [Int]?)] = [
    ("Пс. 45:2", [19, 45, 2, 2]), ("Ин. 3:16–18", [43, 3, 16, 18]), ("Исаии 41:10", [23, 41, 10, 10]),
    ("Книга пророка Исаии 41:10", [23, 41, 10, 10]), ("Послание к Римлянам 8:28", [45, 8, 28, 28]),
    ("Первое послание к Коринфянам 13:4-7", [46, 13, 4, 7]), ("Psalms 46:1 (KJV)", [19, 46, 1, 1]), ("1 John 4:8", [62, 4, 8, 8]),
    ("Матфея 5:3-12", [40, 5, 3, 6]), ("Книга Радости 1:1", nil), ("Сирах 2:1", nil), ("Псалом 151:1", nil), ("Псалом 22", nil)
]
for (text, wanted) in signatures {
    let place = QuotedVerseFinder.place(in: text).map { [$0.bookId, $0.chapter, $0.verseFrom, $0.verseTo] }
    check(place == wanted, "подпись «\(text)»: \(String(describing: place)), а нужно \(String(describing: wanted))")
}

func verseTexts(_ columns: [String], _ book: Int, _ chapter: Int, _ verse: Int) -> [String] {
    var statement: OpaquePointer?
    defer { sqlite3_finalize(statement) }
    let sql = "SELECT \(columns.joined(separator: ", ")) FROM verses WHERE book_id = \(book) AND chapter = \(chapter) AND verse = \(verse);"
    guard sqlite3_prepare_v2(db, sql, -1, &statement, nil) == SQLITE_OK, sqlite3_step(statement) == SQLITE_ROW else { return [] }
    return columns.indices.map { VerseTextCleaner.clean(columnString(statement, Int32($0))) }
}

/// Стихи и поиск те же, что у приложения (AIChatVerses.swift)
func library(_ columns: [String]) -> QuotedVerseFinder.Library {
    QuotedVerseFinder.Library(
        texts: { verseTexts(columns, $0, $1, $2) },
        search: { words in
            for column in columns {
                let found = engine.search(db: db, query: words, column: column)
                if found.isEmpty { continue }
                return found.map { QuotedVerseFinder.Place(bookId: $0.bookId, chapter: $0.chapter, verseFrom: $0.verse, verseTo: $0.verse) }
            }
            return []
        }
    )
}
let libraries = ["hy": library(["text_hy_ararat", "text_hy"]), "ru": library(["text_ru"]), "en": library(["text_en"])]

// Цитаты, как их пишет ИИ: слова из другого перевода, псалмы по русскому счёту.
// Формат: язык | цитата | подпись ИИ | верное место по-английски | книга глава стих [последний стих]
let quotedVerses = """
hy | Մի՛ վախեցիր, որովհետև Ես քեզ հետ եմ, մի՛ երկնչիր, որովհետև Ես եմ քո Աստվածը: | Եսայի 41:10 | Isaiah 41:10 | 23 41 10
hy | Սերն համբերատար է, քաղցրասիրտ է, սերը չի նախանձում, սերը չի ամբարտավանանում, չի գոռոզանում, անվայել վարմունք չի ունենում, իրանը չի որոնում, չի գրգռվում, չար բան չի խորհում, անիրավության վրա չի ուրախանում, այլ ուրախանում է ճշմարտության հետ. ամեն բանի համբերում է, ամեն բանի հավատում, ամեն բանի հուսում, ամեն բանի տանում։ | Ա Կորնթացիներ 13:4-7 | 1 Corinthians 13:4-7 | 46 13 4 7
hy | Աստված է մեր ապավենը և զորությունը, երկնչում չի լինի, երբ երկիրը փոխվի | Սաղմոս 45:1 | Psalm 46:1 | 19 46 1
hy | Աստված մեր ապաստանն է և զորությունը, օգնական՝ ամենայն նեղութեանց մէջ, որ յայտնի եղաւ մեր մէջ։ | Սաղմոս 46:1 | Psalm 46:1 | 19 46 1
hy | Աստված մեր ապավենն է և զորությունը, փորձությունների մեջ մեր օգնականը, որ գտնվում է հույժ: | Սաղմոս 45:2 | Psalm 46:1 | 19 46 1
hy | Եկեք ինձ մոտ, բոլոր հոգնածներդ ու բեռնավորվածներդ, և ես հանգիստ կտամ ձեզ։ | Մատթեոս 11:28 | Matthew 11:28 | 40 11 28
hy | Ես եմ աշխարհի լույսը. ով իմ հետևից է գալիս, խավարի մեջ չի քայլի, այլ կունենա կյանքի լույսը։ | Հովհաննես 8:12 | John 8:12 | 43 8 12
hy | Տերը իմ հովիվն է, և ես կարիք չեմ ունենա։ | Սաղմոս 22:1 | Psalm 23:1 | 19 23 1
hy | Տերը իմ հովիվն է, և ես կարիք չեմ ունենա։ | Սաղմոս 23:1 | Psalm 23:1 | 19 23 1
hy | Տերն իմ լույսն է և իմ փրկությունը, ումի՞ց վախենամ։ | Սաղմոս 26:1 | Psalm 27:1 | 19 27 1
ru | Господь — Пастырь мой; я ни в чем не буду нуждаться | Псалом 22:1 | Psalm 23:1 | 19 23 1
ru | Бог нам прибежище и сила, скорый помощник в бедах | Псалом 45:2 | Psalm 46:1 | 19 46 1
ru | Слово Твое — светильник ноге моей и свет стезе моей. | Псалом 118:105 | Psalm 119:105 | 19 119 105
ru | Живущий под кровом Всевышнего под сенью Всемогущего покоится | Псалом 90:1 | Psalm 91:1 | 19 91 1
ru | Сердце чистое сотвори во мне, Боже, и дух правый обнови внутри меня. | Псалом 50:12 | Psalm 51:10 | 19 51 10
ru | Я взыскал Господа, и Он услышал меня, и от всех опасностей моих избавил меня. | Псалом 33:5 | Psalm 34:4 | 19 34 4
ru | Господь — свет мой и спасение мое: кого мне бояться? | Псалом 26:1 | Psalm 27:1 | 19 27 1
ru | Он исцеляет сокрушенных сердцем и врачует скорби их | Псалом 146:3 | Psalm 147:3 | 19 147 3
ru | Близок Господь ко всем призывающим Его, ко всем призывающим Его в истине. | Псалом 144:18 | Psalm 145:18 | 19 145 18
ru | Предай Господу путь твой и уповай на Него, и Он совершит | Псалом 36:5 | Psalm 37:5 | 19 37 5
ru | Возложи на Господа заботы твои, и Он поддержит тебя. | Псалом 54:23 | Psalm 55:22 | 19 55 22
ru | Возвожу очи мои к горам, откуда придет помощь моя. Помощь моя от Господа, сотворившего небо и землю. | Псалом 120:1-2 | Psalm 121:1-2 | 19 121 1 2
ru | Не нам, Господи, не нам, но имени Твоему дай славу, ради милости Твоей, ради истины Твоей. | Псалом 113:9 | Psalm 115:1 | 19 115 1
ru | Возлюбил я Господа, что Он услышал голос мой, моление мое | Псалом 114:1 | Psalm 116:1 | 19 116 1
ru | Научи нас так счислять дни наши, чтобы нам приобрести сердце мудрое. | Псалом 89:12 | Psalm 90:12 | 19 90 12
ru | но будьте друг ко другу добры, сострадательны, прощайте друг друга, как и Бог во Христе простил вас. | Ефесянам 4:32 | Ephesians 4:32 | 49 4 32
ru | Не заботьтесь ни о чем, но всегда в молитве и прошении с благодарением открывайте свои желания пред Богом | Филиппийцам 4:6 | Philippians 4:6 | 50 4 6
ru | Все заботы ваши возложите на Него, ибо Он печется о вас. | 1 Петра 5:7 | 1 Peter 5:7 | 60 5 7
ru | Не бойся, ибо Я с тобою; не смущайся, ибо Я Бог твой | Исаия 41:13 | Isaiah 41:10 | 23 41 10
en | Therefore do not worry about tomorrow, for tomorrow will worry about itself. Each day has enough trouble of its own. | Matthew 6:34 | Matthew 6:34 | 40 6 34
en | Consider it pure joy, my brothers and sisters, whenever you face trials of many kinds | James 1:2 | James 1:2 | 59 1 2
en | Cast all your anxiety on him because he cares for you. | 1 Peter 5:7 | 1 Peter 5:7 | 60 5 7
en | The LORD is close to the brokenhearted and saves those who are crushed in spirit. | Psalm 34:18 | Psalm 34:18 | 19 34 18
en | God is our refuge and strength, an ever-present help in trouble. | Psalm 46:1 | Psalm 46:1 | 19 46 1
en | Even though I walk through the darkest valley, I will fear no evil, for you are with me; your rod and your staff, they comfort me. | Psalm 23:4 | Psalm 23:4 | 19 23 4
en | He heals the brokenhearted and binds up their wounds. | Psalm 147:3 | Psalm 147:3 | 19 147 3
en | When I am afraid, I put my trust in you. | Psalm 56:3 | Psalm 56:3 | 19 56 3
"""
for line in quotedVerses.split(separator: "\n") {
    let parts = line.components(separatedBy: " | ")
    let numbers = (parts.last ?? "").split(separator: " ").compactMap { Int($0) }
    guard parts.count == 5, numbers.count >= 3, let library = libraries[parts[0]] else {
        check(false, "строка таблицы цитат: \(line)")
        continue
    }
    let wanted = QuotedVerseFinder.Place(bookId: numbers[0], chapter: numbers[1], verseFrom: numbers[2], verseTo: numbers.last ?? numbers[2])
    // Английская подпись верная, её нет вовсе, или в ней та же ошибка, что и в подписи на языке ответа
    let named = QuotedVerseFinder.place(in: parts[2])
    let mistaken = named.map { "\(books[$0.bookId - 1].names[2]) \($0.chapter):\($0.verseFrom)-\($0.verseTo)" }
    for code in [parts[3], nil, mistaken] {
        let place = QuotedVerseFinder.find(quote: parts[1], code: code, reference: parts[2], in: library)
        check(place == wanted, "цитата «\(parts[1].prefix(50))» (\(parts[2]), \(code ?? "без английской подписи")): \(String(describing: place)), а нужно \(parts[4])")
    }
}

// Русский счёт псалмов: номер на один меньше, а стих сдвинут, если надписание стоит отдельной строкой
var psalms: [(chapter: Int, verse: Int, text: String)] = []
var psalmStatement: OpaquePointer?
let psalmSQL = "SELECT chapter, verse, text_ru FROM verses WHERE book_id = 19 AND (chapter BETWEEN 11 AND 113 OR chapter BETWEEN 117 AND 146) AND id % 5 = 0 ORDER BY id;"
if sqlite3_prepare_v2(db, psalmSQL, -1, &psalmStatement, nil) == SQLITE_OK {
    while sqlite3_step(psalmStatement) == SQLITE_ROW {
        psalms.append((Int(sqlite3_column_int(psalmStatement, 0)), Int(sqlite3_column_int(psalmStatement, 1)), VerseTextCleaner.clean(columnString(psalmStatement, 2))))
    }
}
sqlite3_finalize(psalmStatement)
var psalmChecks = 0
var psalmMisses: [String] = []
if let russian = libraries["ru"] {
    for psalm in psalms {
        // Надписание в квадратных скобках ИИ не цитирует
        var quote = psalm.text
        if quote.hasPrefix("["), let close = quote.firstIndex(of: "]") { quote = String(quote[quote.index(after: close)...]) }
        guard BibleTextSearch.rawWords(quote).count >= 8 else { continue }
        for shift in 0...1 {
            psalmChecks += 1
            let place = QuotedVerseFinder.find(quote: quote, code: nil, reference: "Псалом \(psalm.chapter - 1):\(psalm.verse + shift)", in: russian)
            if place?.chapter != psalm.chapter || place?.verseFrom != psalm.verse { psalmMisses.append("\(psalm.chapter):\(psalm.verse)") }
        }
    }
    // Слов нет ни в одном стихе: номеру псалма без английской подписи не верим, другим книгам верим
    let invented = "Улыбка согревает даже самое холодное утро и дарит надежду уставшему путнику"
    check(QuotedVerseFinder.find(quote: invented, code: nil, reference: "Псалом 12:3", in: russian) == nil, "выдуманная цитата: псалом показывать нельзя")
    check(QuotedVerseFinder.find(quote: invented, code: nil, reference: "Книга Радости 1:1", in: russian) == nil, "выдуманная цитата: такой книги нет")
    let romans = QuotedVerseFinder.Place(bookId: 45, chapter: 8, verseFrom: 28, verseTo: 28)
    check(QuotedVerseFinder.find(quote: invented, code: nil, reference: "Римлянам 8:28", in: russian) == romans, "пересказ своими словами: верим названному месту")
}
check(psalmChecks > 500, "псалмов по русскому счёту проверено мало: \(psalmChecks)")
check(psalmMisses.count * 100 <= psalmChecks, "псалмы по русскому счёту: мимо \(psalmMisses.count) из \(psalmChecks): \(psalmMisses.prefix(12))")

sqlite3_close(db)

print("Проверок: \(checks), ошибок: \(failures.count)")
if !failures.isEmpty {
    exit(1)
}
