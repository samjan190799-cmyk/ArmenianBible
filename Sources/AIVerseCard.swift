import SwiftUI

// MARK: - Стих в ответе

/// Что делает экран чата, когда нажали на стих или на значок под ним
struct AIVerseActions {
    let open: (BibleVerse) -> Void
    let copy: (BibleVerse) -> Void
    let share: (BibleVerse) -> Void
}

/// Лист с той же аркой, что открывает главу в чтении. Текст взят из Библии приложения (AIChatVerses.swift),
/// нажатие на него открывает эту главу
struct AIVerseCard: View {
    let verse: BibleVerse
    let language: AppLanguage
    let accentColor: Color
    let actions: AIVerseActions

    var body: some View {
        VStack(spacing: 0) {
            Button {
                actions.open(verse)
            } label: {
                archAndText
            }
            .buttonStyle(.plain)
            .accessibilityHint(Text("open_in_bible".localized(for: language)))

            Rectangle()
                .fill(Paper.hairline)
                .frame(height: 1)
                .padding(.top, 13)

            HStack(spacing: 0) {
                Button {
                    actions.open(verse)
                } label: {
                    AIChatLink(title: verse.reference(for: language), size: 14.5, color: accentColor)
                        .frame(maxWidth: .infinity, minHeight: 48, alignment: .leading)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityHint(Text("open_in_bible".localized(for: language)))

                AIVerseHeart(verse: verse, language: language, accentColor: accentColor)
                iconButton("doc.on.doc", label: "context_menu_copy") { actions.copy(verse) }
                iconButton("square.and.arrow.up", label: "context_menu_share") { actions.share(verse) }
            }
        }
        .padding(.horizontal, 18)
        .padding(.top, 15)
        .padding(.bottom, 4)
        .paperSheet(cornerRadius: 22)
    }

    private var archAndText: some View {
        let words = verse.text(for: language)
        // Отрывок из нескольких стихов набран мельче, чтобы объяснение не ушло далеко вниз
        let size: CGFloat = words.count > 240 ? 17 : 19.5
        return VStack(spacing: 9) {
            if let place = ScriptureLocator.location(for: verse) {
                ReaderNumberArch(chapter: place.chapter, chapterLabel: "", style: ReaderChapterStyle(bookId: place.bookId))
                    .frame(maxWidth: 288)
                    // Глава названа в подписи под стихом
                    .accessibilityHidden(true)
            }
            Text(words)
                .font(PaperFont.font(size: size, weight: .medium))
                .foregroundColor(Paper.ink)
                .lineSpacing(AIChatText.spacing(size, line: 1.5, language: language))
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity)
        .contentShape(Rectangle())
    }

    private func iconButton(_ symbol: String, label: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            AIVerseIcon(symbol: symbol, color: Paper.inkSecondary)
        }
        .buttonStyle(FluidSpringButtonStyle(scaleDown: 0.88))
        .accessibilityLabel(Text(label.localized(for: language)))
    }
}

/// Значок под стихом: место под палец 44 pt в высоту
private struct AIVerseIcon: View {
    let symbol: String
    let color: Color

    var body: some View {
        Image(systemName: symbol)
            .symbolReplace()
            .font(.system(size: 17, weight: .regular))
            .foregroundColor(color)
            .frame(width: 42, height: 48)
            .contentShape(Rectangle())
    }
}

/// Сердечко: сохраняет стих в Избранное. Отдельно от карточки, чтобы она не перерисовывалась вместе с ним
private struct AIVerseHeart: View {
    let verse: BibleVerse
    let language: AppLanguage
    let accentColor: Color

    @ObservedObject private var manager = BibleManager.shared
    @State private var isBouncing = false

    var body: some View {
        let isSaved = manager.isFavorite(verse)
        Button {
            toggle(isSaved: isSaved)
        } label: {
            AIVerseIcon(symbol: isSaved ? "heart.fill" : "heart", color: isSaved ? accentColor : Paper.inkSecondary)
                .scaleEffect(isBouncing ? 1.3 : 1)
        }
        .buttonStyle(FluidSpringButtonStyle(scaleDown: 0.88))
        .accessibilityLabel(Text((isSaved ? "context_menu_remove_favorite" : "context_menu_add_favorite").localized(for: language)))
    }

    private func toggle(isSaved: Bool) {
        Haptics.impact(.soft)
        withAnimation(PaperMotion.animation(PaperMotion.press)) {
            if isSaved {
                manager.removeFromFavorites(verse)
            } else {
                manager.addToFavorites(verse)
                isBouncing = true
            }
        }
        guard !isSaved else { return }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.28) {
            withAnimation(.easeOut(duration: 0.15)) {
                isBouncing = false
            }
        }
    }
}

// MARK: - Остальные стихи ответа

/// «Ещё стихи» приносит три стиха: первый стоит на карточке с аркой, остальные строками на одном листе
struct AIVerseList: View {
    let verses: [BibleVerse]
    let language: AppLanguage
    let accentColor: Color
    let actions: AIVerseActions

    @ObservedObject private var manager = BibleManager.shared

    var body: some View {
        VStack(spacing: 0) {
            ForEach(verses) { verse in
                if verse.id != verses.first?.id {
                    Rectangle()
                        .fill(Paper.hairline)
                        .frame(height: 1)
                }
                row(verse)
            }
        }
        .padding(.horizontal, 18)
        .paperSheet(cornerRadius: 22)
    }

    private func row(_ verse: BibleVerse) -> some View {
        Button {
            actions.open(verse)
        } label: {
            VStack(alignment: .leading, spacing: 7) {
                Text(verse.text(for: language))
                    .font(PaperFont.font(size: 16.5, weight: .medium))
                    .foregroundColor(Paper.ink)
                    .lineSpacing(AIChatText.spacing(16.5, line: 1.45, language: language))
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)
                AIChatLink(title: verse.reference(for: language), size: 14, color: accentColor)
            }
            .padding(.vertical, 14)
            .frame(maxWidth: .infinity, alignment: .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityHint(Text("open_in_bible".localized(for: language)))
        .contextMenu { menu(for: verse) }
    }

    /// Место под значки есть только на карточке, у строк те же действия по долгому нажатию
    @ViewBuilder
    private func menu(for verse: BibleVerse) -> some View {
        let isSaved = manager.isFavorite(verse)
        Button {
            if isSaved {
                manager.removeFromFavorites(verse)
            } else {
                manager.addToFavorites(verse)
            }
        } label: {
            Label((isSaved ? "context_menu_remove_favorite" : "context_menu_add_favorite").localized(for: language),
                  systemImage: isSaved ? "heart.slash" : "heart")
        }
        Button {
            actions.copy(verse)
        } label: {
            Label("context_menu_copy".localized(for: language), systemImage: "doc.on.doc")
        }
        Button {
            actions.share(verse)
        } label: {
            Label("context_menu_share".localized(for: language), systemImage: "square.and.arrow.up")
        }
    }
}
