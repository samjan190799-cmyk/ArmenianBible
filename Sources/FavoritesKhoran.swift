import SwiftUI

// MARK: - Хоран
/// Рама из рисунка FavoritesKhoranArt: в проёме арки номер главы или значок, между колоннами содержимое.
/// Плита арки и колонны нарисованы порознь: когда под аркой меняется стих и рама становится выше или ниже,
/// заново рисуются только колонны
struct FavoritesKhoran<Opening: View, Content: View>: View {
    let style: ReaderChapterStyle
    /// Получает размер, которым пишется номер в проёме
    @ViewBuilder var opening: (CGFloat) -> Opening
    @ViewBuilder var content: () -> Content

    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        // Порядок важен: по нему FavoritesKhoranLayout узнаёт, что куда поставить
        FavoritesKhoranLayout {
            ZStack {
                FavoritesKhoranStand(style: style)
                    .equatable()
                    .id(style)
                    .transition(.opacity)
            }
            ZStack {
                ReaderOpeningArch(style: style, dark: colorScheme == .dark)
                    .equatable()
                    .id(style)
                    .transition(.opacity)
            }
            GeometryReader { proxy in
                opening(proxy.size.height)
                    .frame(width: proxy.size.width, height: proxy.size.height)
            }
            .foregroundColor(Color(uiColor: ReaderInk.numeral))
            .accessibilityHidden(true)
            // Верх плиты: в новогодние дни на нём лежит снег
            Color.clear
                .winterDrift(cornerRadius: 0)
                .allowsHitTesting(false)
                .accessibilityHidden(true)
            ZStack(alignment: .top) {
                content()
            }
        }
    }
}

private struct FavoritesKhoranStand: View, Equatable {
    let style: ReaderChapterStyle

    var body: some View {
        Canvas { context, size in
            FavoritesKhoranArt.drawStand(style: style, size: size, in: context)
        }
        .accessibilityHidden(true)
    }
}

/// Ширина по экрану, высота по содержимому. Части идут в порядке: колонны, плита, проём, снег, содержимое
private struct FavoritesKhoranLayout: Layout {
    /// На iPad рама не растягивается на всю страницу
    private static let maxWidth: CGFloat = 460
    /// Воздух между рисунком и содержимым
    private static let gap: CGFloat = 12

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        guard let content = subviews.last else { return .zero }
        let width = max(0, min(proposal.width ?? FavoritesKhoranArt.width, Self.maxWidth))
        let zoom = width / FavoritesKhoranArt.width
        let height = content.sizeThatFits(ProposedViewSize(width: contentWidth(zoom), height: nil)).height
        return CGSize(width: width, height: contentTop(zoom) + height + FavoritesKhoranArt.footHeight * zoom)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        guard subviews.count == 5 else { return }
        let zoom = bounds.width / FavoritesKhoranArt.width
        let number = CGSize(width: 90 * zoom, height: 46 * zoom)
        let side = FavoritesKhoranArt.overhang * zoom

        subviews[0].place(at: bounds.origin, proposal: ProposedViewSize(bounds.size))
        subviews[1].place(
            at: bounds.origin,
            proposal: ProposedViewSize(width: bounds.width, height: ReaderChapterArt.openingSize.height * zoom)
        )
        subviews[2].place(
            at: CGPoint(x: bounds.midX, y: bounds.minY + ReaderChapterArt.openingNumberY * zoom),
            anchor: .center,
            proposal: ProposedViewSize(number)
        )
        subviews[3].place(
            at: CGPoint(x: bounds.minX + side, y: bounds.minY + FavoritesKhoranArt.slabTop * zoom),
            proposal: ProposedViewSize(width: max(0, bounds.width - side * 2), height: 1)
        )
        subviews[4].place(
            at: CGPoint(x: bounds.midX, y: bounds.minY + contentTop(zoom)),
            anchor: .top,
            proposal: ProposedViewSize(width: contentWidth(zoom), height: nil)
        )
    }

    private func contentTop(_ zoom: CGFloat) -> CGFloat {
        FavoritesKhoranArt.slabBottom * zoom + Self.gap
    }

    private func contentWidth(_ zoom: CGFloat) -> CGFloat {
        let column = FavoritesKhoranArt.columnInset * zoom + Self.gap
        return max(0, FavoritesKhoranArt.width * zoom - column * 2)
    }
}

// MARK: - Стих под аркой
/// Один из стихов самого человека: каждый день новый, а кнопкой справа внизу можно открыть следующий
struct FavoritesKhoranVerse<Items: View>: View {
    let verse: SavedVerse
    let language: AppLanguage
    let accentColor: Color
    /// nil, если стих здесь один. Тогда на месте этой кнопки стоит меню: списка с меню под хораном ещё нет
    let onNext: (() -> Void)?
    /// nil, если открывать нечего: это молитва
    let onOpen: (() -> Void)?
    let onShare: () -> Void
    @ViewBuilder var menu: () -> Items

    var body: some View {
        let reference = verse.reference(for: language)
        FavoritesKhoran(style: verse.style) { size in
            ZStack {
                chapter(size: size)
                    .id(verse.id)
                    .transition(.opacity)
            }
        } content: {
            VStack(spacing: 0) {
                Text(language.capitals(FavoritesText.fromYours(language)))
                    .font(PaperFont.font(size: 10.5, weight: .semibold))
                    .tracking(1.1)
                    .foregroundColor(Paper.gold)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.top, 2)
                    .padding(.bottom, 8)
                    .accessibilityLabel(Text(FavoritesText.fromYours(language)))
                ZStack(alignment: .top) {
                    words(reference: reference)
                        .id(verse.id)
                        .transition(.opacity)
                }
                actions(reference: reference)
                    .padding(.horizontal, -8)
            }
            .multilineTextAlignment(.center)
        }
    }

    /// Номер главы. В проём помещаются две большие цифры, трём нужен размер поменьше
    @ViewBuilder
    private func chapter(size: CGFloat) -> some View {
        if let place = verse.place {
            Text("\(place.chapter)")
                .font(PaperFont.font(size: max(1, place.chapter < 100 ? size : size * 0.8), weight: .medium))
                .lineLimit(1)
                .fixedSize()
        } else {
            Image(systemName: verse.symbol)
                .font(.system(size: max(1, size * 0.72), weight: .light))
        }
    }

    // MARK: Текст

    @ViewBuilder
    private func words(reference: String) -> some View {
        let text = verse.text(for: language)
        if let onOpen {
            Button(action: onOpen) {
                quote(text)
            }
            .buttonStyle(FluidSpringButtonStyle(scaleDown: 0.98))
            .accessibilityLabel(Text([text, reference, verse.note].filter { !$0.isEmpty }.joined(separator: " ")))
            .accessibilityHint(Text("open_in_bible".localized(for: language)))
        } else {
            quote(text)
        }
    }

    private func quote(_ text: String) -> some View {
        let size: CGFloat = text.count <= 90 ? 20 : (text.count <= 170 ? 18 : 16.5)
        return VStack(spacing: 8) {
            Text(text)
                .font(PaperFont.font(size: size, weight: .medium))
                .foregroundColor(Paper.ink)
                .lineSpacing(AIChatText.spacing(size, line: 1.5, language: language))
                .fixedSize(horizontal: false, vertical: true)
            if !verse.note.isEmpty {
                Text(verse.note)
                    .font(PaperFont.font(size: 14))
                    .foregroundColor(Paper.inkSecondary)
                    .lineSpacing(AIChatText.spacing(14, line: 1.42, language: language))
                    .lineLimit(3)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .frame(maxWidth: .infinity)
        .contentShape(Rectangle())
    }

    // MARK: Кнопки

    private func actions(reference: String) -> some View {
        HStack(spacing: 4) {
            iconButton("square.and.arrow.up", label: "context_menu_share".localized(for: language), action: onShare)
            link(reference)
                .frame(maxWidth: .infinity, minHeight: 48)
            if let onNext {
                iconButton("shuffle", label: FavoritesText.another(language), action: onNext)
            } else {
                Menu(content: menu) {
                    LuysCardIcon(symbol: "ellipsis")
                }
                .accessibilityLabel(Text(FavoritesText.more(language)))
            }
        }
    }

    @ViewBuilder
    private func link(_ reference: String) -> some View {
        if let onOpen {
            Button(action: onOpen) {
                AIChatLink(title: reference, size: 14, color: accentColor)
                    .frame(maxWidth: .infinity, minHeight: 48)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            // VoiceOver уже прочитал подпись вместе со стихом
            .accessibilityHidden(true)
        } else {
            Text(reference)
                .font(PaperFont.font(size: 14, weight: .semibold))
                .foregroundColor(accentColor)
                .lineLimit(2)
                .minimumScaleFactor(0.8)
        }
    }

    private func iconButton(_ symbol: String, label: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            LuysCardIcon(symbol: symbol)
        }
        .buttonStyle(FluidSpringButtonStyle(scaleDown: 0.88))
        .accessibilityLabel(Text(label))
    }
}

// MARK: - Пока ничего не сохранено
struct FavoritesKhoranEmpty: View {
    let language: AppLanguage
    let onOpenBible: () -> Void

    var body: some View {
        FavoritesKhoran(style: .newTestament) { size in
            Image(systemName: "heart")
                .font(.system(size: max(1, size * 0.8), weight: .light))
        } content: {
            VStack(spacing: 0) {
                Text(FavoritesText.emptyTitle(language))
                    .font(PaperFont.font(size: 19, weight: .semibold))
                    .foregroundColor(Paper.ink)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityAddTraits(.isHeader)
                Text("favorites_empty_subtitle".localized(for: language))
                    .font(PaperFont.font(size: 14.5))
                    .foregroundColor(Paper.inkSecondary)
                    .lineSpacing(AIChatText.spacing(14.5, line: 1.42, language: language))
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.top, 7)
                Button(language.pick(hy: "Բացել Աստվածաշունչը", ru: "Открыть Библию", en: "Open the Bible"), action: onOpenBible)
                    .buttonStyle(LuysButtonStyle(isWide: false))
                    .padding(.top, 16)
            }
            .multilineTextAlignment(.center)
            .frame(maxWidth: .infinity)
            .padding(.top, 2)
            .padding(.bottom, 16)
        }
    }
}
