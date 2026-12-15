import SwiftUI

/// Поиск по Библии: одно поле на два способа.
/// - Ссылка («Ин 3:16», «1 Кор 13», «Быт 1», «John 3:16-18», «Սաղ 23») разбирается ScriptureQueryParser: сверху появляется переход к месту,
///   а если название книги набрано не целиком — подсказки книг.
/// - Остальное ищется по тексту стихов (BibleTextSearch и BibleTextSearchEngine): слова в стихе подсвечиваются.
struct BibleSearchView: View {
    @Binding var navigationPath: [BibleNavigationState]
    @Binding var isPresented: Bool

    @ObservedObject var manager = BibleManager.shared
    @State private var searchQuery = ""
    @State private var searchResults: [BibleSearchResult] = []
    @State private var isSearching = false
    @State private var searchTask: Task<Void, Never>? = nil
    /// Номер последнего запущенного поиска: ответ более раннего устарел и выбрасывается
    @State private var searchGeneration = 0
    /// Как понята запись: ссылка, подсказки книг или слова стиха
    @State private var interpretation: ScriptureQuery = .text
    /// Слова запроса для подсветки в найденных стихах
    @State private var highlightWords: [String] = []
    /// Книги по номеру (читаются один раз при открытии): названия в переходах и число глав
    @State private var booksById: [Int: BibleBook] = [:]
    /// Текст стиха, к которому ведёт ссылка
    @State private var referencePreview = ""

    @Environment(\.colorScheme) private var colorScheme
    @FocusState private var isSearchFieldFocused: Bool

    private var accentColor: Color {
        manager.accentTheme.color
    }

    private var backgroundColor: Color {
        Paper.page
    }

    private var cardBgColor: Color {
        Paper.sheet
    }

    private var cardBorderColor: Color {
        Paper.fillMuted
    }

    // MARK: - Переходы к месту

    /// Строка перехода: к месту из ссылки или к книге из подсказок
    private struct PlaceJump: Identifiable {
        let id: String
        let bookId: Int
        let chapter: Int
        let verse: Int?
        let title: String
        let detail: String
    }

    private func bookName(_ book: BibleBook) -> String {
        switch manager.appLanguage {
        case .armenian: return book.nameHy
        case .russian: return book.nameRu
        case .english: return book.nameEn
        }
    }

    /// Подсказки книг (а не одно место из ссылки)
    private var showsBookSuggestions: Bool {
        if case .books = interpretation { return true }
        return false
    }

    private var placeJumps: [PlaceJump] {
        let language = manager.appLanguage
        switch interpretation {
        case .text:
            return []
        case .reference(let reference):
            guard let book = booksById[reference.bookId] else { return [] }
            return [PlaceJump(
                id: "reference",
                bookId: reference.bookId,
                chapter: reference.chapter,
                verse: reference.verse,
                title: reference.label(bookName: bookName(book)),
                detail: referencePreview
            )]
        case .chapterOutOfRange(let bookId, _):
            // Такой главы нет: говорим, сколько их в книге, и ведём к началу книги
            guard let book = booksById[bookId] else { return [] }
            let message = String(format: "search_chapter_out_of_range".localized(for: language), book.chaptersCount)
            return [PlaceJump(id: "range", bookId: bookId, chapter: 1, verse: nil, title: bookName(book), detail: message)]
        case .books(let ids, let chapter, let verse):
            var jumps: [PlaceJump] = []
            for id in ids {
                guard let book = booksById[id] else { continue }
                var title = bookName(book)
                var targetChapter = 1
                var targetVerse: Int? = nil
                // Числа, которые человек уже набрал после названия, переносим на подсказку, если в книге такая глава есть
                if let chapter = chapter, chapter <= book.chaptersCount {
                    title += " \(chapter)"
                    targetChapter = chapter
                    if let verse = verse {
                        title += ":\(verse)"
                        targetVerse = verse
                    }
                }
                let count = "\(book.chaptersCount) \("chapters_count_label".localized(for: language))"
                jumps.append(PlaceJump(id: "book\(id)", bookId: id, chapter: targetChapter, verse: targetVerse, title: title, detail: count))
            }
            return jumps
        }
    }

    /// Стихи ищем, пока запись не разобрана как полная ссылка (в ссылке «Ин 3:16» слов стиха нет)
    private var wantsTextSearch: Bool {
        switch interpretation {
        case .reference, .chapterOutOfRange: return false
        case .text, .books: return true
        }
    }

    // MARK: - Экран

    var body: some View {
        NavigationStack {
            ZStack {
                PaperBackground()

                VStack(spacing: 0) {
                    // Строка ввода поиска
                    HStack {
                        HStack {
                            Image(systemName: "magnifyingglass")
                                .foregroundColor(Paper.inkSecondary)

                            TextField("search_placeholder".localized(for: manager.appLanguage), text: $searchQuery)
                                .focused($isSearchFieldFocused)
                                .textInputAutocapitalization(.never)
                                .disableAutocorrection(true)
                                .submitLabel(.search)
                                .keyboardDismissToolbar()
                                .onSubmit {
                                    submitSearch()
                                }

                            if !searchQuery.isEmpty {
                                Button {
                                    searchQuery = ""
                                    searchResults = []
                                } label: {
                                    Image(systemName: "xmark.circle.fill")
                                        .foregroundColor(Paper.inkSecondary)
                                }
                            }
                        }
                        .padding(10)
                        .paperField(cornerRadius: 12)

                        Button {
                            isPresented = false
                        } label: {
                            Text("search_cancel".localized(for: manager.appLanguage))
                                .foregroundColor(accentColor)
                                .font(PaperFont.font(size: 15, weight: .semibold))
                        }
                        .padding(.leading, 8)
                    }
                    .padding(.horizontal, 20)
                    .padding(.vertical, 12)

                    Divider()

                    resultsContent
                }
                .frame(maxWidth: 680)
                .frame(maxWidth: .infinity)
            }
            .navigationTitle("search_title".localized(for: manager.appLanguage))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    // Заглушка, чтобы скрыть стандартную кнопку назад
                    EmptyView()
                }
            }
            .onChange(of: searchQuery) { newValue in
                handleQueryChange(newValue)
            }
            .onAppear {
                loadBooksIfNeeded()
                #if DEBUG || targetEnvironment(simulator)
                // Для снимков в App Store: запрос берётся из аргумента запуска -bible_search_query, клавиатуру не показываем
                if let debugQuery = UserDefaults.standard.string(forKey: "bible_search_query") {
                    searchQuery = debugQuery
                } else {
                    isSearchFieldFocused = true
                }
                #else
                isSearchFieldFocused = true
                #endif
            }
        }
    }

    @ViewBuilder
    private var resultsContent: some View {
        let jumps = placeJumps
        if jumps.isEmpty && searchResults.isEmpty {
            if isSearching {
                VStack(spacing: 12) {
                    Spacer()
                    ProgressView()
                        .tint(accentColor)
                    Text("search_loading".localized(for: manager.appLanguage))
                        .font(PaperFont.font(size: 13))
                        .foregroundColor(Paper.inkSecondary)
                    Spacer()
                }
            } else {
                VStack(spacing: 16) {
                    Spacer()
                    Image(systemName: "book.closed.fill")
                        .font(.system(size: 48))
                        .foregroundColor(accentColor.opacity(0.2))
                    Text(searchQuery.trimmingCharacters(in: .whitespacesAndNewlines).count >= 3 ? "search_no_results".localized(for: manager.appLanguage) : "search_instruction".localized(for: manager.appLanguage))
                        .font(PaperFont.font(size: 14))
                        .foregroundColor(Paper.inkSecondary)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 40)
                    Spacer()
                }
            }
        } else {
            List {
                if !jumps.isEmpty {
                    sectionLabel(showsBookSuggestions ? "search_section_books" : "search_section_go")
                    ForEach(jumps) { jump in
                        jumpRow(jump)
                    }
                }

                if isSearching {
                    HStack(spacing: 10) {
                        ProgressView()
                            .tint(accentColor)
                        Text("search_loading".localized(for: manager.appLanguage))
                            .font(PaperFont.font(size: 13))
                            .foregroundColor(Paper.inkSecondary)
                    }
                    .listRowBackground(Color.clear)
                    .listRowSeparator(.hidden)
                }

                if !searchResults.isEmpty {
                    if !jumps.isEmpty {
                        sectionLabel("search_section_verses")
                    }
                    ForEach(searchResults) { result in
                        verseRow(result)
                    }
                }
            }
            .listStyle(.plain)
            .scrollDismissesKeyboard(.interactively)
        }
    }

    private func sectionLabel(_ key: String) -> some View {
        Text(key.localized(for: manager.appLanguage))
            .font(PaperFont.font(size: 12, weight: .semibold))
            .foregroundColor(Paper.inkSecondary)
            .listRowBackground(Color.clear)
            .listRowSeparator(.hidden)
    }

    private func jumpRow(_ jump: PlaceJump) -> some View {
        Button {
            openPlace(bookId: jump.bookId, chapter: jump.chapter, verse: jump.verse)
        } label: {
            HStack(alignment: .top, spacing: 12) {
                Image(systemName: showsBookSuggestions ? "book.closed.fill" : "arrow.right.circle.fill")
                    .font(.system(size: 20))
                    .foregroundColor(accentColor)
                    .padding(.top, 2)

                VStack(alignment: .leading, spacing: 4) {
                    Text(jump.title)
                        .font(PaperFont.font(size: 16, weight: .semibold))
                        .foregroundColor(accentColor)
                        .multilineTextAlignment(.leading)

                    if !jump.detail.isEmpty {
                        Text(jump.detail)
                            .font(PaperFont.font(size: 14))
                            .foregroundColor(Paper.inkSecondary)
                            .lineLimit(2)
                            .lineSpacing(3)
                            .multilineTextAlignment(.leading)
                    }
                }

                Spacer(minLength: 0)

                Image(systemName: "chevron.right")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundColor(Paper.inkTertiary)
                    .padding(.top, 5)
            }
            .padding(.vertical, 6)
            .contentShape(Rectangle())
        }
        .listRowBackground(cardBgColor)
    }

    private func verseRow(_ result: BibleSearchResult) -> some View {
        Button {
            openPlace(bookId: result.bookId, chapter: result.chapter, verse: result.verseNumber)
        } label: {
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Text(result.bookName)
                        .font(PaperFont.font(size: 14, weight: .semibold))
                        .foregroundColor(accentColor)
                    Text("\(result.chapter):\(result.verseNumber)")
                        .font(PaperFont.font(size: 13, weight: .semibold).monospacedDigit())
                        .foregroundColor(Paper.inkSecondary)
                }

                // Текст с подсветкой найденных слов
                highlightedText(result.text)
                    .font(PaperFont.font(size: 15))
                    .foregroundColor(Paper.ink)
                    .lineLimit(3)
                    .lineSpacing(4)
                    .multilineTextAlignment(.leading)
            }
            .padding(.vertical, 6)
        }
        .listRowBackground(cardBgColor)
    }

    // MARK: - Поиск

    private func loadBooksIfNeeded() {
        guard booksById.isEmpty else { return }
        DispatchQueue.global(qos: .userInitiated).async {
            let books = BibleDatabase.shared.getBooks()
            DispatchQueue.main.async {
                self.booksById = Dictionary(books.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
            }
        }
    }

    /// Каждая набранная буква: сразу разбираем запись (ссылка это или слова), а поиск по тексту запускаем с паузой
    private func handleQueryChange(_ value: String) {
        searchTask?.cancel()

        let kind = ScriptureQueryParser.interpret(value)
        interpretation = kind
        highlightWords = BibleTextSearch.queryWords(value)
        refreshReferencePreview(for: kind)

        let query = value.trimmingCharacters(in: .whitespacesAndNewlines)
        let wantsText: Bool
        switch kind {
        case .reference, .chapterOutOfRange: wantsText = false
        case .text, .books: wantsText = true
        }

        if wantsText && query.count >= 3 {
            searchTask = Task {
                try? await Task.sleep(nanoseconds: 300_000_000)
                guard !Task.isCancelled else { return }
                performSearch()
            }
        } else {
            // Ответ уже запущенного поиска больше не нужен
            searchGeneration += 1
            searchResults = []
            isSearching = false
        }
    }

    /// Кнопка «Поиск» на клавиатуре: ссылка ведёт к месту сразу, слова ищутся без паузы
    private func submitSearch() {
        if case .reference = interpretation, let jump = placeJumps.first {
            openPlace(bookId: jump.bookId, chapter: jump.chapter, verse: jump.verse)
            return
        }
        searchTask?.cancel()
        performSearch()
    }

    private func performSearch() {
        let query = searchQuery.trimmingCharacters(in: .whitespacesAndNewlines)
        guard query.count >= 2, wantsTextSearch else { return }

        isSearching = true
        searchGeneration += 1
        let generation = searchGeneration
        let language = manager.appLanguage

        DispatchQueue.global(qos: .userInteractive).async {
            let results = BibleDatabase.shared.search(query: query, language: language)
            DispatchQueue.main.async {
                guard generation == self.searchGeneration else { return }
                self.searchResults = results
                self.isSearching = false
            }
        }
    }

    /// Подгружает текст стиха, к которому ведёт ссылка (для главы — её первый стих)
    private func refreshReferencePreview(for kind: ScriptureQuery) {
        referencePreview = ""
        guard case .reference(let reference) = kind else { return }
        let language = manager.appLanguage
        DispatchQueue.global(qos: .userInitiated).async {
            let verse = BibleDatabase.shared.getVerseText(bookId: reference.bookId, chapter: reference.chapter, verse: reference.verse ?? 1)
            DispatchQueue.main.async {
                // Пока читался стих, запись могли изменить
                guard case .reference(let current) = self.interpretation, current == reference else { return }
                self.referencePreview = verse?.text(for: language) ?? ""
            }
        }
    }

    /// Закрывает поиск и открывает главу на нужном стихе (если стиха в главе нет, читалка открывает главу с начала)
    private func openPlace(bookId: Int, chapter: Int, verse: Int?) {
        isPresented = false

        if let book = BibleDatabase.shared.getBook(id: bookId) {
            manager.openBibleReader()

            // Задержка, чтобы дать закрыться sheet
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
                navigationPath = [
                    .reader(book: book, chapter: chapter, targetVerse: verse)
                ]
            }
        }
    }

    // Подсветка найденных слов в тексте стиха: без учёта регистра и «е/ё»
    private func highlightedText(_ text: String) -> Text {
        let ranges = BibleTextSearch.highlightRanges(in: text, words: highlightWords)
        guard !ranges.isEmpty else { return Text(text) }

        var result = AttributedString()
        var cursor = text.startIndex
        for range in ranges {
            if cursor < range.lowerBound {
                result.append(AttributedString(String(text[cursor..<range.lowerBound])))
            }
            var piece = AttributedString(String(text[range]))
            piece.foregroundColor = accentColor
            piece.inlinePresentationIntent = .stronglyEmphasized
            result.append(piece)
            cursor = range.upperBound
        }
        if cursor < text.endIndex {
            result.append(AttributedString(String(text[cursor...])))
        }
        return Text(result)
    }
}
