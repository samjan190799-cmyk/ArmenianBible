import SwiftUI

// MARK: - Мультфильм «Иона и кит»: кисти
// Всё нарисовано кодом на Canvas, как «Ноев ковчег» и «Крещение»: небо, вода, холмы, пальмы, люди и птицы берутся
// из NoahPainter, NativityPainter и BaptismPainter. Здесь только то, чего там нет: корабль, кит, молния, пузыри,
// рыбки, водоросли, стены Ниневии и брызги. Лиц у людей нет. Координаты — в единицах эскиза: поле 390×844, земля на 464.

extension NativityPerson {
    /// Иона: сине-серая одежда, светлое покрывало
    static let jonah = NativityPerson(robe: NP.rgb(111, 134, 168), shade: NP.rgb(67, 83, 110), cover: NP.rgb(227, 213, 180), trim: NP.rgb(201, 160, 96))
    static let sailorRed = NativityPerson(robe: NP.rgb(168, 87, 74), shade: NP.rgb(110, 50, 40), cover: NP.rgb(216, 200, 164), trim: NP.rgb(200, 160, 96))
    static let sailorGreen = NativityPerson(robe: NP.rgb(79, 138, 122), shade: NP.rgb(47, 90, 78), cover: NP.rgb(224, 212, 176), trim: NP.rgb(184, 152, 96))
    static let sailorGold = NativityPerson(robe: NP.rgb(184, 136, 60), shade: NP.rgb(122, 86, 34), cover: NP.rgb(217, 198, 160), trim: NP.rgb(200, 160, 96))
    static let sailorIndigo = NativityPerson(robe: NP.rgb(90, 95, 144), shade: NP.rgb(56, 60, 96), cover: NP.rgb(208, 196, 164), trim: NP.rgb(184, 160, 96))
}

enum JonahSail {
    case full, torn, furled
}

enum JonahPainter {

    private static func pt(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: x, y: y) }

    private static func hex(_ v: UInt32, _ a: Double = 1) -> Color { BaptismPainter.hex(v, a) }

    // MARK: Корабль

    /// Деревянный корабль. (x, y) — середина киля на воде, L — длина, tilt — крен в градусах
    static func ship(_ ctx: inout GraphicsContext, x: CGFloat, y: CGFloat, length L: CGFloat, tilt: Double = 0, sail: JonahSail) {
        var g = ctx
        g.translateBy(x: x, y: y)
        g.rotate(by: .degrees(tilt))

        // мачта и рея
        NoahPainter.box(&g, -0.012 * L, -0.80 * L, 0.024 * L, 0.62 * L, hex(0x6A4630))
        NoahPainter.box(&g, -0.26 * L, -0.77 * L, 0.52 * L, 0.018 * L, hex(0x6A4630))

        switch sail {
        case .full:
            let bw = 0.48 * L / 6
            for i in 0..<6 {
                let color = i % 2 == 0 ? hex(0xF4EAD2) : hex(0xC9473A)
                NoahPainter.box(&g, -0.24 * L + CGFloat(i) * bw, -0.76 * L, bw + 0.4, 0.52 * L, color)
            }
            NoahPainter.curve(&g, pt(-0.24 * L, -0.24 * L), pt(0, -0.19 * L), pt(0.24 * L, -0.24 * L), hex(0x8D6A46), max(1.5, 0.012 * L))
        case .torn:
            let rag = NoahPainter.polygon([
                pt(-0.24 * L, -0.76 * L), pt(0.24 * L, -0.76 * L), pt(0.20 * L, -0.52 * L), pt(0.27 * L, -0.40 * L),
                pt(0.12 * L, -0.34 * L), pt(0.16 * L, -0.22 * L), pt(-0.04 * L, -0.30 * L), pt(-0.12 * L, -0.20 * L),
                pt(-0.16 * L, -0.42 * L), pt(-0.26 * L, -0.50 * L)
            ])
            g.fill(rag, with: .color(hex(0xE8DCC0)))
            NoahPainter.line(&g, pt(-0.10 * L, -0.76 * L), pt(-0.06 * L, -0.48 * L), hex(0xC9473A, 0.8), max(2, 0.03 * L))
            NoahPainter.line(&g, pt(0.08 * L, -0.76 * L), pt(0.04 * L, -0.50 * L), hex(0xC9473A, 0.8), max(2, 0.03 * L))
        case .furled:
            NoahPainter.curve(&g, pt(-0.26 * L, -0.745 * L), pt(0, -0.69 * L), pt(0.26 * L, -0.745 * L), hex(0xE8DCC0), max(3, 0.05 * L))
        }

        // ванты
        NoahPainter.line(&g, pt(-0.012 * L, -0.80 * L), pt(-0.44 * L, -0.30 * L), hex(0x5A3E2A, 0.8), max(1, 0.006 * L))
        NoahPainter.line(&g, pt(0.012 * L, -0.80 * L), pt(0.46 * L, -0.30 * L), hex(0x5A3E2A, 0.8), max(1, 0.006 * L))

        // корпус
        var hull = Path()
        hull.move(to: pt(-0.50 * L, -0.36 * L))
        hull.addQuadCurve(to: pt(-0.26 * L, 0), control: pt(-0.47 * L, -0.05 * L))
        hull.addLine(to: pt(0.24 * L, 0))
        hull.addQuadCurve(to: pt(0.54 * L, -0.28 * L), control: pt(0.46 * L, -0.03 * L))
        hull.addQuadCurve(to: pt(0.32 * L, -0.19 * L), control: pt(0.42 * L, -0.22 * L))
        hull.addLine(to: pt(-0.36 * L, -0.19 * L))
        hull.addQuadCurve(to: pt(-0.50 * L, -0.36 * L), control: pt(-0.44 * L, -0.24 * L))
        hull.closeSubpath()
        g.fill(hull, with: NoahPainter.vertical(hex(0xB9824A), hex(0x5B3A20), from: -0.36 * L, to: 0))
        NoahPainter.curve(&g, pt(-0.46 * L, -0.30 * L), pt(0, -0.12 * L), pt(0.50 * L, -0.24 * L), hex(0xDCAE6C), max(2, 0.018 * L))
        for i in 0..<8 {
            let color = i % 2 == 1 ? hex(0xC9473A, 0.95) : hex(0xE8C872, 0.95)
            NoahPainter.dot(&g, (-0.32 + CGFloat(i) * 0.085) * L, -0.115 * L, 0.036 * L, color)
        }
        // нос и корма загибаются вверх
        NoahPainter.curve(&g, pt(0.54 * L, -0.28 * L), pt(0.60 * L, -0.40 * L), pt(0.52 * L, -0.46 * L), hex(0x8D5E34), max(2, 0.02 * L))
        NoahPainter.curve(&g, pt(-0.50 * L, -0.36 * L), pt(-0.56 * L, -0.48 * L), pt(-0.46 * L, -0.54 * L), hex(0x8D5E34), max(2, 0.02 * L))
    }

    /// Точка на палубе качающегося корабля: dx вдоль корабля, dy вверх от киля (отрицательное число)
    static func onShip(x: CGFloat, y: CGFloat, tilt: Double, dx: CGFloat, dy: CGFloat) -> CGPoint {
        let a = CGFloat(tilt * Double.pi / 180)
        return pt(x + dx * cos(a) - dy * sin(a), y + dx * sin(a) + dy * cos(a))
    }

    // MARK: Кит

    /// Большая рыба. (x, y) — середина тела, нос смотрит вправо. open — угол нижней челюсти в градусах,
    /// spout — сила фонтана от 0 до 1, rot — поворот всего тела в градусах, tail — взмах хвоста в градусах
    static func whale(_ ctx: inout GraphicsContext, x: CGFloat, y: CGFloat, length L: CGFloat, open: Double = 0, spout: Double = 0, rot: Double = 0, tail: Double = 0) {
        let bodyTop = NP.rgb(93, 126, 166)
        let bodyBottom = NP.rgb(42, 68, 103)
        let bellyTop = NP.rgb(214, 229, 238)
        let bellyBottom = NP.rgb(143, 169, 189)

        var g = ctx
        g.translateBy(x: x, y: y)
        g.rotate(by: .degrees(rot))

        // хвост качается вокруг основания
        var fin = g
        fin.translateBy(x: -0.36 * L, y: -0.10 * L)
        fin.rotate(by: .degrees(tail))
        fin.translateBy(x: 0.36 * L, y: 0.10 * L)
        var flukes = Path()
        flukes.move(to: pt(-0.36 * L, -0.10 * L))
        flukes.addQuadCurve(to: pt(-0.58 * L, -0.30 * L), control: pt(-0.52 * L, -0.14 * L))
        flukes.addQuadCurve(to: pt(-0.44 * L, -0.27 * L), control: pt(-0.50 * L, -0.31 * L))
        flukes.addQuadCurve(to: pt(-0.58 * L, -0.44 * L), control: pt(-0.47 * L, -0.38 * L))
        flukes.addQuadCurve(to: pt(-0.34 * L, -0.20 * L), control: pt(-0.40 * L, -0.46 * L))
        flukes.closeSubpath()
        fin.fill(flukes, with: NoahPainter.vertical(bodyTop, bodyBottom, from: -0.46 * L, to: -0.10 * L))

        let hx = 0.02 * L
        let hy = -0.14 * L
        let tx = 0.50 * L
        let ty = -0.15 * L
        let th = open * Double.pi / 180
        let ddx = tx - hx
        let ddy = ty - hy
        let lx = hx + ddx * CGFloat(cos(th)) - ddy * CGFloat(sin(th))
        let ly = hy + ddx * CGFloat(sin(th)) + ddy * CGFloat(cos(th))

        // внутри пасти
        if open > 1 {
            let inside = NoahPainter.polygon([pt(hx, hy), pt(tx, ty), pt(lx, ly)])
            g.fill(inside, with: NoahPainter.vertical(hex(0xD96A82), hex(0x7A2038), from: min(hy, ly), to: max(hy, ly)))
            var tongue = Path()
            tongue.move(to: pt(hx + 0.05 * L, hy + 0.01 * L))
            tongue.addQuadCurve(to: pt(lx - 0.04 * L, ly - 0.02 * L), control: pt((hx + lx) / 2 + 0.03 * L, (hy + ly) / 2 - 0.01 * L))
            tongue.addQuadCurve(to: pt(hx + 0.05 * L, hy + 0.03 * L), control: pt((hx + lx) / 2, (hy + ly) / 2 + 0.04 * L))
            tongue.closeSubpath()
            g.fill(tongue, with: .color(hex(0xF0A0B0, 0.8)))
        }

        // нижняя челюсть и брюхо; челюсть поворачивается вокруг шарнира
        var jawPath = Path()
        jawPath.move(to: pt(-0.36 * L, -0.10 * L))
        jawPath.addLine(to: pt(hx, hy))
        jawPath.addLine(to: pt(tx, ty))
        jawPath.addQuadCurve(to: pt(0.30 * L, 0.02 * L), control: pt(0.50 * L, -0.03 * L))
        jawPath.addQuadCurve(to: pt(-0.28 * L, 0.03 * L), control: pt(-0.05 * L, 0.08 * L))
        jawPath.addQuadCurve(to: pt(-0.36 * L, -0.10 * L), control: pt(-0.40 * L, -0.02 * L))
        jawPath.closeSubpath()
        var jaw = g
        jaw.translateBy(x: hx, y: hy)
        jaw.rotate(by: .degrees(open))
        jaw.translateBy(x: -hx, y: -hy)
        jaw.fill(jawPath, with: NoahPainter.vertical(bellyTop, bellyBottom, from: -0.15 * L, to: 0.08 * L))
        for i in 0..<5 {
            let k = CGFloat(i)
            var fold = Path()
            fold.move(to: pt((-0.20 + k * 0.12) * L, 0.045 * L))
            fold.addQuadCurve(to: pt((-0.12 + k * 0.12) * L, -0.07 * L), control: pt((-0.18 + k * 0.12) * L, -0.01 * L))
            NoahPainter.stroke(&jaw, fold, hex(0x7D97AD, 0.55), max(1, 0.006 * L))
        }

        // верхняя часть: спина и голова
        var upper = Path()
        upper.move(to: pt(-0.36 * L, -0.10 * L))
        upper.addQuadCurve(to: pt(0.02 * L, -0.45 * L), control: pt(-0.28 * L, -0.44 * L))
        upper.addQuadCurve(to: pt(0.54 * L, -0.21 * L), control: pt(0.36 * L, -0.45 * L))
        upper.addQuadCurve(to: pt(tx, ty), control: pt(0.57 * L, -0.17 * L))
        upper.addLine(to: pt(hx, hy))
        upper.closeSubpath()
        g.fill(upper, with: NoahPainter.vertical(bodyTop, bodyBottom, from: -0.45 * L, to: -0.10 * L))
        NoahPainter.curve(&g, pt(0.10 * L, -0.40 * L), pt(0.34 * L, -0.38 * L), pt(0.50 * L, -0.22 * L), hex(0x8FB0D0, 0.4), max(1.5, 0.012 * L))
        NoahPainter.dot(&g, 0.31 * L, -0.27 * L, 0.024 * L, Color.white)
        NoahPainter.dot(&g, 0.315 * L, -0.27 * L, 0.014 * L, hex(0x14202E))
        var flipper = Path()
        flipper.move(to: pt(0.05 * L, -0.12 * L))
        flipper.addQuadCurve(to: pt(0.24 * L, 0), control: pt(0.12 * L, -0.02 * L))
        flipper.addQuadCurve(to: pt(0.12 * L, -0.16 * L), control: pt(0.16 * L, -0.08 * L))
        flipper.closeSubpath()
        g.fill(flipper, with: .color(bodyBottom.opacity(0.9)))

        // фонтан над головой
        if spout > 0.01 {
            let jets: [(CGFloat, CGFloat)] = [(-0.05, 0.30), (0, 0.42), (0.05, 0.30)]
            for jet in jets {
                var water = Path()
                water.move(to: pt(0.08 * L, -0.46 * L))
                water.addQuadCurve(to: pt((0.08 + jet.0 * 3) * L, (-0.46 - jet.1 * 0.6) * L), control: pt((0.08 + jet.0) * L, (-0.46 - jet.1 * 0.9) * L))
                NoahPainter.stroke(&g, water, hex(0xE8F6FF, 0.8 * spout), max(2, 0.014 * L))
            }
        }
    }

    // MARK: Погода и вода

    /// Молния: зигзаг и вспышка вокруг. alpha от 0 до 1
    static func lightning(_ ctx: inout GraphicsContext, x: CGFloat, y: CGFloat, height h: CGFloat, alpha: Double) {
        guard alpha > 0.01 else { return }
        NoahPainter.halo(&ctx, x - 12, y + h * 0.5, radius: 120, color: hex(0xE8F0FF), alpha: 0.6 * alpha)
        var bolt = Path()
        bolt.move(to: pt(x, y))
        bolt.addLine(to: pt(x - 14, y + h * 0.28))
        bolt.addLine(to: pt(x + 4, y + h * 0.30))
        bolt.addLine(to: pt(x - 20, y + h * 0.62))
        bolt.addLine(to: pt(x + 2, y + h * 0.64))
        bolt.addLine(to: pt(x - 30, y + h))
        NoahPainter.stroke(&ctx, bolt, hex(0xFFFBE0, 0.95 * alpha), 4)
        NoahPainter.stroke(&ctx, bolt, Color.white.opacity(alpha), 1.6)
    }

    /// Дождь на части кадра: капли стоят в своих колонках и падают
    static func rainPatch(_ ctx: inout GraphicsContext, ambient: Double, count: Int, x0: CGFloat, x1: CGFloat, y0: CGFloat, y1: CGFloat, seed: Int, alpha: Double, speed: Double) {
        guard alpha > 0.01 else { return }
        var path = Path()
        for i in 0..<count {
            let x = x0 + nvNoise(seed * 101 + i * 3) * (x1 - x0)
            let phase = Double(nvNoise(seed * 101 + i * 3 + 1))
            let k = (ambient * speed + phase).truncatingRemainder(dividingBy: 1)
            let yy = y0 + CGFloat(k) * (y1 - y0)
            let length = 12 + nvNoise(seed * 101 + i * 3 + 2) * 18
            path.move(to: pt(x, yy))
            path.addLine(to: pt(x - length * 0.34, yy + length))
        }
        ctx.stroke(path, with: .color(hex(0xCFE2F7, alpha)), lineWidth: 1.1)
    }

    /// Пузыри поднимаются со дна и дрожат
    static func bubbles(_ ctx: inout GraphicsContext, ambient: Double, count: Int, x0: CGFloat, x1: CGFloat, y0: CGFloat, y1: CGFloat, seed: Int, alpha: Double) {
        for i in 0..<count {
            let r = 2 + nvNoise(seed * 53 + i * 4) * 6
            let baseX = x0 + nvNoise(seed * 53 + i * 4 + 1) * (x1 - x0)
            let phase = Double(nvNoise(seed * 53 + i * 4 + 2))
            let speed = 0.03 + Double(nvNoise(seed * 53 + i * 4 + 3)) * 0.03
            let k = (ambient * speed + phase).truncatingRemainder(dividingBy: 1)
            let cy = y1 - CGFloat(k) * (y1 - y0)
            let cx = baseX + CGFloat(sin(ambient * 0.9 + Double(i))) * 4
            let fade = alpha * min(1, k * 6) * min(1, (1 - k) * 6)
            let ring = Path(ellipseIn: CGRect(x: cx - r, y: cy - r, width: r * 2, height: r * 2))
            ctx.fill(ring, with: .color(hex(0xD9F4FF, 0.18 * fade)))
            ctx.stroke(ring, with: .color(hex(0xEAFAFF, fade)), lineWidth: 1.1)
            NoahPainter.dot(&ctx, cx - r * 0.3, cy - r * 0.3, r * 0.22, Color.white.opacity(0.8 * fade))
        }
    }

    /// Водоросли: три пряди; height отрицательная — висят сверху вниз
    static func seaweed(_ ctx: inout GraphicsContext, x: CGFloat, y: CGFloat, height h: CGFloat, seed: Int, color: Color, width: CGFloat, ambient: Double) {
        for i in 0..<3 {
            let dx = CGFloat(i - 1) * 9 + nvNoise(seed * 17 + i) * 4
            let hh = h * (0.7 + nvNoise(seed * 17 + i + 10) * 0.5)
            let sway = CGFloat(sin(ambient * 1.2 + Double(i) + Double(seed))) * 4
            let start = pt(x + dx, y)
            let c1 = pt(start.x + (-9 + nvNoise(seed * 17 + i + 20) * 18) + sway, start.y - hh * 0.35)
            let e1 = pt(start.x + (nvNoise(seed * 17 + i + 30) * 10 - 5) + sway * 1.5, start.y - hh * 0.6)
            let c2 = pt(e1.x + (nvNoise(seed * 17 + i + 40) * 14 - 7) + sway, e1.y - hh * 0.25)
            let e2 = pt(e1.x + (nvNoise(seed * 17 + i + 50) * 8 - 4) + sway, e1.y - hh * 0.4)
            var strand = Path()
            strand.move(to: start)
            strand.addQuadCurve(to: e1, control: c1)
            strand.addQuadCurve(to: e2, control: c2)
            NoahPainter.stroke(&ctx, strand, color.opacity(0.9), width)
        }
    }

    /// Рыбка. facing -1 — плывёт влево; flick шевелит хвостом (от -1 до 1)
    static func fish(_ ctx: inout GraphicsContext, x: CGFloat, y: CGFloat, size k: CGFloat, color: Color, facing: CGFloat, flick: CGFloat = 0) {
        var g = ctx
        g.translateBy(x: x, y: y)
        g.scaleBy(x: facing, y: 1)
        let body = CGRect(x: -0.5 * k, y: -0.22 * k, width: k, height: 0.44 * k)
        g.fill(Path(ellipseIn: body), with: NoahPainter.vertical(color, hex(0xB9651F), from: body.minY, to: body.maxY))
        let swish = flick * 0.12 * k
        g.fill(NoahPainter.polygon([pt(-0.46 * k, 0), pt(-0.82 * k, -0.26 * k + swish), pt(-0.82 * k, 0.26 * k + swish)]), with: .color(color))
        NoahPainter.dot(&g, 0.28 * k, -0.06 * k, 0.05 * k, Color.white)
        NoahPainter.dot(&g, 0.29 * k, -0.06 * k, 0.025 * k, hex(0x222222))
    }

    /// Брызги на месте падения: p от 0 до 1
    static func splash(_ ctx: inout GraphicsContext, x: CGFloat, y: CGFloat, progress p: Double) {
        guard p > 0.001, p < 1 else { return }
        let jets: [(CGFloat, CGFloat)] = [(-18, 26), (-8, 40), (6, 46), (18, 30), (30, 18)]
        let rise = CGFloat(sin(p * Double.pi))
        for jet in jets {
            var spray = Path()
            spray.move(to: pt(x + jet.0, y))
            spray.addQuadCurve(to: pt(x + jet.0 * 1.4, y - jet.1 * 0.2 * rise), control: pt(x + jet.0 * 1.2, y - jet.1 * rise))
            NoahPainter.stroke(&ctx, spray, hex(0xEAF6FF, 0.85 * (1 - p)), 3)
        }
        BaptismPainter.ripples(&ctx, x: x, y: y + 2, radius: 26, ambient: p * 2.8, alpha: 0.7 * (1 - p))
    }

    // MARK: Ниневия

    /// Город: стена с зубцами, четыре башни, ворота. glow — свет в окнах от 0 до 1
    static func city(_ ctx: inout GraphicsContext, x: CGFloat, y: CGFloat, scale k: CGFloat, wall: Color, dark: Color, glow: Double) {
        let wallRect = CGRect(x: x - 92 * k, y: y - 34 * k, width: 184 * k, height: 34 * k)
        ctx.fill(Path(roundedRect: wallRect, cornerRadius: 2), with: NoahPainter.vertical(wall, dark, from: wallRect.minY, to: wallRect.maxY))
        for i in 0..<14 {
            NoahPainter.box(&ctx, x - 92 * k + CGFloat(i) * 13.2 * k, y - 42 * k, 8 * k, 9 * k, wall)
        }
        let towers: [(CGFloat, CGFloat, CGFloat)] = [(-70, 22, 78), (-20, 28, 104), (32, 22, 92), (74, 20, 70)]
        for tower in towers {
            let left = x + (tower.0 - tower.1 / 2) * k
            let rect = CGRect(x: left, y: y - tower.2 * k, width: tower.1 * k, height: tower.2 * k)
            ctx.fill(Path(roundedRect: rect, cornerRadius: 2), with: NoahPainter.vertical(wall, dark, from: rect.minY, to: rect.maxY))
            for j in 0..<4 {
                NoahPainter.box(&ctx, left + CGFloat(j) * tower.1 * k / 4, y - tower.2 * k - 7 * k, tower.1 * k / 6, 8 * k, wall)
            }
            let lit = hex(0xFFD88A, 0.35 + 0.65 * glow)
            NoahPainter.box(&ctx, x + (tower.0 - 3) * k, y - (tower.2 - 16) * k, 6 * k, 12 * k, lit, radius: 3 * k)
        }
        var gate = Path()
        gate.move(to: pt(x - 9 * k, y))
        gate.addLine(to: pt(x - 9 * k, y - 18 * k))
        gate.addQuadCurve(to: pt(x + 9 * k, y - 18 * k), control: pt(x, y - 30 * k))
        gate.addLine(to: pt(x + 9 * k, y))
        gate.closeSubpath()
        ctx.fill(gate, with: .color(hex(0x3A2A1C)))
    }
}
