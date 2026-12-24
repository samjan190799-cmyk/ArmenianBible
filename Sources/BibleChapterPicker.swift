import SwiftUI

// MARK: - Выбор главы

/// Лист с главами книги: прочитанные — цветные ниши, текущая — золотая, остальные — пустые арки
struct BibleChapterPicker: View {
    let book: BibleBook
    let currentChapter: Int
    let onSelect: (Int) -> Void

    @ObservedObject private var manager = BibleManager.shared
    @Environment(\.dismiss) private var dismiss

    private var language: AppLanguage { manager.appLanguage }
    private static let columns = [GridItem(.adaptive(minimum: 56, maximum: 76), spacing: 10)]

    var body: some View {
        VStack(spacing: 0) {
            LuysSheetBar(title: book.name, language: language) { dismiss() }
            progress
                .padding(.horizontal, 24)
                .padding(.bottom, 14)
            LuysDivider()
            ScrollViewReader { proxy in
                ScrollView {
                    LazyVGrid(columns: Self.columns, spacing: 12) {
                        ForEach(1...max(1, book.chaptersCount), id: \.self) { chapter in
                            cell(chapter)
                                .id(chapter)
                        }
                    }
                    .padding(.horizontal, 20)
                    .padding(.top, 18)
                    .padding(.bottom, 28)
                }
                .onAppear {
                    // В длинной книге (150 псалмов) сразу показываем место, где человек сейчас
                    guard currentChapter > 20 else { return }
                    DispatchQueue.main.async {
                        proxy.scrollTo(currentChapter, anchor: .center)
                    }
                }
            }
        }
        .background(PaperBackground())
    }

    private var progress: some View {
        let read = manager.getBookProgress(bookId: book.id, totalChapters: book.chaptersCount)
        return VStack(spacing: 8) {
            Text(read.readCount == 0 ? LuysCount.chapters(book.chaptersCount, language) : readText(read.readCount))
                .font(PaperFont.font(size: 13.5))
                .foregroundColor(Paper.inkSecondary)
            if read.readCount > 0 {
                LuysProgressBar(fraction: read.percent)
                    .frame(maxWidth: 260)
            }
        }
        .frame(maxWidth: .infinity)
    }

    private func readText(_ count: Int) -> String {
        language.pick(
            hy: "Կարդացված է \(count)՝ \(book.chaptersCount)-ից",
            ru: "Прочитано \(count) из \(book.chaptersCount)",
            en: "\(count) of \(book.chaptersCount) read"
        )
    }

    private func cell(_ chapter: Int) -> some View {
        let isCurrent = chapter == currentChapter
        let isRead = manager.isChapterRead(bookId: book.id, chapter: chapter)
        return Button {
            Haptics.impact(.light)
            onSelect(chapter)
            dismiss()
        } label: {
            LuysNumberArch(
                text: "\(chapter)",
                look: isCurrent ? .current : (isRead ? .done(LuysPigment(bookId: book.id)) : .empty),
                width: 52
            )
            .winterCap()
            .frame(maxWidth: .infinity)
            .contentShape(Rectangle())
        }
        .buttonStyle(FluidSpringButtonStyle(scaleDown: 0.92))
        .accessibilityLabel(Text(accessibilityText(chapter, isRead: isRead)))
        .accessibilityAddTraits(isCurrent ? .isSelected : [])
    }

    private func accessibilityText(_ chapter: Int, isRead: Bool) -> String {
        let name = language.pick(hy: "Գլուխ \(chapter)", ru: "Глава \(chapter)", en: "Chapter \(chapter)")
        guard isRead else { return name }
        return name + ", " + language.pick(hy: "կարդացված է", ru: "прочитана", en: "read")
    }
}
