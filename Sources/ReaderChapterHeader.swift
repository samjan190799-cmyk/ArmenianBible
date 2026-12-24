import SwiftUI

// MARK: - Киноварь в чтении
/// Красные чернила первых слов и номера книги. Не зависят от акцента, выбранного в настройках:
/// это краска рукописи, а не цвет кнопок
enum ReaderInk {
    /// Первые слова главы в тексте
    static let rubric = UIColor { traits in
        ManuscriptPalette.uiColor(traits.userInterfaceStyle == .dark ? 0xDE6E59 : 0xA8291F)
    }
    /// Крупный номер в проёме большой арки
    static let numeral = UIColor { traits in
        ManuscriptPalette.uiColor(traits.userInterfaceStyle == .dark ? 0xE9785F : 0xA8291F)
    }
    /// Номер на цветном поле малой арки: золото, одинаковое в обеих темах
    static let gilded: UInt32 = 0xF4DE9E
}

// MARK: - Заставка главы
/// Первая глава книги открывается большой аркой с названием, остальные — малой аркой с номером.
/// Под аркой псалма стоит его надписание.
struct ReaderChapterHeader: View {
    let bookName: String
    let chapter: Int
    /// «Глава 5» для VoiceOver: на экране в арке только число
    let chapterLabel: String
    /// Надписание псалма без скобок; у остальных глав nil
    let superscription: String?
    let style: ReaderChapterStyle
    let language: AppLanguage
    /// Размер текста главы: от него считается размер надписания
    let textSize: CGFloat

    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.verticalSizeClass) private var verticalSizeClass

    private var opensBook: Bool { chapter == 1 }
    /// Телефон лежит на боку: арка во всю ширину заняла бы весь экран
    private var isShortScreen: Bool { verticalSizeClass == .compact }

    var body: some View {
        VStack(spacing: 0) {
            if opensBook {
                openingArch
                    .padding(.top, 10)
                bookTitle
                    .padding(.top, 10)
            } else {
                compactArch
                    .padding(.top, 14)
            }

            if let superscription = superscription {
                Text(superscription)
                    .font(PaperFont.font(size: textSize * 0.83))
                    .foregroundColor(Paper.inkSecondary)
                    .lineSpacing(4)
                    .multilineTextAlignment(.center)
                    .textSelection(.enabled)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: 520)
                    .padding(.horizontal, 32)
                    .padding(.top, 14)
                    .padding(.bottom, 20)
            } else {
                Color.clear
                    .frame(height: opensBook ? 18 : 24)
            }
        }
        .frame(maxWidth: .infinity)
    }

    /// Рама арки стоит вровень с колонкой текста, а сам рисунок шире её на навершия по углам
    private var openingArch: some View {
        ReaderOpeningArch(style: style, dark: colorScheme == .dark)
            .equatable()
            .overlay(
                ReaderArchNumeral(
                    number: chapter, label: chapterLabel,
                    height: ReaderChapterArt.openingNumberY, artWidth: ReaderChapterArt.openingSize.width,
                    size: 46, weight: .medium, color: Color(uiColor: ReaderInk.numeral)
                )
            )
            .frame(maxWidth: isShortScreen ? 400 : ReaderTypeMetrics.columnWidth + 30)
            .padding(.horizontal, 16)
    }

    private var bookTitle: some View {
        Text(language.capitals(bookName))
            .font(PaperFont.font(size: 15, weight: .semibold))
            .tracking(4)
            .foregroundColor(Paper.inkSecondary)
            .multilineTextAlignment(.center)
            // Разрядка добавляет пустое место и после последней буквы: уравниваем слева, чтобы название стояло по центру
            .padding(.leading, 4)
            .padding(.horizontal, 24)
    }

    private var compactArch: some View {
        ReaderNumberArch(chapter: chapter, chapterLabel: chapterLabel, style: style)
            .frame(maxWidth: isShortScreen ? 360 : 480)
            .padding(.horizontal, 24)
    }
}

// MARK: - Малая арка с номером главы
/// Открывает главу в чтении и стих в ответе помощника (AIVerseCard.swift)
struct ReaderNumberArch: View {
    let chapter: Int
    let chapterLabel: String
    let style: ReaderChapterStyle

    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        ReaderCompactArch(style: style, dark: colorScheme == .dark)
            .equatable()
            .overlay(
                ReaderArchNumeral(
                    number: chapter, label: chapterLabel,
                    height: ReaderChapterArt.compactNumberY, artWidth: ReaderChapterArt.compactSize.width,
                    size: chapter < 100 ? 29 : 22, weight: .semibold, color: ManuscriptPalette.color(ReaderInk.gilded)
                )
            )
    }
}

/// Номер главы внутри арки. Это настоящий текст, а не часть рисунка: его читает VoiceOver
private struct ReaderArchNumeral: View {
    let number: Int
    let label: String
    /// Где стоит число и какой оно величины на рисунке шириной `artWidth`
    let height: CGFloat
    let artWidth: CGFloat
    let size: CGFloat
    let weight: UIFont.Weight
    let color: Color

    var body: some View {
        GeometryReader { geo in
            let scale = geo.size.width / artWidth
            Text("\(number)")
                .font(PaperFont.font(size: max(1, size * scale), weight: weight))
                .foregroundColor(color)
                .lineLimit(1)
                .fixedSize()
                .accessibilityLabel(Text(label))
                .accessibilityAddTraits(.isHeader)
                .position(x: geo.size.width / 2, y: height * scale)
        }
    }
}

// MARK: - Рисунки
// Сравниваются по своим данным: пока краски те же, при прокрутке, выделении и маркерах рисунок не перерисовывается

/// Большая арка. Она же стоит над хораном в «Избранном» (FavoritesKhoran.swift)
struct ReaderOpeningArch: View, Equatable {
    let style: ReaderChapterStyle
    let dark: Bool

    var body: some View {
        Canvas { context, size in
            ReaderChapterArt.drawOpening(style: style, dark: dark, size: size, in: context)
        }
        .aspectRatio(ReaderChapterArt.openingSize, contentMode: .fit)
        .accessibilityHidden(true)
    }
}

private struct ReaderCompactArch: View, Equatable {
    let style: ReaderChapterStyle
    let dark: Bool

    var body: some View {
        Canvas { context, size in
            ReaderChapterArt.drawCompact(style: style, dark: dark, size: size, in: context)
        }
        .aspectRatio(ReaderChapterArt.compactSize, contentMode: .fit)
        .accessibilityHidden(true)
    }
}

/// Буквица: золотая буква на цветном поле. Сама буква остаётся и в тексте стиха, поэтому рисунок от VoiceOver скрыт
struct ReaderInitial: View, Equatable {
    let letter: String
    let style: ReaderChapterStyle

    var body: some View {
        Canvas { context, size in
            ReaderChapterArt.drawInitial(letter, style: style, size: size, in: context)
        }
        .accessibilityHidden(true)
    }
}

// MARK: - Края страницы
/// Маска прокрутки: под верхней панелью строки проступают, у нижнего края экрана плавно гаснут
struct ReaderPageFade: View {
    /// Высота полосы, на которой гаснет текст
    static let bottomHeight: CGFloat = 88

    var body: some View {
        VStack(spacing: 0) {
            LinearGradient(colors: [Color.black.opacity(0), Color.black], startPoint: .top, endPoint: .bottom)
                .frame(height: 10)
            Color.black
            LinearGradient(
                stops: [
                    .init(color: Color.black, location: 0),
                    .init(color: Color.black.opacity(0.62), location: 0.38),
                    .init(color: Color.black.opacity(0.16), location: 0.74),
                    .init(color: Color.black.opacity(0), location: 1)
                ],
                startPoint: .top,
                endPoint: .bottom
            )
            .frame(height: Self.bottomHeight)
        }
    }
}
