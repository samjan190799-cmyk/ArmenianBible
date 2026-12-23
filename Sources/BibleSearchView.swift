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

    @FocusState private var isSearchFieldFocused: Bool

    private var accentColor: Color {
        manager.accentTheme.color
    }

    private var language: AppLanguage { manager.appLanguage }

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
                jumps.append(PlaceJump(
                    id: "book\(id)", bookId: id, chapter: targetChapter, verse: targetVerse,
                    title: title, detail: LuysCount.chapters(book.chaptersCount, language)
                ))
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
                    LuysSearchField(text: $searchQuery, language: language) {
                        TextField("", text: $searchQuery, prompt: Text.fieldPrompt("search_placeholder".localized(for: language)))
                            .focused($isSearchFieldFocused)
                            .textInputAutocapitalization(.never)
                            .disableAutocorrection(true)
                            .submitLabel(.search)
                            .keyboardDismissToolbar()
                            .onSubmit {
                                submitSearch()
                            }
                    }
                    .padding(.horizontal, 20)
                    .padding(.top, 8)
                    .padding(.bottom, 12)

                    ScrollView {
                        resultsContent
                    }
                    .scrollDismissesKeyboard(.interactively)
                }
                .frame(maxWidth: 680)
                .frame(maxWidth: .infinity)
            }
            .navigationTitle("search_title".localized(for: language))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                LuysCloseItem(language: language) {
                    isPresented = false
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
                searchingRow
                    .padding(.top, 60)
            } else {
                emptyState
                    .padding(.top, 36)
                    .padding(.bottom, 24)
            }
        } else {
            LazyVStack(spacing: 10) {
                if !jumps.isEmpty {
                    sectionLabel(showsBookSuggestions ? "search_section_books" : "search_section_go")
                    jumpsCard(jumps)
                }

                if isSearching {
                    searchingRow
                        .padding(.vertical, 12)
                }

                if !searchResults.isEmpty {
                    if !jumps.isEmpty {
                        sectionLabel("search_section_verses")
                            .padding(.top, 12)
                    }
                    ForEach(searchResults) { result in
                        verseCard(result)
                    }
                }
            }
            .padding(.horizontal, 20)
            .padding(.top, 6)
            .padding(.bottom, 28)
        }
    }

    private var searchingRow: some View {
        HStack(spacing: 10) {
            ProgressView()
                .tint(Paper.gold)
            Text("search_loading".localized(for: language))
                .font(PaperFont.font(size: 14))
                .foregroundColor(Paper.inkSecondary)
        }
        .frame(maxWidth: .infinity)
    }

    /// Пока ничего не набрано: как искать и примеры, которые можно нажать
    private var emptyState: some View {
        let isNothingFound = searchQuery.trimmingCharacters(in: .whitespacesAndNewlines).count >= 3
        return LuysEmptyState(
            symbol: "magnifyingglass",
            title: isNothingFound
                ? "search_no_results".localized(for: language)
                : language.pick(hy: "Գտեք համար կամ գլուխ", ru: "Найдите стих или главу", en: "Find a verse or a chapter"),
            text: "search_instruction".localized(for: language),
            language: language
        ) {
            HStack(spacing: 8) {
                ForEach(queryExamples, id: \.self) { example in
                    LuysChip(title: example, isSelected: false) {
                        searchQuery = example
                    }
                }
            }
            .padding(.top, 16)
        }
    }

    private var queryExamples: [String] {
        switch language {
        case .armenian: return ["Հովհ 3:16", "Ա Կոր 13", "հույս"]
        case .russian: return ["Ин 3:16", "1 Кор 13", "надежда"]
        case .english: return ["John 3:16", "1 Cor 13", "hope"]
        }
    }

    private func sectionLabel(_ key: String) -> some View {
        LuysSectionTitle(text: key.localized(for: language), language: language)
            .padding(.horizontal, 6)
    }

    private func jumpsCard(_ jumps: [PlaceJump]) -> some View {
        VStack(spacing: 0) {
            ForEach(jumps) { jump in
                Button {
                    openPlace(bookId: jump.bookId, chapter: jump.chapter, verse: jump.verse)
                } label: {
                    LuysRow(title: jump.title, caption: jump.detail) {
                        LuysIconNiche(symbol: showsBookSuggestions ? "book.closed" : "book", pigment: LuysPigment(bookId: jump.bookId), width: 38)
                    }
                    .lineLimit(3)
                }
                .buttonStyle(PaperRowButtonStyle())
                if jump.id != jumps.last?.id {
                    LuysDivider(inset: 67)
                }
            }
        }
        .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
        .paperSheet(cornerRadius: 20)
    }

    private func verseCard(_ result: BibleSearchResult) -> some View {
        Button {
            openPlace(bookId: result.bookId, chapter: result.chapter, verse: result.verseNumber)
        } label: {
            VStack(alignment: .leading, spacing: 7) {
                AIChatLink(title: "\(result.bookName) \(result.chapter):\(result.verseNumber)", size: 13.5, color: Paper.gold)
                // Текст с подсветкой найденных слов
                highlightedText(result.text)
                    .font(PaperFont.font(size: 16))
                    .foregroundColor(Paper.ink)
                    .lineLimit(4)
                    .lineSpacing(AIChatText.spacing(16, line: 1.45, language: language))
                    .multilineTextAlignment(.leading)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(16)
            .contentShape(Rectangle())
        }
        .buttonStyle(FluidSpringButtonStyle(scaleDown: 0.98))
        .paperSheet(cornerRadius: 18)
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
