import SwiftUI

// MARK: - Мультфильм «Давид и Голиаф»: кисти
// Всё нарисовано кодом на Canvas, как другие мультфильмы. Небо, холмы, облака, птицы, осёл, овцы, огонь и люди берутся
// из NoahPainter, NativityPainter и BaptismPainter. Здесь только то, чего там нет: две горы с лагерями, шатры и знамёна,
// воины в шлемах и броне, великан, дуб, венец Саула и праща. Лиц у людей нет. Крови нет.
// Координаты — в единицах эскиза: поле 390×844, земля на 464.

extension NativityPerson {
    /// Давид: пастушья одежда, рыжеватые волосы
    static let david = NativityPerson(robe: NP.rgb(197, 138, 70), shade: NP.rgb(134, 83, 38), cover: NP.rgb(201, 120, 58), trim: NP.rgb(232, 200, 114), staff: true)
    /// Царь Саул: пурпур и золото
    static let saul = NativityPerson(robe: NP.rgb(125, 74, 150), shade: NP.rgb(74, 42, 98), cover: NP.rgb(227, 213, 180), trim: NP.rgb(232, 192, 80))
}

enum DavidPainter {

    private static func pt(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: x, y: y) }

    static func hex(_ v: UInt32, _ a: Double = 1) -> Color { BaptismPainter.hex(v, a) }

    // Цвета двух войск
    static let israelRobe: (Color, Color) = (BaptismPainter.hex(0x6F86B0), BaptismPainter.hex(0x3E5078))
    static let israelMetal: (Color, Color) = (BaptismPainter.hex(0xCFD5DE), BaptismPainter.hex(0x7D8798))
    static let philistineRobe: (Color, Color) = (BaptismPainter.hex(0xB9503F), BaptismPainter.hex(0x7A2C22))
    static let philistineMetal: (Color, Color) = (BaptismPainter.hex(0xD9A45A), BaptismPainter.hex(0x8A5A24))

    // MARK: Дерево, знамя, шатёр

    /// Дуб долины: ствол и пять шапок листвы, шапки чуть качаются
    static func oak(_ ctx: inout GraphicsContext, x: CGFloat, y: CGFloat, scale k: CGFloat, ambient: Double) {
        var trunk = Path()
        trunk.move(to: pt(x - 5 * k, y))
        trunk.addQuadCurve(to: pt(x - 12 * k, y - 66 * k), control: pt(x - 4 * k, y - 40 * k))
        trunk.addLine(to: pt(x + 12 * k, y - 66 * k))
        trunk.addQuadCurve(to: pt(x + 5 * k, y), control: pt(x + 4 * k, y - 40 * k))
        trunk.closeSubpath()
        ctx.fill(trunk, with: .color(hex(0x5E4430)))
        let crowns: [(CGFloat, CGFloat, CGFloat)] = [(-22, -78, 26), (0, -96, 32), (22, -78, 26), (-8, -70, 22), (12, -66, 22)]
        let sway = CGFloat(sin(ambient * 0.6 + Double(x))) * 1.2 * k
        for crown in crowns {
            let r = crown.2 * k
            let cx = x + crown.0 * k + sway
            let cy = y + crown.1 * k
            let rect = CGRect(x: cx - r, y: cy - r, width: r * 2, height: r * 2)
            ctx.fill(Path(ellipseIn: rect), with: NoahPainter.vertical(hex(0x4F7A3C), hex(0x3A5C2C), from: rect.minY, to: rect.maxY))
        }
    }

    /// Знамя на древке: полотнище колышется
    static func banner(_ ctx: inout GraphicsContext, x: CGFloat, y: CGFloat, height h: CGFloat, color: Color, ambient: Double) {
        NoahPainter.line(&ctx, pt(x, y), pt(x, y - h), hex(0x5A3E2A), max(1.2, h * 0.045))
        let wind = CGFloat(sin(ambient * 3 + Double(x))) * h * 0.05
        var flag = Path()
        flag.move(to: pt(x, y - h))
        flag.addLine(to: pt(x + h * 0.55, y - h * 0.88 + wind))
        flag.addLine(to: pt(x + h * 0.40, y - h * 0.74))
        flag.addLine(to: pt(x + h * 0.55, y - h * 0.60 - wind))
        flag.addLine(to: pt(x, y - h * 0.62))
        flag.closeSubpath()
        ctx.fill(flag, with: .color(color))
    }

    /// Шатёр: светлая и тёмная сторона, тёмный вход, вымпел на макушке
    static func tent(_ ctx: inout GraphicsContext, x: CGFloat, y: CGFloat, width w: CGFloat, height h: CGFloat, light: Color, dark: Color, flag: Color? = nil) {
        ctx.fill(NoahPainter.polygon([pt(x - w / 2, y), pt(x, y - h), pt(x + w / 2, y)]), with: NoahPainter.vertical(light, dark, from: y - h, to: y))
        ctx.fill(NoahPainter.polygon([pt(x, y - h), pt(x - w * 0.08, y), pt(x + w * 0.08, y)]), with: .color(hex(0x3A2A1C, 0.55)))
        if let color = flag {
            NoahPainter.line(&ctx, pt(x, y - h), pt(x, y - h * 1.5), hex(0x5A3E2A), max(1, w * 0.02))
            ctx.fill(NoahPainter.polygon([pt(x, y - h * 1.5), pt(x + w * 0.28, y - h * 1.42), pt(x, y - h * 1.3)]), with: .color(color))
        }
    }

    /// Костёр с дымом
    static func campfire(_ ctx: inout GraphicsContext, x: CGFloat, y: CGFloat, scale k: CGFloat, ambient: Double) {
        NativityPainter.fire(&ctx, at: pt(x, y), size: 16 * k, ambient: ambient)
        NoahPainter.smoke(&ctx, at: pt(x, y - 12 * k), scale: 0.5 * k, ambient: ambient, alpha: 0.7)
    }

    // MARK: Воины

    /// Далёкий воин на склоне: силуэт, шлем, копьё, щит. cheer от 0 — руки подняты и машут
    static func tiny(_ ctx: inout GraphicsContext, x: CGFloat, y: CGFloat, height h: CGFloat, body: Color, facing: CGFloat = 1, shield: Color? = nil, helmet: Color, cheer: Double? = nil, alpha: Double = 1) {
        var g = ctx
        g.opacity *= alpha
        g.translateBy(x: x, y: y)
        g.scaleBy(x: facing, y: 1)
        var shape = Path()
        shape.move(to: pt(-0.14 * h, -0.70 * h))
        shape.addQuadCurve(to: pt(-0.22 * h, 0), control: pt(-0.20 * h, -0.30 * h))
        shape.addLine(to: pt(0.22 * h, 0))
        shape.addQuadCurve(to: pt(0.14 * h, -0.70 * h), control: pt(0.20 * h, -0.30 * h))
        shape.closeSubpath()
        g.fill(shape, with: .color(body))
        NoahPainter.dot(&g, 0, -0.86 * h, 0.13 * h, hex(0xDCB08A))
        var cap = Path()
        cap.move(to: pt(-0.15 * h, -0.86 * h))
        cap.addQuadCurve(to: pt(0, -1.04 * h), control: pt(-0.14 * h, -1.04 * h))
        cap.addQuadCurve(to: pt(0.15 * h, -0.86 * h), control: pt(0.14 * h, -1.04 * h))
        cap.closeSubpath()
        g.fill(cap, with: .color(helmet))
        NoahPainter.line(&g, pt(0.30 * h, -1.30 * h), pt(0.30 * h, 0), hex(0x5A3E2A), max(1, 0.05 * h))
        g.fill(NoahPainter.polygon([pt(0.30 * h, -1.42 * h), pt(0.34 * h, -1.26 * h), pt(0.26 * h, -1.26 * h)]), with: .color(hex(0xD8DDE6)))
        if let color = shield {
            NoahPainter.dot(&g, 0.18 * h, -0.42 * h, 0.19 * h, color)
        }
        if let phase = cheer {
            let wave = CGFloat(sin(phase)) * 0.12 * h
            NoahPainter.line(&g, pt(-0.23 * h, -1.08 * h), pt(-0.38 * h + wave, -1.62 * h), hex(0xE2B48E), max(2, 0.12 * h))
            NoahPainter.line(&g, pt(0.23 * h, -1.08 * h), pt(0.38 * h - wave, -1.62 * h), hex(0xE2B48E), max(2, 0.12 * h))
        }
    }

    /// Воин или великан без лица: одеяние, шлем с гребнем, копьё, круглый щит, чешуйчатая броня.
    /// lean в радианах, step — фаза шага (nil — стоит)
    static func warrior(_ ctx: inout GraphicsContext, x: CGFloat, y: CGFloat, height k: CGFloat, facing: CGFloat = 1, robe: (Color, Color), metal: (Color, Color), spear: Bool = true, shield: Color? = nil, lean: CGFloat = 0, crest: Color, armUp: Bool = false, plate: Bool = false, step: Double? = nil) {
        var g = ctx
        g.translateBy(x: x, y: y)
        g.scaleBy(x: facing, y: 1)
        g.rotate(by: .radians(Double(lean)))

        NoahPainter.oval(&g, -0.13 * k, -0.02 * k, 0.11 * k, 0.04 * k, Color.black.opacity(0.45))
        NoahPainter.oval(&g, 0.02 * k, -0.02 * k, 0.11 * k, 0.04 * k, Color.black.opacity(0.45))
        if let w = step {
            g.translateBy(x: 0, y: -CGFloat(abs(sin(w))) * k * 0.02)
        }

        if spear {
            NoahPainter.line(&g, pt(0.27 * k, -1.55 * k), pt(0.27 * k, 0.02 * k), hex(0x6A4630), max(1.6, 0.03 * k))
            g.fill(NoahPainter.polygon([pt(0.27 * k, -1.72 * k), pt(0.31 * k, -1.52 * k), pt(0.23 * k, -1.52 * k)]), with: .color(hex(0xCFD5DE)))
        }

        var gown = Path()
        gown.move(to: pt(-0.13 * k, -0.78 * k))
        gown.addQuadCurve(to: pt(-0.23 * k, -0.02 * k), control: pt(-0.20 * k, -0.40 * k))
        gown.addLine(to: pt(0.23 * k, -0.02 * k))
        gown.addQuadCurve(to: pt(0.13 * k, -0.78 * k), control: pt(0.20 * k, -0.40 * k))
        gown.closeSubpath()
        g.fill(gown, with: NoahPainter.vertical(robe.0, robe.1, from: -0.78 * k, to: -0.02 * k))

        // поножи
        let greaves = CGRect(x: -0.21 * k, y: -0.20 * k, width: 0.42 * k, height: 0.17 * k)
        g.fill(Path(roundedRect: greaves, cornerRadius: 0.02 * k), with: NoahPainter.vertical(metal.0, metal.1, from: greaves.minY, to: greaves.maxY))

        if plate {
            var chest = Path()
            chest.move(to: pt(-0.15 * k, -0.80 * k))
            chest.addQuadCurve(to: pt(0.15 * k, -0.80 * k), control: pt(0, -0.88 * k))
            chest.addLine(to: pt(0.17 * k, -0.40 * k))
            chest.addQuadCurve(to: pt(-0.17 * k, -0.40 * k), control: pt(0, -0.34 * k))
            chest.closeSubpath()
            g.fill(chest, with: NoahPainter.vertical(metal.0, metal.1, from: -0.88 * k, to: -0.34 * k))
            for row in 0..<4 {
                for col in 0..<4 {
                    let sx = (-0.12 + CGFloat(col) * 0.075) * k
                    let sy = (-0.72 + CGFloat(row) * 0.095) * k
                    var scale = Path()
                    scale.move(to: pt(sx, sy))
                    scale.addQuadCurve(to: pt(sx + 0.07 * k, sy), control: pt(sx + 0.035 * k, sy + 0.05 * k))
                    NoahPainter.stroke(&g, scale, hex(0x6D4A1C, 0.7), max(0.8, 0.012 * k))
                }
            }
        } else {
            NoahPainter.box(&g, -0.17 * k, -0.47 * k, 0.34 * k, 0.04 * k, metal.1, radius: 0.015 * k)
        }

        if armUp {
            NoahPainter.curve(&g, pt(0.06 * k, -0.68 * k), pt(0.26 * k, -0.70 * k), pt(0.30 * k, -0.96 * k), robe.1, 0.095 * k)
            NoahPainter.dot(&g, 0.31 * k, -0.99 * k, 0.04 * k, NP.skin)
        } else {
            NoahPainter.box(&g, 0.04 * k, -0.70 * k, 0.11 * k, 0.26 * k, robe.1, radius: 0.05 * k)
        }

        if let color = shield {
            let disc = CGRect(x: -0.01 * k, y: -0.73 * k, width: 0.42 * k, height: 0.42 * k)
            g.fill(Path(ellipseIn: disc), with: NoahPainter.vertical(color, hex(0x3A2418), from: disc.minY, to: disc.maxY))
            NoahPainter.dot(&g, 0.20 * k, -0.52 * k, 0.08 * k, metal.0)
            let ring = CGRect(x: 0.01 * k, y: -0.71 * k, width: 0.38 * k, height: 0.38 * k)
            g.stroke(Path(ellipseIn: ring), with: .color(metal.0), lineWidth: max(1.2, 0.02 * k))
        }

        // голова, шлем и гребень
        NoahPainter.oval(&g, -0.045 * k, -0.955 * k, 0.12 * k, 0.125 * k, NP.skin)
        var helmet = Path()
        helmet.move(to: pt(-0.095 * k, -0.89 * k))
        helmet.addQuadCurve(to: pt(0.015 * k, -1.08 * k), control: pt(-0.10 * k, -1.08 * k))
        helmet.addQuadCurve(to: pt(0.115 * k, -0.89 * k), control: pt(0.13 * k, -1.08 * k))
        helmet.addLine(to: pt(0.07 * k, -0.93 * k))
        helmet.addLine(to: pt(-0.05 * k, -0.93 * k))
        helmet.closeSubpath()
        g.fill(helmet, with: NoahPainter.vertical(metal.0, metal.1, from: -1.08 * k, to: -0.89 * k))
        var plume = Path()
        plume.move(to: pt(0.015 * k, -1.08 * k))
        plume.addQuadCurve(to: pt(-0.09 * k, -1.17 * k), control: pt(-0.02 * k, -1.20 * k))
        plume.addQuadCurve(to: pt(0, -1.07 * k), control: pt(-0.04 * k, -1.10 * k))
        plume.closeSubpath()
        g.fill(plume, with: .color(crest))
    }

    /// Венец над головой человека, нарисованного BaptismPainter.figure с тем же base, height, facing и lean
    static func crown(_ ctx: inout GraphicsContext, at base: CGPoint, height H: CGFloat, facing: CGFloat = 1, lean: CGFloat = 0) {
        var g = ctx
        g.translateBy(x: base.x, y: base.y)
        g.scaleBy(x: facing, y: 1)
        g.rotate(by: .radians(Double(lean)))
        let band = NoahPainter.polygon([
            pt(-0.085 * H, -1.03 * H), pt(-0.095 * H, -1.17 * H), pt(-0.045 * H, -1.10 * H), pt(0, -1.19 * H),
            pt(0.045 * H, -1.10 * H), pt(0.095 * H, -1.17 * H), pt(0.085 * H, -1.03 * H)
        ])
        g.fill(band, with: .color(hex(0xE8C050)))
        NoahPainter.dot(&g, 0, -1.06 * H, 0.014 * H, hex(0xD5454A))
    }

    // MARK: Две горы и долина

    /// Небо, две горы (слева Израиль, справа филистимляне) и долина с ручьём. yv — линия дна долины
    static func valley(_ ctx: inout GraphicsContext, _ s: NoahStage, yv: CGFloat, ambient: Double, time t: Double) {
        let left = s.left - 12
        let right = s.right + 12
        NoahPainter.sky(&ctx, s, hex(0x3D4C88), hex(0xE99A7E), hex(0xFFDC9E))
        let sunY = yv - 120 - CGFloat(nvEase(t / 10)) * 6
        NoahPainter.halo(&ctx, 195, sunY, radius: 190, color: hex(0xFFF0C4), alpha: 0.95)
        NoahPainter.dot(&ctx, 195, sunY, 15, hex(0xFFF6DC))
        NoahPainter.cloud(&ctx, 60 + CGFloat(t) * 2, 140, scale: 1.4, color: hex(0xF4C4B0), alpha: 0.6)
        NoahPainter.cloud(&ctx, 310 - CGFloat(t) * 2, 210, scale: 1.1, color: hex(0xF6CFAE), alpha: 0.5)
        NoahPainter.hills(&ctx, s, base: yv - 60, amplitude: 16, wave: 130, phase: 0.9, top: hex(0xC58F8C), bottom: hex(0x8A6678))

        var rightHill = Path()
        rightHill.move(to: pt(right, yv + 60))
        rightHill.addLine(to: pt(right, yv - 216))
        rightHill.addQuadCurve(to: pt(280, yv - 150), control: pt(336, yv - 250))
        rightHill.addQuadCurve(to: pt(170, yv + 4), control: pt(240, yv - 74))
        rightHill.addLine(to: pt(170, yv + 60))
        rightHill.closeSubpath()
        ctx.fill(rightHill, with: NoahPainter.vertical(hex(0xC29A62), hex(0x8A5F3C), from: yv - 230, to: yv + 60))

        var leftHill = Path()
        leftHill.move(to: pt(left, yv + 60))
        leftHill.addLine(to: pt(left, yv - 190))
        leftHill.addQuadCurve(to: pt(112, yv - 140), control: pt(50, yv - 230))
        leftHill.addQuadCurve(to: pt(222, yv + 4), control: pt(160, yv - 72))
        leftHill.addLine(to: pt(222, yv + 60))
        leftHill.closeSubpath()
        ctx.fill(leftHill, with: NoahPainter.vertical(hex(0x7A9A70), hex(0x486450), from: yv - 210, to: yv + 60))

        var brook = Path()
        brook.move(to: pt(120, yv + 60))
        brook.addQuadCurve(to: pt(196, yv + 4), control: pt(175, yv + 10))
        brook.addQuadCurve(to: pt(270, yv + 60), control: pt(214, yv + 10))
        brook.addLine(to: pt(240, yv + 60))
        brook.addQuadCurve(to: pt(196, yv + 20), control: pt(205, yv + 22))
        brook.addQuadCurve(to: pt(152, yv + 60), control: pt(184, yv + 22))
        brook.closeSubpath()
        ctx.fill(brook, with: .color(hex(0x8CC4D8, 0.85)))

        let floor = CGRect(x: left, y: yv + 44, width: right - left, height: s.bottom - (yv + 44))
        ctx.fill(Path(floor), with: NoahPainter.vertical(hex(0x98A864), hex(0x566A3A), from: floor.minY, to: floor.maxY))
        var edge = Path()
        edge.move(to: pt(left, yv + 44))
        edge.addQuadCurve(to: pt(196, yv + 30), control: pt(100, yv + 24))
        edge.addQuadCurve(to: pt(right, yv + 44), control: pt(300, yv + 24))
        NoahPainter.stroke(&ctx, edge, hex(0xB8C47A, 0.6), 2)
    }

    /// Стан Израиля на левой горе
    static func israelCamp(_ ctx: inout GraphicsContext, yv: CGFloat, ambient: Double) {
        let tents: [(CGFloat, CGFloat, CGFloat, CGFloat)] = [(46, -120, 64, 52), (118, -80, 58, 46), (20, -52, 70, 56), (96, -22, 62, 50)]
        for item in tents {
            tent(&ctx, x: item.0, y: yv + item.1, width: item.2, height: item.3, light: hex(0xE2D6B8), dark: hex(0xA69A78), flag: hex(0x4F78B8))
        }
        banner(&ctx, x: 70, y: yv - 138, height: 42, color: hex(0x3F6FB8), ambient: ambient)
        let guards: [(CGFloat, CGFloat)] = [(144, -40), (160, -22), (178, -8), (128, -60)]
        for (index, item) in guards.enumerated() {
            let sway = CGFloat(sin(ambient * 1.2 + Double(index))) * 0.6
            tiny(&ctx, x: item.0 + sway, y: yv + item.1, height: 22, body: hex(0x4E6A98), facing: 1, shield: hex(0x6A8FC0), helmet: hex(0xCDD3DC))
        }
        campfire(&ctx, x: 46, y: yv - 8, scale: 0.8, ambient: ambient)
    }

    /// Стан филистимлян на правой горе
    static func philistineCamp(_ ctx: inout GraphicsContext, yv: CGFloat, ambient: Double, soldiers: Bool = true) {
        let tents: [(CGFloat, CGFloat, CGFloat, CGFloat)] = [(338, -150, 74, 60), (264, -100, 62, 50), (360, -66, 70, 54), (292, -34, 62, 50)]
        for item in tents {
            tent(&ctx, x: item.0, y: yv + item.1, width: item.2, height: item.3, light: hex(0xC88A5A), dark: hex(0x8A5834), flag: hex(0xB9403A))
        }
        banner(&ctx, x: 318, y: yv - 170, height: 46, color: hex(0xB9403A), ambient: ambient)
        if soldiers {
            let guards: [(CGFloat, CGFloat)] = [(236, -46), (222, -26), (212, -10), (246, -66)]
            for (index, item) in guards.enumerated() {
                let sway = CGFloat(sin(ambient * 1.1 + Double(index) * 1.3)) * 0.6
                tiny(&ctx, x: item.0 + sway, y: yv + item.1, height: 22, body: hex(0xA8483A), facing: -1, shield: hex(0xC8884A), helmet: hex(0xD9A45A))
            }
        }
        campfire(&ctx, x: 372, y: yv - 14, scale: 0.8, ambient: ambient)
    }
}
