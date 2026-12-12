import Foundation
import SQLite3

// MARK: - Запросы к полнотекстовому индексу (FTS5) Библии
// Только SQL: без экранов и без менеджеров приложения, поэтому тот же код гоняет тест на настоящей bible.db
// (Tests/ScriptureSearchTests, CI «Scripture Search»). Замок базы держит вызывающий (`BibleDatabase.search`).

/// Найденный стих: названия книги на трёх языках и текст из того столбца, по которому искали
struct BibleTextHit: Equatable {
    let bookId: Int
    let nameHy: String
    let nameRu: String
    let nameEn: String
    let chapter: Int
    let verse: Int
    let text: String
}

final class BibleTextSearchEngine {
    /// Столбцы с текстом стихов, по которым есть индекс
    static let columns: Set<String> = ["text_hy", "text_hy_ararat", "text_ru", "text_en"]

    private var yoVocabulary: YoVocabulary?

    /// Последняя ошибка SQLite (nil, если запросы прошли чисто). Смотрит тест.
    private(set) var lastError: String?

    /// Ищет стихи по словам запроса в одном столбце. Сначала идут стихи, где слова стоят подряд, потом остальные,
    /// внутри каждой группы по порядку книг. Регистр, знаки препинания и (для русского) «е/ё» не важны.
    func search(db: OpaquePointer?, query: String, column: String, limit: Int = 150) -> [BibleTextHit] {
        lastError = nil
        guard let db = db, BibleTextSearchEngine.columns.contains(column) else { return [] }
        let words = BibleTextSearch.queryWords(query)
        guard !words.isEmpty else { return [] }

        let yo = column == "text_ru" ? vocabulary(db: db) : YoVocabulary(words: [])
        guard let queries = BibleTextSearch.ftsQueries(words: words, yo: yo) else { return [] }

        var hits: [BibleTextHit] = []
        var seen = Set<Int>()
        let expressions = [queries.phrase, queries.allWords].compactMap { $0 }
        for expression in expressions {
            for hit in run(db: db, column: column, expression: expression, limit: limit) {
                let key = hit.bookId * 1_000_000 + hit.chapter * 1_000 + hit.verse
                if seen.insert(key).inserted { hits.append(hit) }
                if hits.count >= limit { return hits }
            }
        }
        return hits
    }

    private func run(db: OpaquePointer, column: String, expression: String, limit: Int) -> [BibleTextHit] {
        let sql = """
        SELECT v.book_id, b.name_hy, b.name_ru, b.name_en, v.chapter, v.verse, v.\(column)
        FROM verses_fts f
        JOIN verses v ON v.id = f.rowid
        JOIN books b ON b.id = v.book_id
        WHERE f.\(column) MATCH ?
        ORDER BY f.rowid
        LIMIT \(limit);
        """

        var statement: OpaquePointer?
        guard sqlite3_prepare_v2(db, sql, -1, &statement, nil) == SQLITE_OK else {
            lastError = "prepare: " + errorText(db)
            sqlite3_finalize(statement)
            return []
        }
        defer { sqlite3_finalize(statement) }

        let transient = unsafeBitCast(-1, to: sqlite3_destructor_type.self)
        sqlite3_bind_text(statement, 1, expression, -1, transient)

        var hits: [BibleTextHit] = []
        while true {
            let code = sqlite3_step(statement)
            if code == SQLITE_ROW {
                hits.append(BibleTextHit(
                    bookId: Int(sqlite3_column_int(statement, 0)),
                    nameHy: text(statement, 1),
                    nameRu: text(statement, 2),
                    nameEn: text(statement, 3),
                    chapter: Int(sqlite3_column_int(statement, 4)),
                    verse: Int(sqlite3_column_int(statement, 5)),
                    text: VerseTextCleaner.clean(text(statement, 6))
                ))
            } else {
                if code != SQLITE_DONE { lastError = "step: " + errorText(db) }
                break
            }
        }
        return hits
    }

    /// Слова с «ё» из русского текста: читается один раз (около двухсот стихов из 31 тысячи)
    private func vocabulary(db: OpaquePointer) -> YoVocabulary {
        if let cached = yoVocabulary { return cached }

        var statement: OpaquePointer?
        guard sqlite3_prepare_v2(db, "SELECT text_ru FROM verses WHERE text_ru LIKE '%ё%';", -1, &statement, nil) == SQLITE_OK else {
            sqlite3_finalize(statement)
            return YoVocabulary(words: [])
        }
        var words: [String] = []
        while sqlite3_step(statement) == SQLITE_ROW {
            for word in BibleTextSearch.rawWords(text(statement, 0)) where word.lowercased().contains("ё") {
                words.append(word)
            }
        }
        sqlite3_finalize(statement)

        let result = YoVocabulary(words: words)
        yoVocabulary = result
        return result
    }

    private func text(_ statement: OpaquePointer?, _ index: Int32) -> String {
        guard let statement = statement, let cString = sqlite3_column_text(statement, index) else { return "" }
        return String(cString: cString)
    }

    private func errorText(_ db: OpaquePointer) -> String {
        if let message = sqlite3_errmsg(db) { return String(cString: message) }
        return "unknown"
    }
}
