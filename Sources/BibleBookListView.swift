import SwiftUI

// MARK: - Список книг Библии

struct BibleBookListView: View {
    @ObservedObject var manager = BibleManager.shared
    @Binding var navigationPath: [BibleNavigationState]
    @State private var books: [BibleBook] = BibleDatabase.shared.getBooks()
    @State private var selectedTestament = 0 // 0 - Ветхий Завет, 1 - Новый Завет
    @State private var showingLibrarySheet = false

    private var language: AppLanguage { manager.appLanguage }

    var body: some View {
        ScrollView {
            LazyVStack(spacing: 24) {
                if books.isEmpty {
                    emptyState
                        .padding(.top, 60)
                } else {
                    VStack(spacing: 14) {
                        if let last = lastReadPlace {
                            continueRow(book: last.book, chapter: last.chapter)
                        }
                        LuysTabs<Int>(
                            items: [
                                .init(value: 0, title: "testament_old".localized(for: language)),
                                .init(value: 1, title: "testament_new".localized(for: language))
                            ],
                            selection: $selectedTestament
                        )
                    }
                    ForEach(BibleBookGroup.groups(isNewTestament: selectedTestament == 1)) { group in
                        section(group)
                    }
                }
            }
            .padding(.horizontal, 20)
            .padding(.top, 10)
            .padding(.bottom, 28)
        }
        .navigationTitle("tab_bible".localized(for: language))
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .navigationBarLeading) {
                Button {
                    showingLibrarySheet = true
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: "books.vertical")
                            .font(.system(size: 14, weight: .medium))
                        Text(language.displayName)
                            .font(PaperFont.font(size: 14, weight: .semibold))
                    }
                    .foregroundColor(Paper.inkSecondary)
                }
            }
        }
        .sheet(isPresented: $showingLibrarySheet) {
            BibleLibrarySheetView(isPresented: $showingLibrarySheet)
                .presentationDetents([.height(470)])
                .presentationDragIndicator(.visible)
        }
        .onAppear {
            if books.isEmpty {
                books = BibleDatabase.shared.getBooks()
            }
        }
        .onChange(of: manager.appLanguage) { _ in
            // Мгновенно обновляем список книг при смене языка Библии
            books = BibleDatabase.shared.getBooks()
        }
    }

    // MARK: Продолжить чтение

    private var lastReadPlace: (book: BibleBook, chapter: Int)? {
        guard let last = manager.readingProgress.lastLocation, let book = books.first(where: { $0.id == last.bookId }) else { return nil }
        return (book, ReadingProgress.clampedChapter(last.chapter, chaptersCount: book.chaptersCount))
    }

    private func continueRow(book: BibleBook, chapter: Int) -> some View {
        Button {
            Haptics.impact(.light)
            open(book)
        } label: {
            LuysRow(
                title: "\(book.name) \(chapter)",
                caption: language.pick(hy: "Շարունակել ընթերցումը", ru: "Продолжить чтение", en: "Continue reading"),
                titleSize: 18
            ) {
                LuysIconNiche(symbol: "book", pigment: LuysPigment(bookId: book.id), width: 44)
            }
        }
        .buttonStyle(FluidSpringButtonStyle(scaleDown: 0.98))
        .paperSheet(cornerRadius: 20)
    }

    // MARK: Книги

    /// Часть Библии: золотая надпись и лист с книгами
    private func section(_ group: BibleBookGroup) -> some View {
        let groupBooks = books.filter { group.bookIds.contains($0.id) }
        return VStack(spacing: 10) {
            LuysSectionTitle(text: group.title(for: language), language: language)
                .padding(.horizontal, 6)
            VStack(spacing: 0) {
                ForEach(groupBooks) { book in
                    row(book)
                    if book.id != groupBooks.last?.id {
                        LuysDivider(inset: 65)
                    }
                }
            }
            .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
            .paperSheet(cornerRadius: 20)
        }
    }

    private func row(_ book: BibleBook) -> some View {
        let progress = manager.getBookProgress(bookId: book.id, totalChapters: book.chaptersCount)
        let isFinished = progress.percent >= 1
        return Button {
            open(book)
        } label: {
            VStack(spacing: 0) {
                LuysRow(title: book.name, caption: caption(of: book, readCount: progress.readCount)) {
                    LuysNiche(pigment: LuysPigment(bookId: book.id), width: 36) {
                        Text(String(book.name.prefix(1)))
                            .font(PaperFont.font(size: 17, weight: .semibold))
                    }
                } trailing: {
                    if isFinished {
                        Image(systemName: "checkmark.seal")
                            .font(.system(size: 17))
                            .foregroundColor(Paper.gold)
                    } else {
                        LuysChevron()
                    }
                }
                if progress.readCount > 0 && !isFinished {
                    LuysProgressBar(fraction: progress.percent, height: 3)
                        .padding(.leading, 65)
                        .padding(.trailing, 16)
                        .padding(.bottom, 10)
                }
            }
        }
        .buttonStyle(PaperRowButtonStyle())
    }

    private func caption(of book: BibleBook, readCount: Int) -> String {
        let chapters = LuysCount.chapters(book.chaptersCount, language)
        guard readCount > 0 else { return chapters }
        let read = language.pick(hy: "կարդացված է", ru: "прочитано", en: "read")
        return "\(chapters) · \(read) \(readCount)"
    }

    /// Открываем там, где остановились: глава и стих (если стих не сохранён, глава с начала).
    /// Глава ограничена числом глав книги; если пришлось её поправить, стих от другой главы не берём.
    private func open(_ book: BibleBook) {
        let rawChapter = manager.getBookLastReadChapter(bookId: book.id)
        let savedChapter = ReadingProgress.clampedChapter(rawChapter, chaptersCount: book.chaptersCount)
        let savedVerse = savedChapter == rawChapter ? manager.getBookLastReadVerse(bookId: book.id) : nil
        navigationPath.append(.reader(book: book, chapter: savedChapter, targetVerse: savedVerse))
    }

    // MARK: Книги не загрузились

    private var emptyState: some View {
        LuysEmptyState(
            symbol: "book.closed",
            title: language.pick(hy: "Գրքերը չբեռնվեցին", ru: "Книги не загрузились", en: "The books did not load"),
            language: language
        ) {
            Button {
                books = BibleDatabase.shared.getBooks()
            } label: {
                LuysButtonLabel(
                    title: language.pick(hy: "Կրկնել բեռնումը", ru: "Повторить загрузку", en: "Retry Loading"),
                    symbol: "arrow.clockwise"
                )
            }
            .buttonStyle(LuysButtonStyle(isWide: false))
            .padding(.top, 18)
        }
    }
}

// MARK: - Части Библии

/// Книги, которые в оглавлении стоят под одной надписью
struct BibleBookGroup: Identifiable {
    let bookIds: ClosedRange<Int>
    private let hy: String
    private let ru: String
    private let en: String

    var id: Int { bookIds.lowerBound }

    func title(for language: AppLanguage) -> String {
        language.pick(hy: hy, ru: ru, en: en)
    }

    static func groups(isNewTestament: Bool) -> [BibleBookGroup] {
        isNewTestament ? newTestament : oldTestament
    }

    private static let oldTestament = [
        BibleBookGroup(bookIds: 1...5, hy: "Մովսեսի հնգամատյան", ru: "Пятикнижие Моисея", en: "Books of Moses"),
        BibleBookGroup(bookIds: 6...17, hy: "Պատմական գրքեր", ru: "Исторические книги", en: "Historical books"),
        BibleBookGroup(bookIds: 18...22, hy: "Իմաստության գրքեր", ru: "Книги мудрости", en: "Books of wisdom"),
        BibleBookGroup(bookIds: 23...39, hy: "Մարգարեական գրքեր", ru: "Книги пророков", en: "Books of the prophets")
    ]

    private static let newTestament = [
        BibleBookGroup(bookIds: 40...44, hy: "Ավետարաններ և Գործք առաքելոց", ru: "Евангелия и Деяния", en: "Gospels and Acts"),
        BibleBookGroup(bookIds: 45...58, hy: "Պողոսի թղթերը", ru: "Послания Павла", en: "Letters of Paul"),
        BibleBookGroup(bookIds: 59...66, hy: "Ընդհանրական թղթեր և Հայտնություն", ru: "Соборные послания и Откровение", en: "General letters and Revelation")
    ]
}
