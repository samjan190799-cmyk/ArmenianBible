import SwiftUI
import UIKit

// MARK: - Избранное: сердечки, заметки и маркеры
/// Сверху хоран с одним из сохранённых стихов, под ним все стихи. Стих с сердечком и заметкой — одна запись (SavedVerse.swift)
struct FavoritesView: View {
    @ObservedObject private var manager = BibleManager.shared
    @AppStorage("favorites_order") private var order = SavedVerseOrder.recent

    @State private var shelf = SavedVerseShelf()
    @State private var filter = SavedVerseFilter.all
    @State private var today = SavedVerseShelf.today
    /// Стих, который человек открыл в хоране кнопкой. nil — стих этого дня
    @State private var khoranID: String?

    @State private var isSearching = false
    @State private var query = ""
    @FocusState private var isFieldFocused: Bool

    @State private var marking: SavedVerse?
    @State private var wallpaper: BibleVerse?
    @State private var shareItem: ShareItem?
    /// «Поделиться» нажали в листе заметки: открытка откроется, когда он закроется
    @State private var shareAfterSheet: BibleVerse?

    @State private var toast: String?
    @State private var removal: Removal?
    @State private var toastTask: Task<Void, Never>?

    @Environment(\.colorScheme) private var colorScheme

    /// Что вернуть кнопкой «Вернуть»
    private struct Removal {
        var hearts: [(offset: Int, element: FavoriteItem)] = []
        var mark: VerseAnnotation?
    }

    private var language: AppLanguage { manager.appLanguage }
    private var accentColor: Color { manager.accentTheme.color }

    // MARK: - Экран

    var body: some View {
        let verses = shelf.verses(favorites: manager.favoriteVerses, marks: manager.annotations)
        let found = isSearching ? verses.matching(query, language: language) : []
        VStack(spacing: 0) {
            header(verses, found: found.count)
            if isSearching {
                searchField
                    .transition(.opacity)
            }
            ZStack {
                // Поиск ложится поверх: закроют его — список на том же месте
                page {
                    collection(verses)
                }
                .opacity(isSearching ? 0 : 1)
                .allowsHitTesting(!isSearching)
                .accessibilityHidden(isSearching)
                if isSearching {
                    page {
                        results(found)
                    }
                    .transition(.opacity)
                }
            }
        }
        .background(PaperBackground())
        .onReceive(NotificationCenter.default.publisher(for: UIApplication.significantTimeChangeNotification)) { _ in
            guard today != SavedVerseShelf.today else { return }
            today = SavedVerseShelf.today
            khoranID = nil
        }
        .luysToast(toast, actionTitle: removal == nil ? nil : FavoritesText.undo(language), action: restore)
        .sheet(item: $marking, onDismiss: shareFromSheet) { verse in
            markSheet(verse)
        }
        .sheet(item: $shareItem) { item in
            ActivityView(activityItems: [item.image])
        }
        .sheet(item: $wallpaper) { verse in
            BibleWallpaperMakerView(verse: verse)
        }
    }

    private func page<Content: View>(@ViewBuilder content: () -> Content) -> some View {
        ScrollView(showsIndicators: false) {
            LazyVStack(spacing: 0) {
                content()
            }
            .padding(.top, 12)
            .padding(.bottom, 28)
            .frame(maxWidth: 680)
            .frame(maxWidth: .infinity)
        }
        .scrollDismissesKeyboard(.interactively)
        .mask { FavoritesPageEdge() }
    }

    // MARK: - Шапка

    private func header(_ verses: [SavedVerse], found: Int) -> some View {
        ZStack {
            VStack(spacing: 1) {
                Text("tab_favorites".localized(for: language))
                    .font(PaperFont.font(size: 17, weight: .semibold))
                    .foregroundColor(Paper.ink)
                    .accessibilityAddTraits(.isHeader)
                if !verses.isEmpty {
                    Text(isSearching ? FavoritesText.found(found, language) : FavoritesText.total(verses, language))
                        .font(PaperFont.font(size: 12.5).monospacedDigit())
                        .foregroundColor(Paper.inkSecondary)
                }
            }
            .lineLimit(1)
            .minimumScaleFactor(0.75)
            .padding(.horizontal, 54)
            HStack {
                // Одному стиху порядок не нужен, а искать не среди чего
                if verses.count > 1 {
                    orderMenu
                }
                Spacer()
                if verses.count > 1 || isSearching {
                    LuysRoundButton(
                        symbol: isSearching ? "xmark" : "magnifyingglass",
                        label: isSearching
                            ? language.pick(hy: "Փակել", ru: "Закрыть", en: "Close")
                            : "search_title".localized(for: language),
                        action: toggleSearch
                    )
                }
            }
        }
        .frame(height: 44)
        .padding(.horizontal, 20)
        .padding(.top, 4)
        .frame(maxWidth: 680)
        .frame(maxWidth: .infinity)
    }

    private var orderMenu: some View {
        Menu {
            Picker(FavoritesText.order(language), selection: $order) {
                ForEach(SavedVerseOrder.allCases) { order in
                    Text(order.title(for: language))
                        .tag(order)
                }
            }
            .pickerStyle(.inline)
        } label: {
            LuysRoundIcon(symbol: "line.3.horizontal.decrease")
        }
        .accessibilityLabel(Text(FavoritesText.order(language)))
    }

    private var searchField: some View {
        LuysSearchField(text: $query, language: language) {
            TextField("", text: $query, prompt: Text.fieldPrompt("favorites_search_placeholder".localized(for: language)))
                .focused($isFieldFocused)
                .submitLabel(.search)
                .autocorrectionDisabled()
                .keyboardDismissToolbar()
        }
        .padding(.horizontal, 20)
        .padding(.top, 10)
        .frame(maxWidth: 680)
        .task {
            // Поле ещё только появляется: фокус, поставленный сразу, iOS 16 теряет
            guard (try? await Task.sleep(nanoseconds: 80_000_000)) != nil else { return }
            isFieldFocused = true
        }
    }

    private func toggleSearch() {
        isFieldFocused = false
        withAnimation(PaperMotion.animation(PaperMotion.swap)) {
            isSearching.toggle()
        }
        query = ""
    }

    // MARK: - Хоран и список

    @ViewBuilder
    private func collection(_ verses: [SavedVerse]) -> some View {
        khoran(verses)
            .padding(.horizontal, 20)
            .padding(.bottom, 14)
        // Единственный стих уже стоит в хоране, повторять его строкой незачем
        if verses.count > 1 {
            list(verses)
        }
        if verses.count < 3 {
            starters(besides: verses)
        }
    }

    private func khoran(_ verses: [SavedVerse]) -> some View {
        let turn = shelf.turn(of: verses, on: today)
        return ZStack(alignment: .top) {
            if let verse = turn.first(where: { $0.id == khoranID }) ?? turn.first {
                FavoritesKhoranVerse(
                    verse: verse,
                    language: language,
                    accentColor: accentColor,
                    onNext: turn.count > 1 ? { showNext(after: verse, in: turn) } : nil,
                    onOpen: opener(verse),
                    onShare: { share(verse.card) }
                ) {
                    menu(for: verse)
                }
                .transition(.opacity)
            } else {
                FavoritesKhoranEmpty(language: language) {
                    Haptics.impact(.soft)
                    manager.openBibleReader()
                }
                .transition(.opacity)
            }
        }
        .frame(maxWidth: .infinity)
    }

    private func showNext(after verse: SavedVerse, in turn: [SavedVerse]) {
        let index = turn.firstIndex { $0.id == verse.id } ?? 0
        Haptics.selection()
        withAnimation(PaperMotion.animation(PaperMotion.swap)) {
            khoranID = turn[(index + 1) % turn.count].id
        }
    }

    @ViewBuilder
    private func list(_ verses: [SavedVerse]) -> some View {
        let options = SavedVerseFilter.options(for: verses)
        // Последнюю заметку удалили — такого отбора больше нет, показываем всё
        let current = options.contains { $0.filter == filter } ? filter : .all
        let shown = verses.filter(current.accepts)
        if !options.isEmpty {
            LuysChipStrip(margin: 22) {
                ForEach(options) { option in
                    LuysChip(title: option.filter.title(for: language), count: option.count, isSelected: option.filter == current) {
                        withAnimation(PaperMotion.animation(PaperMotion.swap)) {
                            filter = option.filter
                        }
                    }
                }
            }
        }
        switch order {
        case .recent:
            rows(shown)
        case .books:
            ForEach(SavedVerseGroup.byBook(shown, language: language)) { group in
                LuysSectionTitle(text: group.title, language: language, note: "\(group.verses.count)")
                    .padding(.horizontal, 26)
                    .padding(.top, 18)
                rows(group.verses)
            }
        }
    }

    private func rows(_ verses: [SavedVerse]) -> some View {
        ForEach(verses) { verse in
            SavedVerseRow(
                verse: verse,
                language: language,
                accentColor: accentColor,
                isLast: verse.id == verses.last?.id,
                onOpen: opener(verse),
                onNote: { mark(verse) }
            ) {
                Menu {
                    menu(for: verse)
                } label: {
                    LuysCardIcon(symbol: "ellipsis")
                }
                .accessibilityLabel(Text(FavoritesText.more(language)))
            }
            .transition(.opacity)
        }
    }

    /// Пока своих стихов почти нет: известные стихи, которые можно сохранить сразу
    @ViewBuilder
    private func starters(besides verses: [SavedVerse]) -> some View {
        let offered = shelf.starters(besides: verses)
        if !offered.isEmpty {
            LuysSectionTitle(text: FavoritesText.start(language), language: language)
                .padding(.horizontal, 26)
                .padding(.top, 14)
            ForEach(offered) { verse in
                SavedVerseRow(
                    verse: verse,
                    language: language,
                    accentColor: accentColor,
                    isLast: verse.id == offered.last?.id,
                    onOpen: opener(verse)
                ) {
                    Button {
                        save(verse)
                    } label: {
                        LuysCardIcon(symbol: "heart", color: Paper.cinnabar)
                    }
                    .buttonStyle(FluidSpringButtonStyle(scaleDown: 0.88))
                    .accessibilityLabel(Text("context_menu_add_favorite".localized(for: language)))
                }
                .transition(.opacity)
            }
        }
    }

    @ViewBuilder
    private func results(_ verses: [SavedVerse]) -> some View {
        if verses.isEmpty {
            LuysEmptyState(symbol: "magnifyingglass", title: "search_no_results".localized(for: language), language: language)
                .padding(.top, 36)
        } else {
            rows(verses)
        }
    }

    private func menu(for verse: SavedVerse) -> some View {
        SavedVerseMenu(verse: verse, language: language) { action in
            perform(action, with: verse)
        }
    }
}

// MARK: - Действия
extension FavoritesView {
    private func perform(_ action: SavedVerseAction, with verse: SavedVerse) {
        switch action {
        case .share: share(verse.card)
        case .copy: copy(verse)
        case .mark: mark(verse)
        case .wallpaper: wallpaper = verse.card
        case .pin: pin(verse)
        case .removeHeart: removeHearts(of: verse)
        case .removeMark: removeMark(of: verse)
        }
    }

    /// Место в Библии открывается в чтении, строка «в духе Нарекаци» на его экране. У молитвы открывать нечего
    private func opener(_ verse: SavedVerse) -> (() -> Void)? {
        guard verse.canOpen else { return nil }
        return {
            Haptics.impact(.soft)
            if let place = verse.place {
                manager.openBibleReader(bookId: place.bookId, chapter: place.chapter, verse: place.verse)
            } else {
                manager.openNarekatsi()
            }
        }
    }

    private func save(_ verse: SavedVerse) {
        guard let text = verse.bibleText else { return }
        Haptics.impact(.light)
        withAnimation(PaperMotion.animation(PaperMotion.appear)) {
            manager.addToFavorites(verseText: text, bookName: BibleBookNames.name(of: text.bookId, for: language) ?? "")
        }
    }

    private func copy(_ verse: SavedVerse) {
        Haptics.impact(.light)
        UIPasteboard.general.string = verse.copyText(for: language)
        showToast("copied_to_clipboard".localized(for: language))
    }

    private func pin(_ verse: SavedVerse) {
        Haptics.impact(.soft)
        let saved = verse.original
        manager.pinVerseToWidget(
            textHy: saved.textHy,
            textRu: saved.textRu,
            textEn: saved.textEn,
            refHy: saved.refHy,
            refRu: saved.refRu,
            refEn: saved.refEn
        )
        showToast("toast_pinned_to_widget".localized(for: language))
    }

    // MARK: Удалить и вернуть

    private func removeHearts(of verse: SavedVerse) {
        let ids = Set(verse.hearts.map(\.id))
        let hearts = manager.favoriteVerses.enumerated().filter { ids.contains($0.element.id) }
        Haptics.impact(.light)
        withAnimation(PaperMotion.animation(PaperMotion.appear)) {
            for id in ids {
                manager.removeFromFavorites(id: id)
            }
        }
        showToast("favorite_removed".localized(for: language), undo: Removal(hearts: hearts))
    }

    private func removeMark(of verse: SavedVerse) {
        guard let mark = verse.mark else { return }
        Haptics.impact(.light)
        withAnimation(PaperMotion.animation(PaperMotion.appear)) {
            manager.deleteAnnotation(bookId: mark.bookId, chapter: mark.chapter, verseNumber: mark.verseNumber)
        }
        let text = verse.note.isEmpty
            ? language.pick(hy: "Հեռացված է", ru: "Удалено", en: "Deleted")
            : "note_deleted_toast".localized(for: language)
        showToast(text, undo: Removal(mark: mark))
    }

    private func restore() {
        guard let removal else { return }
        Haptics.impact(.light)
        withAnimation(PaperMotion.animation(PaperMotion.appear)) {
            manager.restoreFavorites(removal.hearts)
            if let mark = removal.mark {
                manager.saveAnnotation(mark)
            }
        }
        toastTask?.cancel()
        toast = nil
        self.removal = nil
    }

    private func showToast(_ text: String, undo: Removal? = nil) {
        toast = text
        removal = undo
        // С VoiceOver до кнопки «Вернуть» добираются дольше
        let seconds: UInt64 = undo == nil ? 2 : (UIAccessibility.isVoiceOverRunning ? 15 : 5)
        toastTask?.cancel()
        toastTask = Task { @MainActor in
            try? await Task.sleep(nanoseconds: seconds * 1_000_000_000)
            guard !Task.isCancelled else { return }
            toast = nil
            removal = nil
        }
    }

    // MARK: Заметка и маркер

    private func mark(_ verse: SavedVerse) {
        Haptics.impact(.light)
        marking = verse
    }

    @ViewBuilder
    private func markSheet(_ verse: SavedVerse) -> some View {
        if let text = verse.bibleText, let book = BibleBookNames.book(text.bookId) {
            VerseActionSheetView(
                book: book,
                chapter: text.chapter,
                verse: text,
                language: language,
                isSaved: !verse.hearts.isEmpty,
                onPinToWidget: { pin(verse) },
                onToggleFavorite: {
                    if verse.hearts.isEmpty {
                        save(verse)
                        showToast("favorite_added".localized(for: language))
                    } else {
                        removeHearts(of: verse)
                    }
                },
                onCopy: { copy(verse) },
                onShare: { shareAfterSheet = verse.card }
            )
            .presentationDetents([.medium, .large])
            .presentationDragIndicator(.visible)
        }
    }

    // MARK: Открытка

    private func shareFromSheet() {
        guard let verse = shareAfterSheet else { return }
        shareAfterSheet = nil
        share(verse)
    }

    @MainActor
    private func share(_ verse: BibleVerse) {
        Haptics.impact(.soft)
        let exportView = VerseCardExportView(
            verse: verse,
            theme: manager.accentTheme,
            colorScheme: colorScheme
        )

        let hostingController = UIHostingController(rootView: exportView)
        hostingController.view.frame = CGRect(x: 0, y: 0, width: 1080, height: 1080)
        hostingController.view.backgroundColor = UIColor.clear
        hostingController.view.setNeedsLayout()
        hostingController.view.layoutIfNeeded()

        let renderer = UIGraphicsImageRenderer(size: CGSize(width: 1080, height: 1080))
        let image = renderer.image { _ in
            hostingController.view.drawHierarchy(in: hostingController.view.bounds, afterScreenUpdates: true)
        }

        shareItem = ShareItem(image: image)
    }
}

// MARK: - Край страницы
/// Маска прокрутки: под шапкой строки проступают плавно. Внизу она продолжается под панелью вкладок:
/// там край гасит сама вкладка (SacredTabBarFade)
private struct FavoritesPageEdge: View {
    var body: some View {
        GeometryReader { proxy in
            VStack(spacing: 0) {
                LinearGradient(colors: [Color.black.opacity(0), Color.black], startPoint: .top, endPoint: .bottom)
                    .frame(height: 10)
                Color.black
            }
            .frame(width: proxy.size.width, height: proxy.size.height + proxy.safeAreaInsets.bottom, alignment: .top)
        }
    }
}
