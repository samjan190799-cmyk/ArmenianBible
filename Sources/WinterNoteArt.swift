import SwiftUI

// MARK: - Новогодняя записка: рисунки
// Валики свитка, лента с сургучной печатью и звёзды. Размеры в точках листа рукописи (лист 360 на 640),
// вместе с листом их растит экран записки (WinterNoteView.swift). Ветви с гранатами на верхнем валике рисует WinterArt.
enum WinterNoteArt {
    /// Валик над листом и такой же под ним. Ручки выступают за края листа
    static let roll = CGSize(width: 404, height: 30)
    /// Место для ленты с печатью. Середина рисунка там, где сходятся валики
    static let seal = CGSize(width: 130, height: 210)

    private static func c(_ hex: UInt32, _ alpha: Double = 1) -> Color {
        ManuscriptRenderer.c(hex, alpha)
    }

    // MARK: Валик

    static func drawRoll(in ctx: GraphicsContext) {
        let middle = CGPoint(x: roll.width / 2, y: roll.height / 2)

        // Ручки: тёмное дерево и золотой шарик на конце
        for side in [-1, 1] as [CGFloat] {
            let end = middle.x + side * (middle.x - 7)
            let start = middle.x + side * (middle.x - 24)
            let handle = CGRect(x: min(start, end), y: middle.y - 4, width: abs(end - start), height: 8)
            ctx.fill(Path(handle), with: .linearGradient(
                Gradient(colors: [c(0x8A5A34), c(0x5B3820), c(0x2F1B0E)]),
                startPoint: CGPoint(x: 0, y: handle.minY),
                endPoint: CGPoint(x: 0, y: handle.maxY)
            ))
            ctx.fill(Path(ellipseIn: ManuscriptRenderer.circle(CGPoint(x: end, y: middle.y), 6.5)), with: .radialGradient(
                Gradient(colors: [c(0xFFF3CB), c(0xDDAE50), c(0x7A5212)]),
                center: CGPoint(x: end - 2, y: middle.y - 2.4),
                startRadius: 0,
                endRadius: 8.5
            ))
        }

        // Намотанный пергамент: свет сверху, тень снизу
        let paper = CGRect(x: 20, y: 1, width: roll.width - 40, height: roll.height - 2)
        let shape = Path(roundedRect: paper, cornerRadius: 4)
        let light: [Gradient.Stop] = [
            .init(color: c(0xCDB486), location: 0),
            .init(color: c(0xF8EED6), location: 0.26),
            .init(color: c(0xEBDBB6), location: 0.55),
            .init(color: c(0xB99A64), location: 0.88),
            .init(color: c(0x8F7043), location: 1)
        ]
        ctx.fill(shape, with: .linearGradient(
            Gradient(stops: light),
            startPoint: CGPoint(x: 0, y: paper.minY),
            endPoint: CGPoint(x: 0, y: paper.maxY)
        ))
        // Край последнего витка
        var seam = Path()
        seam.move(to: CGPoint(x: paper.minX + 16, y: paper.minY + 19))
        seam.addLine(to: CGPoint(x: paper.maxX - 16, y: paper.minY + 19))
        ctx.stroke(seam, with: .color(c(0x7A5616, 0.35)), lineWidth: 0.7)
        ctx.stroke(shape, with: .color(c(0x5C4324, 0.7)), lineWidth: 0.7)

        // Золотые кольца у краёв
        for side in [-1, 1] as [CGFloat] {
            let x = middle.x + side * (paper.width / 2 - 9)
            let ring = CGRect(x: x - 2.2, y: paper.minY, width: 4.4, height: paper.height)
            ctx.fill(Path(ring), with: .linearGradient(
                Gradient(colors: [c(0x9A7024), c(0xF8E3A8), c(0xCB9A3E), c(0x6E4A12)]),
                startPoint: CGPoint(x: 0, y: ring.minY),
                endPoint: CGPoint(x: 0, y: ring.maxY)
            ))
        }
    }

    // MARK: Лента и печать

    static func drawSeal(in ctx: GraphicsContext) {
        let middle = CGPoint(x: seal.width / 2, y: seal.height / 2)
        drawRibbon(around: middle, in: ctx)

        // Сургуч растёкся неровно
        var wax = Path()
        for step in 0..<60 {
            let angle: CGFloat = CGFloat(step) / 60 * 2 * .pi
            let broad: CGFloat = 0.045 * sin(angle * 5 + 0.6)
            let fine: CGFloat = 0.03 * sin(angle * 9 + 2)
            let reach: CGFloat = 26 * (1 + broad + fine)
            let point = CGPoint(x: middle.x + cos(angle) * reach, y: middle.y + sin(angle) * reach)
            if step == 0 {
                wax.move(to: point)
            } else {
                wax.addLine(to: point)
            }
        }
        wax.closeSubpath()
        var shadow = ctx
        shadow.translateBy(x: 0, y: 2.5)
        shadow.fill(wax, with: .color(c(0x000000, 0.35)))
        ctx.fill(wax, with: .radialGradient(
            Gradient(colors: [c(0xDF5A48), c(0xB3271E), c(0x741310)]),
            center: CGPoint(x: middle.x - 8, y: middle.y - 9),
            startRadius: 0,
            endRadius: 38
        ))

        // Оттиск: кольцо и цветущий крест, вдавленные в сургуч
        let ring = Path(ellipseIn: ManuscriptRenderer.circle(middle, 18.5))
        let lower = Path(ellipseIn: ManuscriptRenderer.circle(CGPoint(x: middle.x, y: middle.y + 1), 18.5))
        ctx.stroke(lower, with: .color(c(0xF29A88, 0.45)), lineWidth: 0.9)
        ctx.stroke(ring, with: .color(c(0x5E0F0C, 0.75)), lineWidth: 1.5)
        let deep = ManuscriptRenderer.blossomCross(center: CGPoint(x: middle.x, y: middle.y + 0.9), size: 25)
        let cross = ManuscriptRenderer.blossomCross(center: middle, size: 25)
        ctx.fill(deep, with: .color(c(0x5E0F0C, 0.8)))
        ctx.fill(cross, with: .color(c(0xE9806E)))
    }

    /// Лента обхватывает оба валика, концы свисают из-под печати
    private static func drawRibbon(around middle: CGPoint, in ctx: GraphicsContext) {
        let silk = Gradient(colors: [c(0x7E1713), c(0xC9382B), c(0xD9584A), c(0xB52B21), c(0x7E1713)])
        for side in [-1, 1] as [CGFloat] {
            let tip = CGPoint(x: middle.x + side * 25, y: middle.y + 82 - side * 5)
            let bend = CGPoint(x: middle.x + side * 5, y: middle.y + 46)
            var tail = Path()
            tail.move(to: CGPoint(x: middle.x - 8, y: middle.y + 8))
            tail.addQuadCurve(to: CGPoint(x: tip.x - 9, y: tip.y), control: CGPoint(x: bend.x - 9, y: bend.y))
            // Конец ленты вырезан уголком
            tail.addLine(to: CGPoint(x: tip.x - side * 1.5, y: tip.y - 8))
            tail.addLine(to: CGPoint(x: tip.x + 8, y: tip.y - side * 2))
            tail.addQuadCurve(to: CGPoint(x: middle.x + 8, y: middle.y + 8), control: CGPoint(x: bend.x + 8, y: bend.y))
            tail.closeSubpath()
            ctx.fill(tail, with: .linearGradient(
                silk,
                startPoint: CGPoint(x: tip.x - 14, y: tip.y),
                endPoint: CGPoint(x: tip.x + 14, y: tip.y)
            ))
            ctx.stroke(tail, with: .color(c(0x4E0D0A, 0.6)), lineWidth: 0.6)
        }

        let band = CGRect(x: middle.x - 11, y: middle.y - roll.height, width: 22, height: roll.height * 2)
        ctx.fill(Path(band), with: .linearGradient(
            silk,
            startPoint: CGPoint(x: band.minX, y: 0),
            endPoint: CGPoint(x: band.maxX, y: 0)
        ))
        // Лента огибает круглые валики: у краёв и там, где они сходятся, на ней тень
        let folds: [Gradient.Stop] = [
            .init(color: c(0x2A0604, 0.60), location: 0),
            .init(color: c(0x2A0604, 0), location: 0.16),
            .init(color: c(0x2A0604, 0), location: 0.38),
            .init(color: c(0x2A0604, 0.55), location: 0.5),
            .init(color: c(0x2A0604, 0), location: 0.62),
            .init(color: c(0x2A0604, 0), location: 0.80),
            .init(color: c(0x2A0604, 0.65), location: 1)
        ]
        ctx.fill(Path(band), with: .linearGradient(
            Gradient(stops: folds),
            startPoint: CGPoint(x: 0, y: band.minY),
            endPoint: CGPoint(x: 0, y: band.maxY)
        ))
    }

    // MARK: Звёзды

    /// Небо над запиской: чем ниже, тем звёзд меньше
    static func drawStars(size: CGSize, in ctx: GraphicsContext) {
        for index in 0..<80 {
            let key = CGFloat(index) * 3.17 + 0.5
            let depth = WinterArt.noise(key + 1)
            let place = CGPoint(x: WinterArt.noise(key) * size.width, y: depth * depth * size.height * 0.8)
            let radius = 0.5 + 0.9 * WinterArt.noise(key + 2)
            let alpha = Double(0.20 + 0.55 * WinterArt.noise(key + 3))
            ctx.fill(Path(ellipseIn: ManuscriptRenderer.circle(place, radius)), with: .color(c(0xF7E7BC, alpha)))
        }
    }
}
