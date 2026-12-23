import SwiftUI
import UIKit

// MARK: - Избранное, заметки и выделения

struct FavoritesView: View {
    @ObservedObject var manager = BibleManager.shared
    @State private var searchText = ""
    @State private var selectedSectionTab: Int = 0 // 0: Все, 1: Избранное, 2: Заметки, 3: Выделения
    @State private var selectedTagFilter: VerseTag? = nil

    // Редактирование выбранной заметки
    @State private var editingAnnotation: VerseAnnotation? = nil

    // Экспорт открытки со стихом и обоев
    @State private var selectedWallpaperVerse: BibleVerse? = nil
    @State private var shareItem: ShareItem? = nil

    @State private var toast: String? = nil
    @State private var toastTask: Task<Void, Never>? = nil

    @Environment(\.colorScheme) private var colorScheme

    private var language: AppLanguage { manager.appLanguage }

    private var trimmedSearch: String {
        searchText.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    // MARK: - Фильтрация заметок и аннотаций
    private var filteredAnnotations: [VerseAnnotation] {
        // На вкладке «Избранное» заметок нет
        var list = selectedSectionTab == 1 ? [] : manager.allAnnotations

        // Фильтр по разделу
        if selectedSectionTab == 2 {
            // Только заметки
            list = list.filter { !$0.note.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
        } else if selectedSectionTab == 3 {
            // Только маркеры
            list = list.filter { $0.colorHex != nil && !$0.colorHex!.isEmpty }
        }

        // Фильтр по тегу
        if let tag = selectedTagFilter {
            list = list.filter { $0.tags.contains(tag) }
        }

        // Фильтр по поиску
        if !trimmedSearch.isEmpty {
            let q = trimmedSearch.lowercased()
            list = list.filter {
                $0.text(for: language).lowercased().contains(q) ||
                $0.reference(for: language).lowercased().contains(q) ||
                $0.note.lowercased().contains(q)
            }
        }

        return list
    }

    // MARK: - Фильтрация избранных стихов
    private var filteredFavorites: [FavoriteItem] {
        if selectedSectionTab == 2 || selectedSectionTab == 3 {
            return []
        }
        // Категория избранного стиха определяется по смыслу (VerseTagClassifier), поэтому он попадает в категории
        var list = manager.favoriteVerses
        if let tag = selectedTagFilter {
            list = list.filter { VerseTag.suggested(for: $0).contains(tag) }
        }
        if !trimmedSearch.isEmpty {
            let q = trimmedSearch.lowercased()
            list = list.filter { item in
                item.text(for: language).lowercased().contains(q) ||
                item.reference(for: language).lowercased().contains(q)
            }
        }
        return list
    }

    /// Пока ничего не сохранено, фильтры и поиск не показываем
    private var isLibraryEmpty: Bool {
        manager.favoriteVerses.isEmpty && manager.allAnnotations.isEmpty
    }

    // MARK: - Экран

    var body: some View {
        let annotations = filteredAnnotations
        let favorites = filteredFavorites

        ScrollView(showsIndicators: false) {
            LazyVStack(spacing: 12) {
                header(count: annotations.count + favorites.count)
                    .padding(.bottom, 4)

                if annotations.isEmpty && favorites.isEmpty {
                    emptyState
                        .padding(.top, isLibraryEmpty ? 70 : 36)
                }

                // Сначала заметки и выделения, затем стихи из Избранного
                ForEach(annotations) { ann in
                    annotationCard(ann)
                        .padding(.horizontal, 20)
                        .transition(.scale(scale: 0.96).combined(with: .opacity))
                }
                ForEach(favorites) { item in
                    favoriteCard(item)
                        .padding(.horizontal, 20)
                        .transition(.scale(scale: 0.96).combined(with: .opacity))
                }
            }
            .animation(PaperMotion.animation(PaperMotion.appear), value: selectedSectionTab)
            .animation(PaperMotion.animation(PaperMotion.appear), value: selectedTagFilter)
            .padding(.bottom, 28)
            .frame(maxWidth: 680)
            .frame(maxWidth: .infinity)
        }
        .scrollDismissesKeyboard(.interactively)
        .background(PaperBackground())
        .luysToast(toast)
        .sheet(item: $editingAnnotation) { ann in
            annotationEditor(ann)
        }
        .sheet(item: $shareItem) { item in
            ActivityView(activityItems: [item.image])
        }
        .sheet(item: $selectedWallpaperVerse) { verse in
            BibleWallpaperMakerView(verse: verse)
        }
    }

    // MARK: - Шапка: название, поиск, вкладки и темы

    private func header(count: Int) -> some View {
        VStack(spacing: 14) {
            HStack(alignment: .firstTextBaseline, spacing: 12) {
                Text("notes_title".localized(for: language))
                    .font(PaperFont.font(size: 26, weight: .semibold))
                    .foregroundColor(Paper.ink)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .accessibilityAddTraits(.isHeader)
                if count > 0 {
                    Text(countText(count))
                        .font(PaperFont.font(size: 13.5))
                        .foregroundColor(Paper.inkSecondary)
                        .fixedSize()
                }
            }
            .padding(.horizontal, 20)
            .padding(.top, 16)

            if !isLibraryEmpty {
                LuysSearchField(text: $searchText, language: language) {
                    TextField("", text: $searchText, prompt: Text.fieldPrompt("favorites_search_placeholder".localized(for: language)))
                        .submitLabel(.search)
                        .keyboardDismissToolbar()
                }
                .padding(.horizontal, 20)

                LuysTabs<Int>(
                    items: [
                        .init(value: 0, title: "notes_tab_all".localized(for: language)),
                        .init(value: 1, title: "notes_tab_favorites".localized(for: language)),
                        .init(value: 2, title: "notes_tab_notes".localized(for: language)),
                        .init(value: 3, title: "notes_tab_highlights".localized(for: language))
                    ],
                    selection: $selectedSectionTab
                )
                .padding(.horizontal, 20)

                LuysChipStrip {
                    LuysChip(title: "all_tags_filter".localized(for: language), isSelected: selectedTagFilter == nil) {
                        selectedTagFilter = nil
                    }
                    ForEach(VerseTag.allCases) { tag in
                        LuysChip(
                            title: tag.localizedTitle(for: language),
                            symbol: tag.symbol,
                            tint: tag.color,
                            isSelected: selectedTagFilter == tag
                        ) {
                            selectedTagFilter = selectedTagFilter == tag ? nil : tag
                        }
                    }
                }
            }
        }
    }

    private func countText(_ count: Int) -> String {
        language.pick(
            hy: "\(count) գրառում",
            ru: "\(count) \(LuysCount.russian(count, "запись", "записи", "записей"))",
            en: count == 1 ? "1 entry" : "\(count) entries"
        )
    }

    // MARK: - Пусто

    private var emptyState: some View {
        let isSearch = !trimmedSearch.isEmpty
        return LuysEmptyState(
            symbol: isSearch ? "magnifyingglass" : "heart",
            pigment: isSearch ? .lapis : .garnet,
            title: (isSearch ? "search_no_results" : "no_notes_found").localized(for: language),
            text: isSearch ? nil : "favorites_empty_subtitle".localized(for: language),
            language: language
        ) {
            if isLibraryEmpty {
                Button(language.pick(hy: "Բացել Աստվածաշունչը", ru: "Открыть Библию", en: "Open the Bible")) {
                    Haptics.impact(.soft)
                    manager.openBibleReader()
                }
                .buttonStyle(LuysButtonStyle(isWide: false))
                .padding(.top, 18)
            }
        }
    }

    // MARK: - Карточки

    private func annotationCard(_ ann: VerseAnnotation) -> some View {
        SavedVerseCard(
            text: ann.text(for: language),
            reference: ann.reference(for: language),
            note: ann.note.trimmingCharacters(in: .whitespacesAndNewlines),
            markerHex: ann.colorHex,
            tags: ann.tags,
            language: language,
            onOpen: { openAnnotationInBible(ann) }
        ) {
            iconButton("pencil", label: language.pick(hy: "Խմբագրել", ru: "Изменить", en: "Edit")) {
                Haptics.impact(.light)
                editingAnnotation = ann
            }
            iconButton("square.and.arrow.up", label: "context_menu_share".localized(for: language)) {
                share(verse(from: ann))
            }
            moreMenu {
                Button {
                    copyAnnotation(ann)
                } label: {
                    Label("context_menu_copy".localized(for: language), systemImage: "doc.on.doc")
                }
                Button(role: .destructive) {
                    delete(ann)
                } label: {
                    Label(language.pick(hy: "Ջնջել", ru: "Удалить", en: "Delete"), systemImage: "trash")
                }
            }
        }
    }

    private func favoriteCard(_ item: FavoriteItem) -> some View {
        SavedVerseCard(
            text: item.text(for: language),
            reference: item.reference(for: language),
            note: "",
            markerHex: nil,
            // Категории стиха определяются по смыслу: по ним работает фильтр сверху
            tags: VerseTag.suggested(for: item),
            language: language,
            onOpen: item.bookId != nil && item.chapter != nil ? { openInBible(item) } : nil
        ) {
            Button {
                Haptics.impact(.light)
                withAnimation(PaperMotion.animation(PaperMotion.appear)) {
                    manager.removeFromFavorites(id: item.id)
                }
            } label: {
                LuysCardIcon(symbol: "heart.fill", color: Paper.cinnabar)
            }
            .buttonStyle(FluidSpringButtonStyle(scaleDown: 0.88))
            .accessibilityLabel(Text("context_menu_remove_favorite".localized(for: language)))
            iconButton("square.and.arrow.up", label: "context_menu_share".localized(for: language)) {
                share(verse(from: item))
            }
            moreMenu {
                Button {
                    copyFavorite(item)
                } label: {
                    Label("context_menu_copy".localized(for: language), systemImage: "doc.on.doc")
                }
                Button {
                    pinFavoriteToWidget(item)
                } label: {
                    Label("pin_to_widget".localized(for: language), systemImage: "square.stack.3d.up")
                }
                Button {
                    selectedWallpaperVerse = verse(from: item)
                } label: {
                    Label(language.pick(hy: "Ստեղծել պաստառ", ru: "Сделать обои", en: "Make a wallpaper"), systemImage: "photo.artframe")
                }
            }
        }
    }

    private func iconButton(_ symbol: String, label: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            LuysCardIcon(symbol: symbol)
        }
        .buttonStyle(FluidSpringButtonStyle(scaleDown: 0.88))
        .accessibilityLabel(Text(label))
    }

    private func moreMenu<Items: View>(@ViewBuilder items: () -> Items) -> some View {
        Menu(content: items) {
            LuysCardIcon(symbol: "ellipsis")
        }
        .accessibilityLabel(Text(language.pick(hy: "Լրացուցիչ", ru: "Ещё", en: "More")))
    }

    // MARK: - Правка заметки

    @ViewBuilder
    private func annotationEditor(_ ann: VerseAnnotation) -> some View {
        if let book = BibleDatabase.shared.getBook(id: ann.bookId) {
            let v = BibleVerseText(
                id: ann.verseNumber,
                bookId: ann.bookId,
                chapter: ann.chapter,
                verseNumber: ann.verseNumber,
                textHy: ann.textHy,
                textHyArarat: ann.textHyArarat,
                textRu: ann.textRu,
                textEn: ann.textEn
            )
            VerseActionSheetView(
                book: book,
                chapter: ann.chapter,
                verse: v,
                language: language,
                onPinToWidget: {
                    manager.pinVerseToWidget(
                        textHy: ann.textHy,
                        textRu: ann.textRu,
                        textEn: ann.textEn,
                        refHy: ann.reference(for: .armenian),
                        refRu: ann.reference(for: .russian),
                        refEn: ann.reference(for: .english)
                    )
                    showToast("toast_pinned_to_widget".localized(for: language))
                },
                onToggleFavorite: {
                    if manager.isFavorite(verseText: v) {
                        manager.removeFromFavorites(verseText: v)
                    } else {
                        manager.addToFavorites(verseText: v, bookName: book.name)
                    }
                },
                onCopy: {
                    copyAnnotation(ann)
                },
                onShare: {
                    share(verse(from: ann))
                }
            )
            .presentationDetents([.medium, .large])
            .presentationDragIndicator(.visible)
        }
    }

    // MARK: - Действия

    private func showToast(_ message: String) {
        toast = message
        toastTask?.cancel()
        toastTask = Task { @MainActor in
            try? await Task.sleep(nanoseconds: 2_000_000_000)
            guard !Task.isCancelled else { return }
            toast = nil
        }
    }

    private func delete(_ ann: VerseAnnotation) {
        Haptics.impact(.light)
        withAnimation(PaperMotion.animation(PaperMotion.appear)) {
            manager.deleteAnnotation(bookId: ann.bookId, chapter: ann.chapter, verseNumber: ann.verseNumber)
        }
        showToast("note_deleted_toast".localized(for: language))
    }

    private func copyFavorite(_ item: FavoriteItem) {
        Haptics.impact(.light)
        UIPasteboard.general.string = "\(item.text(for: language))\n— \(item.reference(for: language))"
        showToast("copied_to_clipboard".localized(for: language))
    }

    private func copyAnnotation(_ ann: VerseAnnotation) {
        Haptics.impact(.light)
        var textToCopy = "\(ann.text(for: language))\n— \(ann.reference(for: language))"
        if !ann.note.isEmpty {
            textToCopy += "\n\n📝 \(ann.note)"
        }
        UIPasteboard.general.string = textToCopy
        showToast("copied_to_clipboard".localized(for: language))
    }

    private func openInBible(_ item: FavoriteItem) {
        guard let bookId = item.bookId, let chapter = item.chapter else { return }
        Haptics.impact(.soft)
        manager.openBibleReader(bookId: bookId, chapter: chapter, verse: item.verseNumber)
    }

    private func openAnnotationInBible(_ ann: VerseAnnotation) {
        Haptics.impact(.soft)
        manager.openBibleReader(bookId: ann.bookId, chapter: ann.chapter, verse: ann.verseNumber)
    }

    private func pinFavoriteToWidget(_ item: FavoriteItem) {
        Haptics.impact(.soft)
        manager.pinVerseToWidget(
            textHy: item.textHy,
            textRu: item.textRu,
            textEn: item.textEn,
            refHy: item.refHy,
            refRu: item.refRu,
            refEn: item.refEn
        )
        showToast("toast_pinned_to_widget".localized(for: language))
    }

    private func verse(from item: FavoriteItem) -> BibleVerse {
        BibleVerse(
            id: item.id,
            textHy: item.textHy,
            textRu: item.textRu,
            textEn: item.textEn,
            refHy: item.refHy,
            refRu: item.refRu,
            refEn: item.refEn
        )
    }

    private func verse(from ann: VerseAnnotation) -> BibleVerse {
        BibleVerse(
            id: ann.id,
            textHy: ann.textHy,
            textRu: ann.textRu,
            textEn: ann.textEn,
            refHy: ann.reference(for: .armenian),
            refRu: ann.reference(for: .russian),
            refEn: ann.reference(for: .english)
        )
    }

    /// Открытка со стихом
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

// MARK: - Карточка сохранённого стиха

/// Одна на избранное, заметки и выделения: стих, своя заметка, темы, ссылка на место и значки
private struct SavedVerseCard<Icons: View>: View {
    let text: String
    let reference: String
    let note: String
    let markerHex: String?
    let tags: [VerseTag]
    let language: AppLanguage
    /// nil, если место в Библии неизвестно
    let onOpen: (() -> Void)?
    @ViewBuilder var icons: () -> Icons

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            verseText
            if !note.isEmpty {
                noteBlock
                    .padding(.top, 12)
            }
            if !tags.isEmpty {
                tagRow
                    .padding(.top, 12)
            }
            LuysDivider()
                .padding(.top, 13)
            HStack(spacing: 0) {
                referenceLink
                icons()
            }
            .padding(.trailing, -8)
        }
        .padding(.horizontal, 18)
        .padding(.top, 16)
        .padding(.bottom, 4)
        .paperSheet(cornerRadius: 20)
    }

    private var markerColor: Color? {
        guard let markerHex, !markerHex.isEmpty else { return nil }
        return Color(hex: markerHex)
    }

    /// Выделенный стих стоит с полоской своего маркера
    private var verseText: some View {
        Text(text)
            .font(PaperFont.font(size: 17, weight: .medium))
            .foregroundColor(Paper.ink)
            .lineSpacing(AIChatText.spacing(17, line: 1.48, language: language))
            .multilineTextAlignment(.leading)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.leading, markerColor == nil ? 0 : 14)
            .overlay(alignment: .leading) {
                if let markerColor {
                    Capsule()
                        .fill(markerColor)
                        .frame(width: 4)
                }
            }
    }

    private var noteBlock: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("personal_note_title".localized(for: language))
                .font(PaperFont.font(size: 13, weight: .semibold))
                .foregroundColor(Paper.gold)
            Text(note)
                .font(PaperFont.font(size: 14.5))
                .foregroundColor(Paper.ink)
                .lineSpacing(AIChatText.spacing(14.5, line: 1.42, language: language))
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 11)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: 13, style: .continuous)
                .fill(Paper.fillSubtle)
        )
    }

    private var tagRow: some View {
        FlowLayout(spacing: 6) {
            ForEach(tags) { tag in
                HStack(spacing: 5) {
                    Image(appSymbol: tag.symbol, size: 11)
                        .font(.system(size: 11))
                    Text(tag.localizedTitle(for: language))
                        .font(PaperFont.font(size: 12, weight: .medium))
                }
                .foregroundColor(tag.color)
                .padding(.horizontal, 10)
                .padding(.vertical, 4)
                .background(Capsule().fill(tag.color.opacity(0.13)))
            }
        }
    }

    @ViewBuilder
    private var referenceLink: some View {
        if let onOpen {
            Button(action: onOpen) {
                AIChatLink(title: reference, size: 14.5, color: Paper.gold)
                    .frame(maxWidth: .infinity, minHeight: 48, alignment: .leading)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityHint(Text("open_in_bible".localized(for: language)))
        } else {
            Text(reference)
                .font(PaperFont.font(size: 14.5, weight: .semibold))
                .foregroundColor(Paper.gold)
                .lineLimit(2)
                .minimumScaleFactor(0.8)
                .frame(maxWidth: .infinity, minHeight: 48, alignment: .leading)
        }
    }
}
