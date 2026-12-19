import SwiftUI

// MARK: - Мультфильм «Крещение Господне»: шесть сцен
// 0 пустыня у Иордана, 1 Иоанн проповедует, 2 Иисус приходит к реке, 3 входят в воду, 4 небеса отверзаются, 5 глас с небес.
// Каждая сцена — чистая функция времени: кадр определяется t (секунды с начала сцены) и ambient (часы для воды, света и мерцания).
// Числа те же, что в эскизах, которые утверждал владелец: поле 390×844, земля на 464, сцена поднята на NoahStage.lift.

enum BaptismArt {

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
        case 0: desert(&g, s, t, ambient)
        case 1: preaching(&g, s, t, ambient)
        case 2: arrival(&g, s, t, ambient)
        case 3: entering(&g, s, t, ambient)
        case 4: heavens(&g, s, t, ambient)
        default: voice(&g, s, t, ambient)
        }
    }

    // MARK: Общее

    private static func c(_ v: UInt32, _ a: Double = 1) -> Color { BaptismPainter.hex(v, a) }

    private static func pt(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: x, y: y) }

    /// Народ на берегу: цвета одежды по кругу
    private static let crowd: [NativityPerson] = [.noahWife, .noahSonGreen, .noahSonBlue, .noahSonBrown, .pilgrimViolet, .pilgrimTeal, .pilgrimRed]

    private static let beardColor = BaptismPainter.hex(0x4A3320)

    /// Дальний берег: тонкая полоса земли, за которой начинается вода
    private static func farShore(_ ctx: inout GraphicsContext, _ s: NoahStage, y: CGFloat, top: Color, bottom: Color) {
        NoahPainter.hills(&ctx, s, base: y, amplitude: 4, wave: 100, phase: 0.5, top: top, bottom: bottom)
    }

    /// Река: вода от дальнего берега до низа кадра, гребни плывут
    private static func river(_ ctx: inout GraphicsContext, _ s: NoahStage, shore y: CGFloat, top: Color, bottom: Color, shift: Double, foam: Double) {
        NoahPainter.water(&ctx, s, y: y + 10, amp: 3, wave: 64, shift: shift, top: top, bottom: bottom, foam: foam)
    }

    // MARK: 0. Пустыня у Иордана

    private static func desert(_ ctx: inout GraphicsContext, _ s: NoahStage, _ t: Double, _ amb: Double) {
        let tt = CGFloat(t)
        NoahPainter.sky(&ctx, s, c(0x34498A), c(0xD8957F), c(0xFBD9A0))

        // солнце медленно поднимается над холмами
        let rise = nvEase(t / 10)
        let sunY = nvLerp(424, 410, rise)
        NoahPainter.halo(&ctx, 96, sunY, radius: 180, color: c(0xFFF0C4), alpha: 0.70 + 0.25 * rise)
        NoahPainter.dot(&ctx, 96, sunY + 4, 15, c(0xFFF6DC))
        let sunRays: [CGFloat] = [-30, 40, 120]
        for dx in sunRays {
            BaptismPainter.ray(&ctx, from: pt(96, sunY + 4), left: 96 + dx + 150, right: 96 + dx + 230, to: 330, color: c(0xFFE9AE), alpha: 0.03 + 0.03 * rise)
        }
        NoahPainter.cloud(&ctx, 300 + tt * 2, 150, scale: 1.1, color: c(0xF0C6B4), alpha: 0.55)
        NoahPainter.cloud(&ctx, 70 + tt * 3, 250, scale: 0.9, color: c(0xF4CFB0), alpha: 0.45)

        NoahPainter.hills(&ctx, s, base: 388, amplitude: 22, wave: 92, phase: 0.6, top: c(0xD9A58A), bottom: c(0xB3786F))
        NoahPainter.hills(&ctx, s, base: 420, amplitude: 14, wave: 74, phase: 2.2, top: c(0xCF9A62), bottom: c(0x9B6A41))
        farShore(&ctx, s, y: 436, top: c(0xB99466), bottom: c(0x8A6A48))
        BaptismPainter.palm(&ctx, x: 318, y: 444, scale: 0.9, lean: 7, ambient: amb)
        BaptismPainter.palm(&ctx, x: 348, y: 440, scale: 0.7, lean: -5, ambient: amb)
        BaptismPainter.palm(&ctx, x: 46, y: 446, scale: 0.8, lean: 6, ambient: amb)
        river(&ctx, s, shore: 436, top: c(0xF0C4A0), bottom: c(0x7A88B4), shift: amb * 5 + 10, foam: 0.4)

        // вдали другие уже стоят в воде и крестятся
        let wading: [(CGFloat, CGFloat, Int)] = [(228, 36, 4), (258, 34, 5), (286, 38, 6)]
        for (index, item) in wading.enumerated() {
            let bob = CGFloat(sin(amb * 1.3 + Double(index) * 1.7)) * 0.9
            BaptismPainter.figure(&ctx, crowd[item.2], at: pt(item.0, 486 + bob), height: item.1, facing: -1)
        }
        NoahPainter.water(&ctx, s, y: 470, amp: 2.5, wave: 52, shift: amb * 5 + 28, top: c(0xEFC2A2), bottom: c(0x7685B2), foam: 0.5, alpha: 0.82)
        BaptismPainter.sparkles(&ctx, s, ambient: amb, count: 18, y0: 452, y1: 520, seed: 3, alpha: 0.5)

        // ближний берег
        NoahPainter.hills(&ctx, s, base: 526, amplitude: 6, wave: 120, phase: 1.0, top: c(0xE0B87C), bottom: c(0x9B7344))
        BaptismPainter.reeds(&ctx, x: 8, y: 528, count: 6, height: 32, seed: 4, ambient: amb)
        BaptismPainter.reeds(&ctx, x: 352, y: 530, count: 7, height: 36, seed: 6, ambient: amb)

        // паломники приходят слева, один за другим, и останавливаются возле Иоанна
        func arrive(_ delay: Double) -> (CGFloat, Double?) {
            let k = nvEase((t - delay) / 8)
            let offset = nvLerp(-150, 0, k)
            let phase: Double? = k < 0.995 ? t * 4.2 + delay * 3 : nil
            return (offset, phase)
        }
        let donkeyPlace = arrive(0.2)
        let first = arrive(0)
        let second = arrive(0.5)
        let third = arrive(1.0)
        let fourth = arrive(1.5)
        NativityPainter.donkey(&ctx, at: pt(98 + donkeyPlace.0, 574), length: 38, walk: donkeyPlace.1)
        BaptismPainter.figure(&ctx, crowd[0], at: pt(58 + first.0, 566), height: 88, walk: first.1)
        BaptismPainter.figure(&ctx, crowd[1], at: pt(128 + second.0, 560), height: 94, arm: .front, walk: second.1)
        BaptismPainter.figure(&ctx, crowd[2], at: pt(176 + third.0, 552), height: 84, walk: third.1)
        BaptismPainter.figure(&ctx, crowd[3], at: pt(212 + fourth.0, 566), height: 62, walk: fourth.1)

        // Иоанн ждёт на берегу и приветствует идущих
        let sway = CGFloat(sin(amb * 0.8)) * 0.012
        BaptismPainter.figure(&ctx, .john, at: pt(300, 544), height: 112, facing: -1, arm: .up, beard: beardColor, camelHair: true, lean: sway)

        // птицы летят над рекой
        let flap = CGFloat(0.6 + 0.6 * sin(amb * 7))
        NoahPainter.bird(&ctx, at: pt(250 + tt * 6, 340), size: 8, flap: flap)
        NoahPainter.bird(&ctx, at: pt(282 + tt * 6, 322), size: 7, flap: CGFloat(0.6 + 0.6 * sin(amb * 7 + 1)))
        NoahPainter.bird(&ctx, at: pt(120 + tt * 5, 360), size: 6, flap: CGFloat(0.6 + 0.6 * sin(amb * 7 + 2)))
    }

    // MARK: 1. Иоанн проповедует

    private static func preaching(_ ctx: inout GraphicsContext, _ s: NoahStage, _ t: Double, _ amb: Double) {
        let tt = CGFloat(t)
        NoahPainter.sky(&ctx, s, c(0x4A7BC0), c(0x9CC3E0), c(0xF6E6C0))
        NoahPainter.halo(&ctx, 304, 150, radius: 170, color: c(0xFFF6D8), alpha: 0.85)
        NoahPainter.dot(&ctx, 304, 150, 15, c(0xFFFBE8))
        NoahPainter.cloud(&ctx, 76 + tt * 3, 132, scale: 1.3, color: .white, alpha: 0.9)
        NoahPainter.cloud(&ctx, 334 - tt * 2, 236, scale: 1.0, color: .white, alpha: 0.8)
        NoahPainter.cloud(&ctx, 160 + tt * 2, 312, scale: 0.8, color: .white, alpha: 0.7)

        NoahPainter.hills(&ctx, s, base: 386, amplitude: 26, wave: 100, phase: 1.4, top: c(0xC9A98A), bottom: c(0xA07A62))
        NoahPainter.hills(&ctx, s, base: 420, amplitude: 16, wave: 70, phase: 0.3, top: c(0xC99B62), bottom: c(0x94643A))
        farShore(&ctx, s, y: 440, top: c(0xB9946A), bottom: c(0x8A6A48))
        BaptismPainter.palm(&ctx, x: 36, y: 448, scale: 1.0, lean: 6, ambient: amb)
        BaptismPainter.palm(&ctx, x: 70, y: 444, scale: 0.75, lean: -4, ambient: amb)
        BaptismPainter.palm(&ctx, x: 340, y: 446, scale: 0.9, lean: 5, ambient: amb)
        river(&ctx, s, shore: 440, top: c(0xBFE0E6), bottom: c(0x5F86AE), shift: amb * 5 + 20, foam: 0.45)
        BaptismPainter.sparkles(&ctx, s, ambient: amb, count: 20, y0: 450, y1: 520, seed: 7, alpha: 0.6)

        NoahPainter.hills(&ctx, s, base: 528, amplitude: 6, wave: 120, phase: 2.0, top: c(0xE2BD84), bottom: c(0x9B7344))
        BaptismPainter.reeds(&ctx, x: 6, y: 530, count: 6, height: 30, seed: 9, ambient: amb)
        BaptismPainter.rock(&ctx, x: 228, y: 568, width: 150, height: 68, top: c(0xC3A582), bottom: c(0x7C5F47))

        // Иоанн говорит: рука то поднимается, то указывает вперёд
        let arm: BaptismArm = sin(t * 1.1) > 0 ? .up : .front
        BaptismPainter.figure(&ctx, .john, at: pt(296, 510), height: 132, facing: -1, arm: arm, beard: beardColor, camelHair: true, lean: CGFloat(sin(amb * 0.7)) * 0.01)

        // слушатели чуть покачиваются, у одного рука поднята
        let nod = CGFloat(sin(amb * 0.9)) * 0.012
        let raised: BaptismArm = sin(t * 0.8 + 1) > 0.2 ? .up : .rest
        BaptismPainter.figure(&ctx, crowd[0], at: pt(40, 566), height: 88, lean: nod)
        BaptismPainter.figure(&ctx, crowd[2], at: pt(86, 556), height: 94, arm: .front, lean: -nod)
        BaptismPainter.figure(&ctx, crowd[4], at: pt(132, 566), height: 84, lean: nod)
        BaptismPainter.figure(&ctx, crowd[5], at: pt(174, 552), height: 90, arm: raised, lean: -nod)
        BaptismPainter.figure(&ctx, crowd[6], at: pt(204, 570), height: 58, lean: nod)

        NoahPainter.bird(&ctx, at: pt(200 + tt * 5, 150), size: 8, flap: CGFloat(0.6 + 0.6 * sin(amb * 7)))
        NoahPainter.bird(&ctx, at: pt(226 + tt * 5, 168), size: 6.5, flap: CGFloat(0.6 + 0.6 * sin(amb * 7 + 1)))
        NoahPainter.bird(&ctx, at: pt(60 + tt * 4, 210), size: 7, flap: CGFloat(0.6 + 0.6 * sin(amb * 7 + 2)))
    }

    // MARK: 2. Иисус приходит к реке

    private static func arrival(_ ctx: inout GraphicsContext, _ s: NoahStage, _ t: Double, _ amb: Double) {
        let tt = CGFloat(t)
        NoahPainter.sky(&ctx, s, c(0x5A86C8), c(0xBCD3E6), c(0xFDECC8))
        NoahPainter.halo(&ctx, 78, 170, radius: 150, color: c(0xFFF6D8), alpha: 0.8)
        NoahPainter.dot(&ctx, 78, 170, 13, c(0xFFFBE8))
        NoahPainter.cloud(&ctx, 290 + tt * 2, 140, scale: 1.2, color: .white, alpha: 0.85)
        NoahPainter.cloud(&ctx, 140 + tt * 3, 250, scale: 0.9, color: .white, alpha: 0.75)

        NoahPainter.hills(&ctx, s, base: 384, amplitude: 22, wave: 96, phase: 0.2, top: c(0xCFB09A), bottom: c(0xA8826B))
        NoahPainter.hills(&ctx, s, base: 418, amplitude: 14, wave: 70, phase: 1.1, top: c(0xCAA068), bottom: c(0x94643A))
        farShore(&ctx, s, y: 436, top: c(0xBD9A6C), bottom: c(0x8A6A48))
        BaptismPainter.palm(&ctx, x: 322, y: 444, scale: 0.95, lean: 6, ambient: amb)
        BaptismPainter.palm(&ctx, x: 354, y: 440, scale: 0.7, lean: -5, ambient: amb)
        river(&ctx, s, shore: 436, top: c(0xA6D2DC), bottom: c(0x4A7AA6), shift: amb * 5 + 30, foam: 0.45)
        BaptismPainter.sparkles(&ctx, s, ambient: amb, count: 16, y0: 450, y1: 520, seed: 11, alpha: 0.55)

        let wading: [(CGFloat, CGFloat, Int)] = [(230, 34, 4), (262, 36, 5)]
        for (index, item) in wading.enumerated() {
            let bob = CGFloat(sin(amb * 1.3 + Double(index) * 1.9)) * 0.9
            BaptismPainter.figure(&ctx, crowd[item.2], at: pt(item.0, 488 + bob), height: item.1, facing: -1)
        }
        NoahPainter.water(&ctx, s, y: 472, amp: 2.5, wave: 52, shift: amb * 5 + 12, top: c(0xA6D2DC), bottom: c(0x4A7AA6), foam: 0.5, alpha: 0.82)

        // берег и тропа с холмов
        NoahPainter.hills(&ctx, s, base: 526, amplitude: 6, wave: 130, phase: 0.4, top: c(0xE2BD84), bottom: c(0x9B7344))
        var trail = Path()
        trail.move(to: pt(-20, 540))
        trail.addQuadCurve(to: pt(210, 528), control: pt(120, 520))
        trail.addQuadCurve(to: pt(400, 530), control: pt(300, 536))
        trail.addLine(to: pt(400, 560))
        trail.addQuadCurve(to: pt(190, 560), control: pt(300, 566))
        trail.addQuadCurve(to: pt(-20, 580), control: pt(80, 556))
        trail.closeSubpath()
        ctx.fill(trail, with: .color(c(0xF0D5A2, 0.55)))
        BaptismPainter.reeds(&ctx, x: 352, y: 532, count: 7, height: 34, seed: 13, ambient: amb)

        // Иисус идёт по берегу к Иоанну и останавливается
        let walkIn = nvEase(t / 7)
        let pace: Double? = walkIn < 0.995 ? t * 4.0 : nil
        BaptismPainter.figure(&ctx, .jesus, at: pt(nvLerp(-40, 108, walkIn), 566), height: 116, nimbus: true, walk: pace)

        // Иоанн замечает Его: сначала рука вперёд, потом поднята в приветствии
        let arm: BaptismArm = t < 6 ? .front : .up
        BaptismPainter.figure(&ctx, .john, at: pt(296, 540), height: 114, facing: -1, arm: arm, beard: beardColor, camelHair: true)
    }

    // MARK: 3. Входят в воду

    private static func entering(_ ctx: inout GraphicsContext, _ s: NoahStage, _ t: Double, _ amb: Double) {
        let tt = CGFloat(t)
        NoahPainter.sky(&ctx, s, c(0x6AA0D8), c(0xBFE0EE), c(0xFFF2D0))
        NoahPainter.halo(&ctx, 70, 200, radius: 170, color: c(0xFFF6D8), alpha: 0.85)
        NoahPainter.dot(&ctx, 70, 200, 14, c(0xFFFBE8))
        NoahPainter.cloud(&ctx, 300 + tt * 2, 150, scale: 1.2, color: .white, alpha: 0.85)
        NoahPainter.cloud(&ctx, 150 + tt * 3, 290, scale: 0.8, color: .white, alpha: 0.7)

        NoahPainter.hills(&ctx, s, base: 344, amplitude: 20, wave: 96, phase: 0.9, top: c(0xCFB09A), bottom: c(0xA8826B))
        NoahPainter.hills(&ctx, s, base: 374, amplitude: 12, wave: 70, phase: 2.0, top: c(0xC9A068), bottom: c(0x94643A))
        farShore(&ctx, s, y: 392, top: c(0xBD9A6C), bottom: c(0x8A6A48))
        BaptismPainter.palm(&ctx, x: 30, y: 400, scale: 0.95, lean: 6, ambient: amb)
        BaptismPainter.palm(&ctx, x: 360, y: 398, scale: 0.85, lean: -6, ambient: amb)
        BaptismPainter.reeds(&ctx, x: 120, y: 404, count: 7, height: 24, seed: 3, ambient: amb)
        BaptismPainter.reeds(&ctx, x: 254, y: 404, count: 6, height: 22, seed: 5, ambient: amb)
        let onShore: [(CGFloat, CGFloat, Int)] = [(86, 34, 0), (150, 32, 4), (208, 36, 5), (300, 34, 6)]
        for item in onShore {
            BaptismPainter.figure(&ctx, crowd[item.2], at: pt(item.0, 399), height: item.1)
        }
        river(&ctx, s, shore: 392, top: c(0xA2D0DC), bottom: c(0x3F6F9C), shift: amb * 5 + 18, foam: 0.5)
        BaptismPainter.sparkles(&ctx, s, ambient: amb, count: 26, y0: 410, y1: 560, seed: 21, alpha: 0.55)

        // оба заходят в воду; Иисус склоняет голову, Иоанн поднимает руку над Ним
        let enter = nvEase(t / 3.5)
        let pace: Double? = enter < 0.995 ? t * 4.0 : nil
        let jesusX = nvLerp(104, 176, enter)
        let johnX = nvLerp(310, 246, enter)
        let bow = CGFloat(0.05 * nvEase((t - 3.5) / 2))
        let johnArm: BaptismArm = t < 3.5 ? .front : .up
        BaptismPainter.figure(&ctx, .jesus, at: pt(jesusX, 556), height: 118, arm: .both, nimbus: true, walk: pace, lean: bow)
        BaptismPainter.figure(&ctx, .john, at: pt(johnX, 552), height: 116, facing: -1, arm: johnArm, beard: beardColor, camelHair: true, walk: pace)

        // вода закрывает ноги по колено, вокруг идут круги
        NoahPainter.water(&ctx, s, y: 500, amp: 3.2, wave: 70, shift: amb * 6 + 14, top: c(0x98C8D8), bottom: c(0x3A6A98), foam: 0.7, alpha: 0.88)
        BaptismPainter.ripples(&ctx, x: jesusX, y: 502, radius: 30, ambient: amb)
        BaptismPainter.ripples(&ctx, x: johnX, y: 500, radius: 30, ambient: amb)

        // струя воды на голову
        let pour = nvEase((t - 5) / 1.2)
        if pour > 0.01 {
            var bowl = Path()
            bowl.move(to: pt(196, 448))
            bowl.addQuadCurve(to: pt(210, 448), control: pt(203, 458))
            bowl.closeSubpath()
            ctx.fill(bowl, with: .color(c(0xE0B24C, pour)))
            let dropShift: [CGFloat] = [0, 4, -3, 2, -1]
            for i in 0..<5 {
                let k = ((t - 5) * 1.5 + Double(i) * 0.2).truncatingRemainder(dividingBy: 1)
                let dropY = 452 + CGFloat(k) * 52
                NoahPainter.oval(&ctx, 202 + dropShift[i] - 2.5, dropY, 5, 9, c(0xC4ECFF, 0.95 * (1 - k) * pour))
            }
        }
        BaptismPainter.sparkles(&ctx, s, ambient: amb, count: 10, y0: 470, y1: 560, seed: 5, alpha: 0.7)
    }

    // MARK: 4. Небеса отверзаются

    private static func heavens(_ ctx: inout GraphicsContext, _ s: NoahStage, _ t: Double, _ amb: Double) {
        NoahPainter.sky(&ctx, s, c(0x2C3A64), c(0x6B7FA8), c(0xE9CFA0))

        // небо раскрывается: свет разгорается, тучи расходятся в стороны
        let light = nvEase((t - 0.4) / 3.5)
        // к концу раскрытия тучи стоят там же, где на утверждённом эскизе; в начале они сдвинуты к середине
        let closed = CGFloat(1 - nvEase((t - 0.4) / 5)) * 34
        NoahPainter.halo(&ctx, 195, 160, radius: 260, color: c(0xFFF3C4), alpha: light)
        NoahPainter.halo(&ctx, 195, 160, radius: 110, color: .white, alpha: 0.9 * light)
        let beams: [(CGFloat, CGFloat, UInt32)] = [(40, 140, 0xFFE39A), (250, 352, 0xFFE39A), (140, 252, 0xFFEAB0)]
        for beam in beams {
            BaptismPainter.ray(&ctx, from: pt(195, 150), left: beam.0, right: beam.1, to: 510, color: c(beam.2), alpha: 0.20 * light)
        }
        NoahPainter.cloud(&ctx, 36 + closed, 112, scale: 2.0, color: c(0x46557C), alpha: 0.95)
        NoahPainter.cloud(&ctx, 352 - closed, 96, scale: 2.1, color: c(0x3E4D74), alpha: 0.95)
        NoahPainter.cloud(&ctx, 50 + closed * 0.7, 250, scale: 1.6, color: c(0x5B6C92), alpha: 0.9)
        NoahPainter.cloud(&ctx, 346 - closed * 0.7, 262, scale: 1.6, color: c(0x566790), alpha: 0.9)
        NoahPainter.cloud(&ctx, 120 + closed * 1.2, 40, scale: 1.8, color: c(0x334069), alpha: 0.9)
        NoahPainter.cloud(&ctx, 290 - closed * 1.2, 28, scale: 1.8, color: c(0x334069), alpha: 0.9)

        NoahPainter.hills(&ctx, s, base: 356, amplitude: 20, wave: 96, phase: 0.5, top: c(0x8A8AA8), bottom: c(0x5E607F))
        NoahPainter.hills(&ctx, s, base: 384, amplitude: 12, wave: 70, phase: 1.8, top: c(0x8A7A62), bottom: c(0x5A4A3A))
        farShore(&ctx, s, y: 398, top: c(0x8C7556), bottom: c(0x5A4836))
        BaptismPainter.palm(&ctx, x: 30, y: 408, scale: 0.9, lean: 6, ambient: amb)
        BaptismPainter.palm(&ctx, x: 362, y: 404, scale: 0.8, lean: -6, ambient: amb)
        river(&ctx, s, shore: 398, top: c(0xA9C8DC), bottom: c(0x3C6592), shift: amb * 5 + 24, foam: 0.55)
        BaptismPainter.sparkles(&ctx, s, ambient: amb, count: 30, y0: 410, y1: 560, seed: 31, alpha: 0.7)
        NoahPainter.halo(&ctx, 195, 470, radius: 110, color: c(0xFFF3C4), alpha: 0.9 * light)

        BaptismPainter.figure(&ctx, .jesus, at: pt(192, 554), height: 118, arm: .both, nimbus: true)
        BaptismPainter.figure(&ctx, .john, at: pt(274, 550), height: 112, facing: -1, arm: .up, beard: beardColor, camelHair: true)
        NoahPainter.water(&ctx, s, y: 502, amp: 3.2, wave: 70, shift: amb * 6 + 6, top: c(0xA6CADC), bottom: c(0x3C6592), foam: 0.7, alpha: 0.88)
        BaptismPainter.ripples(&ctx, x: 192, y: 504, radius: 32, ambient: amb)
        BaptismPainter.ripples(&ctx, x: 274, y: 502, radius: 28, ambient: amb)
        BaptismPainter.sparkles(&ctx, s, ambient: amb, count: 12, y0: 470, y1: 560, seed: 8, alpha: 0.8)

        // голубь спускается с неба на Иисуса
        let appear = nvEase((t - 2.2) / 1.6)
        let down = nvEase((t - 2.5) / 6)
        let doveY = nvLerp(110, 296, down)
        let doveSize = nvLerp(30, 52, down)
        let tilt = Double(nvLerp(24, -8, down))
        let flap = CGFloat(0.55 + 0.45 * sin(amb * 9)) * CGFloat(1 - 0.6 * down)
        NoahPainter.halo(&ctx, 195, doveY - 4, radius: 78, color: c(0xFFCF6A), alpha: 0.75 * appear)
        var bird = ctx
        bird.translateBy(x: 195, y: doveY)
        bird.rotate(by: .degrees(tilt))
        NoahPainter.dove(&bird, at: pt(0, 0), size: doveSize, facing: 1, flap: flap, leaf: false, alpha: appear)
    }

    // MARK: 5. Глас с небес

    private static func voice(_ ctx: inout GraphicsContext, _ s: NoahStage, _ t: Double, _ amb: Double) {
        NoahPainter.sky(&ctx, s, c(0x463C86), c(0xD98F78), c(0xFFD9A0))

        // золотой свет разгорается и дышит, лучи медленно качаются
        let glow = nvEase(t / 3)
        let breath = 1 + 0.04 * sin(amb * 1.4)
        NoahPainter.halo(&ctx, 195, 180, radius: 320 * CGFloat(breath), color: c(0xFFF3C4), alpha: 0.85 * glow)
        NoahPainter.halo(&ctx, 195, 170, radius: 120, color: .white, alpha: 0.8 * glow)
        for i in 0..<9 {
            let angle = Double(i - 4) * 17 * Double.pi / 180
            let sway = CGFloat(sin(amb * 0.25 + Double(i))) * 10
            let tx = 195 + CGFloat(tan(angle)) * 330 + sway
            BaptismPainter.ray(&ctx, from: pt(195, 220), left: tx - 22, right: tx + 22, to: 560, color: c(0xFFF0B8), alpha: 0.13 * glow)
        }
        NoahPainter.cloud(&ctx, 30, 100, scale: 1.8, color: c(0xA07AA8), alpha: 0.7)
        NoahPainter.cloud(&ctx, 360, 120, scale: 1.8, color: c(0x9A74A2), alpha: 0.7)
        NoahPainter.cloud(&ctx, 60, 330, scale: 1.2, color: c(0xF0C6A4), alpha: 0.6)
        NoahPainter.cloud(&ctx, 340, 340, scale: 1.2, color: c(0xF0C6A4), alpha: 0.6)

        NoahPainter.hills(&ctx, s, base: 376, amplitude: 20, wave: 96, phase: 0.9, top: c(0xC99A82), bottom: c(0x98688A))
        NoahPainter.hills(&ctx, s, base: 408, amplitude: 12, wave: 70, phase: 2.0, top: c(0xB88A5A), bottom: c(0x6F4A3A))
        farShore(&ctx, s, y: 424, top: c(0xA98A60), bottom: c(0x6A5238))
        BaptismPainter.palm(&ctx, x: 24, y: 434, scale: 1.0, lean: 6, ambient: amb)
        BaptismPainter.palm(&ctx, x: 366, y: 430, scale: 0.95, lean: -6, ambient: amb)
        BaptismPainter.palm(&ctx, x: 64, y: 430, scale: 0.7, lean: -3, ambient: amb)
        river(&ctx, s, shore: 424, top: c(0xC9A3B8), bottom: c(0x5F4F8E), shift: amb * 5 + 16, foam: 0.5)

        // золотая дорожка на воде под Иисусом
        NoahPainter.oval(&ctx, 150, 440, 90, 120, c(0xFFE6A8, 0.22 * glow))
        BaptismPainter.sparkles(&ctx, s, ambient: amb, count: 34, y0: 436, y1: 560, seed: 41, alpha: 0.85)

        BaptismPainter.figure(&ctx, .jesus, at: pt(188, 542), height: 110, arm: .both, nimbus: true)
        BaptismPainter.figure(&ctx, .john, at: pt(248, 538), height: 104, facing: -1, arm: .up, beard: beardColor, camelHair: true)
        NoahPainter.water(&ctx, s, y: 498, amp: 3.0, wave: 70, shift: amb * 6 + 22, top: c(0xC49CB4), bottom: c(0x5A4A8A), foam: 0.7, alpha: 0.86)
        BaptismPainter.ripples(&ctx, x: 188, y: 500, radius: 30, ambient: amb)
        BaptismPainter.ripples(&ctx, x: 248, y: 498, radius: 26, ambient: amb)

        // песчаные берега по краям, народ смотрит вверх
        var left = Path()
        left.move(to: pt(-10, 540))
        left.addQuadCurve(to: pt(126, 548), control: pt(60, 520))
        left.addQuadCurve(to: pt(130, 600), control: pt(150, 566))
        left.addLine(to: pt(-10, 600))
        left.closeSubpath()
        ctx.fill(left, with: NoahPainter.vertical(c(0xE8C48C), c(0x8A6540), from: 520, to: 600))
        var right = Path()
        right.move(to: pt(400, 536))
        right.addQuadCurve(to: pt(262, 546), control: pt(330, 516))
        right.addQuadCurve(to: pt(258, 600), control: pt(236, 566))
        right.addLine(to: pt(400, 600))
        right.closeSubpath()
        ctx.fill(right, with: NoahPainter.vertical(c(0xE8C48C), c(0x8A6540), from: 520, to: 600))

        let look = CGFloat(sin(amb * 0.8)) * 0.012
        BaptismPainter.figure(&ctx, crowd[0], at: pt(34, 566), height: 92, arm: .up, lean: look)
        BaptismPainter.figure(&ctx, crowd[4], at: pt(88, 574), height: 74, arm: .up, lean: -look)
        BaptismPainter.figure(&ctx, crowd[5], at: pt(308, 570), height: 88, facing: -1, arm: .up, lean: look)
        BaptismPainter.figure(&ctx, crowd[6], at: pt(360, 562), height: 96, facing: -1, lean: -look)

        // голубь парит в свете над рекой
        let hover = CGFloat(sin(amb * 1.4)) * 3
        let flap = CGFloat(0.5 + 0.4 * sin(amb * 6))
        NoahPainter.halo(&ctx, 195, 150, radius: 60, color: c(0xFFE39A), alpha: 0.85 * glow)
        var hovering = ctx
        hovering.translateBy(x: 195, y: 154 + hover)
        hovering.rotate(by: .degrees(-4))
        NoahPainter.dove(&hovering, at: pt(0, 0), size: 32, facing: 1, flap: flap, leaf: false, alpha: glow)
        NoahPainter.bird(&ctx, at: pt(70, 150), size: 7, flap: CGFloat(0.6 + 0.6 * sin(amb * 7)))
        NoahPainter.bird(&ctx, at: pt(310, 170), size: 6.5, flap: CGFloat(0.6 + 0.6 * sin(amb * 7 + 1)))
    }
}
