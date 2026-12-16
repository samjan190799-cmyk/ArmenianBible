import SwiftUI

// MARK: - Мультфильм «Ноев ковчег»: кисти
// Всё нарисовано кодом на Canvas. Лиц у людей нет, как в «Рождестве Христовом».
// Координаты — в единицах эскиза: поле 390×844, земля на высоте 464. Люди, осёл, овцы и огонь берутся из NativityPainter.

/// Видимая часть кадра в единицах эскиза: на широком экране фон тянется дальше поля 390
struct NoahStage {
    static let ground: CGFloat = 464
    /// Насколько сцена поднята над линией земли, чтобы длинный стих не накрывал фигуры
    static let lift: CGFloat = 20

    let left: CGFloat
    let right: CGFloat
    let top: CGFloat
    let bottom: CGFloat

    init(_ stage: NativityStage) {
        let u = stage.u
        left = 195 - stage.w / 2 / u - 2
        right = 195 + stage.w / 2 / u + 2
        top = NoahStage.ground + NoahStage.lift - stage.ground / u - 2
        bottom = NoahStage.ground + NoahStage.lift + (stage.h - stage.ground) / u + 2
    }
}

extension NativityPerson {
    static let noah = NativityPerson(robe: NP.rgb(142, 92, 62), shade: NP.rgb(88, 56, 40), cover: NP.rgb(230, 224, 210), trim: NP.rgb(216, 176, 112))
    static let noahWithStaff = NativityPerson(robe: NP.rgb(142, 92, 62), shade: NP.rgb(88, 56, 40), cover: NP.rgb(230, 224, 210), trim: NP.rgb(216, 176, 112), staff: true)
    static let noahWife = NativityPerson(robe: NP.rgb(140, 76, 98), shade: NP.rgb(86, 48, 62), cover: NP.rgb(217, 185, 154), trim: NP.rgb(201, 154, 98))
    static let noahSonGreen = NativityPerson(robe: NP.rgb(92, 112, 78), shade: NP.rgb(56, 70, 50), cover: NP.rgb(206, 186, 142), trim: NP.rgb(170, 140, 84))
    static let noahSonBlue = NativityPerson(robe: NP.rgb(63, 110, 138), shade: NP.rgb(38, 71, 92), cover: NP.rgb(217, 201, 162), trim: NP.rgb(184, 152, 96))
    static let noahSonBrown = NativityPerson(robe: NP.rgb(156, 102, 54), shade: NP.rgb(98, 62, 36), cover: NP.rgb(200, 170, 128), trim: NP.rgb(180, 136, 88))
}

enum NoahArm {
    case rest, up, front
}

enum NoahDoor {
    case absent, closed, open
}

enum NoahPainter {

    // MARK: Простые фигуры

    static func pt(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: x, y: y) }

    static func vertical(_ top: Color, _ bottom: Color, from y0: CGFloat, to y1: CGFloat) -> GraphicsContext.Shading {
        .linearGradient(Gradient(colors: [top, bottom]), startPoint: CGPoint(x: 0, y: y0), endPoint: CGPoint(x: 0, y: y1))
    }

    static func oval(_ ctx: inout GraphicsContext, _ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat, _ color: Color) {
        ctx.fill(Path(ellipseIn: CGRect(x: x, y: y, width: w, height: h)), with: .color(color))
    }

    static func dot(_ ctx: inout GraphicsContext, _ cx: CGFloat, _ cy: CGFloat, _ r: CGFloat, _ color: Color) {
        ctx.fill(Path(ellipseIn: CGRect(x: cx - r, y: cy - r, width: r * 2, height: r * 2)), with: .color(color))
    }

    static func box(_ ctx: inout GraphicsContext, _ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat, _ color: Color, radius: CGFloat = 0) {
        let rect = CGRect(x: x, y: y, width: w, height: h)
        ctx.fill(Path(roundedRect: rect, cornerRadius: radius), with: .color(color))
    }

    static func stroke(_ ctx: inout GraphicsContext, _ path: Path, _ color: Color, _ width: CGFloat) {
        ctx.stroke(path, with: .color(color), style: StrokeStyle(lineWidth: width, lineCap: .round, lineJoin: .round))
    }

    static func line(_ ctx: inout GraphicsContext, _ from: CGPoint, _ to: CGPoint, _ color: Color, _ width: CGFloat) {
        var path = Path()
        path.move(to: from)
        path.addLine(to: to)
        stroke(&ctx, path, color, width)
    }

    static func curve(_ ctx: inout GraphicsContext, _ from: CGPoint, _ control: CGPoint, _ to: CGPoint, _ color: Color, _ width: CGFloat) {
        var path = Path()
        path.move(to: from)
        path.addQuadCurve(to: to, control: control)
        stroke(&ctx, path, color, width)
    }

    static func polygon(_ points: [CGPoint]) -> Path {
        var path = Path()
        guard let first = points.first else { return path }
        path.move(to: first)
        for point in points.dropFirst() {
            path.addLine(to: point)
        }
        path.closeSubpath()
        return path
    }

    // MARK: Небо и свет

    static func sky(_ ctx: inout GraphicsContext, _ s: NoahStage, _ top: Color, _ middle: Color, _ horizon: Color) {
        let gradient = Gradient(stops: [
            Gradient.Stop(color: top, location: 0),
            Gradient.Stop(color: middle, location: 0.34),
            Gradient.Stop(color: horizon, location: 0.56)
        ])
        let rect = CGRect(x: s.left, y: s.top, width: s.right - s.left, height: s.bottom - s.top)
        ctx.fill(Path(rect), with: .linearGradient(gradient, startPoint: CGPoint(x: 0, y: s.top), endPoint: CGPoint(x: 0, y: s.bottom)))
    }

    static func stars(_ ctx: inout GraphicsContext, _ s: NoahStage, ambient: Double, count: Int, depth: CGFloat, seed: Int) {
        for i in 0..<count {
            let x = s.left + nvNoise(seed * 997 + i * 4) * (s.right - s.left)
            let y = s.top + nvNoise(seed * 997 + i * 4 + 1) * depth
            let r = 0.6 + nvNoise(seed * 997 + i * 4 + 2) * 1.2
            let phase = Double(nvNoise(seed * 997 + i * 4 + 3)) * 6.2832
            let twinkle = 0.5 + 0.5 * sin(ambient * 1.3 + phase)
            dot(&ctx, x, y, r, Color.white.opacity(0.30 + 0.65 * twinkle))
        }
    }

    /// Мягкое сияние обычным наложением: на светлом небе не выбеливает кадр
    static func halo(_ ctx: inout GraphicsContext, _ cx: CGFloat, _ cy: CGFloat, radius r: CGFloat, color: Color, alpha: Double) {
        guard alpha > 0.001 else { return }
        let gradient = Gradient(stops: [
            Gradient.Stop(color: color.opacity(alpha), location: 0),
            Gradient.Stop(color: color.opacity(alpha * 0.35), location: 0.45),
            Gradient.Stop(color: color.opacity(0), location: 1)
        ])
        let rect = CGRect(x: cx - r, y: cy - r, width: r * 2, height: r * 2)
        ctx.fill(Path(ellipseIn: rect), with: .radialGradient(gradient, center: CGPoint(x: cx, y: cy), startRadius: 0, endRadius: r))
    }

    static func cloud(_ ctx: inout GraphicsContext, _ x: CGFloat, _ y: CGFloat, scale k: CGFloat, color: Color, alpha: Double) {
        let parts: [(CGFloat, CGFloat, CGFloat)] = [(-34, 6, 22), (-12, -6, 28), (16, -2, 24), (38, 8, 18), (4, 10, 26), (-22, 12, 20)]
        var path = Path()
        for part in parts {
            let r = part.2 * k
            path.addEllipse(in: CGRect(x: x + part.0 * k - r, y: y + part.1 * k - r, width: r * 2, height: r * 2))
        }
        ctx.fill(path, with: .color(color.opacity(alpha)))
    }

    // MARK: Земля и вода

    static func hills(_ ctx: inout GraphicsContext, _ s: NoahStage, base: CGFloat, amplitude: CGFloat, wave: CGFloat, phase: CGFloat, top: Color, bottom: Color) {
        var path = Path()
        path.move(to: CGPoint(x: s.left, y: s.bottom))
        var x = s.left
        while x <= s.right + 8 {
            let a = x / wave
            let first = sin(a + phase)
            let second = sin(a * 2.3 + phase * 1.7)
            let y = base + amplitude * (first + 0.45 * second)
            path.addLine(to: CGPoint(x: x, y: y))
            x += 8
        }
        path.addLine(to: CGPoint(x: s.right + 8, y: s.bottom))
        path.closeSubpath()
        ctx.fill(path, with: vertical(top, bottom, from: base - amplitude * 1.5, to: s.bottom))
    }

    /// Волны от уровня y до низа кадра. shift двигает гребни
    static func water(_ ctx: inout GraphicsContext, _ s: NoahStage, y: CGFloat, amp: CGFloat, wave: CGFloat, shift: Double, top: Color, bottom: Color, foam: Double = 0, alpha: Double = 1) {
        var offset = CGFloat(shift).truncatingRemainder(dividingBy: wave)
        if offset < 0 { offset += wave }
        var x = s.left - wave + offset
        var crest = Path()
        crest.move(to: CGPoint(x: x, y: y))
        while x < s.right {
            crest.addQuadCurve(to: CGPoint(x: x + wave / 2, y: y), control: CGPoint(x: x + wave / 4, y: y - amp))
            crest.addQuadCurve(to: CGPoint(x: x + wave, y: y), control: CGPoint(x: x + wave * 0.75, y: y + amp))
            x += wave
        }
        var body = crest
        body.addLine(to: CGPoint(x: x, y: s.bottom))
        body.addLine(to: CGPoint(x: s.left - wave, y: s.bottom))
        body.closeSubpath()
        var g = ctx
        g.opacity *= alpha
        g.fill(body, with: vertical(top, bottom, from: y, to: s.bottom))
        if foam > 0 {
            g.stroke(crest, with: .color(NP.rgb(234, 246, 255, foam)), lineWidth: 1.4)
        }
    }

    static func rain(_ ctx: inout GraphicsContext, _ s: NoahStage, ambient: Double, count: Int, color: Color, alpha: Double, speed: Double, seed: Int) {
        let top = s.top - 40
        let height = NoahStage.ground + 100 - top
        let width = s.right - s.left + 80
        var path = Path()
        for i in 0..<count {
            let x = s.left + nvNoise(seed * 101 + i * 3) * width
            let phase = Double(nvNoise(seed * 101 + i * 3 + 1))
            let k = (ambient * speed + phase).truncatingRemainder(dividingBy: 1)
            let y = top + CGFloat(k) * height
            let length = 12 + nvNoise(seed * 101 + i * 3 + 2) * 18
            path.move(to: CGPoint(x: x, y: y))
            path.addLine(to: CGPoint(x: x - length * 0.34, y: y + length))
        }
        ctx.stroke(path, with: .color(color.opacity(alpha)), lineWidth: 1.1)
    }

    /// Арарат, вид из Армении: слева Малый (острый конус), справа Большой (широкая снежная вершина).
    /// shelf — ровная площадка на седловине, на ней стоит ковчег
    static func ararat(_ ctx: inout GraphicsContext, _ s: NoahStage, base: CGFloat, scale k: CGFloat, center cx: CGFloat, rockTop: Color, rockBottom: Color, shelf: Bool = false) {
        func p(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: cx + (x - 195) * k, y: base - y * k) }
        let foot = p(0, -20).y
        var body = Path()
        body.move(to: CGPoint(x: min(s.left, p(-60, 0).x), y: foot))
        body.addLine(to: p(-60, -20))
        body.addLine(to: p(8, 46))
        body.addQuadCurve(to: p(96, 166), control: p(60, 96))
        body.addQuadCurve(to: p(112, 164), control: p(104, 172))
        if shelf {
            body.addQuadCurve(to: p(138, 112), control: p(122, 128))
            body.addLine(to: p(220, 112))
        } else {
            body.addQuadCurve(to: p(166, 102), control: p(140, 112))
        }
        body.addQuadCurve(to: p(248, 224), control: p(232, 160))
        body.addQuadCurve(to: p(278, 234), control: p(262, 238))
        body.addQuadCurve(to: p(306, 224), control: p(294, 240))
        body.addQuadCurve(to: p(396, 84), control: p(344, 140))
        body.addLine(to: p(450, 24))
        body.addLine(to: CGPoint(x: max(s.right, p(450, 0).x), y: foot))
        body.closeSubpath()
        ctx.fill(body, with: vertical(rockTop, rockBottom, from: p(0, 240).y, to: foot))

        var cap = Path()
        cap.move(to: p(215, 160))
        cap.addQuadCurve(to: p(248, 224), control: p(233, 192))
        cap.addQuadCurve(to: p(278, 234), control: p(262, 238))
        cap.addQuadCurve(to: p(306, 224), control: p(294, 240))
        cap.addQuadCurve(to: p(342, 160), control: p(322, 190))
        let capEdge: [CGPoint] = [p(322, 172), p(310, 150), p(292, 184), p(276, 158), p(260, 190), p(244, 156), p(234, 178)]
        for point in capEdge {
            cap.addLine(to: point)
        }
        cap.closeSubpath()
        ctx.fill(cap, with: .color(NP.rgb(246, 244, 255, 0.95)))

        var tip = Path()
        tip.move(to: p(80, 135))
        tip.addQuadCurve(to: p(96, 166), control: p(90, 152))
        tip.addQuadCurve(to: p(112, 164), control: p(104, 172))
        let tipEdge: [CGPoint] = [p(126, 138), p(112, 148), p(103, 134), p(94, 150)]
        for point in tipEdge {
            tip.addLine(to: point)
        }
        tip.closeSubpath()
        ctx.fill(tip, with: .color(NP.rgb(246, 244, 255, 0.9)))
    }

    /// Радуга: семь дуг, progress от 0 до 1 протягивает их слева направо
    static func rainbow(_ ctx: inout GraphicsContext, center: CGPoint, radius: CGFloat, band: CGFloat, progress: Double, alpha: Double) {
        guard progress > 0.001 else { return }
        let colors: [Color] = [
            NP.rgb(232, 87, 74), NP.rgb(243, 154, 61), NP.rgb(246, 209, 82), NP.rgb(108, 195, 106),
            NP.rgb(74, 168, 224), NP.rgb(90, 111, 214), NP.rgb(154, 99, 200)
        ]
        let end = Angle.degrees(180 + 180 * progress)
        for (index, color) in colors.enumerated() {
            var arc = Path()
            arc.addArc(center: center, radius: radius - CGFloat(index) * band, startAngle: .degrees(180), endAngle: end, clockwise: false)
            ctx.stroke(arc, with: .color(color.opacity(alpha)), lineWidth: band + 0.6)
        }
    }

    // MARK: Ковчег

    /// x, y — середина днища. built меньше 1: справа видны только рёбра каркаса
    static func ark(_ ctx: inout GraphicsContext, x: CGFloat, y: CGFloat, width w: CGFloat, height h: CGFloat, door: NoahDoor, lit: Bool, built: CGFloat = 1, tilt: Double = 0) {
        var g = ctx
        g.translateBy(x: x, y: y)
        g.rotate(by: .degrees(tilt))

        let x0 = -w / 2
        let x1 = w / 2
        let cut = x0 + w * built

        var solid = g
        if built < 1 {
            solid.clip(to: Path(CGRect(x: x0 - 5, y: -h * 3, width: cut - x0 + 5, height: h * 4)))
        }

        var hull = Path()
        hull.move(to: pt(x0, -h))
        hull.addQuadCurve(to: pt(x0 + w * 0.17, 0), control: pt(x0 + w * 0.02, -h * 0.18))
        hull.addLine(to: pt(x1 - w * 0.17, 0))
        hull.addQuadCurve(to: pt(x1, -h), control: pt(x1 - w * 0.02, -h * 0.18))
        hull.addQuadCurve(to: pt(x0, -h), control: pt(0, -h * 0.82))
        hull.closeSubpath()
        solid.fill(hull, with: vertical(NP.rgb(168, 113, 63), NP.rgb(93, 58, 34), from: -h, to: 0))

        // доски обшивки
        let seam = max(1, h * 0.022)
        for i in 1..<5 {
            let step = CGFloat(i)
            let yy = -h + step * h / 5
            let inset = w * 0.03 + step * w * 0.012
            curve(&solid, pt(x0 + inset, yy), pt(0, yy + h * 0.15), pt(x1 - inset, yy), NP.rgb(74, 45, 26, 0.65), seam)
        }
        curve(&solid, pt(x0, -h), pt(0, -h * 0.82), pt(x1, -h), NP.rgb(212, 154, 88), max(2, h * 0.06))

        // надстройка, крыша и окна
        let cabin = w * 0.58
        let cabinHeight = h * 0.52
        let deck = -h * 0.88
        let wall = CGRect(x: -cabin / 2, y: deck - cabinHeight, width: cabin, height: cabinHeight)
        solid.fill(Path(roundedRect: wall, cornerRadius: 2), with: vertical(NP.rgb(191, 138, 82), NP.rgb(140, 92, 52), from: wall.minY, to: wall.maxY))
        let eave = deck - cabinHeight
        let ridge = eave - h * 0.42
        let roof = polygon([pt(-cabin / 2 - w * 0.05, eave), pt(0, ridge), pt(cabin / 2 + w * 0.05, eave)])
        solid.fill(roof, with: vertical(NP.rgb(138, 82, 48), NP.rgb(90, 51, 29), from: ridge, to: eave))
        let glass = lit ? NP.rgb(255, 210, 122) : NP.rgb(58, 36, 22)
        for i in 0..<5 {
            let wx = -cabin / 2 + cabin * (0.10 + CGFloat(i) * 0.185)
            box(&solid, wx, deck - cabinHeight * 0.72, cabin * 0.075, cabinHeight * 0.34, glass, radius: cabin * 0.03)
        }

        if built < 1 {
            let rib = NP.rgb(192, 138, 82)
            var rx = cut + w * 0.03
            while rx < x1 - w * 0.03 {
                curve(&g, pt(rx, -h * 0.95), pt(rx - w * 0.01, -h * 0.3), pt(rx - w * 0.045, 0), rib, max(2, h * 0.055))
                rx += w * 0.075
            }
            line(&g, pt(cut, -h * 0.88), pt(x1 - w * 0.01, -h * 0.96), rib, max(2, h * 0.05))
            line(&g, pt(cut, 0), pt(x1 - w * 0.17, 0), NP.rgb(140, 92, 52), max(2, h * 0.07))
        }

        guard door != .absent else { return }
        let dw = w * 0.14
        let dh = h * 0.62
        let dx = w * 0.07
        let dy = -h * 0.74
        if door == .open {
            box(&g, dx, dy, dw, dh, NP.rgb(255, 207, 120), radius: 3)
            halo(&g, dx + dw / 2, dy + dh / 2, radius: dw * 1.8, color: NP.rgb(255, 216, 144), alpha: 0.8)
        } else {
            box(&g, dx, dy, dw, dh, NP.rgb(107, 66, 38), radius: 3)
            let brace = NP.rgb(63, 38, 22, 0.8)
            line(&g, pt(dx, dy), pt(dx + dw, dy + dh), brace, 2)
            line(&g, pt(dx + dw, dy), pt(dx, dy + dh), brace, 2)
        }
    }

    // MARK: Люди

    /// Фигура из NativityPainter, а поверх — борода Ноя и поднятая или вытянутая рука
    static func figure(_ ctx: inout GraphicsContext, _ p: NativityPerson, at base: CGPoint, height H: CGFloat, facing: CGFloat = 1, arm: NoahArm = .rest, beard: Bool = false, walk: Double? = nil) {
        NativityPainter.person(&ctx, p, at: base, height: H, facing: facing, walk: walk)

        var g = ctx
        g.translateBy(x: base.x, y: base.y)
        g.scaleBy(x: facing, y: 1)
        if let w = walk {
            g.translateBy(x: 0, y: -CGFloat(abs(sin(w))) * H * 0.02)
        }

        switch arm {
        case .rest:
            break
        case .up:
            curve(&g, pt(0.06 * H, -0.68 * H), pt(0.24 * H, -0.66 * H), pt(0.30 * H, -0.90 * H), p.shade, 0.095 * H)
            dot(&g, 0.31 * H, -0.93 * H, 0.04 * H, NP.skin)
        case .front:
            curve(&g, pt(0.06 * H, -0.66 * H), pt(0.20 * H, -0.55 * H), pt(0.34 * H, -0.60 * H), p.shade, 0.095 * H)
            dot(&g, 0.37 * H, -0.60 * H, 0.04 * H, NP.skin)
        }

        if beard {
            var shape = Path()
            shape.move(to: pt(-0.03 * H, -0.86 * H))
            shape.addQuadCurve(to: pt(0.075 * H, -0.87 * H), control: pt(0.03 * H, -0.70 * H))
            shape.addQuadCurve(to: pt(-0.03 * H, -0.86 * H), control: pt(0.02 * H, -0.83 * H))
            shape.closeSubpath()
            g.fill(shape, with: .color(NP.rgb(236, 234, 228)))
        }
    }

    // MARK: Звери

    /// Четыре ноги вокруг туловища: сначала дальняя пара, потом body, потом ближняя.
    /// stance — углы ног стоя (градусы); при walk ноги качаются
    private static func legged(_ ctx: inout GraphicsContext, length L: CGFloat, hip: CGFloat, thickness: CGFloat, xs: [CGFloat], stance: [Double], walk: Double?, far: Color, near: Color, body: (inout GraphicsContext) -> Void) {
        let phases: [Double] = [0, Double.pi, Double.pi, 0]
        for index in 0..<4 {
            if index == 2 { body(&ctx) }
            var leg = ctx
            leg.translateBy(x: xs[index] * L, y: -hip * L)
            let angle: Double
            if let w = walk {
                angle = sin(w + phases[index]) * 18
            } else {
                angle = stance[index]
            }
            leg.rotate(by: .degrees(angle))
            let width = thickness * L
            let shape = CGRect(x: -width / 2, y: 0, width: width, height: hip * L)
            leg.fill(Path(roundedRect: shape, cornerRadius: width * 0.4), with: .color(index < 2 ? far : near))
        }
    }

    static func giraffe(_ ctx: inout GraphicsContext, at base: CGPoint, length L: CGFloat, fur: Color, walk: Double?) {
        let spot = NP.rgb(140, 90, 46)
        var g = ctx
        g.translateBy(x: base.x, y: base.y)
        legged(&g, length: L, hip: 0.62, thickness: 0.065, xs: [-0.26, 0.22, -0.14, 0.32], stance: [8, -8, -6, 7], walk: walk, far: NP.rgb(180, 129, 60), near: fur) { c in
            curve(&c, pt(-0.36 * L, -0.82 * L), pt(-0.46 * L, -0.70 * L), pt(-0.44 * L, -0.50 * L), spot, 0.03 * L)
            oval(&c, -0.38 * L, -0.92 * L, 0.76 * L, 0.38 * L, fur)
        }
        let neck = polygon([pt(0.14 * L, -0.86 * L), pt(0.40 * L, -1.52 * L), pt(0.52 * L, -1.48 * L), pt(0.36 * L, -0.72 * L)])
        g.fill(neck, with: .color(fur))
        var head = g
        head.translateBy(x: 0.48 * L, y: -1.54 * L)
        head.rotate(by: .degrees(18))
        oval(&head, -0.09 * L, -0.07 * L, 0.26 * L, 0.13 * L, fur)
        oval(&head, 0.09 * L, -0.045 * L, 0.09 * L, 0.09 * L, NP.rgb(240, 204, 140))
        box(&head, -0.045 * L, -0.15 * L, 0.025 * L, 0.10 * L, spot, radius: 0.01 * L)
        box(&head, 0.01 * L, -0.15 * L, 0.025 * L, 0.10 * L, spot, radius: 0.01 * L)
        let spots: [(CGFloat, CGFloat, CGFloat)] = [
            (-0.22, -0.78, 0.065), (-0.04, -0.70, 0.055), (0.10, -0.82, 0.06), (-0.12, -0.86, 0.045),
            (0.24, -0.72, 0.05), (0.28, -0.98, 0.04), (0.34, -1.16, 0.035), (0.40, -1.33, 0.03)
        ]
        for item in spots {
            dot(&g, item.0 * L, item.1 * L, item.2 * L, spot.opacity(0.9))
        }
    }

    static func elephant(_ ctx: inout GraphicsContext, at base: CGPoint, length L: CGFloat, skin: Color, dark: Color, walk: Double?) {
        var g = ctx
        g.translateBy(x: base.x, y: base.y)
        legged(&g, length: L, hip: 0.38, thickness: 0.17, xs: [-0.30, 0.20, -0.16, 0.32], stance: [6, -6, -4, 5], walk: walk, far: dark, near: skin) { c in
            curve(&c, pt(-0.46 * L, -0.62 * L), pt(-0.60 * L, -0.50 * L), pt(-0.56 * L, -0.30 * L), dark, 0.03 * L)
            let body = CGRect(x: -0.50 * L, y: -0.82 * L, width: 0.96 * L, height: 0.60 * L)
            c.fill(Path(ellipseIn: body), with: vertical(skin, dark, from: body.minY, to: body.maxY))
        }
        dot(&g, 0.46 * L, -0.66 * L, 0.21 * L, skin)
        var trunk = Path()
        trunk.move(to: pt(0.58 * L, -0.64 * L))
        trunk.addQuadCurve(to: pt(0.70 * L, -0.22 * L), control: pt(0.78 * L, -0.52 * L))
        trunk.addQuadCurve(to: pt(0.80 * L, -0.14 * L), control: pt(0.68 * L, -0.12 * L))
        stroke(&g, trunk, skin, 0.11 * L)
        curve(&g, pt(0.56 * L, -0.52 * L), pt(0.68 * L, -0.42 * L), pt(0.82 * L, -0.46 * L), NP.rgb(244, 236, 216), 0.035 * L)
        let ear = CGRect(x: 0.24 * L, y: -0.84 * L, width: 0.26 * L, height: 0.40 * L)
        g.fill(Path(ellipseIn: ear), with: vertical(NP.rgb(164, 167, 192), dark, from: ear.minY, to: ear.maxY))
    }

    static func lion(_ ctx: inout GraphicsContext, at base: CGPoint, length L: CGFloat, mane: Bool, walk: Double?) {
        let fur = NP.rgb(219, 161, 78)
        let dark = NP.rgb(168, 118, 47)
        var g = ctx
        g.translateBy(x: base.x, y: base.y)
        legged(&g, length: L, hip: 0.34, thickness: 0.10, xs: [-0.30, 0.22, -0.18, 0.34], stance: [10, -10, -7, 9], walk: walk, far: dark, near: fur) { c in
            curve(&c, pt(-0.46 * L, -0.50 * L), pt(-0.72 * L, -0.52 * L), pt(-0.70 * L, -0.76 * L), fur, 0.05 * L)
            dot(&c, -0.70 * L, -0.78 * L, 0.055 * L, NP.rgb(122, 74, 32))
            let body = CGRect(x: -0.50 * L, y: -0.62 * L, width: 0.94 * L, height: 0.36 * L)
            c.fill(Path(ellipseIn: body), with: vertical(fur, dark, from: body.minY, to: body.maxY))
        }
        if mane {
            dot(&g, 0.44 * L, -0.60 * L, 0.23 * L, NP.rgb(156, 95, 38))
        }
        dot(&g, 0.47 * L, -0.60 * L, 0.14 * L, fur)
        oval(&g, 0.50 * L, -0.58 * L, 0.15 * L, 0.11 * L, NP.rgb(240, 207, 148))
        dot(&g, 0.40 * L, -0.74 * L, 0.045 * L, fur)
    }

    /// Верблюд без всадника (у NativityPainter верблюд всегда с всадником)
    static func camel(_ ctx: inout GraphicsContext, at base: CGPoint, length L: CGFloat, fur: Color, dark: Color, walk: Double?) {
        var g = ctx
        g.translateBy(x: base.x, y: base.y)
        legged(&g, length: L, hip: 0.50, thickness: 0.064, xs: [-0.34, 0.30, -0.22, 0.40], stance: [12, -12, -8, 10], walk: walk, far: dark, near: fur) { c in
            let body = CGRect(x: -0.50 * L, y: -0.80 * L, width: 1.0 * L, height: 0.34 * L)
            c.fill(Path(ellipseIn: body), with: vertical(fur, dark, from: body.minY, to: body.maxY))
            oval(&c, -0.22 * L, -1.00 * L, 0.30 * L, 0.30 * L, fur)
        }
        var neck = Path()
        neck.move(to: pt(0.30 * L, -0.78 * L))
        neck.addQuadCurve(to: pt(0.50 * L, -1.12 * L), control: pt(0.34 * L, -1.02 * L))
        neck.addLine(to: pt(0.60 * L, -1.06 * L))
        neck.addQuadCurve(to: pt(0.46 * L, -0.66 * L), control: pt(0.48 * L, -0.94 * L))
        neck.closeSubpath()
        g.fill(neck, with: .color(fur))
        var head = g
        head.translateBy(x: 0.58 * L, y: -1.13 * L)
        head.rotate(by: .degrees(20))
        oval(&head, -0.13 * L, -0.055 * L, 0.28 * L, 0.11 * L, fur)
        oval(&head, -0.10 * L, -0.09 * L, 0.05 * L, 0.07 * L, dark)
    }

    // MARK: Птицы, дым, жертвенник

    /// Голубь. facing -1 — клювом влево, flap от -0.5 до 1 — взмах крыла
    static func dove(_ ctx: inout GraphicsContext, at c: CGPoint, size k: CGFloat, facing: CGFloat, flap: CGFloat, leaf: Bool, alpha: Double = 1) {
        guard alpha > 0.001 else { return }
        var g = ctx
        g.opacity *= alpha
        g.translateBy(x: c.x, y: c.y)
        g.scaleBy(x: facing, y: 1)

        let tail = polygon([pt(-0.52 * k, -0.06 * k), pt(-0.92 * k, -0.20 * k), pt(-0.86 * k, 0.12 * k), pt(-0.48 * k, 0.08 * k)])
        g.fill(tail, with: .color(NP.rgb(238, 242, 250)))
        let body = CGRect(x: -0.56 * k, y: -0.20 * k, width: 1.0 * k, height: 0.40 * k)
        g.fill(Path(ellipseIn: body), with: vertical(NP.rgb(255, 255, 255), NP.rgb(217, 224, 238), from: body.minY, to: body.maxY))
        dot(&g, 0.44 * k, -0.16 * k, 0.17 * k, NP.rgb(255, 255, 255))
        let beak = polygon([pt(0.58 * k, -0.18 * k), pt(0.76 * k, -0.12 * k), pt(0.58 * k, -0.08 * k)])
        g.fill(beak, with: .color(NP.rgb(232, 160, 90)))

        var wing = g
        wing.translateBy(x: 0, y: -0.12 * k)
        // нулевой масштаб ломает преобразование, поэтому крыло не складывается совсем
        wing.scaleBy(x: 1, y: abs(flap) < 0.08 ? 0.08 : flap)
        wing.translateBy(x: 0, y: 0.12 * k)
        var feathers = Path()
        feathers.move(to: pt(-0.14 * k, -0.10 * k))
        feathers.addQuadCurve(to: pt(-0.02 * k, -1.02 * k), control: pt(-0.46 * k, -0.82 * k))
        feathers.addQuadCurve(to: pt(0.24 * k, -0.12 * k), control: pt(0.02 * k, -0.56 * k))
        feathers.closeSubpath()
        wing.fill(feathers, with: .color(NP.rgb(246, 248, 253)))
        let vein = NP.rgb(195, 204, 224)
        curve(&wing, pt(-0.06 * k, -0.22 * k), pt(-0.24 * k, -0.62 * k), pt(-0.04 * k, -0.86 * k), vein, max(1, 0.025 * k))
        curve(&wing, pt(0.04 * k, -0.22 * k), pt(-0.06 * k, -0.52 * k), pt(0.00 * k, -0.70 * k), vein, max(1, 0.025 * k))

        guard leaf else { return }
        curve(&g, pt(0.70 * k, -0.10 * k), pt(0.86 * k, 0.06 * k), pt(0.98 * k, 0.22 * k), NP.rgb(95, 125, 50), max(1.2, 0.035 * k))
        let leaves: [(CGFloat, CGFloat, Double)] = [(0.80, 0.02, -20), (0.90, 0.07, 65), (0.98, 0.22, 35)]
        for item in leaves {
            var l = g
            l.translateBy(x: item.0 * k, y: item.1 * k)
            l.rotate(by: .degrees(item.2))
            oval(&l, -0.15 * k, -0.055 * k, 0.30 * k, 0.11 * k, NP.rgb(126, 165, 60))
        }
    }

    /// Далёкая птица «галочкой»
    static func bird(_ ctx: inout GraphicsContext, at c: CGPoint, size k: CGFloat, flap: CGFloat) {
        var path = Path()
        path.move(to: pt(c.x - k, c.y))
        path.addQuadCurve(to: c, control: pt(c.x - k / 2, c.y - k * 0.7 * flap))
        path.addQuadCurve(to: pt(c.x + k, c.y), control: pt(c.x + k / 2, c.y - k * 0.7 * flap))
        stroke(&ctx, path, NP.rgb(45, 39, 66, 0.8), max(1.4, k * 0.18))
    }

    static func smoke(_ ctx: inout GraphicsContext, at base: CGPoint, scale k: CGFloat, ambient: Double, alpha: Double) {
        let puffs = 22
        for i in 0..<puffs {
            let f = (ambient * 0.12 + Double(i) / Double(puffs)).truncatingRemainder(dividingBy: 1)
            let rise = CGFloat(f)
            let sway = CGFloat(sin(f * 7 + ambient * 0.8)) * 5 * k * rise
            let x = base.x + sway + 10 * k * rise
            let y = base.y - 96 * k * rise
            let r = (4 + 11 * rise) * k
            let fade = alpha * 0.42 * (1 - f) * min(1, f * 6)
            dot(&ctx, x, y, r, NP.rgb(232, 226, 218, fade))
        }
    }

    /// Жертвенник из камней: base — середина нижнего ряда
    static func altar(_ ctx: inout GraphicsContext, at base: CGPoint) {
        let rows = [4, 3, 2]
        let stone: CGFloat = 15
        for (row, count) in rows.enumerated() {
            for i in 0..<count {
                let x = base.x - CGFloat(count) * stone / 2 + CGFloat(i) * stone + 0.5
                let y = base.y - CGFloat(row + 1) * 11
                let color = (row + i) % 2 == 0 ? NP.rgb(133, 124, 118) : NP.rgb(155, 146, 138)
                box(&ctx, x, y, stone - 1, 10.5, color, radius: 3)
            }
        }
    }
}
