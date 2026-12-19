import SwiftUI

// MARK: - Мультфильм «Давид и Голиаф»: шесть сцен
// 0 войска друг против друга, 1 Голиаф вызывает на бой, 2 Давид у царя Саула, 3 пять гладких камней,
// 4 «во имя Господа», 5 камень, и великан падает.
// Каждая сцена — чистая функция времени: кадр определяется t (секунды с начала сцены) и ambient (часы для воды, света и мерцания).
// Числа те же, что в эскизах, которые утверждал владелец: поле 390×844, земля на 464, сцена поднята на NoahStage.lift.
// Никакой крови: стих об отсечённой голове (17:51) не взят, показаны падение великана и бегство.

enum DavidArt {

    static func render(scene: Int, time t: Double, ambient: Double, size: CGSize, in ctx: inout GraphicsContext) {
        guard size.width > 1, size.height > 1 else { return }
        let stage = NativityStage(size: size)
        let s = NoahStage(stage)

        // дальше рисуем в единицах эскиза
        var g = ctx
        let shiftX = stage.w / 2 - 195 * stage.u
        let shiftY = stage.ground - (NoahStage.ground + NoahStage.lift) * stage.u
        g.translateBy(x: shiftX, y: shiftY)
        g.scaleBy(x: stage.u, y: stage.u)

        switch scene {
        case 0: armies(&g, s, t, ambient)
        case 1: challenge(&g, s, t, ambient)
        case 2: atSaul(&g, s, t, ambient)
        case 3: stones(&g, s, t, ambient)
        case 4: faceToFace(&g, s, t, ambient)
        default: victory(&g, s, t, ambient)
        }
    }

    // MARK: Общее

    private static func c(_ v: UInt32, _ a: Double = 1) -> Color { BaptismPainter.hex(v, a) }

    private static func pt(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: x, y: y) }

    private static func rad(_ degrees: Double) -> CGFloat { CGFloat(degrees * Double.pi / 180) }

    private static func stageRect(_ s: NoahStage) -> CGRect {
        CGRect(x: s.left, y: s.top, width: s.right - s.left, height: s.bottom - s.top)
    }

    /// Точка на кривой Безье второго порядка
    private static func bezier(_ a: CGPoint, _ control: CGPoint, _ b: CGPoint, _ u: Double) -> CGPoint {
        let k = CGFloat(min(1, max(0, u)))
        let m = 1 - k
        return pt(m * m * a.x + 2 * m * k * control.x + k * k * b.x, m * m * a.y + 2 * m * k * control.y + k * k * b.y)
    }

    private static let goliathRobe = DavidPainter.philistineRobe
    private static let goliathMetal = DavidPainter.philistineMetal
    private static let goliathShield = BaptismPainter.hex(0x7A4A2A)
    private static let goliathCrest = BaptismPainter.hex(0xB9403A)
    private static let israelCrest = BaptismPainter.hex(0x3F6FB8)

    // MARK: 0. Войска друг против друга

    private static func armies(_ ctx: inout GraphicsContext, _ s: NoahStage, _ t: Double, _ amb: Double) {
        let tt = CGFloat(t)
        let yv: CGFloat = 410
        DavidPainter.valley(&ctx, s, yv: yv, ambient: amb, time: t)
        DavidPainter.israelCamp(&ctx, yv: yv, ambient: amb)
        DavidPainter.philistineCamp(&ctx, yv: yv, ambient: amb)
        DavidPainter.oak(&ctx, x: 188, y: yv + 38, scale: 0.9, ambient: amb)
        NoahPainter.bird(&ctx, at: pt(120 + tt * 4, 130), size: 8, flap: CGFloat(0.6 + 0.6 * sin(amb * 7)))
        NoahPainter.bird(&ctx, at: pt(280 - tt * 3, 100), size: 7, flap: CGFloat(0.6 + 0.6 * sin(amb * 7 + 1)))
        NoahPainter.bird(&ctx, at: pt(160 + tt * 4, 110), size: 6, flap: CGFloat(0.6 + 0.6 * sin(amb * 7 + 2)))

        // из стана выходит великан, за ним оруженосец
        let walkIn = nvEase(t / 8)
        let gx = nvLerp(440, 284, walkIn)
        let step: Double? = walkIn < 0.995 ? t * 3.2 : nil
        NoahPainter.oval(&ctx, gx - 48, 540, 96, 12, Color.black.opacity(0.22))
        DavidPainter.warrior(&ctx, x: gx, y: 552, height: 128, facing: -1, robe: goliathRobe, metal: goliathMetal, spear: true, shield: goliathShield, crest: goliathCrest, plate: true, step: step)
        DavidPainter.warrior(&ctx, x: gx + 56, y: 556, height: 62, facing: -1, robe: goliathRobe, metal: goliathMetal, spear: false, shield: c(0x8A5A32), crest: goliathCrest, step: step)
    }

    // MARK: 1. Голиаф вызывает на бой

    private static func challenge(_ ctx: inout GraphicsContext, _ s: NoahStage, _ t: Double, _ amb: Double) {
        let tt = CGFloat(t)
        let yv: CGFloat = 430
        NoahPainter.sky(&ctx, s, c(0x2A3356), c(0xC2707A), c(0xF6B47C))
        NoahPainter.halo(&ctx, 300, 300, radius: 220, color: c(0xFFD89A), alpha: 0.7)
        NoahPainter.cloud(&ctx, 60 + tt * 3, 120, scale: 1.8, color: c(0x7A4A6A), alpha: 0.8)
        NoahPainter.cloud(&ctx, 330 - tt * 3, 90, scale: 1.6, color: c(0x8A4E64), alpha: 0.7)
        NoahPainter.cloud(&ctx, 200 + tt * 2, 220, scale: 1.2, color: c(0xE29A78), alpha: 0.5)
        NoahPainter.hills(&ctx, s, base: yv - 40, amplitude: 16, wave: 120, phase: 0.4, top: c(0xA8727C), bottom: c(0x6E4A62))

        var slope = Path()
        slope.move(to: pt(s.left - 12, yv + 140))
        slope.addLine(to: pt(s.left - 12, yv - 150))
        slope.addQuadCurve(to: pt(120, yv - 100), control: pt(60, yv - 190))
        slope.addQuadCurve(to: pt(200, yv + 10), control: pt(164, yv - 50))
        slope.addLine(to: pt(200, yv + 140))
        slope.closeSubpath()
        ctx.fill(slope, with: NoahPainter.vertical(c(0x6A8A64), c(0x3E5844), from: yv - 190, to: yv + 140))
        let meadow = CGRect(x: s.left - 12, y: yv + 40, width: s.right - s.left + 24, height: s.bottom - (yv + 40))
        ctx.fill(Path(meadow), with: NoahPainter.vertical(c(0x8E9C5E), c(0x4C6034), from: meadow.minY, to: meadow.maxY))
        DavidPainter.banner(&ctx, x: 26, y: yv - 70, height: 40, color: israelCrest, ambient: amb)

        // израильтяне на склоне вжимают головы и вздрагивают; царь Саул среди них
        let soldiers: [(CGFloat, CGFloat, CGFloat, Double)] = [(34, 14, 66, 0.00), (92, 36, 70, 1.3), (150, 66, 74, 2.1)]
        for item in soldiers {
            let shake = CGFloat(sin(amb * 9 + item.3)) * 0.012
            DavidPainter.warrior(&ctx, x: item.0, y: yv + item.1, height: item.2, facing: 1, robe: DavidPainter.israelRobe, metal: DavidPainter.israelMetal, spear: true, shield: c(0x6A8FC0), lean: -0.10 + shake, crest: israelCrest)
        }
        BaptismPainter.figure(&ctx, .saul, at: pt(60, yv + 96), height: 86, arm: .both, lean: CGFloat(sin(amb * 9)) * 0.01)
        DavidPainter.crown(&ctx, at: pt(60, yv + 96), height: 86, lean: CGFloat(sin(amb * 9)) * 0.01)

        // Голиаф огромный: кричит, рука то поднята, то опущена; слова расходятся дугами
        NoahPainter.halo(&ctx, 280, 330, radius: 190, color: c(0xFFE0B0), alpha: 0.5)
        NoahPainter.oval(&ctx, 210, 556, 150, 14, Color.black.opacity(0.25))
        let shout = sin(t * 2.2) > 0
        DavidPainter.warrior(&ctx, x: 274, y: 566, height: 196, facing: -1, robe: goliathRobe, metal: goliathMetal, spear: true, shield: goliathShield, lean: CGFloat(sin(amb * 1.1)) * 0.01, crest: goliathCrest, armUp: shout, plate: true)
        DavidPainter.warrior(&ctx, x: 368, y: 556, height: 84, facing: -1, robe: goliathRobe, metal: goliathMetal, spear: false, shield: c(0x8A5A32), crest: goliathCrest)
        for i in 0..<3 {
            let phase = (amb * 0.7 + Double(i) / 3).truncatingRemainder(dividingBy: 1)
            let r = 24 + 110 * CGFloat(phase)
            var arc = Path()
            arc.move(to: pt(250 - r * 0.87, 392 - r * 0.5))
            arc.addQuadCurve(to: pt(250 - r * 0.87, 392 + r * 0.5), control: pt(250 - r * 1.3, 392))
            NoahPainter.stroke(&ctx, arc, c(0xFFF0D0, 0.55 * (1 - phase)), 3)
        }
    }

    // MARK: 2. Давид у царя Саула

    private static func atSaul(_ ctx: inout GraphicsContext, _ s: NoahStage, _ t: Double, _ amb: Double) {
        let wallArea = Path(stageRect(s))
        let wallGradient = Gradient(stops: [
            Gradient.Stop(color: c(0x3A2A3C), location: 0),
            Gradient.Stop(color: c(0x6A4A48), location: 0.5),
            Gradient.Stop(color: c(0x3A2A22), location: 1)
        ])
        ctx.fill(wallArea, with: .linearGradient(wallGradient, startPoint: pt(0, s.top), endPoint: pt(0, s.bottom)))

        // вход в шатёр справа: за ним рассвет и стан
        let doorRight = max(400, s.right + 10)
        var doorway = Path()
        doorway.move(to: pt(232, 100))
        doorway.addQuadCurve(to: pt(doorRight, 120), control: pt(330, 20))
        doorway.addLine(to: pt(doorRight, 600))
        doorway.addLine(to: pt(232, 600))
        doorway.closeSubpath()
        var outside = ctx
        outside.clip(to: doorway)
        let dawn = Gradient(stops: [
            Gradient.Stop(color: c(0x6A8AC8), location: 0),
            Gradient.Stop(color: c(0xF2B88A), location: 0.5),
            Gradient.Stop(color: c(0xFFE0A8), location: 1)
        ])
        outside.fill(Path(CGRect(x: 232, y: 20, width: doorRight - 232, height: 580)), with: .linearGradient(dawn, startPoint: pt(0, 20), endPoint: pt(0, 600)))
        NoahPainter.hills(&outside, s, base: 392, amplitude: 14, wave: 70, phase: 0.8, top: c(0x9A7288), bottom: c(0x6A4A60))
        NoahPainter.hills(&outside, s, base: 440, amplitude: 8, wave: 90, phase: 1.9, top: c(0x8E9A64), bottom: c(0x566A3C))
        DavidPainter.tent(&outside, x: 310, y: 450, width: 40, height: 34, light: c(0xD8C8A8), dark: c(0xA89878))
        DavidPainter.tent(&outside, x: 352, y: 462, width: 34, height: 28, light: c(0xD8C8A8), dark: c(0xA89878))
        NoahPainter.smoke(&outside, at: pt(330, 446), scale: 0.3, ambient: amb, alpha: 0.6)

        // полотнища шатра
        var curtain = Path()
        curtain.move(to: pt(s.left - 12, s.top - 10))
        curtain.addLine(to: pt(260, s.top - 10))
        curtain.addLine(to: pt(232, 100))
        curtain.addLine(to: pt(240, 600))
        curtain.addLine(to: pt(s.left - 12, 600))
        curtain.closeSubpath()
        ctx.fill(curtain, with: NoahPainter.vertical(c(0x8A4A3A), c(0x4A2622), from: s.top, to: 600))
        var lintel = Path()
        lintel.move(to: pt(232, 100))
        lintel.addLine(to: pt(260, s.top - 10))
        lintel.addLine(to: pt(doorRight, s.top - 10))
        lintel.addLine(to: pt(doorRight, 120))
        lintel.addQuadCurve(to: pt(232, 100), control: pt(330, 20))
        lintel.closeSubpath()
        ctx.fill(lintel, with: NoahPainter.vertical(c(0x8A4A3A), c(0x4A2622), from: s.top, to: 120))
        for i in 0..<7 {
            NoahPainter.line(&ctx, pt(18 + CGFloat(i) * 36, s.top), pt(12 + CGFloat(i) * 34, 600), c(0xC88A58, 0.16), 1.6)
        }
        NoahPainter.line(&ctx, pt(232, 100), pt(236, 600), c(0xE8C870), 6)
        NoahPainter.curve(&ctx, pt(232, 100), pt(330, 20), pt(doorRight, 120), c(0xE8C870), 6)

        // лампа
        NoahPainter.line(&ctx, pt(151, s.top), pt(151, 150), c(0xD8B868), 2)
        NoahPainter.oval(&ctx, 138, 146, 26, 18, c(0xE8C050))
        NoahPainter.halo(&ctx, 151, 160, radius: 120, color: c(0xFFD88A), alpha: 0.55 + 0.1 * sin(amb * 9))
        var flame = Path()
        flame.move(to: pt(151, 144))
        flame.addQuadCurve(to: pt(151, 124), control: pt(146, 134))
        flame.addQuadCurve(to: pt(151, 144), control: pt(156, 134))
        ctx.fill(flame, with: .color(c(0xFFF2B0)))

        // ковёр
        let carpet = CGRect(x: s.left - 12, y: 440, width: s.right - s.left + 24, height: s.bottom - 440)
        ctx.fill(Path(carpet), with: NoahPainter.vertical(c(0x8A3A3A), c(0x4A1C24), from: 440, to: 640))
        NoahPainter.line(&ctx, pt(s.left - 12, 462), pt(s.right + 12, 462), c(0xE8C870, 0.6), 3)
        NoahPainter.line(&ctx, pt(s.left - 12, 530), pt(s.right + 12, 530), c(0xE8C870, 0.6), 3)

        // стража за царём
        DavidPainter.warrior(&ctx, x: 300, y: 520, height: 96, facing: -1, robe: DavidPainter.israelRobe, metal: DavidPainter.israelMetal, spear: true, crest: israelCrest)
        DavidPainter.warrior(&ctx, x: 346, y: 526, height: 90, facing: -1, robe: DavidPainter.israelRobe, metal: DavidPainter.israelMetal, spear: true, crest: israelCrest)

        // Саул слушает и отвечает рукой; Давид говорит и показывает вперёд
        let kingArm: BaptismArm = sin(t * 1.0) > 0.3 ? .up : .front
        BaptismPainter.figure(&ctx, .saul, at: pt(262, 548), height: 150, facing: -1, arm: kingArm)
        DavidPainter.crown(&ctx, at: pt(262, 548), height: 150, facing: -1)
        let davidArm: BaptismArm = sin(t * 1.4 + 1) > 0 ? .up : .front
        BaptismPainter.figure(&ctx, .david, at: pt(112, 560), height: 102, arm: davidArm, lean: CGFloat(sin(amb * 0.8)) * 0.01)
        NoahPainter.curve(&ctx, pt(130, 500), pt(142, 530), pt(132, 554), c(0xCAA86A), 2.4)

        // мысль Давида: лев и овца, из которых Господь его избавил
        let pop = nvEase((t - 1.5) / 1.0)
        if pop > 0.01 {
            var thought = ctx
            thought.opacity = pop
            NoahPainter.dot(&thought, 80, 250, 66, Color.white.opacity(0.20))
            NoahPainter.dot(&thought, 100, 332, 13, Color.white.opacity(0.20))
            NoahPainter.dot(&thought, 112, 362, 7, Color.white.opacity(0.20))
            NoahPainter.lion(&thought, at: pt(48, 282), length: 80, mane: true, walk: amb * 2.4)
            NativityPainter.sheep(&thought, at: pt(110, 290), size: 46, facing: 1, lying: false, ambient: amb)
        }
    }

    // MARK: 3. Пять гладких камней

    private static func stones(_ ctx: inout GraphicsContext, _ s: NoahStage, _ t: Double, _ amb: Double) {
        let tt = CGFloat(t)
        NoahPainter.sky(&ctx, s, c(0x5A86C8), c(0xBCD3E6), c(0xFDECC8))
        NoahPainter.halo(&ctx, 310, 120, radius: 160, color: c(0xFFF6D8), alpha: 0.8)
        NoahPainter.dot(&ctx, 310, 120, 14, c(0xFFFBE8))
        NoahPainter.cloud(&ctx, 80 + tt * 2, 90, scale: 1.2, color: .white, alpha: 0.85)
        NoahPainter.cloud(&ctx, 290 - tt * 2, 190, scale: 0.9, color: .white, alpha: 0.7)
        NoahPainter.hills(&ctx, s, base: 300, amplitude: 14, wave: 120, phase: 0.7, top: c(0xB0B8C8), bottom: c(0x8A94AA))
        // далёкие станы
        DavidPainter.tent(&ctx, x: 40, y: 306, width: 26, height: 20, light: c(0xE2D6B8), dark: c(0xA69A78))
        DavidPainter.tent(&ctx, x: 70, y: 310, width: 22, height: 18, light: c(0xE2D6B8), dark: c(0xA69A78))
        DavidPainter.tent(&ctx, x: 330, y: 300, width: 26, height: 20, light: c(0xC88A5A), dark: c(0x8A5834))
        DavidPainter.tent(&ctx, x: 358, y: 306, width: 22, height: 18, light: c(0xC88A5A), dark: c(0x8A5834))
        NoahPainter.hills(&ctx, s, base: 370, amplitude: 18, wave: 100, phase: 2.4, top: c(0x9BB874), bottom: c(0x5C8450))
        let meadow = CGRect(x: s.left - 12, y: 390, width: s.right - s.left + 24, height: s.bottom - 390)
        ctx.fill(Path(meadow), with: NoahPainter.vertical(c(0x8CB060), c(0x4C7A3A), from: 390, to: s.bottom))
        DavidPainter.oak(&ctx, x: 54, y: 402, scale: 0.8, ambient: amb)
        DavidPainter.oak(&ctx, x: 344, y: 396, scale: 0.7, ambient: amb)

        // овцы Давида пасутся
        NativityPainter.sheep(&ctx, at: pt(150, 434 + CGFloat(sin(amb * 1.3)) * 0.8), size: 40, facing: 1, lying: false, ambient: amb)
        NativityPainter.sheep(&ctx, at: pt(206, 446), size: 32, facing: -1, lying: false, ambient: amb + 1)

        // ручей наискосок
        let right = s.right + 12
        let left = s.left - 12
        var brook = Path()
        brook.move(to: pt(left, 450))
        brook.addQuadCurve(to: pt(250, 450), control: pt(120, 410))
        brook.addQuadCurve(to: pt(right, 470), control: pt(340, 480))
        brook.addLine(to: pt(right, 590))
        brook.addQuadCurve(to: pt(240, 550), control: pt(330, 590))
        brook.addQuadCurve(to: pt(left, 540), control: pt(120, 510))
        brook.closeSubpath()
        ctx.fill(brook, with: NoahPainter.vertical(c(0xA8E0EE), c(0x4A98B8), from: 410, to: 590))
        let drift = CGFloat(amb * 6).truncatingRemainder(dividingBy: 40)
        let ripple: [(CGFloat, CGFloat, CGFloat)] = [(20, 476, 60), (170, 460, 64), (280, 508, 56)]
        for item in ripple {
            var line = Path()
            line.move(to: pt(item.0 + drift, item.1))
            line.addQuadCurve(to: pt(item.0 + drift + item.2, item.1), control: pt(item.0 + drift + item.2 / 2, item.1 - 8))
            NoahPainter.stroke(&ctx, line, Color.white.opacity(0.6), 2)
        }
        BaptismPainter.sparkles(&ctx, s, ambient: amb, count: 18, y0: 450, y1: 570, seed: 5, alpha: 0.7)

        // плоский камень, на нём пять гладких камней; они вспыхивают по одному и уходят в сумку
        BaptismPainter.rock(&ctx, x: 24, y: 538, width: 200, height: 44, top: c(0xD6C8B0), bottom: c(0x8A7860))
        let spots: [(CGFloat, CGFloat, CGFloat, CGFloat, UInt32)] = [
            (52, 510, 17, 11, 0xD8D4CC), (90, 504, 16, 10, 0xC9C8D2), (126, 508, 18, 11, 0xE0D6C4), (162, 502, 15, 10, 0xCFD2D8), (196, 508, 16, 11, 0xD8CFC0)
        ]
        let bag = pt(258, 542)
        for (index, item) in spots.enumerated() {
            let flash = nvEase((t - 1.0 - Double(index) * 0.9) / 0.8)
            let hop = nvEase((t - 6.4 - Double(index) * 0.75) / 0.8)
            if hop >= 1 { continue }
            var spot = pt(item.0, item.1)
            if hop > 0 {
                spot = pt(nvLerp(item.0, bag.x, hop), nvLerp(item.1, bag.y, hop) - 40 * CGFloat(sin(hop * Double.pi)))
            }
            NoahPainter.halo(&ctx, spot.x, spot.y, radius: 34, color: c(0xFFF3B8), alpha: 0.15 + 0.65 * flash * (1 - hop))
            let rect = CGRect(x: spot.x - item.2, y: spot.y - item.3, width: item.2 * 2, height: item.3 * 2)
            ctx.fill(Path(ellipseIn: rect), with: NoahPainter.vertical(c(item.4), c(0x8F8A82), from: rect.minY, to: rect.maxY))
            NoahPainter.oval(&ctx, spot.x - item.2 * 0.5, spot.y - item.3 * 0.7, item.2 * 0.7, item.3 * 0.5, Color.white.opacity(0.45))
        }

        // пастушья сумка: когда камни в ней, она светится
        var pouch = Path()
        pouch.move(to: pt(232, 546))
        pouch.addQuadCurve(to: pt(270, 520), control: pt(244, 516))
        pouch.addQuadCurve(to: pt(286, 554), control: pt(290, 526))
        pouch.closeSubpath()
        let filled = nvEase((t - 9.5) / 1.5)
        NoahPainter.halo(&ctx, 260, 536, radius: 40, color: c(0xFFF3B8), alpha: 0.7 * filled)
        ctx.fill(pouch, with: NoahPainter.vertical(c(0xA4743E), c(0x5E3C1E), from: 516, to: 554))
        NoahPainter.curve(&ctx, pt(240, 530), pt(262, 518), pt(280, 532), c(0xE8C870), 2)

        // Давид приходит с посохом и склоняется к камням, пока выбирает
        let arrive = nvEase(t / 2.5)
        let pace: Double? = arrive < 0.995 ? t * 4.0 : nil
        let pick = 0.5 + 0.5 * sin(t * 1.6)
        let bend: CGFloat = arrive < 0.995 ? 0 : 0.05 + 0.07 * CGFloat(pick)
        BaptismPainter.figure(&ctx, .david, at: pt(nvLerp(400, 322, arrive), 560), height: 128, facing: -1, arm: .front, walk: pace, lean: bend)
        NoahPainter.curve(&ctx, pt(298, 500), pt(290, 534), pt(302, 558), c(0xCAA86A), 2.6)
    }

    // MARK: 4. Во имя Господа

    private static func faceToFace(_ ctx: inout GraphicsContext, _ s: NoahStage, _ t: Double, _ amb: Double) {
        let yv: CGFloat = 390
        DavidPainter.valley(&ctx, s, yv: yv, ambient: amb, time: t)
        DavidPainter.israelCamp(&ctx, yv: yv, ambient: amb)
        DavidPainter.philistineCamp(&ctx, yv: yv, ambient: amb)
        // свет на Давида сверху
        let glow = nvEase((t - 0.5) / 2)
        BaptismPainter.ray(&ctx, from: pt(98, s.top), left: 30, right: 180, to: 600, color: c(0xFFF0B8), alpha: 0.22 * glow)
        NoahPainter.halo(&ctx, 98, 470, radius: 110, color: c(0xFFF0C0), alpha: 0.65 * glow)

        // Голиаф: большой, слегка покачивается
        NoahPainter.oval(&ctx, 220, 528, 150, 14, Color.black.opacity(0.25))
        DavidPainter.warrior(&ctx, x: 290, y: 540, height: 208, facing: -1, robe: goliathRobe, metal: goliathMetal, spear: true, shield: goliathShield, lean: CGFloat(sin(amb * 0.9)) * 0.008, crest: goliathCrest, plate: true)

        // Давид маленький и спокойный; праща вращается над головой
        NoahPainter.oval(&ctx, 40, 546, 100, 12, Color.black.opacity(0.25))
        BaptismPainter.figure(&ctx, .david, at: pt(92, 552), height: 104, arm: .up)
        let hand = pt(92 + 0.31 * 104, 552 - 0.93 * 104 - 4)
        let center = pt(hand.x, hand.y - 12)
        let loop = Path(ellipseIn: CGRect(x: center.x - 34, y: center.y - 12, width: 68, height: 24))
        ctx.stroke(loop, with: .color(c(0xE8D298, 0.9)), style: StrokeStyle(lineWidth: 2.4, lineCap: .round, dash: [7, 5], dashPhase: CGFloat(amb * 50)))
        let spin = amb * 12
        NoahPainter.dot(&ctx, center.x + 34 * CGFloat(cos(spin)), center.y + 12 * CGFloat(sin(spin)), 4.2, c(0xD8D4CC))
    }

    // MARK: 5. Камень, и великан падает

    private static func victory(_ ctx: inout GraphicsContext, _ s: NoahStage, _ t: Double, _ amb: Double) {
        let yv: CGFloat = 390
        DavidPainter.valley(&ctx, s, yv: yv, ambient: amb, time: t)
        DavidPainter.israelCamp(&ctx, yv: yv, ambient: amb)
        DavidPainter.philistineCamp(&ctx, yv: yv, ambient: amb, soldiers: false)
        let joy = nvEase((t - 2.0) / 2.0)
        BaptismPainter.ray(&ctx, from: pt(195, yv - 120), left: 60, right: 330, to: s.top, color: c(0xFFF6C8), alpha: 0.06 + 0.10 * joy)
        NoahPainter.halo(&ctx, 195, yv - 120, radius: 240, color: c(0xFFF0C0), alpha: 0.35 + 0.25 * joy)

        // бросок: камень летит по дуге от пращи до лба великана
        let hit = 1.7
        let flight = (t - 0.3) / (hit - 0.3)
        let start = pt(124, 458)
        let target = pt(300, 392)
        // падение вперёд, на лицо: сначала медленно, потом быстрее
        let fall = nvClamp((t - hit) / 1.7)
        let tip = fall * fall
        let lean = rad(56 * tip)

        NoahPainter.oval(&ctx, 150 + CGFloat(tip) * 10, 540, 190, 16, Color.black.opacity(0.22))
        DavidPainter.warrior(&ctx, x: 304, y: 546, height: 170, facing: -1, robe: goliathRobe, metal: goliathMetal, spear: false, shield: nil, lean: lean, crest: goliathCrest, plate: true)
        // копьё осталось лежать на земле
        let dropped = nvEase((t - hit - 0.4) / 1.0)
        if dropped > 0.01 {
            NoahPainter.line(&ctx, pt(120, 562), pt(236, 548), c(0x6A4630, dropped), 3.4)
            ctx.fill(NoahPainter.polygon([pt(112, 563), pt(126, 557), pt(126, 568)]), with: .color(c(0xCFD5DE, dropped)))
        }
        // щит отлетает в сторону и катится
        let roll = nvEase((t - hit) / 1.4)
        let shieldPos = pt(nvLerp(322, 352, roll), nvLerp(492, 536, roll) - 36 * CGFloat(sin(roll * Double.pi)))
        let shieldRect = CGRect(x: shieldPos.x - 32, y: shieldPos.y - 32, width: 64, height: 64)
        ctx.fill(Path(ellipseIn: shieldRect), with: NoahPainter.vertical(goliathShield, c(0x3A2418), from: shieldRect.minY, to: shieldRect.maxY))
        NoahPainter.dot(&ctx, shieldPos.x, shieldPos.y, 12, goliathMetal.0)

        // пыль от падения
        let dust = CGFloat(nvEase((t - hit - 0.9) / 1.2))
        let dustFade = max(0, 1 - Double(dust) * 0.9)
        let puffs: [(CGFloat, CGFloat, CGFloat)] = [(-10, 0, 24), (20, 6, 20), (-34, 10, 16), (56, 2, 16)]
        if dust > 0 {
            for puff in puffs {
                NoahPainter.dot(&ctx, 210 + puff.0 - dust * 10, 540 + puff.1 - dust * 18, puff.2 * (0.6 + dust * 0.6), c(0xEFE0C4, 0.5 * dustFade))
            }
        }

        // камень в полёте и вспышка попадания
        if flight > 0 && flight < 1 {
            for i in 0..<5 {
                let back = bezier(start, pt(210, 330), target, flight - Double(i) * 0.05)
                NoahPainter.dot(&ctx, back.x, back.y, 2.4 - CGFloat(i) * 0.3, Color.white.opacity(0.55 - Double(i) * 0.1))
            }
            let rock = bezier(start, pt(210, 330), target, flight)
            NoahPainter.dot(&ctx, rock.x, rock.y, 4.6, c(0xD8D4CC))
        }
        let flash = max(0, 1 - abs(t - hit - 0.1) / 0.5)
        if flash > 0.01 {
            NoahPainter.halo(&ctx, target.x, target.y, radius: 46, color: c(0xFFF3B8), alpha: flash)
            var star = Path()
            for i in 0..<8 {
                let a = Double(i) * Double.pi / 4
                let r: CGFloat = i % 2 == 0 ? 22 : 8
                let p = pt(target.x + r * CGFloat(cos(a)), target.y + r * CGFloat(sin(a)))
                if i == 0 { star.move(to: p) } else { star.addLine(to: p) }
            }
            star.closeSubpath()
            ctx.fill(star, with: .color(c(0xFFF3B8, 0.9 * flash)))
        }

        // Давид: рука поднята до броска, потом вытянута вперёд
        let davidArm: BaptismArm = t < 0.8 ? .up : .front
        BaptismPainter.figure(&ctx, .david, at: pt(62, 556), height: 104, arm: davidArm)

        // филистимляне бегут вправо и уходят за край
        let run = nvEase((t - 2.0) / 7)
        let fleeing: [(CGFloat, CGFloat)] = [(332, 440), (352, 476), (310, 456), (366, 420)]
        for (index, item) in fleeing.enumerated() {
            let go = run * 150
            let hop: CGFloat = (run > 0 && run < 1) ? CGFloat(abs(sin(t * 7 + Double(index)))) * 3 : 0
            DavidPainter.tiny(&ctx, x: item.0 + CGFloat(go), y: item.1 - hop, height: 24, body: c(0xA8483A), facing: 1, shield: c(0xC8884A), helmet: c(0xD9A45A), alpha: 0.95)
        }
        for i in 0..<2 {
            let dustPuff = CGFloat(run) * 24
            NoahPainter.dot(&ctx, 306 - dustPuff * 0.2 + CGFloat(i) * 30, 500 - CGFloat(i) * 20, 7, c(0xEFE0C4, 0.3 * (1 - run)))
        }

        // израильтяне поднимают руки и копья, когда великан упал
        let cheering: Double? = t > 2.4 ? amb * 6 : nil
        let crowd: [(CGFloat, CGFloat)] = [(124, 470), (156, 488), (32, 484), (108, 512)]
        for (index, item) in crowd.enumerated() {
            let phase = cheering.map { $0 + Double(index) * 1.4 }
            DavidPainter.tiny(&ctx, x: item.0, y: item.1, height: 26, body: c(0x4E6A98), facing: 1, shield: c(0x6A8FC0), helmet: c(0xCDD3DC), cheer: phase)
        }

        NoahPainter.bird(&ctx, at: pt(80 + CGFloat(t) * 3, 120), size: 8, flap: CGFloat(0.6 + 0.6 * sin(amb * 7)))
        NoahPainter.bird(&ctx, at: pt(120 + CGFloat(t) * 3, 90), size: 6.5, flap: CGFloat(0.6 + 0.6 * sin(amb * 7 + 1)))
        NoahPainter.bird(&ctx, at: pt(330 - CGFloat(t) * 3, 160), size: 7, flap: CGFloat(0.6 + 0.6 * sin(amb * 7 + 2)))
    }
}
