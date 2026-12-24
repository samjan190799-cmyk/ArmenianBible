import SwiftUI

// MARK: - Рисунок хорана
/// В старых армянских Евангелиях перед текстом стоят хораны: под расписной аркой, между колоннами, записаны места
/// из Писания. Такой же хоран открывает «Избранное», под аркой в нём стих, который сохранил сам человек.
///
/// Арка та же, что у первой главы книги в чтении (ReaderChapterArt.drawOpening), здесь к ней пристроены колонны и подножие.
/// Рисунок описан на ширине 408 и уменьшается вместе с экраном. Высота любая: колонны тянутся за текстом.
enum FavoritesKhoranArt {
    static let width: CGFloat = 408
    /// Сколько рисунка по бокам занимают навершия арки: сама арка на столько уже
    static let overhang: CGFloat = 8.8
    /// Где кончается расписная плита и начинаются колонны
    static let slabBottom: CGFloat = 164
    /// Верх плиты: над ним только птицы, гранаты и крест
    static let slabTop: CGFloat = 46
    /// Сколько места внутри рисунка занимают колонна с просветом и подножие
    static let columnInset: CGFloat = 27
    static let footHeight: CGFloat = 13

    /// Две колонны и подножие. Плиту арки над ними рисует чтение: у неё высота постоянная
    static func drawStand(style: ReaderChapterStyle, size: CGSize, in context: GraphicsContext) {
        let zoom = size.width / width
        guard zoom > 0.2, size.height / zoom > slabBottom + 60 else { return }
        let height = size.height / zoom
        let palette = style.palette
        let gold = ManuscriptGold(palette: palette, sheen: CGPoint(x: 0.2, y: -0.1), span: CGSize(width: 411.6, height: height))
        var ctx = context
        ctx.scaleBy(x: zoom, y: zoom)

        drawFoot(bottom: height, palette: palette, gold: gold, in: ctx)
        drawColumn(bottom: height - footHeight, palette: palette, gold: gold, in: ctx)
        var mirror = ctx
        mirror.translateBy(x: width, y: 0)
        mirror.scaleBy(x: -1, y: 1)
        drawColumn(bottom: height - footHeight, palette: palette, gold: gold, in: mirror)
    }

    /// Левая колонна: капитель под плитой, ствол цвета арки с золотыми краями, база
    private static func drawColumn(bottom: CGFloat, palette: ManuscriptPalette, gold: ManuscriptGold, in ctx: GraphicsContext) {
        let middle = overhang + 10.5
        let shaftTop = slabBottom + 12
        let shaftBottom = bottom - 11
        let edge = ManuscriptRenderer.c(palette.goldDark, 0.7)

        let shaft = CGRect(x: middle - 4.2, y: shaftTop, width: 8.4, height: shaftBottom - shaftTop)
        ctx.fill(Path(shaft), with: .color(ManuscriptRenderer.c(palette.field)))
        for x in [shaft.minX, shaft.maxX] as [CGFloat] {
            var line = Path()
            line.move(to: CGPoint(x: x, y: shaftTop))
            line.addLine(to: CGPoint(x: x, y: shaftBottom))
            ctx.stroke(line, with: gold.shading, lineWidth: 1.3)
        }
        let axis = [CGPoint(x: middle, y: shaftTop + 5), CGPoint(x: middle, y: shaftBottom - 5)]
        ReaderChapterArt.drawPearls(along: axis, spacing: 8.5, radius: 0.85, palette: palette, in: ctx)

        // Капитель шире кверху, база шире книзу
        let capital = tapered(middle: middle, top: slabBottom, topHalf: 10.5, bottom: shaftTop, bottomHalf: 5.6)
        let base = tapered(middle: middle, top: shaftBottom, topHalf: 5.6, bottom: bottom, bottomHalf: 10.5)
        for part in [capital, base] {
            ctx.fill(part, with: gold.shading)
            ctx.stroke(part, with: .color(edge), lineWidth: 0.6)
        }
        for y in [shaftTop, shaftBottom] as [CGFloat] {
            let ring = CGRect(x: middle - 6.6, y: y - 1.3, width: 13.2, height: 2.6)
            ctx.fill(Path(ring), with: .color(ManuscriptRenderer.c(palette.fieldAccent)))
            ctx.stroke(Path(ring), with: gold.shading, lineWidth: 0.7)
        }
    }

    /// Половинка песочных часов: прямые верх и низ, вогнутые бока
    private static func tapered(middle: CGFloat, top: CGFloat, topHalf: CGFloat, bottom: CGFloat, bottomHalf: CGFloat) -> Path {
        let waist = min(topHalf, bottomHalf)
        let height = bottom - top
        // Бок изгибается у узкого конца
        let bendY = topHalf > bottomHalf ? top + height * 0.35 : bottom - height * 0.35
        var path = Path()
        path.move(to: CGPoint(x: middle - topHalf, y: top))
        path.addLine(to: CGPoint(x: middle + topHalf, y: top))
        path.addQuadCurve(to: CGPoint(x: middle + bottomHalf, y: bottom), control: CGPoint(x: middle + waist, y: bendY))
        path.addLine(to: CGPoint(x: middle - bottomHalf, y: bottom))
        path.addQuadCurve(to: CGPoint(x: middle - topHalf, y: top), control: CGPoint(x: middle - waist, y: bendY))
        path.closeSubpath()
        return path
    }

    /// Подножие во всю ширину: золотая ступень с жемчугом
    private static func drawFoot(bottom: CGFloat, palette: ManuscriptPalette, gold: ManuscriptGold, in ctx: GraphicsContext) {
        let left = overhang
        let span = width - overhang * 2
        let step = CGRect(x: left, y: bottom - footHeight, width: span, height: footHeight - 0.5)
        ctx.fill(Path(step), with: gold.shading)
        ctx.stroke(Path(step), with: .color(ManuscriptRenderer.c(palette.goldDark, 0.8)), lineWidth: 0.6)
        let field = step.insetBy(dx: 4.6, dy: 3.4)
        ctx.fill(Path(field), with: .color(ManuscriptRenderer.c(palette.field)))
        let axis = [CGPoint(x: field.minX, y: field.midY), CGPoint(x: field.maxX, y: field.midY)]
        ReaderChapterArt.drawPearls(along: axis, spacing: 7, radius: 0.9, palette: palette, in: ctx)
    }
}
