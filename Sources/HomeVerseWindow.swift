import SwiftUI

// MARK: - Окно со стихом дня
// Карточка стиха на Главной похожа на окно: золотая арка с лозой по углам, как на первых листах рукописей,
// а сквозь неё видно фотографию. Краски, листья и жемчуг те же, что у арок в чтении Библии (ReaderChapterArt.swift).
//
// Рисунок описан на карточке шириной 400 и растёт вместе с ней. На широком экране (iPad) он крупнее всего на 15 %:
// дальше арка просто становится шире, а лоза остаётся в углах.
//
// Окно бывает двух видов (настройка «Карточка стиха дня», VerseCardStyle):
// закрытое — фото на всю карточку, стих внизу прямо на нём;
// открытое снизу — в арке только фото, под золотой чертой стих на листе.

// MARK: - Рисунок
enum HomeWindowArt {
    /// Скругление углов карточки
    static let corner: CGFloat = 24
    /// Насколько фото меньше карточки: его край спрятан под золотой аркой
    static let photoInset: CGFloat = 8
    /// Насколько проём отступает от края карточки
    private static let inset: CGFloat = 10
    /// Скругление нижних углов проёма
    private static let foot: CGFloat = 16
    /// Высота свода. У карточки шириной до 400 он полукруглый, шире становится пологим
    private static let vaultHeight: CGFloat = 190

    static func scale(for width: CGFloat) -> CGFloat {
        min(width / 400, 1.15)
    }

    static func draw(isClosed: Bool, size real: CGSize, in context: GraphicsContext) {
        guard real.width > 40, real.height > 40 else { return }
        let style = ReaderChapterStyle.newTestament
        let palette = style.palette
        let zoom = scale(for: real.width)
        let size = CGSize(width: real.width / zoom, height: real.height / zoom)
        // Блик на левом плече арки
        let gold = ManuscriptGold(palette: palette, sheen: CGPoint(x: 0, y: -0.4), span: CGSize(width: size.width, height: size.height * 0.95))
        var ctx = context
        ctx.scaleBy(x: zoom, y: zoom)

        // Синее поле вокруг проёма, по краю две золотые линии
        let arch = archPoints(size: size, isClosed: isClosed)
        let hole = opening(arch, size: size, isClosed: isClosed)
        var field = panel(size: size, inset: 0, isClosed: isClosed)
        field.addPath(hole)
        let around = FillStyle(eoFill: true)
        ctx.fill(field, with: .color(ManuscriptRenderer.c(palette.field)), style: around)
        ctx.stroke(panel(size: size, inset: 1, isClosed: isClosed), with: gold.shading, lineWidth: 1.6)
        var thin = ctx
        thin.opacity = 0.8
        thin.stroke(panel(size: size, inset: 4.6, isClosed: isClosed), with: gold.shading, lineWidth: 0.6)

        // Лоза в левом углу и её отражение в правом
        var vines = ctx
        vines.clip(to: field, style: around)
        drawVine(style: style, gold: gold, in: vines)
        vines.translateBy(x: size.width, y: 0)
        vines.scaleBy(x: -1, y: 1)
        drawVine(style: style, gold: gold, in: vines)

        // Золотая арка с жемчугом
        ctx.stroke(hole, with: .color(ManuscriptRenderer.c(palette.goldDark, 0.55)), lineWidth: 6.4)
        ctx.stroke(hole, with: gold.shading, lineWidth: 5)
        ReaderChapterArt.drawPearls(along: arch, spacing: 7, radius: 0.95, palette: palette, in: ctx)

        if !isClosed {
            // Черта, под которой начинается лист со стихом
            let sill = CGRect(x: 0, y: size.height - 2.2, width: size.width, height: 2.2)
            ctx.fill(Path(sill), with: gold.shading)
        }
    }

    /// Контур карточки, отодвинутый внутрь. У открытого окна нижнего края нет: там начинается лист
    private static func panel(size: CGSize, inset gap: CGFloat, isClosed: Bool) -> Path {
        let radius = corner - gap
        let right = size.width - gap
        let bottom = isClosed ? size.height - gap : size.height
        var path = Path()
        path.move(to: CGPoint(x: gap, y: isClosed ? bottom - radius : bottom))
        path.addLine(to: CGPoint(x: gap, y: corner))
        path.addArc(center: CGPoint(x: corner, y: corner), radius: radius, startAngle: .degrees(180), endAngle: .degrees(270), clockwise: false)
        path.addLine(to: CGPoint(x: size.width - corner, y: gap))
        path.addArc(center: CGPoint(x: size.width - corner, y: corner), radius: radius, startAngle: .degrees(270), endAngle: .degrees(360), clockwise: false)
        if isClosed {
            path.addLine(to: CGPoint(x: right, y: bottom - radius))
            path.addArc(center: CGPoint(x: right - radius, y: bottom - radius), radius: radius, startAngle: .degrees(0), endAngle: .degrees(90), clockwise: false)
            path.addLine(to: CGPoint(x: gap + radius, y: bottom))
            path.addArc(center: CGPoint(x: gap + radius, y: bottom - radius), radius: radius, startAngle: .degrees(90), endAngle: .degrees(180), clockwise: false)
            path.closeSubpath()
        } else {
            path.addLine(to: CGPoint(x: right, y: bottom))
        }
        return path
    }

    /// Арка слева направо: стенка, свод, стенка. По этой линии лежит жемчуг
    private static func archPoints(size: CGSize, isClosed: Bool) -> [CGPoint] {
        let base = isClosed ? size.height - inset - foot : size.height
        let middle = size.width / 2
        let reach = middle - inset
        let rise = min(reach, vaultHeight)
        var points = [CGPoint(x: inset, y: base)]
        // Свод растянут по ширине из полукруга радиусом 1
        for point in ReaderChapterArt.arc(center: .zero, radius: 1, from: .pi, to: .pi * 2, steps: 96) {
            points.append(CGPoint(x: middle + point.x * reach, y: inset + rise + point.y * rise))
        }
        points.append(CGPoint(x: size.width - inset, y: base))
        return points
    }

    /// Проём: арка и низ со скруглёнными углами. У открытого окна низа нет
    private static func opening(_ arch: [CGPoint], size: CGSize, isClosed: Bool) -> Path {
        var path = Path()
        path.addLines(arch)
        if isClosed {
            let bottom = size.height - inset - foot
            path.addArc(center: CGPoint(x: size.width - inset - foot, y: bottom), radius: foot, startAngle: .degrees(0), endAngle: .degrees(90), clockwise: false)
            path.addArc(center: CGPoint(x: inset + foot, y: bottom), radius: foot, startAngle: .degrees(90), endAngle: .degrees(180), clockwise: false)
            path.closeSubpath()
        }
        return path
    }

    /// Лист на побеге: откуда растёт и куда смотрит
    private struct Shoot {
        let x: CGFloat
        let y: CGFloat
        let angle: CGFloat
        let length: CGFloat
        let isAccent: Bool
    }

    /// Виток в углу карточки, от него один побег идёт вниз вдоль стенки, другой такой же вправо вдоль верха
    private static func drawVine(style: ReaderChapterStyle, gold: ManuscriptGold, in ctx: GraphicsContext) {
        let leaf = style.palette.leaf
        let accent = style.vineAccent(onDark: true)
        let shoots = [
            Shoot(x: 14, y: 150, angle: -1.05, length: 15, isAccent: false),
            Shoot(x: 18, y: 118, angle: -0.55, length: 17, isAccent: true),
            Shoot(x: 17, y: 128, angle: -1.9, length: 13, isAccent: false),
            Shoot(x: 22, y: 92, angle: -0.15, length: 17, isAccent: false)
        ]
        for isAlongTop in [false, true] {
            // Второй побег: тот же, перевёрнутый по диагонали угла
            func place(_ x: CGFloat, _ y: CGFloat) -> CGPoint {
                isAlongTop ? CGPoint(x: y, y: x) : CGPoint(x: x, y: y)
            }
            var stem = Path()
            stem.move(to: place(10, 196))
            stem.addCurve(to: place(20, 104), control1: place(13, 158), control2: place(14, 128))
            stem.addCurve(to: place(20, 53), control1: place(25, 86), control2: place(22, 76))
            ReaderChapterArt.drawStem(stem, width: 1.5, gold: gold, in: ctx)
            for shoot in shoots {
                let root = place(shoot.x, shoot.y)
                let angle: CGFloat = isAlongTop ? CGFloat.pi / 2 - shoot.angle : shoot.angle
                ReaderChapterArt.drawLeaf(root.x, root.y, angle: angle, length: shoot.length, width: shoot.length * 0.31,
                                          color: shoot.isAccent ? accent : leaf, gold: gold, in: ctx)
            }
        }
        let curl = ReaderChapterArt.Scroll(center: CGPoint(x: 47, y: 47), radius: 27, start: .pi * 0.98, direction: 1, turns: 1.5,
                                           inner: 0.33, rosette: 8.2, leafCount: 5, leafLength: 13.5, lineWidth: 1.6)
        ReaderChapterArt.drawScroll(curl, leaves: [leaf, accent, leaf], disc: style.palette.fieldAccent, gold: gold, in: ctx)
        ReaderChapterArt.drawLeaf(13, 13, angle: 0.785, length: 17, width: 5.2, color: leaf, gold: gold, in: ctx)
    }
}

// MARK: - Рама окна
/// Сравнивается по своим данным: пока размер карточки тот же, при прокрутке и смене стиха рама не перерисовывается
struct HomeWindowFrame: View, Equatable {
    let isClosed: Bool

    var body: some View {
        Canvas { context, size in
            HomeWindowArt.draw(isClosed: isClosed, size: size, in: context)
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

/// Форма карточки: углы те же, что у рамы, и растут вместе с ней
struct HomeWindowCardShape: InsettableShape {
    var gap: CGFloat = 0

    func path(in rect: CGRect) -> Path {
        let radius = HomeWindowArt.corner * HomeWindowArt.scale(for: rect.width) - gap
        return Path(roundedRect: rect.insetBy(dx: gap, dy: gap), cornerRadius: max(0, radius), style: .circular)
    }

    func inset(by amount: CGFloat) -> HomeWindowCardShape {
        HomeWindowCardShape(gap: gap + amount)
    }
}

// MARK: - Фото в окне
/// Кадр под рамой. `textTop` — где на карточке начинается стих: темнеет только под ним, верх кадра остаётся открытым
private struct HomeWindowPhoto: View {
    let choice: QuoteBackdropChoice?
    let isClosed: Bool
    var textTop: CGFloat? = nil

    var body: some View {
        GeometryReader { proxy in
            let inset = HomeWindowArt.photoInset * HomeWindowArt.scale(for: proxy.size.width)
            CinematicQuoteBackground(choice: choice, textTop: textTop.map { $0 - inset })
                .padding(EdgeInsets(top: inset, leading: inset, bottom: isClosed ? inset : 0, trailing: inset))
        }
        .allowsHitTesting(false)
    }
}

// MARK: - Карточка стиха
/// Окно с фотографией и стих. Сам стих, подпись и кнопки задаёт Главная
struct HomeVerseWindow<Content: View>: View {
    let choice: QuoteBackdropChoice?
    let style: VerseCardStyle
    private let content: Content

    init(choice: QuoteBackdropChoice?, style: VerseCardStyle, @ViewBuilder content: () -> Content) {
        self.choice = choice
        self.style = style
        self.content = content()
    }

    var body: some View {
        card
            // Еловые ветви на арке: только в новогодние дни (WinterSeason.swift)
            .overlay(alignment: .top) {
                WinterGarland()
            }
            // Тень рисует ровная подложка, а не само окно: так она не пересчитывается вместе с фото
            .background(
                HomeWindowCardShape()
                    .fill(SanctuaryPalette.surface)
                    .shadow(color: Paper.shadow, radius: 14, x: 0, y: 8)
            )
            .contentShape(Rectangle())
    }

    @ViewBuilder
    private var card: some View {
        switch style {
        case .full: closedWindow
        case .photoTop: openWindow
        }
    }

    /// Стих внизу окна, прямо на фото
    private var closedWindow: some View {
        HomeWindowLayout {
            content
                .anchorPreference(key: HomeWindowTextKey.self, value: .bounds) { $0 }
        }
        .backgroundPreferenceValue(HomeWindowTextKey.self) { anchor in
            GeometryReader { proxy in
                let textTop = anchor.map { proxy[$0].minY }
                ZStack {
                    HomeWindowPhoto(choice: choice, isClosed: true, textTop: textTop)
                    WinterWindowView(isClosed: true, textTop: textTop)
                }
            }
        }
        .overlay(HomeWindowFrame(isClosed: true).equatable())
        .environment(\.colorScheme, .dark)
    }

    /// Фото в арке, под золотой чертой стих на листе
    private var openWindow: some View {
        VStack(spacing: 0) {
            HomeWindowPhotoLayout {
                HomeWindowPhoto(choice: choice, isClosed: false)
                WinterWindowView(isClosed: false)
                HomeWindowFrame(isClosed: false).equatable()
            }
            content
                .frame(maxWidth: HomeWindowLayout.widestText)
                .padding(.horizontal, 24)
                .padding(.top, 20)
                .padding(.bottom, 8)
        }
        .frame(maxWidth: .infinity)
        .background(
            HomeWindowCardShape()
                .fill(LinearGradient(colors: [SanctuaryPalette.surfaceLit, SanctuaryPalette.surface], startPoint: .top, endPoint: .bottom))
                .overlay(HomeWindowCardShape().strokeBorder(SanctuaryPalette.border, lineWidth: 1))
        )
    }
}

/// Верхняя часть открытого окна: высота считается от ширины, на iPad она не растёт бесконечно
private struct HomeWindowPhotoLayout: Layout {
    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let width = HomeWindowLayout.usableWidth(proposal.width)
        return CGSize(width: width, height: min(width * 0.62, 300))
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        for subview in subviews {
            subview.place(at: bounds.origin, proposal: ProposedViewSize(bounds.size))
        }
    }
}

// MARK: - Раскладка закрытого окна
/// Стих с кнопками стоит внизу окна. Окно не ниже своих обычных пропорций, а длинный стих растягивает его:
/// над первой строкой всегда остаётся открытое фото.
struct HomeWindowLayout: Layout {
    /// Поля вокруг текста на карточке шириной 400
    private static let sideMargin: CGFloat = 26
    private static let bottomMargin: CGFloat = 20
    /// Шире этого строки стиха тяжело читать (iPad)
    static let widestText: CGFloat = 540

    static func usableWidth(_ proposed: CGFloat?) -> CGFloat {
        if let proposed, proposed.isFinite, proposed > 0 { return proposed }
        return 350
    }

    private func textWidth(for width: CGFloat) -> CGFloat {
        min(Self.widestText, max(0, width - Self.sideMargin * 2 * HomeWindowArt.scale(for: width)))
    }

    /// Обычная высота: у телефона окно чуть выше своей ширины, на iPad не занимает весь экран
    private func leastHeight(for width: CGFloat) -> CGFloat {
        width < 480 ? width * 1.215 : 480
    }

    /// Сколько фото остаётся открытым над длинным стихом
    private func openSky(for width: CGFloat) -> CGFloat {
        min(width * 0.42, 220)
    }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let width = Self.usableWidth(proposal.width)
        var text: CGFloat = 0
        for subview in subviews {
            text = max(text, subview.sizeThatFits(ProposedViewSize(width: textWidth(for: width), height: nil)).height)
        }
        let bottom = Self.bottomMargin * HomeWindowArt.scale(for: width)
        return CGSize(width: width, height: max(leastHeight(for: width), openSky(for: width) + text + bottom))
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let bottom = Self.bottomMargin * HomeWindowArt.scale(for: bounds.width)
        for subview in subviews {
            subview.place(
                at: CGPoint(x: bounds.midX, y: bounds.maxY - bottom),
                anchor: .bottom,
                proposal: ProposedViewSize(width: textWidth(for: bounds.width), height: nil)
            )
        }
    }
}

/// Где на карточке стоит стих: по его верхнему краю начинается затемнение фото
struct HomeWindowTextKey: PreferenceKey {
    static let defaultValue: Anchor<CGRect>? = nil

    static func reduce(value: inout Anchor<CGRect>?, nextValue: () -> Anchor<CGRect>?) {
        value = value ?? nextValue()
    }
}

// MARK: - Кегль стиха
enum HomeVerseType {
    /// Длинный стих набирается мельче, чтобы над ним осталось фото. До 120 знаков это примерно две трети всех стихов
    static func size(for text: String) -> CGFloat {
        switch text.count {
        case ...120: return 23
        case ...200: return 21
        default: return 19.5
        }
    }
}
