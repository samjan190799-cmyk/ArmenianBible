import SwiftUI

// MARK: - Лист действий над стихом: скопировать, маркер, заметка, темы, рукопись
struct VerseActionSheetView: View {
    let book: BibleBook
    let chapter: Int
    let verse: BibleVerseText
    let language: AppLanguage
    /// Стоит ли сердечко. nil — лист спросит сам: он узнаёт стих по номерам, а у стиха, сохранённого с Главной, их нет
    var isSaved: Bool? = nil

    @ObservedObject var manager = BibleManager.shared
    @Environment(\.dismiss) private var dismiss

    @State private var selectedColorHex: String? = nil
    @State private var noteText: String = ""
    @State private var selectedTags: Set<VerseTag> = []
    @State private var manuscriptLaunch: ManuscriptLaunch? = nil

    let onPinToWidget: () -> Void
    let onToggleFavorite: () -> Void
    let onCopy: () -> Void
    let onShare: () -> Void

    /// Цвета маркера. Код цвета сохраняется вместе с заметкой, поэтому менять его нельзя
    private struct Marker {
        let hex: String
        let hy: String
        let ru: String
        let en: String
    }

    private static let markers = [
        Marker(hex: "FACC15", hy: "Դեղին", ru: "Жёлтый", en: "Yellow"),
        Marker(hex: "4ADE80", hy: "Կանաչ", ru: "Зелёный", en: "Green"),
        Marker(hex: "38BDF8", hy: "Կապույտ", ru: "Голубой", en: "Blue"),
        Marker(hex: "C084FC", hy: "Մանուշակագույն", ru: "Сиреневый", en: "Purple"),
        Marker(hex: "FB7185", hy: "Մարջանագույն", ru: "Коралловый", en: "Coral")
    ]

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 24) {
                    verseCard
                    actions
                    markerSection
                    noteSection
                    tagsSection
                    manuscriptRow
                }
                .padding(.horizontal, 20)
                .padding(.top, 10)
                .padding(.bottom, 28)
            }
            .scrollDismissesKeyboard(.interactively)
            .background(PaperBackground())
            .fullScreenCover(item: $manuscriptLaunch) { launch in
                ManuscriptStudioView(source: launch.source)
            }
            .navigationTitle("\(book.name) \(chapter):\(verse.verseNumber)")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                LuysCloseItem(language: language) { dismiss() }
            }
            .onAppear {
                if let ann = manager.annotation(bookId: book.id, chapter: chapter, verseNumber: verse.verseNumber) {
                    selectedColorHex = ann.colorHex
                    noteText = ann.note
                    selectedTags = Set(ann.tags)
                } else if let hex = manager.highlightColor(bookId: book.id, chapter: chapter, verseNumber: verse.verseNumber) {
                    selectedColorHex = hex
                }
            }
        }
    }

    // MARK: Стих

    private var verseCard: some View {
        Text(verse.text(for: language))
            .font(PaperFont.font(size: 17, weight: .medium))
            .foregroundColor(Paper.ink)
            .lineSpacing(AIChatText.spacing(17, line: 1.48, language: language))
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.leading, selectedColorHex == nil ? 0 : 14)
            .overlay(alignment: .leading) {
                if let hex = selectedColorHex {
                    Capsule()
                        .fill(Color(hex: hex))
                        .frame(width: 4)
                }
            }
            .animation(PaperMotion.animation(PaperMotion.swap), value: selectedColorHex)
            .padding(18)
            .paperSheet(cornerRadius: 20)
    }

    // MARK: Быстрые действия

    private var actions: some View {
        let isSaved = self.isSaved ?? manager.isFavorite(verseText: verse)
        return HStack(alignment: .top, spacing: 8) {
            actionTile(
                isSaved ? "heart.fill" : "heart",
                key: isSaved ? "context_menu_remove_favorite" : "context_menu_add_favorite",
                color: Paper.cinnabar,
                action: onToggleFavorite
            )
            actionTile("doc.on.doc", key: "context_menu_copy", action: onCopy)
            actionTile("square.and.arrow.up", key: "context_menu_share", action: onShare)
            actionTile("square.stack.3d.up", key: "pin_to_widget", action: onPinToWidget)
        }
        .fixedSize(horizontal: false, vertical: true)
    }

    private func actionTile(_ symbol: String, key: String, color: Color = Paper.gold, action: @escaping () -> Void) -> some View {
        Button {
            action()
            dismiss()
        } label: {
            VStack(spacing: 7) {
                Image(systemName: symbol)
                    .font(.system(size: 19, weight: .regular))
                    .foregroundColor(color)
                    .frame(height: 24)
                Text(key.localized(for: language))
                    .font(PaperFont.font(size: 11.5, weight: .medium))
                    .foregroundColor(Paper.inkSecondary)
                    .lineLimit(2)
                    .minimumScaleFactor(0.75)
                    .multilineTextAlignment(.center)
            }
            .padding(.horizontal, 4)
            .padding(.vertical, 12)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            .contentShape(Rectangle())
        }
        .buttonStyle(FluidSpringButtonStyle(scaleDown: 0.94))
        .paperSheet(cornerRadius: 16)
    }

    // MARK: Маркер

    private var markerSection: some View {
        VStack(spacing: 12) {
            HStack(spacing: 12) {
                LuysSectionTitle(text: "highlight_color_title".localized(for: language), language: language)
                if selectedColorHex != nil {
                    Button("remove_highlight_btn".localized(for: language)) {
                        Haptics.impact(.soft)
                        select(marker: nil)
                    }
                    .font(PaperFont.font(size: 13.5, weight: .medium))
                    .foregroundColor(Paper.cinnabar)
                    .buttonStyle(.plain)
                    .fixedSize()
                }
            }
            .padding(.horizontal, 6)
            HStack(spacing: 0) {
                ForEach(Self.markers, id: \.hex) { marker in
                    markerButton(marker)
                        .frame(maxWidth: .infinity)
                }
            }
            .padding(.vertical, 6)
            .paperSheet(cornerRadius: 20)
        }
    }

    private func markerButton(_ marker: Marker) -> some View {
        let isSelected = selectedColorHex == marker.hex
        return Button {
            Haptics.impact(.light)
            select(marker: isSelected ? nil : marker.hex)
        } label: {
            Circle()
                .fill(Color(hex: marker.hex))
                .frame(width: 30, height: 30)
                .padding(5)
                .overlay(Circle().strokeBorder(isSelected ? Paper.ink : Color.clear, lineWidth: 2))
                .frame(width: 48, height: 48)
                .contentShape(Rectangle())
        }
        .buttonStyle(FluidSpringButtonStyle(scaleDown: 0.88))
        .accessibilityLabel(Text(language.pick(hy: marker.hy, ru: marker.ru, en: marker.en)))
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    private func select(marker hex: String?) {
        selectedColorHex = hex
        saveChanges()
    }

    // MARK: Заметка

    private var noteSection: some View {
        VStack(spacing: 12) {
            LuysSectionTitle(text: "personal_note_title".localized(for: language), language: language)
                .padding(.horizontal, 6)
            TextField("", text: $noteText, prompt: Text.fieldPrompt("add_note_placeholder".localized(for: language)), axis: .vertical)
                .lineLimit(3...8)
                .font(PaperFont.font(size: 16))
                .foregroundColor(Paper.ink)
                .padding(16)
                .paperSheet(cornerRadius: 20)
                .keyboardDismissToolbar()
                .onChange(of: noteText) { _ in
                    saveChanges()
                }
        }
    }

    // MARK: Темы

    private var tagsSection: some View {
        VStack(spacing: 8) {
            LuysSectionTitle(text: "tags_section_title".localized(for: language), language: language)
                .padding(.horizontal, 6)
            FlowLayout(spacing: 8, lineSpacing: 0) {
                ForEach(VerseTag.allCases) { tag in
                    LuysChip(
                        title: tag.localizedTitle(for: language),
                        symbol: tag.symbol,
                        tint: tag.color,
                        isSelected: selectedTags.contains(tag)
                    ) {
                        if selectedTags.contains(tag) {
                            selectedTags.remove(tag)
                        } else {
                            selectedTags.insert(tag)
                        }
                        saveChanges()
                    }
                }
            }
        }
    }

    // MARK: Рукопись

    /// Стих на странице армянского манускрипта
    private var manuscriptRow: some View {
        Button {
            Haptics.impact(.soft)
            // Листание влево и вправо идёт по стихам этой же главы
            let source = ManuscriptPool.chapterSource(book: book, chapter: chapter, startVerse: verse.verseNumber, language: language)
                ?? .curated(first: ManuscriptPage.from(book: book, chapter: chapter, verse: verse, language: language))
            manuscriptLaunch = ManuscriptLaunch(source: source)
        } label: {
            LuysRow(
                title: language.pick(hy: "Ստեղծել ձեռագիր", ru: "Создать рукопись", en: "Create a manuscript"),
                caption: language.pick(
                    hy: "Այս համարը՝ հայկական ձեռագրի էջի վրա",
                    ru: "Этот стих на странице армянской рукописи",
                    en: "This verse on an Armenian manuscript page"
                )
            ) {
                LuysIconNiche(symbol: "scroll", pigment: .garnet, width: 42)
            }
        }
        .buttonStyle(FluidSpringButtonStyle(scaleDown: 0.98))
        .paperSheet(cornerRadius: 20)
    }

    private func saveChanges() {
        var ann = manager.annotation(bookId: book.id, chapter: chapter, verseNumber: verse.verseNumber) ?? VerseAnnotation(
            bookId: book.id,
            chapter: chapter,
            verseNumber: verse.verseNumber,
            bookNameHy: book.nameHy,
            bookNameRu: book.nameRu,
            bookNameEn: book.nameEn,
            textHy: verse.textHy,
            textHyArarat: verse.textHyArarat,
            textRu: verse.textRu,
            textEn: verse.textEn
        )
        ann.colorHex = selectedColorHex
        ann.note = noteText
        ann.tags = Array(selectedTags)
        ann.updatedAt = Date()
        manager.saveAnnotation(ann)
        manager.setHighlight(
            bookId: book.id,
            chapter: chapter,
            verseNumber: verse.verseNumber,
            colorHex: selectedColorHex,
            bookNameHy: book.nameHy,
            bookNameRu: book.nameRu,
            bookNameEn: book.nameEn,
            textHy: verse.textHy,
            textHyArarat: verse.textHyArarat,
            textRu: verse.textRu,
            textEn: verse.textEn
        )
    }
}
