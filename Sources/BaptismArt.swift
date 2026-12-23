import SwiftUI

// MARK: - Мультфильм «Крещение Господне»: кисти
// Всё нарисовано кодом на Canvas, как «Ноев ковчег» и «Рождество Христово»: небо, вода, холмы, пальмы, люди, голубь берутся
// из NoahPainter и NativityPainter, здесь только то, чего там нет: пальмы, камыш, камень, лучи, круги на воде,
// фигуры с поднятой рукой, бородой, одеждой из верблюжьего волоса и золотым венцом вокруг головы Иисуса.
// Лиц у людей нет. Координаты — в единицах эскиза: поле 390×844, земля на высоте 464 (как у NoahPainter).

extension NativityPerson {
    /// Иисус: белое одеяние, светлое покрывало, золотая кайма
    static let jesus = NativityPerson(robe: NP.rgb(244, 238, 221), shade: NP.rgb(169, 157, 132), cover: NP.rgb(255, 250, 240), trim: NP.rgb(226, 187, 98))
    /// Иоанн Креститель: одежда из верблюжьего волоса, тёмные волосы, кожаный пояс
    static let john = NativityPerson(robe: NP.rgb(154, 114, 70), shade: NP.rgb(99, 70, 41), cover: NP.rgb(90, 61, 36), trim: NP.rgb(58, 37, 21))
    static let pilgrimViolet = NativityPerson(robe: NP.rgb(110, 76, 140), shade: NP.rgb(71, 48, 92), cover: NP.rgb(216, 200, 168), trim: NP.rgb(184, 152, 96))
    static let pilgrimTeal = NativityPerson(robe: NP.rgb(47, 127, 132), shade: NP.rgb(29, 81, 86), cover: NP.rgb(226, 214, 180), trim: NP.rgb(200, 168, 96))
    static let pilgrimRed = NativityPerson(robe: NP.rgb(168, 74, 58), shade: NP.rgb(110, 44, 34), cover: NP.rgb(208, 176, 136), trim: NP.rgb(184, 138, 88))
}

enum BaptismArm {
    /// wide — обе руки подняты над головой (молитва)
    case rest, up, front, both, wide
}

enum BaptismPainter {

    private static func pt(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: x, y: y) }

    /// Цвет из шестнадцатеричной записи: hex(0x34498A)
    static func hex(_ v: UInt32, _ a: Double = 1) -> Color {
        NP.rgb(Double((v >> 16) & 0xFF), Double((v >> 8) & 0xFF), Double(v & 0xFF), a)
    }

    // MARK: Берег

    /// Пальма: ствол и шесть листьев, листья чуть качаются
    static func palm(_ ctx: inout GraphicsContext, x: CGFloat, y: CGFloat, scale k: CGFloat, lean: CGFloat, ambient: Double) {
        let top = pt(x + lean, y - 74 * k)
        var trunk = Path()
        trunk.move(to: pt(x, y))
        trunk.addQuadCurve(to: top, control: pt(x + lean * 0.5, y - 38 * k))
        NoahPainter.stroke(&ctx, trunk, NP.rgb(94, 68, 48), 5.5 * k)

        let sway = CGFloat(sin(ambient * 0.9 + Double(x))) * 3 * k
        let angles: [Double] = [-170, -140, -110, -80, -50, -20]
        for degrees in angles {
            let a = degrees * Double.pi / 180
            let dx = CGFloat(cos(a)) * 34 * k
            let dy = CGFloat(sin(a)) * 30 * k
            var frond = Path()
            frond.move(to: top)
            frond.addQuadCurve(to: pt(top.x + dx * 1.7 + sway, top.y + dy * 0.25 + 22 * k), control: pt(top.x + dx, top.y + dy))
            NoahPainter.stroke(&ctx, frond, NP.rgb(47, 106, 58), 3.6 * k)
        }
    }

    /// Камыш у воды: стебли разной высоты, на каждом третьем рогоз
    static func reeds(_ ctx: inout GraphicsContext, x: CGFloat, y: CGFloat, count: Int, height h: CGFloat, seed: Int, ambient: Double) {
        for i in 0..<count {
            let xx = x + CGFloat(i) * 5 + nvNoise(seed * 31 + i) * 3
            let hh = h * (0.6 + nvNoise(seed * 31 + i + 100) * 0.6)
            let wind = CGFloat(sin(ambient * 1.1 + Double(i))) * 1.5
            let lean = (nvNoise(seed * 31 + i + 200) - 0.5) * 14 + wind
            var stem = Path()
            stem.move(to: pt(xx, y))
            stem.addQuadCurve(to: pt(xx + lean, y - hh), control: pt(xx + lean * 0.4, y - hh * 0.6))
            NoahPainter.stroke(&ctx, stem, i % 2 == 0 ? NP.rgb(134, 166, 76) : NP.rgb(111, 143, 63), 1.8)
            if i % 3 == 0 {
                NoahPainter.oval(&ctx, xx + lean - 1.7, y - hh - 9, 3.4, 10, NP.rgb(106, 74, 44))
            }
        }
    }

    /// Камень: широкий и пологий, на нём стоит Иоанн
    static func rock(_ ctx: inout GraphicsContext, x: CGFloat, y: CGFloat, width w: CGFloat, height h: CGFloat, top: Color, bottom: Color) {
        var path = Path()
        path.move(to: pt(x, y))
        path.addQuadCurve(to: pt(x + w * 0.3, y - h * 0.92), control: pt(x + w * 0.04, y - h * 0.7))
        path.addQuadCurve(to: pt(x + w * 0.86, y - h * 0.74), control: pt(x + w * 0.62, y - h * 1.04))
        path.addQuadCurve(to: pt(x + w * 0.98, y), control: pt(x + w, y - h * 0.4))
        path.closeSubpath()
        ctx.fill(path, with: NoahPainter.vertical(top, bottom, from: y - h, to: y))
    }

    // MARK: Свет и вода

    /// Луч света: треугольник от точки наверху до отрезка внизу
    static func ray(_ ctx: inout GraphicsContext, from apex: CGPoint, left: CGFloat, right: CGFloat, to y: CGFloat, color: Color, alpha: Double) {
        guard alpha > 0.001 else { return }
        let shape = NoahPainter.polygon([apex, pt(left, y), pt(right, y)])
        ctx.fill(shape, with: .color(color.opacity(alpha)))
    }

    /// Блики на воде: стоят на месте и мерцают
    static func sparkles(_ ctx: inout GraphicsContext, _ s: NoahStage, ambient: Double, count: Int, y0: CGFloat, y1: CGFloat, seed: Int, alpha: Double) {
        for i in 0..<count {
            let x = s.left + nvNoise(seed * 131 + i * 3) * (s.right - s.left)
            let y = y0 + nvNoise(seed * 131 + i * 3 + 1) * (y1 - y0)
            let r = 0.8 + nvNoise(seed * 131 + i * 3 + 2) * 1.6
            let twinkle = 0.5 + 0.5 * sin(ambient * 1.7 + Double(i) * 1.9)
            NoahPainter.dot(&ctx, x, y, r, Color.white.opacity(alpha * (0.25 + 0.75 * twinkle)))
        }
    }

    /// Круги на воде вокруг человека: три кольца расходятся и гаснут
    static func ripples(_ ctx: inout GraphicsContext, x: CGFloat, y: CGFloat, radius r: CGFloat, ambient: Double, alpha: Double = 0.4) {
        for i in 0..<3 {
            let phase = (ambient * 0.35 + Double(i) / 3).truncatingRemainder(dividingBy: 1)
            let k = CGFloat(phase)
            let rx = r * (0.75 + 0.9 * k)
            let ry = 3.5 + 6 * k
            let ring = Path(ellipseIn: CGRect(x: x - rx, y: y - ry, width: rx * 2, height: ry * 2))
            ctx.stroke(ring, with: .color(NP.rgb(242, 251, 255, alpha * (1 - phase))), lineWidth: 1.3)
        }
    }

    // MARK: Люди

    /// Человек из NativityPainter, а вокруг него: рука, борода, верблюжий волос с поясом и золотой венец над головой.
    /// nimbus рисуется до фигуры, поэтому голова и плечи закрывают его нижнюю часть
    static func figure(_ ctx: inout GraphicsContext, _ p: NativityPerson, at base: CGPoint, height H: CGFloat, facing: CGFloat = 1, arm: BaptismArm = .rest, beard: Color? = nil, camelHair: Bool = false, nimbus: Bool = false, walk: Double? = nil, lean: CGFloat = 0) {
        var g = ctx
        g.translateBy(x: base.x, y: base.y)
        g.scaleBy(x: facing, y: 1)
        g.rotate(by: .radians(Double(lean)))
        // при ходьбе вся фигура чуть подпрыгивает, как у NativityPainter.person; венец идёт вместе с головой
        if let w = walk {
            g.translateBy(x: 0, y: -CGFloat(abs(sin(w))) * H * 0.02)
        }

        if nimbus {
            let c = pt(-0.015 * H, -0.92 * H)
            NoahPainter.halo(&g, c.x, c.y, radius: 0.42 * H, color: NP.rgb(255, 227, 154), alpha: 0.55)
            NoahPainter.dot(&g, c.x, c.y, 0.205 * H, NP.rgb(243, 207, 120, 0.30))
            let ring = Path(ellipseIn: CGRect(x: c.x - 0.205 * H, y: c.y - 0.205 * H, width: 0.41 * H, height: 0.41 * H))
            g.stroke(ring, with: .color(NP.rgb(227, 176, 74, 0.95)), lineWidth: max(1.5, 0.024 * H))
        }

        NativityPainter.person(&ctx, p, at: base, height: H, facing: facing, walk: walk, lean: lean)

        if camelHair {
            // редкие тёмные штрихи по одежде и кожаный пояс
            for i in 0..<9 {
                let yy = -0.70 * H + CGFloat(i % 5) * 0.12 * H
                let xx = (-0.10 + (CGFloat(i) * 0.073).truncatingRemainder(dividingBy: 0.2)) * H
                NoahPainter.line(&g, pt(xx, yy), pt(xx + 0.03 * H, yy + 0.04 * H), p.shade.opacity(0.8), max(1, 0.014 * H))
            }
            NoahPainter.box(&g, -0.19 * H, -0.47 * H, 0.38 * H, 0.04 * H, p.trim, radius: 0.015 * H)
        }

        switch arm {
        case .rest:
            break
        case .up:
            NoahPainter.curve(&g, pt(0.06 * H, -0.68 * H), pt(0.24 * H, -0.66 * H), pt(0.30 * H, -0.90 * H), p.shade, 0.095 * H)
            NoahPainter.dot(&g, 0.31 * H, -0.93 * H, 0.04 * H, NP.skin)
        case .front:
            NoahPainter.curve(&g, pt(0.06 * H, -0.66 * H), pt(0.20 * H, -0.55 * H), pt(0.34 * H, -0.60 * H), p.shade, 0.095 * H)
            NoahPainter.dot(&g, 0.37 * H, -0.60 * H, 0.04 * H, NP.skin)
        case .both:
            // руки сложены перед собой
            NoahPainter.curve(&g, pt(0.06 * H, -0.66 * H), pt(0.16 * H, -0.58 * H), pt(0.22 * H, -0.62 * H), p.shade, 0.09 * H)
            NoahPainter.dot(&g, 0.24 * H, -0.62 * H, 0.04 * H, NP.skin)
        case .wide:
            NoahPainter.curve(&g, pt(0.05 * H, -0.70 * H), pt(0.22 * H, -0.78 * H), pt(0.26 * H, -1.04 * H), p.shade, 0.09 * H)
            NoahPainter.dot(&g, 0.27 * H, -1.07 * H, 0.04 * H, NP.skin)
            NoahPainter.curve(&g, pt(-0.05 * H, -0.70 * H), pt(-0.22 * H, -0.78 * H), pt(-0.24 * H, -1.04 * H), p.shade, 0.09 * H)
            NoahPainter.dot(&g, -0.25 * H, -1.07 * H, 0.04 * H, NP.skin)
        }

        if let color = beard {
            var shape = Path()
            shape.move(to: pt(-0.03 * H, -0.86 * H))
            shape.addQuadCurve(to: pt(0.075 * H, -0.87 * H), control: pt(0.03 * H, -0.68 * H))
            shape.addQuadCurve(to: pt(-0.03 * H, -0.86 * H), control: pt(0.02 * H, -0.83 * H))
            shape.closeSubpath()
            g.fill(shape, with: .color(color))
        }
    }
}
