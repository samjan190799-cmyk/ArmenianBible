import SwiftUI

// MARK: - Строка сохранённого стиха
/// Лежит прямо на странице, как запись в рукописи: слева арка с номером главы, дальше стих под своим маркером,
/// под ним собственная заметка и подпись
struct SavedVerseRow<Trailing: View>: View {
    let verse: SavedVerse
    let language: AppLanguage
    let accentColor: Color
    /// Под последней строкой черты нет
    var isLast = false
    /// nil, если открывать нечего: это молитва
    let onOpen: (() -> Void)?
    var onNote: () -> Void = {}
    /// Справа от подписи: меню, а в «С чего начать» сердечко
    @ViewBuilder var trailing: () -> Trailing

    @Environment(\.colorScheme) private var colorScheme
    @State private var isUnfolded = false

    private static var archWidth: CGFloat { 40 }
    private static var gap: CGFloat { 14 }

    /// Целую молитву открыть негде, поэтому длинная свёрнута и раскрывается на месте
    private var canUnfold: Bool { verse.isLong && onOpen == nil }

    var body: some View {
        let text = verse.text(for: language)
        let reference = verse.reference(for: language)
        VStack(alignment: .leading, spacing: 0) {
            quote(text, reference: reference)
            VStack(alignment: .leading, spacing: 0) {
                note
                HStack(spacing: 8) {
                    Text(reference)
                        .font(PaperFont.font(size: 13.5, weight: .semibold))
                        .foregroundColor(accentColor)
                        .lineLimit(2)
                        .minimumScaleFactor(0.85)
                        .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                        .contentShape(Rectangle())
                        .onTapGesture(perform: tap)
                        .accessibilityHidden(true)
                    trailing()
                }
                // Значок стоит посередине своего места под палец: сдвигаем, чтобы он кончался там же, где текст
                .padding(.trailing, -12)
            }
            .padding(.leading, Self.archWidth + Self.gap)
        }
        .padding(.top, 16)
        .padding(.bottom, 4)
        .overlay(alignment: .bottom) {
            if !isLast {
                LuysDivider(inset: Self.archWidth + Self.gap)
            }
        }
        .padding(.leading, 26)
        .padding(.trailing, 24)
    }

    private func tap() {
        if let onOpen {
            onOpen()
        } else if canUnfold {
            Haptics.selection()
            withAnimation(PaperMotion.animation(PaperMotion.swap)) {
                isUnfolded.toggle()
            }
        }
    }

    /// Арка и стих. Короткую молитву ни открыть, ни развернуть нельзя: это просто текст, а не кнопка
    @ViewBuilder
    private func quote(_ text: String, reference: String) -> some View {
        let line = HStack(alignment: .top, spacing: Self.gap) {
            arch
                .padding(.top, 2)
            words(text)
        }
        .contentShape(Rectangle())
        if onOpen != nil || canUnfold {
            Button(action: tap) {
                line
            }
            .buttonStyle(FluidSpringButtonStyle(scaleDown: 0.985))
            .accessibilityLabel(Text("\(text) \(reference)"))
            .accessibilityHint(Text(onOpen == nil ? "" : "open_in_bible".localized(for: language)))
        } else {
            line
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(Text("\(text) \(reference)"))
        }
    }

    @ViewBuilder
    private var arch: some View {
        if let place = verse.place {
            LuysNumberArch(text: "\(place.chapter)", look: .done(LuysPigment(bookId: place.bookId)), width: Self.archWidth)
        } else {
            LuysIconNiche(symbol: verse.symbol, pigment: .garnet, width: Self.archWidth)
        }
    }

    private func words(_ text: String) -> some View {
        Text(marked(text))
            .font(PaperFont.font(size: 16.5))
            .foregroundColor(Paper.ink)
            .lineSpacing(AIChatText.spacing(16.5, line: 1.5, language: language))
            .lineLimit(canUnfold && !isUnfolded ? 7 : nil)
            .multilineTextAlignment(.leading)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
    }

    /// Маркер лежит под словами, как в чтении, и такой же прозрачный
    private func marked(_ text: String) -> AttributedString {
        var words = AttributedString(text)
        if let hex = verse.markerHex {
            let color = Color(hex: hex).opacity(colorScheme == .dark ? 0.35 : 0.25)
            words[AttributeScopes.SwiftUIAttributes.BackgroundColorAttribute.self] = color
        }
        return words
    }

    @ViewBuilder
    private var note: some View {
        if !verse.note.isEmpty {
            let title = "personal_note_title".localized(for: language)
            Button(action: onNote) {
                Text(verse.note)
                    .font(PaperFont.font(size: 14.5))
                    .foregroundColor(Paper.inkSecondary)
                    .lineSpacing(AIChatText.spacing(14.5, line: 1.42, language: language))
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.leading, 13)
                    .padding(.vertical, 3)
                    .overlay(alignment: .leading) {
                        Capsule()
                            .fill(Paper.goldFill)
                            .frame(width: 2)
                    }
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .padding(.top, 10)
            .accessibilityLabel(Text("\(title): \(verse.note)"))
        }
    }
}

// MARK: - Меню стиха
enum SavedVerseAction {
    case share, copy, mark, wallpaper, pin, removeHeart, removeMark
}

struct SavedVerseMenu: View {
    let verse: SavedVerse
    let language: AppLanguage
    let onAction: (SavedVerseAction) -> Void

    var body: some View {
        item(.share, "context_menu_share".localized(for: language), "square.and.arrow.up")
        item(.copy, "context_menu_copy".localized(for: language), "doc.on.doc")
        if verse.canMark {
            item(.mark, FavoritesText.noteAndMarker(language), "square.and.pencil")
        }
        item(.wallpaper, language.pick(hy: "Ստեղծել պաստառ", ru: "Сделать обои", en: "Make a wallpaper"), "photo.artframe")
        item(.pin, "pin_to_widget".localized(for: language), "square.stack.3d.up")
        Divider()
        if !verse.hearts.isEmpty {
            item(.removeHeart, "context_menu_remove_favorite".localized(for: language), "heart.slash", role: .destructive)
        }
        if verse.mark != nil {
            item(.removeMark, removeMarkTitle, "trash", role: .destructive)
        }
    }

    /// Заметка, маркер и темы хранятся одной пометкой и удаляются вместе: пункт называет то, что пропадёт
    private var removeMarkTitle: String {
        switch (verse.note.isEmpty, verse.markerHex == nil) {
        case (false, false): return FavoritesText.removeNoteAndMarker(language)
        case (false, true): return FavoritesText.removeNote(language)
        case (true, false): return "remove_highlight_btn".localized(for: language)
        case (true, true): return language.pick(hy: "Ջնջել", ru: "Удалить", en: "Delete")
        }
    }

    private func item(_ action: SavedVerseAction, _ title: String, _ symbol: String, role: ButtonRole? = nil) -> some View {
        Button(role: role) {
            onAction(action)
        } label: {
            Label(title, systemImage: symbol)
        }
    }
}

// MARK: - Надписи раздела
enum FavoritesText {
    static func fromYours(_ language: AppLanguage) -> String {
        language.pick(hy: "Ձեր տողերից", ru: "Из ваших стихов", en: "From your verses")
    }

    static func emptyTitle(_ language: AppLanguage) -> String {
        language.pick(hy: "Այստեղ կհավաքվեն ձեր տողերը", ru: "Здесь соберутся ваши стихи", en: "Your verses will gather here")
    }

    static func start(_ language: AppLanguage) -> String {
        language.pick(hy: "Ինչից սկսել", ru: "С чего начать", en: "Where to start")
    }

    static func another(_ language: AppLanguage) -> String {
        language.pick(hy: "Այլ տող", ru: "Другой стих", en: "Another verse")
    }

    static func more(_ language: AppLanguage) -> String {
        language.pick(hy: "Լրացուցիչ", ru: "Ещё", en: "More")
    }

    static func order(_ language: AppLanguage) -> String {
        language.pick(hy: "Դասավորել", ru: "Порядок", en: "Sort order")
    }

    static func undo(_ language: AppLanguage) -> String {
        language.pick(hy: "Վերադարձնել", ru: "Вернуть", en: "Undo")
    }

    static func noteAndMarker(_ language: AppLanguage) -> String {
        language.pick(hy: "Նշում և ընդգծում", ru: "Заметка и маркер", en: "Note and highlight")
    }

    static func removeNote(_ language: AppLanguage) -> String {
        language.pick(hy: "Հեռացնել նշումը", ru: "Удалить заметку", en: "Delete note")
    }

    static func removeNoteAndMarker(_ language: AppLanguage) -> String {
        language.pick(hy: "Հեռացնել նշումն ու ընդգծումը", ru: "Удалить заметку и маркер", en: "Delete note and highlight")
    }

    static func found(_ count: Int, _ language: AppLanguage) -> String {
        language.pick(hy: "Գտնվել է՝ \(count)", ru: "Найдено: \(count)", en: "Found: \(count)")
    }

    /// «24 стиха · 5 заметок». Заметок нет — только стихи
    static func total(_ verses: [SavedVerse], _ language: AppLanguage) -> String {
        let count = verses.count
        let notes = verses.filter { !$0.note.isEmpty }.count
        let first = language.pick(
            hy: "\(count) տող",
            ru: "\(count) \(LuysCount.russian(count, "стих", "стиха", "стихов"))",
            en: count == 1 ? "1 verse" : "\(count) verses"
        )
        guard notes > 0 else { return first }
        let second = language.pick(
            hy: "\(notes) նշում",
            ru: "\(notes) \(LuysCount.russian(notes, "заметка", "заметки", "заметок"))",
            en: notes == 1 ? "1 note" : "\(notes) notes"
        )
        return "\(first) · \(second)"
    }
}
