import SwiftUI

// MARK: - Мультфильм «Ноев ковчег»: семь сцен
// 0 постройка, 1 звери входят по паре, 2 потоп, 3 ковчег на водах, 4 горы Араратские, 5 голубь, 6 радуга.
// Каждая сцена — чистая функция времени: кадр определяется t (секунды с начала сцены) и ambient (часы для волн, дождя и мерцания).

enum NoahArt {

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
        case 0: building(&g, s, t, ambient)
        case 1: boarding(&g, s, t, ambient)
        case 2: flood(&g, s, t, ambient)
        case 3: drifting(&g, s, t, ambient)
        case 4: resting(&g, s, t, ambient)
        case 5: dove(&g, s, t, ambient)
        default: covenant(&g, s, t, ambient)
        }
    }

    private static let G = NoahStage.ground

    private static func pt(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: x, y: y) }

    /// Дробная часть: движение по кругу от 0 до 1
    private static func cycle(_ x: Double) -> Double { x - floor(x) }

    // MARK: 0. Постройка ковчега

    private static func building(_ ctx: inout GraphicsContext, _ s: NoahStage, _ t: Double, _ amb: Double) {
        let tt = CGFloat(t)
        NoahPainter.sky(&ctx, s, NP.rgb(44, 50, 112), NP.rgb(154, 106, 156), NP.rgb(246, 189, 126))

        // свет сверху разгорается, пока звучит повеление
        let light = nvEase((t - 0.3) / 3)
        NoahPainter.halo(&ctx, 322, 236, radius: 140, color: NP.rgb(255, 240, 196), alpha: 0.55 + 0.40 * light)
        NoahPainter.dot(&ctx, 322, 236, 13, NP.rgb(255, 248, 224))
        let rays: [CGFloat] = [-210, -120, -40]
        for (index, dx) in rays.enumerated() {
            let shimmer = 0.85 + 0.15 * sin(amb * 1.3 + Double(index) * 2)
            let ray = NoahPainter.polygon([pt(318, 240), pt(274 + dx, G), pt(326 + dx, G)])
            ctx.fill(ray, with: .color(NP.rgb(255, 233, 174, 0.12 * light * shimmer)))
        }
        NoahPainter.cloud(&ctx, 90 + tt * 3, 150, scale: 0.9, color: NP.rgb(233, 183, 180), alpha: 0.55)
        NoahPainter.cloud(&ctx, 340 - tt * 2, 210, scale: 0.7, color: NP.rgb(242, 201, 166), alpha: 0.5)

        NoahPainter.hills(&ctx, s, base: G - 66, amplitude: 22, wave: 88, phase: 1.4, top: NP.rgb(162, 113, 143), bottom: NP.rgb(108, 74, 110))
        NoahPainter.hills(&ctx, s, base: G - 22, amplitude: 14, wave: 70, phase: 3.0, top: NP.rgb(119, 80, 106), bottom: NP.rgb(74, 52, 80))
        NoahPainter.hills(&ctx, s, base: G + 16, amplitude: 6, wave: 90, phase: 0.5, top: NP.rgb(138, 98, 72), bottom: NP.rgb(62, 44, 36))

        // обшивка растёт доска за доской
        let built = 0.50 + 0.24 * nvEase((t - 1) / 10)
        NoahPainter.ark(&ctx, x: 196, y: G + 44, width: 306, height: 104, door: .absent, lit: false, built: CGFloat(built))

        // подпорки и лестница
        let props: [CGFloat] = [74, 118, 282, 326]
        for x in props {
            let lean: CGFloat = x < 195 ? -12 : 12
            NoahPainter.line(&ctx, pt(x, G + 20), pt(x + lean, G + 58), NP.rgb(107, 71, 44), 5)
        }
        let wood = NP.rgb(140, 92, 52)
        NoahPainter.line(&ctx, pt(286, G + 58), pt(262, G - 66), wood, 4)
        NoahPainter.line(&ctx, pt(306, G + 58), pt(282, G - 66), wood, 4)
        for i in 0..<7 {
            let step = CGFloat(i)
            let x = 283 - step * 3.4
            let y = G + 42 - step * 16
            NoahPainter.line(&ctx, pt(x, y), pt(x + 20, y), wood, 3)
        }

        // брёвна
        let logs: [(CGFloat, CGFloat)] = [(22, 74), (46, 74), (34, 58)]
        for log in logs {
            NoahPainter.dot(&ctx, log.0, G + log.1, 12, wood)
            NoahPainter.dot(&ctx, log.0, G + log.1, 7, NP.rgb(200, 154, 98))
        }

        // Ной смотрит на свет, сыновья несут доску к ковчегу
        NoahPainter.figure(&ctx, .noahWithStaff, at: pt(112, G + 92), height: 92, beard: true)
        let carry = nvEase((t - 0.5) / 6)
        let dx = nvLerp(-34, 0, carry)
        let pace: Double? = carry < 0.995 ? t * 4.2 : nil
        NoahPainter.figure(&ctx, .noahSonGreen, at: pt(190 + dx, G + 90), height: 74, arm: .front, walk: pace)
        NoahPainter.figure(&ctx, .noahSonBlue, at: pt(268 + dx, G + 92), height: 74, facing: -1, arm: .front, walk: pace)
        NoahPainter.box(&ctx, 196 + dx, G + 44, 66, 7, NP.rgb(216, 165, 102), radius: 2)

        // котёл со смолой
        NativityPainter.fire(&ctx, at: pt(346, G + 90), size: 16, ambient: amb)
        var pot = Path()
        pot.move(to: pt(332, G + 66))
        pot.addLine(to: pt(360, G + 66))
        pot.addQuadCurve(to: pt(346, G + 88), control: pt(358, G + 88))
        pot.addQuadCurve(to: pt(332, G + 66), control: pt(334, G + 88))
        pot.closeSubpath()
        ctx.fill(pot, with: .color(NP.rgb(46, 38, 34)))
        NoahPainter.smoke(&ctx, at: pt(346, G + 60), scale: 0.55, ambient: amb, alpha: 0.7)
    }

    // MARK: 1. Звери входят по паре

    private static func boarding(_ ctx: inout GraphicsContext, _ s: NoahStage, _ t: Double, _ amb: Double) {
        NoahPainter.sky(&ctx, s, NP.rgb(61, 95, 158), NP.rgb(143, 169, 200), NP.rgb(244, 210, 154))
        NoahPainter.halo(&ctx, 70, 150, radius: 130, color: NP.rgb(255, 242, 200), alpha: 0.8)
        // собираются тучи
        let coming = CGFloat(1 - nvEase(t / 12)) * 90
        NoahPainter.cloud(&ctx, 300 + coming, 112, scale: 1.5, color: NP.rgb(111, 120, 152), alpha: 0.8)
        NoahPainter.cloud(&ctx, 372 + coming, 160, scale: 1.1, color: NP.rgb(95, 103, 134), alpha: 0.8)
        NoahPainter.cloud(&ctx, 214 + coming * 1.6, 150, scale: 0.8, color: NP.rgb(152, 160, 186), alpha: 0.6)

        NoahPainter.hills(&ctx, s, base: G - 70, amplitude: 20, wave: 92, phase: 0.8, top: NP.rgb(140, 147, 166), bottom: NP.rgb(102, 112, 136))
        NoahPainter.hills(&ctx, s, base: G - 26, amplitude: 14, wave: 66, phase: 2.6, top: NP.rgb(126, 138, 94), bottom: NP.rgb(86, 100, 63))
        NoahPainter.hills(&ctx, s, base: G + 14, amplitude: 6, wave: 80, phase: 1.0, top: NP.rgb(154, 130, 80), bottom: NP.rgb(67, 52, 31))

        NoahPainter.ark(&ctx, x: 292, y: G + 6, width: 250, height: 116, door: .open, lit: true)

        // трап к двери
        let ramp = NoahPainter.polygon([pt(312, G - 56), pt(344, G - 56), pt(300, G + 34), pt(238, G + 34)])
        ctx.fill(ramp, with: NoahPainter.vertical(NP.rgb(200, 150, 96), NP.rgb(138, 96, 56), from: G - 56, to: G + 34))
        for i in 1..<6 {
            let f = CGFloat(i) / 6
            let y = G - 56 + 90 * f
            NoahPainter.line(&ctx, pt(312 - 74 * f, y), pt(344 - 44 * f, y), NP.rgb(107, 71, 44, 0.8), 2.5)
        }

        // птицы летят парами
        let birds: [(CGFloat, CGFloat, CGFloat)] = [(70, 190, 9), (96, 205, 8), (140, 170, 7), (166, 183, 6.5)]
        for (index, item) in birds.enumerated() {
            let x = item.0 + CGFloat(t) * 11
            let flap = CGFloat(0.6 + 0.6 * sin(amb * 7 + Double(index)))
            NoahPainter.bird(&ctx, at: pt(x, item.1), size: item.2, flap: flap)
        }

        // дальний ряд: жирафы и слоны
        let back = nvEase(t / 10)
        let backShift = CGFloat(back - 1) * 130
        let backWalk: Double? = back < 0.995 ? t * 4.4 : nil
        NoahPainter.giraffe(&ctx, at: pt(38 + backShift, G + 10), length: 64, fur: NP.rgb(204, 150, 72), walk: backWalk)
        NoahPainter.giraffe(&ctx, at: pt(80 + backShift, G + 18), length: 76, fur: NP.rgb(228, 172, 86), walk: backWalk.map { $0 + 1.3 })
        NoahPainter.elephant(&ctx, at: pt(138 + backShift, G + 14), length: 62, skin: NP.rgb(127, 131, 156), dark: NP.rgb(85, 88, 113), walk: backWalk.map { $0 + 0.6 })
        NoahPainter.elephant(&ctx, at: pt(198 + backShift, G + 24), length: 76, skin: NP.rgb(143, 147, 173), dark: NP.rgb(98, 101, 127), walk: backWalk.map { $0 + 2.0 })

        // пара ослов поднимается по трапу и скрывается за дверью
        let climb = cycle(t * 0.085 + 0.30)
        climbingDonkey(&ctx, progress: cycle(climb + 0.20), walk: t * 5)
        climbingDonkey(&ctx, progress: climb, walk: t * 5 + 1.6)

        NoahPainter.figure(&ctx, .noahWithStaff, at: pt(368, G + 22), height: 80, facing: -1, beard: true)

        // ближний ряд: львы, овцы, верблюды
        let front = nvEase(t / 9)
        let frontShift = CGFloat(front - 1) * 190
        let frontWalk: Double? = front < 0.995 ? t * 5 : nil
        NoahPainter.lion(&ctx, at: pt(50 + frontShift, G + 66), length: 58, mane: true, walk: frontWalk)
        NoahPainter.lion(&ctx, at: pt(122 + frontShift, G + 70), length: 52, mane: false, walk: frontWalk.map { $0 + 1.1 })
        let hop: CGFloat = frontWalk == nil ? 0 : CGFloat(abs(sin(t * 6))) * 2.5
        NativityPainter.sheep(&ctx, at: pt(180 + frontShift, G + 68 - hop), size: 40, ambient: amb)
        NativityPainter.sheep(&ctx, at: pt(222 + frontShift, G + 60 - hop), size: 36, ambient: amb)
        NoahPainter.camel(&ctx, at: pt(280 + frontShift, G + 66), length: 56, fur: NP.rgb(200, 146, 90), dark: NP.rgb(150, 104, 60), walk: frontWalk.map { $0 + 0.4 })
        NoahPainter.camel(&ctx, at: pt(340 + frontShift, G + 72), length: 62, fur: NP.rgb(219, 169, 106), dark: NP.rgb(168, 120, 68), walk: frontWalk.map { $0 + 1.9 })
    }

    private static func climbingDonkey(_ ctx: inout GraphicsContext, progress p: Double, walk: Double) {
        let fadeIn = min(1, p / 0.12)
        let fadeOut = min(1, (1 - p) / 0.18)
        var g = ctx
        g.opacity *= max(0, min(fadeIn, fadeOut))
        let at = CGPoint(x: nvLerp(256, 324, p), y: nvLerp(G + 28, G - 46, p))
        NativityPainter.donkey(&g, at: at, length: nvLerp(40, 28, p), walk: walk)
    }

    // MARK: 2. Потоп

    private static func flood(_ ctx: inout GraphicsContext, _ s: NoahStage, _ t: Double, _ amb: Double) {
        NoahPainter.sky(&ctx, s, NP.rgb(13, 18, 48), NP.rgb(39, 48, 90), NP.rgb(77, 91, 130))
        let drift = CGFloat(sin(amb * 0.25)) * 10
        NoahPainter.cloud(&ctx, 60 + drift, 80, scale: 2.0, color: NP.rgb(34, 42, 78), alpha: 1)
        NoahPainter.cloud(&ctx, 200 - drift, 54, scale: 2.4, color: NP.rgb(27, 34, 66), alpha: 1)
        NoahPainter.cloud(&ctx, 340 + drift, 92, scale: 2.1, color: NP.rgb(37, 45, 82), alpha: 1)
        NoahPainter.cloud(&ctx, 130 - drift, 140, scale: 1.4, color: NP.rgb(58, 69, 108), alpha: 0.85)
        NoahPainter.cloud(&ctx, 300 + drift, 156, scale: 1.2, color: NP.rgb(55, 66, 104), alpha: 0.85)

        // две вспышки молнии
        let flash = max(spark(t, at: 2.6), spark(t, at: 8.4))
        if flash > 0.01 {
            NoahPainter.halo(&ctx, 306, 190, radius: 150, color: NP.rgb(223, 232, 255), alpha: 0.6 * flash)
            let bolt = NoahPainter.polygon([pt(312, 150), pt(290, 214), pt(308, 214), pt(286, 290), pt(326, 198), pt(306, 198), pt(326, 150)])
            ctx.fill(bolt, with: .color(NP.rgb(244, 241, 208, 0.95 * flash)))
        }

        // дальние вершины, вода их догоняет
        var peak = Path()
        peak.move(to: pt(-10, G + 70))
        peak.addLine(to: pt(62, G - 112))
        peak.addQuadCurve(to: pt(92, G - 108), control: pt(78, G - 124))
        peak.addLine(to: pt(176, G + 70))
        peak.closeSubpath()
        ctx.fill(peak, with: .color(NP.rgb(42, 51, 88)))
        ctx.fill(NoahPainter.polygon([pt(214, G + 70), pt(322, G - 78), pt(420, G + 70)]), with: .color(NP.rgb(37, 45, 80)))

        NoahPainter.rain(&ctx, s, ambient: amb, count: 90, color: NP.rgb(207, 226, 247), alpha: 0.30, speed: 1.1, seed: 7)

        let low = CGFloat(1 - nvEase(t / 11)) * 46
        NoahPainter.water(&ctx, s, y: G - 8 + low, amp: 9, wave: 74, shift: amb * 20, top: NP.rgb(56, 90, 140), bottom: NP.rgb(16, 28, 60), foam: 0.45)
        let bob = CGFloat(sin(amb * 1.6)) * 3.5
        let roll = sin(amb * 1.1) * 3.5
        NoahPainter.ark(&ctx, x: 192, y: G + 46 + low * 0.8 + bob, width: 254, height: 102, door: .closed, lit: true, tilt: roll)
        NoahPainter.halo(&ctx, 192, G - 74 + low, radius: 130, color: NP.rgb(255, 207, 120), alpha: 0.35)
        NoahPainter.water(&ctx, s, y: G + 30 + low * 0.8, amp: 11, wave: 96, shift: amb * -28, top: NP.rgb(43, 74, 122), bottom: NP.rgb(12, 22, 50), foam: 0.5)
        NoahPainter.water(&ctx, s, y: G + 66 + low * 0.6, amp: 14, wave: 120, shift: amb * 36, top: NP.rgb(30, 55, 99), bottom: NP.rgb(8, 15, 38), foam: 0.35, alpha: 0.97)

        NoahPainter.rain(&ctx, s, ambient: amb, count: 80, color: NP.rgb(228, 240, 255), alpha: 0.45, speed: 1.5, seed: 11)

        if flash > 0.01 {
            let whole = CGRect(x: s.left, y: s.top, width: s.right - s.left, height: s.bottom - s.top)
            ctx.fill(Path(whole), with: .color(NP.rgb(223, 232, 255, 0.12 * flash)))
        }
    }

    /// Короткая вспышка вокруг заданной секунды: от 0 до 1
    private static func spark(_ t: Double, at moment: Double) -> Double {
        max(0, 1 - abs(t - moment) / 0.28)
    }

    // MARK: 3. Ковчег на водах

    private static func drifting(_ ctx: inout GraphicsContext, _ s: NoahStage, _ t: Double, _ amb: Double) {
        let tt = CGFloat(t)
        NoahPainter.sky(&ctx, s, NP.rgb(7, 11, 38), NP.rgb(28, 37, 88), NP.rgb(90, 95, 150))
        NoahPainter.stars(&ctx, s, ambient: amb, count: 90, depth: 340, seed: 5)

        // луна
        NoahPainter.halo(&ctx, 292, 140, radius: 130, color: NP.rgb(207, 216, 255), alpha: 0.7)
        NoahPainter.dot(&ctx, 292, 140, 27, NP.rgb(243, 241, 226))
        NoahPainter.dot(&ctx, 282, 132, 5, NP.rgb(220, 217, 196))
        NoahPainter.dot(&ctx, 300, 150, 7, NP.rgb(220, 217, 196))
        NoahPainter.cloud(&ctx, 340 - tt * 1.5, 170, scale: 1.0, color: NP.rgb(47, 56, 112), alpha: 0.85)
        NoahPainter.cloud(&ctx, 70 + tt * 2, 196, scale: 1.1, color: NP.rgb(41, 49, 95), alpha: 0.8)

        // ветер поднимается со вторым стихом
        let wind = nvEase((t - 6) / 1.5)
        if wind > 0.001 {
            let gusts: [(CGFloat, CGFloat)] = [(28, 232), (66, 262), (150, 216)]
            for (index, gust) in gusts.enumerated() {
                let x = gust.0 + CGFloat(t - 6) * (16 + CGFloat(index) * 5)
                let y = gust.1
                var path = Path()
                path.move(to: pt(x, y))
                path.addQuadCurve(to: pt(x + 70, y), control: pt(x + 34, y - 12))
                path.addQuadCurve(to: pt(x + 136, y - 4), control: pt(x + 106, y + 12))
                path.addQuadCurve(to: pt(x + 142, y - 18), control: pt(x + 152, y - 10))
                NoahPainter.stroke(&ctx, path, NP.rgb(201, 212, 255, 0.5 * wind), 1.6)
            }
        }

        NoahPainter.water(&ctx, s, y: G - 34, amp: 5, wave: 60, shift: amb * 7, top: NP.rgb(71, 84, 140), bottom: NP.rgb(19, 28, 68), foam: 0.3)
        // лунная дорожка
        let glints: [CGFloat] = [46, 30, 52, 22, 36, 18]
        for (index, width) in glints.enumerated() {
            let shimmer = 0.7 + 0.3 * sin(amb * 2 + Double(index))
            let alpha = (0.45 - Double(index) * 0.05) * shimmer
            NoahPainter.box(&ctx, 292 - width / 2, G - 24 + CGFloat(index) * 12, width, 2.4, NP.rgb(243, 241, 226, alpha), radius: 1)
        }

        let x = nvLerp(150, 206, t / 13)
        let bob = CGFloat(sin(amb * 0.9)) * 3
        NoahPainter.halo(&ctx, x, G - 40, radius: 130, color: NP.rgb(255, 207, 120), alpha: 0.35)
        NoahPainter.ark(&ctx, x: x, y: G + 28 + bob, width: 218, height: 86, door: .closed, lit: true, tilt: sin(amb * 0.7) * 2)
        NoahPainter.water(&ctx, s, y: G + 18, amp: 7, wave: 84, shift: amb * -12, top: NP.rgb(47, 63, 120), bottom: NP.rgb(11, 19, 52), foam: 0.35)
        NoahPainter.water(&ctx, s, y: G + 58, amp: 9, wave: 110, shift: amb * 18, top: NP.rgb(34, 48, 95), bottom: NP.rgb(7, 13, 40), foam: 0.25, alpha: 0.97)
    }

    // MARK: 4. Горы Араратские

    private static func resting(_ ctx: inout GraphicsContext, _ s: NoahStage, _ t: Double, _ amb: Double) {
        let tt = CGFloat(t)
        NoahPainter.sky(&ctx, s, NP.rgb(50, 59, 134), NP.rgb(181, 126, 168), NP.rgb(255, 201, 138))
        // восходит солнце
        let sunY = nvLerp(G - 50, G - 138, nvEase(t / 9))
        NoahPainter.halo(&ctx, 70, sunY, radius: 170, color: NP.rgb(255, 231, 176), alpha: 1)
        NoahPainter.dot(&ctx, 70, sunY, 22, NP.rgb(255, 243, 207))
        NoahPainter.cloud(&ctx, 80 + tt * 2, 150, scale: 0.8, color: NP.rgb(231, 178, 188), alpha: 0.55)
        NoahPainter.cloud(&ctx, 330 - tt * 2, 196, scale: 0.6, color: NP.rgb(244, 198, 172), alpha: 0.6)

        NoahPainter.ararat(&ctx, s, base: G + 6, scale: 1, center: 195, rockTop: NP.rgb(125, 120, 168), rockBottom: NP.rgb(63, 68, 112), shelf: true)

        // вода уходит; ковчег опускается вместе с ней и встаёт на седловину
        let level = nvLerp(G - 132, G + 2, nvEase(t / 7.5))
        let shelf = G - 105
        let floating = level + 6 < shelf
        let arkY = min(level + 6, shelf)
        let roll = floating ? sin(amb * 1.4) * 3 : -2
        NoahPainter.halo(&ctx, 179, arkY - 25, radius: 70, color: NP.rgb(255, 216, 144), alpha: 0.45)
        NoahPainter.ark(&ctx, x: 179, y: arkY, width: 100, height: 40, door: .closed, lit: true, tilt: roll)

        let dry = nvClamp(Double(level - shelf) / 20)
        NoahPainter.curve(&ctx, pt(134, shelf), pt(178, shelf + 4), pt(224, shelf - 1), NP.rgb(201, 182, 216, 0.7 * dry), 2.2)

        let mist = nvEase((t - 5.5) / 2.5)
        NoahPainter.cloud(&ctx, 36 + tt, G - 44, scale: 1.0, color: NP.rgb(246, 217, 212), alpha: 0.55 * mist)
        NoahPainter.cloud(&ctx, 352 - tt, G - 52, scale: 0.9, color: NP.rgb(246, 217, 212), alpha: 0.5 * mist)

        NoahPainter.water(&ctx, s, y: level, amp: 4, wave: 56, shift: amb * 9, top: NP.rgb(154, 134, 180), bottom: NP.rgb(52, 58, 108), foam: 0.4)
        let glints: [CGFloat] = [58, 40, 52, 26, 34]
        for (index, width) in glints.enumerated() {
            let shimmer = 0.7 + 0.3 * sin(amb * 2.2 + Double(index))
            let alpha = (0.55 - Double(index) * 0.07) * shimmer
            NoahPainter.box(&ctx, 70 - width / 2, level + 10 + CGFloat(index) * 11, width, 2.4, NP.rgb(255, 231, 176, alpha), radius: 1)
        }
        NoahPainter.water(&ctx, s, y: max(G + 52, level + 50), amp: 6, wave: 88, shift: amb * -14, top: NP.rgb(90, 92, 146), bottom: NP.rgb(24, 28, 64), foam: 0.3, alpha: 0.96)

        let birds = nvEase((t - 6) / 2)
        if birds > 0.001 {
            var g = ctx
            g.opacity *= birds
            let flap = CGFloat(0.6 + 0.6 * sin(amb * 7))
            NoahPainter.bird(&g, at: pt(200 + tt * 5, 148), size: 8, flap: flap)
            NoahPainter.bird(&g, at: pt(224 + tt * 5, 163), size: 6, flap: 1.2 - flap)
        }
    }

    // MARK: 5. Голубь с масличным листом

    private static func dove(_ ctx: inout GraphicsContext, _ s: NoahStage, _ t: Double, _ amb: Double) {
        let tt = CGFloat(t)
        NoahPainter.sky(&ctx, s, NP.rgb(47, 111, 180), NP.rgb(134, 191, 226), NP.rgb(251, 230, 184))
        NoahPainter.halo(&ctx, 330, 130, radius: 140, color: NP.rgb(255, 246, 208), alpha: 0.9)
        NoahPainter.dot(&ctx, 330, 130, 20, NP.rgb(255, 251, 232))
        NoahPainter.cloud(&ctx, 76 + tt * 2.5, 126, scale: 1.0, color: NP.rgb(255, 255, 255), alpha: 0.75)
        NoahPainter.cloud(&ctx, 250 + tt * 1.5, 214, scale: 0.65, color: NP.rgb(255, 255, 255), alpha: 0.6)

        NoahPainter.ararat(&ctx, s, base: G + 20, scale: 0.62, center: 282, rockTop: NP.rgb(138, 151, 188), rockBottom: NP.rgb(88, 100, 140))
        NoahPainter.water(&ctx, s, y: G + 6, amp: 4, wave: 54, shift: amb * 8, top: NP.rgb(106, 168, 204), bottom: NP.rgb(44, 92, 140), foam: 0.45)

        // борт и надстройка ковчега крупно, слегка качаются
        var deck = ctx
        deck.translateBy(x: 0, y: CGFloat(sin(amb * 0.9)) * 2)
        let edge = s.left - 20
        var hull = Path()
        hull.move(to: pt(edge, G - 6))
        hull.addQuadCurve(to: pt(214, G - 2), control: pt(110, G + 18))
        hull.addQuadCurve(to: pt(150, s.bottom), control: pt(206, G + 96))
        hull.addLine(to: pt(edge, s.bottom))
        hull.closeSubpath()
        deck.fill(hull, with: NoahPainter.vertical(NP.rgb(168, 113, 63), NP.rgb(60, 36, 21), from: G - 6, to: s.bottom))
        for i in 1..<7 {
            let step = CGFloat(i)
            let y = G + step * 28
            NoahPainter.curve(&deck, pt(edge, y - 4), pt(96, y + 16), pt(210 - step * 9, y - 2), NP.rgb(74, 45, 26, 0.6), 3)
        }
        NoahPainter.curve(&deck, pt(edge, G - 6), pt(110, G + 18), pt(214, G - 2), NP.rgb(224, 168, 100), 9)
        deck.fill(Path(roundedRect: CGRect(x: -10, y: G - 132, width: 76, height: 134), cornerRadius: 4),
                  with: NoahPainter.vertical(NP.rgb(191, 138, 82), NP.rgb(124, 79, 44), from: G - 132, to: G + 2))
        deck.fill(NoahPainter.polygon([pt(-24, G - 130), pt(24, G - 176), pt(86, G - 130)]), with: .color(NP.rgb(106, 61, 34)))
        NoahPainter.box(&deck, 14, G - 100, 30, 40, NP.rgb(255, 210, 122), radius: 8)
        NoahPainter.figure(&deck, .noah, at: pt(112, G + 6), height: 132, arm: .up, beard: true)

        // первый стих: голубь улетает; второй: возвращается с листом и садится к руке
        let flap = CGFloat(0.25 + 0.75 * sin(amb * 9))
        if t < 6.6 {
            let p = nvEase((t - 0.4) / 5.4)
            let at = CGPoint(x: nvLerp(176, 440, p), y: nvLerp(G - 138, G - 262, p) + CGFloat(sin(p * Double.pi * 2)) * 12)
            let fade = 1 - nvEase((t - 5.6) / 1)
            NoahPainter.dove(&ctx, at: at, size: nvLerp(44, 24, p), facing: 1, flap: flap, leaf: false, alpha: fade)
        } else {
            let q = nvEase((t - 6.8) / 5.2)
            let near = nvEase((t - 12) / 1.6)
            let farX = nvLerp(430, 236, q)
            let farY = nvLerp(G - 258, G - 186, q) - CGFloat(sin(q * Double.pi)) * 18
            let x = nvLerp(farX, 194, near)
            let y = nvLerp(farY, G - 142, near) + CGFloat(sin(amb * 5)) * 2
            let size = nvLerp(26, 48, q)
            NoahPainter.halo(&ctx, x, y - 4, radius: 90, color: NP.rgb(255, 255, 255), alpha: 0.5 * q)
            NoahPainter.dove(&ctx, at: pt(x, y), size: size, facing: -1, flap: flap, leaf: true)
        }

        NoahPainter.water(&ctx, s, y: G + 74, amp: 8, wave: 96, shift: amb * -12, top: NP.rgb(61, 124, 171), bottom: NP.rgb(15, 44, 80), foam: 0.35, alpha: 0.55)
    }

    // MARK: 6. Радуга завета

    private static func covenant(_ ctx: inout GraphicsContext, _ s: NoahStage, _ t: Double, _ amb: Double) {
        NoahPainter.sky(&ctx, s, NP.rgb(44, 98, 172), NP.rgb(140, 196, 232), NP.rgb(255, 233, 188))
        NoahPainter.halo(&ctx, 195, G - 120, radius: 260, color: NP.rgb(255, 243, 200), alpha: 0.75)
        NoahPainter.rainbow(&ctx, center: pt(195, G - 20), radius: 232, band: 8, progress: nvEase((t - 0.6) / 4.5), alpha: 0.82)
        let drift = CGFloat(sin(amb * 0.3)) * 4
        NoahPainter.cloud(&ctx, 22 + drift, G - 42, scale: 1.3, color: NP.rgb(255, 255, 255), alpha: 0.92)
        NoahPainter.cloud(&ctx, 370 - drift, G - 40, scale: 1.3, color: NP.rgb(255, 255, 255), alpha: 0.92)

        NoahPainter.ararat(&ctx, s, base: G + 10, scale: 0.8, center: 195, rockTop: NP.rgb(139, 143, 188), rockBottom: NP.rgb(75, 85, 132))
        NoahPainter.hills(&ctx, s, base: G + 8, amplitude: 12, wave: 78, phase: 2.0, top: NP.rgb(127, 174, 87), bottom: NP.rgb(76, 122, 60))
        NoahPainter.hills(&ctx, s, base: G + 46, amplitude: 8, wave: 96, phase: 0.4, top: NP.rgb(95, 148, 68), bottom: NP.rgb(31, 56, 32))

        NoahPainter.ark(&ctx, x: 80, y: G + 38, width: 130, height: 56, door: .open, lit: true)

        // жертвенник, огонь и дым
        NoahPainter.altar(&ctx, at: pt(218, G + 74))
        NativityPainter.fire(&ctx, at: pt(218, G + 40), size: 20, ambient: amb)
        NoahPainter.smoke(&ctx, at: pt(218, G + 18), scale: 0.8, ambient: amb, alpha: 0.9)

        NoahPainter.figure(&ctx, .noah, at: pt(170, G + 76), height: 84, arm: .up, beard: true)
        NoahPainter.figure(&ctx, .noahWife, at: pt(270, G + 78), height: 70, facing: -1)
        NoahPainter.figure(&ctx, .noahSonGreen, at: pt(302, G + 72), height: 72, facing: -1)
        NoahPainter.figure(&ctx, .noahSonBlue, at: pt(332, G + 80), height: 72, facing: -1)
        NoahPainter.figure(&ctx, .noahSonBrown, at: pt(360, G + 72), height: 70, facing: -1)

        NativityPainter.sheep(&ctx, at: pt(54, G + 80), size: 36, ambient: amb)
        NativityPainter.sheep(&ctx, at: pt(98, G + 90), size: 32, ambient: amb)
        NativityPainter.donkey(&ctx, at: pt(124, G + 68), length: 34)

        // пара голубей кружит под радугой
        let birds = nvEase((t - 2) / 2)
        let flap = CGFloat(0.25 + 0.75 * sin(amb * 8))
        let sway = CGFloat(sin(amb * 0.8)) * 10
        NoahPainter.dove(&ctx, at: pt(120 + sway, G - 168), size: 22, facing: 1, flap: flap, leaf: false, alpha: birds)
        NoahPainter.dove(&ctx, at: pt(162 + sway, G - 188), size: 17, facing: 1, flap: 1.2 - flap, leaf: false, alpha: birds)
    }
}
