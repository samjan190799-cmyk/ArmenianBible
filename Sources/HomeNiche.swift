import SwiftUI

// MARK: - Ниши разделов
// Картинка раздела на Главной стоит в каменной нише: цветной фон, рисунок и золотой ободок, как у арок в «Рукописи».
// Всё описано на поле 108×112 и уменьшается до нужной ширины: в списке 67 pt, на плитке сколько позволит место.
// Краска ниши тёмная в обеих темах, поэтому рисунки везде берутся «ночные».

/// Что стоит в нише раздела
enum HomeNicheArt {
    /// Первый лист «Моего Матенадарана»: живая страница
    case manuscript(ManuscriptPage?)
    case narek
    case consolation
    /// Кадр показанного мультфильма
    case cartoon(HomeTileArt)
    case candles
    case prayerHours
    /// Дерево человека в его нынешнем виде
    case tree(PomegranateStage, isThirsty: Bool)
    case readingPlan
    case personalPath
    case quiz
    case puzzle
    case photoVerse
    case calendar
    case faithBasics
    case map
    case recap
    case premium

    /// Краска ниши вверху и внизу
    var pigment: (top: UInt32, bottom: UInt32) {
        switch self {
        case .manuscript, .readingPlan, .calendar, .recap: return (0x24488A, 0x15294F)
        case .narek, .puzzle, .faithBasics: return (0x2C5646, 0x173027)
        case .consolation, .photoVerse: return (0x5A3A5E, 0x301F35)
        case .candles, .quiz, .premium: return (0x7E2226, 0x3C1014)
        case .prayerHours: return (0x5E3E63, 0xE79A5B)
        case .personalPath: return (0x3A568C, 0xEDBB86)
        case .tree: return (0x24483A, 0x14281F)
        // Рисунок закрывает нишу целиком
        case .cartoon, .map: return (0x1E3F7C, 0x14284F)
        }
    }

    /// Рисунок с плитки (HomeTileArt.swift), увеличенный под нишу
    fileprivate var tile: HomeNicheTile? {
        switch self {
        case .narek: return HomeNicheTile(art: .narek, scale: 1.55, shift: CGPoint(x: 0, y: 3), skipsGlow: true)
        case .consolation: return HomeNicheTile(art: .consolation, scale: 1.42, shift: CGPoint(x: 0, y: 2), skipsGlow: true)
        case .candles: return HomeNicheTile(art: .candles, scale: 1.5, shift: CGPoint(x: 0, y: 1))
        case .readingPlan: return HomeNicheTile(art: .plan, scale: 1.45, shift: CGPoint(x: 0, y: 2), skipsGlow: true)
        case .quiz: return HomeNicheTile(art: .quiz, scale: 1.45, shift: CGPoint(x: 0, y: 1), skipsGlow: true)
        case .calendar: return HomeNicheTile(art: .calendar, scale: 1.45, shift: CGPoint(x: 1, y: 2), skipsGlow: true)
        case .premium: return HomeNicheTile(art: .premium, scale: 1.45, shift: CGPoint(x: 0, y: 2), skipsGlow: true)
        case .cartoon(let art): return HomeNicheTile(art: art, scale: HomeNicheTile.wholeNiche, shift: CGPoint(x: 0, y: 2))
        case .map: return HomeNicheTile(art: .map, scale: HomeNicheTile.wholeNiche, shift: CGPoint(x: 0, y: 2))
        default: return nil
        }
    }

    /// Рисунок, сделанный сразу для ниши
    fileprivate var scene: [HomeTileShape]? {
        switch self {
        case .prayerHours: return HomeNicheScenes.prayerHours
        case .personalPath: return HomeNicheScenes.personalPath
        case .puzzle: return HomeNicheScenes.puzzle
        case .photoVerse: return HomeNicheScenes.photoVerse
        case .faithBasics: return HomeNicheScenes.faithBasics
        case .recap: return HomeNicheScenes.recap
        default: return nil
        }
    }

    /// Живая картинка стоит между фоном и ободком, остальные рисуются вместе с ними
    fileprivate var isLive: Bool {
        switch self {
        case .manuscript, .tree: return true
        default: return false
        }
    }
}

/// Как рисунок плитки 68×68 стоит в нише
private struct HomeNicheTile {
    /// Рисунок во всю высоту ниши
    static let wholeNiche: CGFloat = 112.0 / 68.0

    let art: HomeTileArt
    let scale: CGFloat
    /// Сдвиг от середины ниши
    let shift: CGPoint
    /// Первая фигура рисунка бывает свечением во всю плитку: в нише у него был бы виден квадратный край
    var skipsGlow = false
}

// MARK: - Контур ниши
/// Полукруглый свод, прямые стенки, ровный низ
struct HomeNicheShape: Shape {
    /// Отступ контура от краёв
    let inset: CGFloat

    func path(in rect: CGRect) -> Path {
        HomeNichePainter.arch(in: rect, inset: inset)
    }
}

// MARK: - Рисование
enum HomeNichePainter {
    /// Поле, на котором описаны все рисунки
    static let field = CGSize(width: 108, height: 112)
    static let inset: CGFloat = 2.5

    static func arch(in rect: CGRect, inset: CGFloat) -> Path {
        let radius = rect.width / 2 - inset
        let center = CGPoint(x: rect.midX, y: rect.minY + inset + radius)
        let base = rect.maxY - inset
        var path = Path()
        path.move(to: CGPoint(x: center.x - radius, y: base))
        path.addLine(to: CGPoint(x: center.x - radius, y: center.y))
        path.addArc(center: center, radius: radius, startAngle: .degrees(180), endAngle: .degrees(360), clockwise: false)
        path.addLine(to: CGPoint(x: center.x + radius, y: base))
        path.closeSubpath()
        return path
    }

    /// Золото ободка: блик лежит на левом плече свода
    static func gold(size: CGSize) -> ManuscriptGold {
        ManuscriptGold(palette: .roslin, sheen: CGPoint(x: 0, y: -0.4), span: CGSize(width: size.width * 1.1, height: size.height * 1.2))
    }

    /// Краска ниши
    private static func drawGround(_ niche: Path, pigment: (top: UInt32, bottom: UInt32), height: CGFloat, in ctx: GraphicsContext) {
        let colors = [ManuscriptRenderer.c(pigment.top), ManuscriptRenderer.c(pigment.bottom)]
        ctx.fill(niche, with: .linearGradient(
            Gradient(colors: colors),
            startPoint: CGPoint(x: 0, y: 0),
            endPoint: CGPoint(x: 0, y: height)
        ))
    }

    /// Закрашивает нишу и возвращает полотно, обрезанное по ней: рисунок не выйдет за свод
    static func ground(pigment: (top: UInt32, bottom: UInt32), in ctx: GraphicsContext) -> GraphicsContext {
        let niche = arch(in: CGRect(origin: .zero, size: field), inset: inset)
        drawGround(niche, pigment: pigment, height: field.height, in: ctx)
        var inside = ctx
        inside.clip(to: niche)
        return inside
    }

    /// Краска ниши и рисунок в ней
    static func drawInside(_ art: HomeNicheArt, in ctx: GraphicsContext) {
        let inside = ground(pigment: art.pigment, in: ctx)
        if let tile = art.tile {
            drawTile(tile, in: inside)
        }
        if let scene = art.scene {
            for shape in scene {
                HomeArtTile.draw(shape, in: inside)
            }
        }
        if case .tree = art {
            // Свет за кроной и тёмная земля под корнями
            let glow = Path(ellipseIn: ManuscriptRenderer.circle(CGPoint(x: 54, y: 50), 40))
            inside.fill(glow, with: .color(ManuscriptRenderer.c(0xEDD17F, 0.13)))
            let soil = Path(ellipseIn: CGRect(x: -4, y: 95, width: 116, height: 24))
            inside.fill(soil, with: .color(ManuscriptRenderer.c(0x0C1712, 0.6)))
        }
    }

    private static func drawTile(_ tile: HomeNicheTile, in ctx: GraphicsContext) {
        let half = HomeTileArtParser.side / 2
        var scaled = ctx
        scaled.translateBy(x: field.width / 2 + tile.shift.x, y: field.height / 2 + tile.shift.y)
        scaled.scaleBy(x: tile.scale, y: tile.scale)
        scaled.translateBy(x: -half, y: -half)
        let shapes = HomeTileArtParser.shapes(for: tile.art, parchment: false)
        for shape in shapes.dropFirst(tile.skipsGlow ? 1 : 0) {
            HomeArtTile.draw(shape, in: scaled)
        }
        if tile.art == .calendar {
            // Сегодняшнее число на листе календаря: место то же, что на плитке 68×68
            let day = Text("\(Calendar.current.component(.day, from: Date()))")
                .font(PaperFont.font(size: 19, weight: .semibold))
                .foregroundColor(ManuscriptRenderer.c(0x2B241D))
            scaled.draw(day, at: CGPoint(x: half - 1, y: half + 8))
        }
    }

    /// Золотой ободок поверх рисунка
    static func drawRim(in ctx: GraphicsContext) {
        let niche = arch(in: CGRect(origin: .zero, size: field), inset: inset)
        let metal = gold(size: field)
        ctx.stroke(niche, with: .color(ManuscriptRenderer.c(metal.palette.goldDark, 0.55)), lineWidth: 3.4)
        ctx.stroke(niche, with: metal.shading, lineWidth: 2.2)
    }

    // MARK: Маленькая ниша под значок

    /// Золото значка на тёмной краске
    static let gilt = ManuscriptRenderer.c(0xF6E3B4)

    /// Ниша без рисунка: полоса «Сегодня» на Главной и темы в чате. `rim` — толщина ободка
    static func drawSmall(pigment: (top: UInt32, bottom: UInt32), size: CGSize, rim: CGFloat, in ctx: GraphicsContext) {
        let niche = arch(in: CGRect(origin: .zero, size: size), inset: rim)
        drawGround(niche, pigment: pigment, height: size.height, in: ctx)
        ctx.stroke(niche, with: gold(size: size).shading, lineWidth: rim)
    }
}

// MARK: - Ниша
struct HomeNiche: View {
    let art: HomeNicheArt
    let width: CGFloat

    private var scale: CGFloat { width / HomeNichePainter.field.width }

    var body: some View {
        let live = art.isLive
        ZStack {
            Canvas { context, _ in
                var ctx = context
                ctx.scaleBy(x: scale, y: scale)
                HomeNichePainter.drawInside(art, in: ctx)
                if !live {
                    HomeNichePainter.drawRim(in: ctx)
                }
            }
            if live {
                liveArt
                    .frame(width: width, height: HomeNichePainter.field.height * scale)
                    .clipShape(HomeNicheShape(inset: HomeNichePainter.inset * scale))
                Canvas { context, _ in
                    var ctx = context
                    ctx.scaleBy(x: scale, y: scale)
                    HomeNichePainter.drawRim(in: ctx)
                }
            }
        }
        .frame(width: width, height: HomeNichePainter.field.height * scale)
        .accessibilityHidden(true)
    }

    @ViewBuilder
    private var liveArt: some View {
        switch art {
        case .manuscript(let page):
            if let page {
                // Лист чуть наклонён и уходит за нижний край ниши, будто стоит на полке
                let sheet: CGFloat = 64 * scale / ManuscriptGeometry.size.width
                ManuscriptPageView(page: page, sheen: CGPoint(x: 0.25, y: -0.2))
                    .scaleEffect(sheet)
                    .frame(width: ManuscriptGeometry.size.width * sheet, height: ManuscriptGeometry.size.height * sheet)
                    .shadow(color: Color.black.opacity(0.35), radius: 3 * scale, x: scale, y: 2 * scale)
                    .rotationEffect(.degrees(-3))
                    .offset(x: 1.5 * scale, y: 23 * scale)
            }
        case .tree(let stage, let isThirsty):
            // Дерево стоит на 0,9 высоты своего квадрата: земля приходится на нижний край ниши
            PomegranateTreeView(stage: stage, style: .compact(height: 104 * scale), isThirsting: isThirsty)
                .environment(\.colorScheme, .dark)
                .offset(y: 3.4 * scale)
        default:
            EmptyView()
        }
    }
}
