import Foundation
import SQLite3

// MARK: - Модели данных Библии

struct BibleBook: Identifiable, Codable, Hashable {
    let id: Int // Номер книги (1-66)
    let nameHy: String
    let nameRu: String
    let nameEn: String
    let shortNameHy: String
    let shortNameRu: String
    let shortNameEn: String
    let chaptersCount: Int
    
    var name: String {
        let savedLang = AppGroupConstants.sharedDefaults.string(forKey: "app_language")
        let lang = savedLang ?? Bundle.main.preferredLocalizations.first ?? "hy"
        if lang.hasPrefix("ru") || lang == "russian" {
            return nameRu
        } else if lang.hasPrefix("en") || lang == "english" {
            return nameEn
        } else {
            return nameHy
        }
    }
    
    var shortName: String {
        let savedLang = AppGroupConstants.sharedDefaults.string(forKey: "app_language")
        let lang = savedLang ?? Bundle.main.preferredLocalizations.first ?? "hy"
        if lang.hasPrefix("ru") || lang == "russian" {
            return shortNameRu
        } else if lang.hasPrefix("en") || lang == "english" {
            return shortNameEn
        } else {
            return shortNameHy
        }
    }
    
    var isNewTestament: Bool {
        return id >= 40 // Книги Нового Завета начинаются с Евангелия от Матфея (40)
    }
}

struct BibleVerseText: Identifiable, Codable, Hashable {
    let id: Int
    let bookId: Int
    let chapter: Int
    let verseNumber: Int
    let textHy: String          // Эчмиадзин 1895
    let textHyArarat: String    // Нор Арарат 2018
    let textRu: String
    let textEn: String
    
    func text(for language: AppLanguage) -> String {
        switch language {
        case .armenian:
            // Выбираем перевод по настройке пользователя
            // (старые сохранения в Избранном могли сохраниться с пометками базы, поэтому чистим и здесь)
            switch BibleManager.shared.armenianEdition {
            case .ararat:
                return VerseTextCleaner.clean(textHyArarat.isEmpty ? textHy : textHyArarat)
            case .echmiadzin, .grabar:
                return VerseTextCleaner.clean(textHy)
            }
        case .russian: return VerseTextCleaner.clean(textRu)
        case .english: return VerseTextCleaner.clean(textEn)
        }
    }
    
    func reference(for language: AppLanguage, bookName: String) -> String {
        switch language {
        case .armenian: return "\(bookName) \(chapter):\(verseNumber)"
        case .russian: return "\(bookName) \(chapter):\(verseNumber)"
        case .english: return "\(bookName) \(chapter):\(verseNumber)"
        }
    }
}

struct BibleChapterText: Identifiable, Codable, Hashable {
    var id: String { "\(book.id)_\(chapterNumber)" }
    let book: BibleBook
    let chapterNumber: Int
    let verses: [BibleVerseText]
}

struct BibleSearchResult: Identifiable, Hashable {
    var id: String { "\(bookId)_\(chapter)_\(verseNumber)" }
    let bookId: Int
    let bookName: String
    let chapter: Int
    let verseNumber: Int
    let text: String
}

// MARK: - Менеджер Базы Данных SQLite

class BibleDatabase {
    static let shared = BibleDatabase()
    
    private var db: OpaquePointer?
    private let dbName = "bible"
    private let lock = NSLock()
    
    @inline(__always)
    private func columnText(_ statement: OpaquePointer?, _ index: Int32) -> String {
        guard let statement, let cStr = sqlite3_column_text(statement, index) else { return "" }
        return String(cString: cStr)
    }

    /// Текст стиха из базы без служебных пометок ({nl}, {was}, примечания переводчиков), см. VerseTextCleaner.
    /// Так он попадает и на экран, и в Избранное, и на виджет, и в поиск.
    private func verseColumn(_ statement: OpaquePointer?, _ index: Int32) -> String {
        VerseTextCleaner.clean(columnText(statement, index))
    }
    
    private init() {
        openDatabase()
    }
    
    deinit {
        closeDatabase()
    }
    
    private func ensureDatabaseOpen() {
        if db == nil {
            openDatabase()
        }
    }
    
    private func openDatabase() {
        guard let bundlePath = Bundle.main.path(forResource: dbName, ofType: "db") else {
            print("Bible database file '\(dbName).db' not found in bundle resources.")
            return
        }
        
        // 1. Попытка открыть напрямую из Bundle через URI с флагом immutable=1
        // Флаг immutable сообщает SQLite, что база лежит на носителе 'только для чтения'
        // и отключает попытки создания служебных файлов (-wal, -shm) в папке Bundle.
        let uri = "file:\(bundlePath)?immutable=1"
        if sqlite3_open_v2(uri, &db, SQLITE_OPEN_READONLY | SQLITE_OPEN_URI | SQLITE_OPEN_FULLMUTEX, nil) == SQLITE_OK {
            print("Successfully opened Bible database directly from bundle (immutable mode).")
            return
        }
        
        // 2. Если прямой доступ к Bundle ограничен ОС (iOS Sandbox), копируем базу в Application Support
        do {
            let fileManager = FileManager.default
            let appSupportDir = try fileManager.url(for: .applicationSupportDirectory, in: .userDomainMask, appropriateFor: nil, create: true)
            let destUrl = appSupportDir.appendingPathComponent("\(dbName).db")
            
            let bundleSize = (try? fileManager.attributesOfItem(atPath: bundlePath)[.size] as? Int64) ?? 0
            let destSize = (try? fileManager.attributesOfItem(atPath: destUrl.path)[.size] as? Int64) ?? 0
            
            if !fileManager.fileExists(atPath: destUrl.path) || destSize != bundleSize {
                if fileManager.fileExists(atPath: destUrl.path) {
                    try? fileManager.removeItem(at: destUrl)
                }
                try fileManager.copyItem(atPath: bundlePath, toPath: destUrl.path)
                print("Copied Bible database to Application Support.")
            }
            
            if sqlite3_open_v2(destUrl.path, &db, SQLITE_OPEN_READONLY | SQLITE_OPEN_FULLMUTEX, nil) == SQLITE_OK {
                print("Successfully opened Bible database from Application Support.")
                return
            }
        } catch {
            print("Error copying/opening Bible database in Application Support: \(error)")
        }
        
        // 3. Fallback — обычный вызов
        if sqlite3_open_v2(bundlePath, &db, SQLITE_OPEN_READONLY | SQLITE_OPEN_FULLMUTEX, nil) != SQLITE_OK {
            print("Error opening Bible database at path: \(bundlePath)")
            db = nil
        } else {
            print("Successfully opened Bible database in fallback mode.")
        }
    }
    
    private func closeDatabase() {
        lock.lock()
        defer { lock.unlock() }
        if db != nil {
            sqlite3_close(db)
            db = nil
            print("Closed Bible database connection.")
        }
    }
    
    // MARK: - Получение списка книг
    
    var books: [BibleBook] {
        getBooks()
    }
    
    func getBooks() -> [BibleBook] {
        lock.lock()
        defer { lock.unlock() }
        
        ensureDatabaseOpen()
        guard db != nil else { return [] }
        
        var books: [BibleBook] = []
        let query = "SELECT id, name_hy, name_ru, name_en, short_name_hy, short_name_ru, short_name_en, chapters_count FROM books ORDER BY id ASC;"
        var statement: OpaquePointer?
        
        if sqlite3_prepare_v2(db, query, -1, &statement, nil) == SQLITE_OK {
            while sqlite3_step(statement) == SQLITE_ROW {
                let id = Int(sqlite3_column_int(statement, 0))
                let nameHy = columnText(statement, 1)
                let nameRu = columnText(statement, 2)
                let nameEn = columnText(statement, 3)
                let shortNameHy = columnText(statement, 4)
                let shortNameRu = columnText(statement, 5)
                let shortNameEn = columnText(statement, 6)
                let chaptersCount = Int(sqlite3_column_int(statement, 7))
                
                let book = BibleBook(
                    id: id,
                    nameHy: nameHy,
                    nameRu: nameRu,
                    nameEn: nameEn,
                    shortNameHy: shortNameHy,
                    shortNameRu: shortNameRu,
                    shortNameEn: shortNameEn,
                    chaptersCount: chaptersCount
                )
                books.append(book)
            }
        } else {
            print("Error preparing getBooks query.")
        }
        
        sqlite3_finalize(statement)
        return books
    }
    
    // MARK: - Получение книги по ID
    
    func getBook(id: Int) -> BibleBook? {
        lock.lock()
        defer { lock.unlock() }
        
        ensureDatabaseOpen()
        guard db != nil else { return nil }
        
        let query = "SELECT id, name_hy, name_ru, name_en, short_name_hy, short_name_ru, short_name_en, chapters_count FROM books WHERE id = ? LIMIT 1;"
        var statement: OpaquePointer?
        var book: BibleBook? = nil
        
        if sqlite3_prepare_v2(db, query, -1, &statement, nil) == SQLITE_OK {
            sqlite3_bind_int(statement, 1, Int32(id))
            
            if sqlite3_step(statement) == SQLITE_ROW {
                let id = Int(sqlite3_column_int(statement, 0))
                let nameHy = columnText(statement, 1)
                let nameRu = columnText(statement, 2)
                let nameEn = columnText(statement, 3)
                let shortNameHy = columnText(statement, 4)
                let shortNameRu = columnText(statement, 5)
                let shortNameEn = columnText(statement, 6)
                let chaptersCount = Int(sqlite3_column_int(statement, 7))
                
                book = BibleBook(
                    id: id,
                    nameHy: nameHy,
                    nameRu: nameRu,
                    nameEn: nameEn,
                    shortNameHy: shortNameHy,
                    shortNameRu: shortNameRu,
                    shortNameEn: shortNameEn,
                    chaptersCount: chaptersCount
                )
            }
        }
        
        sqlite3_finalize(statement)
        return book
    }
    
    // MARK: - Получение текста главы
    
    func getChapterText(bookId: Int, chapter: Int) -> BibleChapterText? {
        guard let book = getBook(id: bookId) else { return nil }
        
        lock.lock()
        defer { lock.unlock() }
        
        ensureDatabaseOpen()
        guard db != nil else { return nil }
        
        var verses: [BibleVerseText] = []
        let query = "SELECT id, verse, text_hy, text_ru, text_en, COALESCE(text_hy_ararat, '') FROM verses WHERE book_id = ? AND chapter = ? ORDER BY verse ASC;"
        var statement: OpaquePointer?
        
        if sqlite3_prepare_v2(db, query, -1, &statement, nil) == SQLITE_OK {
            sqlite3_bind_int(statement, 1, Int32(bookId))
            sqlite3_bind_int(statement, 2, Int32(chapter))
            
            while sqlite3_step(statement) == SQLITE_ROW {
                let id = Int(sqlite3_column_int(statement, 0))
                let verseNum = Int(sqlite3_column_int(statement, 1))
                let textHy = verseColumn(statement, 2)
                let textRu = verseColumn(statement, 3)
                let textEn = verseColumn(statement, 4)
                let textHyArarat = verseColumn(statement, 5)
                
                let verse = BibleVerseText(
                    id: id,
                    bookId: bookId,
                    chapter: chapter,
                    verseNumber: verseNum,
                    textHy: textHy,
                    textHyArarat: textHyArarat,
                    textRu: textRu,
                    textEn: textEn
                )
                verses.append(verse)
            }
        }
        
        sqlite3_finalize(statement)
        
        guard !verses.isEmpty else { return nil }
        return BibleChapterText(book: book, chapterNumber: chapter, verses: verses)
    }
    
    // MARK: - Получение конкретного стиха
    
    func getVerseText(bookId: Int, chapter: Int, verse: Int) -> BibleVerseText? {
        lock.lock()
        defer { lock.unlock() }
        
        ensureDatabaseOpen()
        guard db != nil else { return nil }
        
        let query = "SELECT id, text_hy, text_ru, text_en, COALESCE(text_hy_ararat, '') FROM verses WHERE book_id = ? AND chapter = ? AND verse = ? LIMIT 1;"
        var statement: OpaquePointer?
        var verseText: BibleVerseText? = nil
        
        if sqlite3_prepare_v2(db, query, -1, &statement, nil) == SQLITE_OK {
            sqlite3_bind_int(statement, 1, Int32(bookId))
            sqlite3_bind_int(statement, 2, Int32(chapter))
            sqlite3_bind_int(statement, 3, Int32(verse))
            
            if sqlite3_step(statement) == SQLITE_ROW {
                let id = Int(sqlite3_column_int(statement, 0))
                let textHy = verseColumn(statement, 1)
                let textRu = verseColumn(statement, 2)
                let textEn = verseColumn(statement, 3)
                let textHyArarat = verseColumn(statement, 4)
                
                verseText = BibleVerseText(
                    id: id,
                    bookId: bookId,
                    chapter: chapter,
                    verseNumber: verse,
                    textHy: textHy,
                    textHyArarat: textHyArarat,
                    textRu: textRu,
                    textEn: textEn
                )
            }
        }
        
        sqlite3_finalize(statement)
        return verseText
    }
    
    // MARK: - Полнотекстовый поиск FTS5
    
    func search(query: String, language: AppLanguage) -> [BibleSearchResult] {
        let cleanQuery = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard cleanQuery.count >= 2 else { return [] }
        
        lock.lock()
        defer { lock.unlock() }
        
        ensureDatabaseOpen()
        guard db != nil else { return [] }
        
        var results: [BibleSearchResult] = []
        
        let searchColumn: String
        switch language {
        case .armenian:
            searchColumn = BibleManager.shared.armenianEdition == .ararat ? "text_hy_ararat" : "text_hy"
        case .russian:
            searchColumn = "text_ru"
        case .english:
            searchColumn = "text_en"
        }
        
        let sql = """
        SELECT v.book_id, b.name_hy, b.name_ru, b.name_en, v.chapter, v.verse, v.text_hy, v.text_ru, v.text_en, COALESCE(v.text_hy_ararat, '')
        FROM verses_fts f
        JOIN verses v ON v.id = f.rowid
        JOIN books b ON b.id = v.book_id
        WHERE f.\(searchColumn) MATCH ?
        LIMIT 100;
        """
        
        var statement: OpaquePointer?
        
        if sqlite3_prepare_v2(db, sql, -1, &statement, nil) == SQLITE_OK {
            // В запрос идут только слова (буквы и цифры), каждое в кавычках. Раньше знаки препинания попадали в запрос
            // как есть: запятая, точка, «?», «:» или дефис — это синтаксис FTS5, запрос падал с ошибкой, и поиск
            // молча ничего не находил («Господи, помилуй», «Иоанна 3:16», «не убий!»).
            let words = cleanQuery
                .split(whereSeparator: { !($0.isLetter || $0.isNumber) })
                .map(String.init)
            guard !words.isEmpty else {
                sqlite3_finalize(statement)
                return []
            }
            let phrase = "\"" + words.joined(separator: " ") + "\""
            // Все слова должны встретиться в стихе, последнее может быть началом слова
            let allWords = words.enumerated()
                .map { index, word in index == words.count - 1 ? "\"\(word)\"*" : "\"\(word)\"" }
                .joined(separator: " ")
            let ftsQuery = "\(phrase) OR (\(allWords))"

            let SQLITE_TRANSIENT = unsafeBitCast(-1, to: sqlite3_destructor_type.self)
            sqlite3_bind_text(statement, 1, (ftsQuery as NSString).utf8String, -1, SQLITE_TRANSIENT)
            
            while sqlite3_step(statement) == SQLITE_ROW {
                let bookId = Int(sqlite3_column_int(statement, 0))
                
                let bNameHy = columnText(statement, 1)
                let bNameRu = columnText(statement, 2)
                let bNameEn = columnText(statement, 3)
                
                let chapter = Int(sqlite3_column_int(statement, 4))
                let verseNum = Int(sqlite3_column_int(statement, 5))
                
                let textHy = verseColumn(statement, 6)
                let textRu = verseColumn(statement, 7)
                let textEn = verseColumn(statement, 8)
                let textHyArarat = verseColumn(statement, 9)
                
                let bookName: String
                let displayedText: String
                switch language {
                case .armenian:
                    bookName = bNameHy
                    if BibleManager.shared.armenianEdition == .ararat && !textHyArarat.isEmpty {
                        displayedText = textHyArarat
                    } else {
                        displayedText = textHy
                    }
                case .russian:
                    bookName = bNameRu
                    displayedText = textRu
                case .english:
                    bookName = bNameEn
                    displayedText = textEn
                }
                
                let result = BibleSearchResult(
                    bookId: bookId,
                    bookName: bookName,
                    chapter: chapter,
                    verseNumber: verseNum,
                    text: displayedText
                )
                results.append(result)
            }
        } else {
            print("Error preparing FTS5 search query.")
            if let errorMsg = sqlite3_errmsg(db) {
                print("SQLite FTS5 Error: \(String(cString: errorMsg))")
            }
        }
        
        sqlite3_finalize(statement)
        return results
    }
    
    // MARK: - Получение случайного стиха из всей базы Библии
    
    func getRandomVerse(scope: VerseSourceScope = .allBible) -> BibleVerse? {
        if scope == .goldenVerses {
            return BibleVerse.database.randomElement()
        }
        
        lock.lock()
        defer { lock.unlock() }
        
        ensureDatabaseOpen()
        guard db != nil else {
            return BibleVerse.database.randomElement()
        }
        
        let condition: String
        switch scope {
        case .allBible:
            condition = "1=1"
        case .gospels:
            condition = "v.book_id IN (40, 41, 42, 43)"
        case .newTestament:
            condition = "v.book_id >= 40"
        case .psalmsProverbs:
            condition = "v.book_id IN (19, 20)"
        case .goldenVerses:
            condition = "1=1"
        }
        
        // Берём не один стих, а выборку: любой стих Библии годился, и на экране появлялись обрывки вроде «И сказал Господь Моисею, говоря:».
        // Из выборки остаются стихи с законченной мыслью (VerseQuality), а из них самый насыщенный смыслом. Выбор остаётся случайным:
        // выборка случайная, а проходит её примерно треть стихов, так что из сорока подходящих находится почти всегда.
        let sampleSize = 40
        let sql = """
        SELECT v.id, b.name_hy, b.name_ru, b.name_en, v.chapter, v.verse, v.text_hy, v.text_ru, v.text_en, COALESCE(v.text_hy_ararat, '')
        FROM verses v
        JOIN books b ON b.id = v.book_id
        WHERE \(condition) AND LENGTH(v.text_hy) > 15
        ORDER BY RANDOM()
        LIMIT \(sampleSize);
        """

        var statement: OpaquePointer?
        var best: (verse: BibleVerse, score: Int)? = nil

        if sqlite3_prepare_v2(db, sql, -1, &statement, nil) == SQLITE_OK {
            while sqlite3_step(statement) == SQLITE_ROW {
                let bNameHy = columnText(statement, 1)
                let bNameRu = columnText(statement, 2)
                let bNameEn = columnText(statement, 3)
                let chapter = Int(sqlite3_column_int(statement, 4))
                let verseNum = Int(sqlite3_column_int(statement, 5))
                let textHy = verseColumn(statement, 6)
                let textRu = verseColumn(statement, 7)
                let textEn = verseColumn(statement, 8)
                let textHyArarat = verseColumn(statement, 9)

                // Обрывок, зачин речи, перечень или пересказ события: пропускаем
                guard VerseQuality.isMeaningful(textHy: textHy, textRu: textRu, textEn: textEn) else { continue }

                let candidate = BibleVerse(
                    textHy: textHy,
                    textHyArarat: textHyArarat,
                    textRu: textRu,
                    textEn: textEn,
                    refHy: "\(bNameHy) \(chapter):\(verseNum)",
                    refRu: "\(bNameRu) \(chapter):\(verseNum)",
                    refEn: "\(bNameEn) \(chapter):\(verseNum)",
                    isPrayer: false
                )
                let score = VerseQuality.richness(textRu: textRu)
                // При равной насыщенности остаётся первый, а порядок в выборке случайный
                if best == nil || score > (best?.score ?? 0) {
                    best = (candidate, score)
                }
            }
        } else {
            print("Error preparing getRandomVerse query.")
        }

        sqlite3_finalize(statement)
        // Если в выборке не нашлось ни одного подходящего стиха (почти невозможно), берём из отобранных вручную
        return best?.verse ?? BibleVerse.database.randomElement()
    }
    
    // MARK: - Поиск стиха по библейской ссылке (для обогащения переводами)
    
    func lookupVerseTexts(referenceHy: String) -> (textHy: String, textHyArarat: String)? {
        let parts = referenceHy.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let lastSpace = parts.lastIndex(of: " ") else { return nil }
        let bookName = String(parts[..<lastSpace]).trimmingCharacters(in: .whitespacesAndNewlines)
        let chapterVerse = String(parts[parts.index(after: lastSpace)...])
        
        let colon = chapterVerse.firstIndex(of: ":") ?? chapterVerse.firstIndex(of: "։")
        guard let colonIdx = colon else { return nil }
        let chapterStr = String(chapterVerse[..<colonIdx])
        var verseStr = String(chapterVerse[chapterVerse.index(after: colonIdx)...])
        if let dash = verseStr.firstIndex(of: "-") {
            verseStr = String(verseStr[..<dash])
        }
        
        guard let chapter = Int(chapterStr.trimmingCharacters(in: .whitespacesAndNewlines)),
              let verse = Int(verseStr.trimmingCharacters(in: .whitespacesAndNewlines)) else {
            return nil
        }
        
        // Нормализация частых армянских названий книг
        var normalizedBook = bookName
        if bookName.hasPrefix("Առակ") { normalizedBook = "Առակ" }
        else if bookName.hasPrefix("Սաղմոս") { normalizedBook = "Սաղմոս" }
        else if bookName.hasPrefix("Հովհան") { normalizedBook = "Հովհան" }
        else if bookName.hasPrefix("Մատթ") { normalizedBook = "Մատթ" }
        else if bookName.hasPrefix("Ղուկ") { normalizedBook = "Ղուկ" }
        else if bookName.hasPrefix("Մարկ") { normalizedBook = "Մարկ" }
        
        lock.lock()
        defer { lock.unlock() }
        
        ensureDatabaseOpen()
        guard db != nil else { return nil }
        
        let sql = """
        SELECT v.text_hy, COALESCE(v.text_hy_ararat, '')
        FROM verses v
        JOIN books b ON b.id = v.book_id
        WHERE (b.name_hy LIKE ? OR ? LIKE b.name_hy || '%')
          AND v.chapter = ? AND v.verse = ?
        LIMIT 1;
        """
        
        var statement: OpaquePointer?
        var result: (textHy: String, textHyArarat: String)? = nil
        
        if sqlite3_prepare_v2(db, sql, -1, &statement, nil) == SQLITE_OK {
            let searchPattern = "%\(normalizedBook)%"
            sqlite3_bind_text(statement, 1, (searchPattern as NSString).utf8String, -1, nil)
            sqlite3_bind_text(statement, 2, (bookName as NSString).utf8String, -1, nil)
            sqlite3_bind_int(statement, 3, Int32(chapter))
            sqlite3_bind_int(statement, 4, Int32(verse))
            
            if sqlite3_step(statement) == SQLITE_ROW {
                let textHy = verseColumn(statement, 0)
                let textHyArarat = verseColumn(statement, 1)
                result = (textHy: textHy, textHyArarat: textHyArarat)
            }
        }
        sqlite3_finalize(statement)
        return result
    }
    
    // MARK: - Обогащение стиха переводами из SQLite базы
    
    func enrichVerse(_ verse: BibleVerse) -> BibleVerse {
        if verse.isPrayer || (!verse.textHy.isEmpty && !verse.textHyArarat.isEmpty) {
            return verse
        }
        
        if let found = lookupVerseTexts(referenceHy: verse.refHy) {
            let araratText = !found.textHyArarat.isEmpty ? found.textHyArarat : verse.textHyArarat
            let echmiadzinText = !found.textHy.isEmpty ? found.textHy : verse.textHy
            return BibleVerse(
                id: verse.id,
                textHy: echmiadzinText,
                textHyArarat: araratText,
                textRu: verse.textRu,
                textEn: verse.textEn,
                refHy: verse.refHy,
                refRu: verse.refRu,
                refEn: verse.refEn,
                isPrayer: verse.isPrayer
            )
        }
        return verse
    }
}

// MARK: - Источник выборки стихов
enum VerseSourceScope: String, CaseIterable, Identifiable, Codable {
    case allBible = "all_bible"
    case gospels = "gospels"
    case newTestament = "new_testament"
    case psalmsProverbs = "psalms_proverbs"
    case goldenVerses = "golden_verses"
    
    var id: String { rawValue }
    
    var icon: String {
        switch self {
        case .allBible: return "book.fill"
        case .gospels: return "cross.fill"
        case .newTestament: return "dove.fill"
        case .psalmsProverbs: return "scroll.fill"
        case .goldenVerses: return "sparkles"
        }
    }
    
    func title(for language: AppLanguage) -> String {
        switch self {
        case .allBible:
            return "scope_all_bible".localized(for: language)
        case .gospels:
            return "scope_gospels".localized(for: language)
        case .newTestament:
            return "scope_new_testament".localized(for: language)
        case .psalmsProverbs:
            return "scope_psalms_proverbs".localized(for: language)
        case .goldenVerses:
            return "scope_golden_verses".localized(for: language)
        }
    }
}
