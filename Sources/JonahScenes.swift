import SwiftUI

// MARK: - Мультфильм «Иона и кит»: шесть сцен
// 0 Иона бежит от Господа, 1 буря, 2 Иону бросают в море, 3 большая рыба, 4 во чреве, 5 на суше.
// Каждая сцена — чистая функция времени: кадр определяется t (секунды с начала сцены) и ambient (часы для воды, света и мерцания).
// Числа те же, что в эскизах, которые утверждал владелец: поле 390×844, земля на 464, сцена поднята на NoahStage.lift.

enum JonahArt {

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
        case 0: flee(&g, s, t, ambient)
        case 1: storm(&g, s, t, ambient)
        case 2: overboard(&g, s, t, ambient)
        case 3: whaleRises(&g, s, t, ambient)
        case 4: inside(&g, s, t, ambient)
        default: shore(&g, s, t, ambient)
        }
    }

    // MARK: Общее

    private static func c(_ v: UInt32, _ a: Double = 1) -> Color { BaptismPainter.hex(v, a) }

    private static func pt(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: x, y: y) }

    private static func rad(_ degrees: Double) -> CGFloat { CGFloat(degrees * Double.pi / 180) }

    private static func stageRect(_ s: NoahStage) -> CGRect {
        CGRect(x: s.left, y: s.top, width: s.right - s.left, height: s.bottom - s.top)
    }

    /// Моряки: цвета одежды по кругу
    private static let crew: [NativityPerson] = [.sailorRed, .sailorGreen, .sailorGold, .sailorIndigo]

    private static let beardColor = BaptismPainter.hex(0x4A3A2C)

    /// Короткая вспышка в момент at шириной width: от 0 до 1
    private static func pulse(_ t: Double, at: Double, width: Double) -> Double {
        max(0, 1 - abs(t - at) / width)
    }

    // MARK: 0. Иона бежит от Господа

    private static func flee(_ ctx: inout GraphicsContext, _ s: NoahStage, _ t: Double, _ amb: Double) {
        let tt = CGFloat(t)
        NoahPainter.sky(&ctx, s, c(0x34497F), c(0xD99A80), c(0xFCDCA4))
        NoahPainter.halo(&ctx, 74, 150, radius: 160, color: c(0xFFF0C4), alpha: 0.9)
        NoahPainter.dot(&ctx, 74, 150, 14, c(0xFFF6DC))
        NoahPainter.cloud(&ctx, 70 + tt * 2, 126, scale: 1.5, color: c(0xF0C6B4), alpha: 0.65)
        NoahPainter.cloud(&ctx, 300 - tt * 2, 210, scale: 1.1, color: c(0xF4CFB0), alpha: 0.5)

        NoahPainter.hills(&ctx, s, base: 388, amplitude: 22, wave: 92, phase: 0.6, top: c(0xD9A58A), bottom: c(0xB3786F))
        // повеление Господа: луч света падает на Ниневию вдали
        BaptismPainter.ray(&ctx, from: pt(74, 160), left: 6, right: 112, to: 420, color: c(0xFFF0B8), alpha: 0.20 + 0.04 * sin(amb * 1.2))
        JonahPainter.city(&ctx, x: 70, y: 400, scale: 0.7, wall: c(0xE2B78F), dark: c(0xA97A58), glow: 0.5 + 0.5 * sin(amb * 1.5))
        NoahPainter.hills(&ctx, s, base: 420, amplitude: 14, wave: 74, phase: 2.2, top: c(0xCF9A62), bottom: c(0x9B6A41))
        BaptismPainter.palm(&ctx, x: 24, y: 446, scale: 0.8, lean: 6, ambient: amb)
        NoahPainter.water(&ctx, s, y: 446, amp: 3, wave: 64, shift: amb * 5 + 10, top: c(0xF0C4A0), bottom: c(0x7A88B4), foam: 0.45)
        BaptismPainter.sparkles(&ctx, s, ambient: amb, count: 16, y0: 456, y1: 520, seed: 3, alpha: 0.5)

        // корабль покачивается у причала; один моряк машет рукой
        let bob = CGFloat(sin(amb * 1.3)) * 2.5
        JonahPainter.ship(&ctx, x: 262, y: 512 + bob, length: 224, tilt: 1.5 * sin(amb * 1.1), sail: .furled)
        let wave: BaptismArm = sin(amb * 2.4) > 0 ? .up : .rest
        BaptismPainter.figure(&ctx, crew[0], at: pt(222, 471 + bob), height: 48, facing: -1)
        BaptismPainter.figure(&ctx, crew[1], at: pt(258, 471 + bob), height: 48, arm: wave)
        BaptismPainter.figure(&ctx, crew[2], at: pt(296, 471 + bob), height: 48)

        // причал со сваями и бочками
        let planks = CGRect(x: -6, y: 524, width: 232, height: 14)
        ctx.fill(Path(roundedRect: planks, cornerRadius: 2), with: NoahPainter.vertical(c(0xA5723E), c(0x6A4426), from: 524, to: 538))
        let posts: [CGFloat] = [14, 74, 134, 196]
        for px in posts {
            NoahPainter.box(&ctx, px, 536, 9, 54, c(0x4E321D), radius: 2)
        }
        let barrelA = CGRect(x: 150, y: 506, width: 22, height: 24)
        let barrelB = CGRect(x: 176, y: 512, width: 20, height: 20)
        ctx.fill(Path(ellipseIn: barrelA), with: NoahPainter.vertical(c(0xA8754A), c(0x5F3D24), from: barrelA.minY, to: barrelA.maxY))
        ctx.fill(Path(ellipseIn: barrelB), with: NoahPainter.vertical(c(0xA8754A), c(0x5F3D24), from: barrelB.minY, to: barrelB.maxY))

        // Иона идёт по причалу к кораблю и оглядывается на свет
        BaptismPainter.ray(&ctx, from: pt(10, 70), left: 70, right: 190, to: 530, color: c(0xFFF0B8), alpha: 0.12)
        let walkIn = nvEase(t / 7)
        let pace: Double? = walkIn < 0.995 ? t * 4.0 : nil
        BaptismPainter.figure(&ctx, .jonah, at: pt(nvLerp(30, 112, walkIn), 530), height: 112, arm: .front, beard: beardColor, walk: pace)

        NoahPainter.bird(&ctx, at: pt(250 + tt * 5, 330), size: 8, flap: CGFloat(0.6 + 0.6 * sin(amb * 7)))
        NoahPainter.bird(&ctx, at: pt(282 + tt * 5, 312), size: 7, flap: CGFloat(0.6 + 0.6 * sin(amb * 7 + 1)))
        NoahPainter.bird(&ctx, at: pt(130 + tt * 4, 350), size: 6, flap: CGFloat(0.6 + 0.6 * sin(amb * 7 + 2)))
    }

    // MARK: 1. Буря

    private static func storm(_ ctx: inout GraphicsContext, _ s: NoahStage, _ t: Double, _ amb: Double) {
        let tt = CGFloat(t)
        NoahPainter.sky(&ctx, s, c(0x161C32), c(0x3A4768), c(0x76829E))
        NoahPainter.rain(&ctx, s, ambient: amb, count: 150, color: c(0xCFE2F7), alpha: 0.5, speed: 1.5, seed: 3)
        NoahPainter.cloud(&ctx, 60 + tt * 4, 110, scale: 2.3, color: c(0x262F4C), alpha: 0.98)
        NoahPainter.cloud(&ctx, 335 - tt * 4, 88, scale: 2.5, color: c(0x222A46), alpha: 0.98)
        NoahPainter.cloud(&ctx, 200 + tt * 3, 214, scale: 2.1, color: c(0x303A5A), alpha: 0.95)
        NoahPainter.cloud(&ctx, 30 + tt * 5, 310, scale: 1.8, color: c(0x2B3452), alpha: 0.9)
        NoahPainter.cloud(&ctx, 360 - tt * 5, 320, scale: 1.9, color: c(0x2E3856), alpha: 0.9)

        // молнии: две за сцену, у каждой короткий повтор
        let bolt = max(pulse(t, at: 1.3, width: 0.30), pulse(t, at: 1.75, width: 0.12), pulse(t, at: 5.6, width: 0.30), pulse(t, at: 5.95, width: 0.12))
        ctx.fill(Path(stageRect(s)), with: .color(Color.white.opacity(0.16 * bolt)))
        JonahPainter.lightning(&ctx, x: 262, y: 120, height: 240, alpha: min(1, bolt * 1.4))

        NoahPainter.water(&ctx, s, y: 398, amp: 9, wave: 90, shift: amb * 14 + 12, top: c(0x4A6A8E), bottom: c(0x17284A), foam: 0.55)
        NoahPainter.water(&ctx, s, y: 430, amp: 13, wave: 110, shift: amb * 18 + 44, top: c(0x3E5F86), bottom: c(0x122240), foam: 0.7)

        // корабль бросает на волнах: крен и подъём меняются сами собой
        let tilt = -8 + 7 * sin(amb * 1.5)
        let lift = CGFloat(sin(amb * 1.1 + 1)) * 8
        JonahPainter.ship(&ctx, x: 190, y: 506 + lift, length: 280, tilt: tilt, sail: .torn)
        let places: [CGFloat] = [-70, -22, 28, 76]
        for (index, dx) in places.enumerated() {
            let spot = JonahPainter.onShip(x: 190, y: 506 + lift, tilt: tilt, dx: dx, dy: -0.19 * 280)
            let swing = sin(amb * 3 + Double(index) * 1.7) > 0
            let arm: BaptismArm
            switch index {
            case 0: arm = swing ? .up : .both
            case 1: arm = swing ? .both : .up
            case 2: arm = .up
            default: arm = .rest
            }
            BaptismPainter.figure(&ctx, crew[index], at: spot, height: 54, arm: arm, lean: rad(tilt))
        }

        NoahPainter.water(&ctx, s, y: 534, amp: 17, wave: 120, shift: amb * 22 + 70, top: c(0x3A5A82), bottom: c(0x0E1D38), foam: 0.8, alpha: 0.93)
        NoahPainter.water(&ctx, s, y: 584, amp: 20, wave: 150, shift: amb * 12 + 18, top: c(0x2F4C74), bottom: c(0x0A1630), foam: 0.55, alpha: 0.96)
        BaptismPainter.sparkles(&ctx, s, ambient: amb, count: 30, y0: 430, y1: 620, seed: 9, alpha: 0.55)
    }

    // MARK: 2. Иону бросают в море

    private static func overboard(_ ctx: inout GraphicsContext, _ s: NoahStage, _ t: Double, _ amb: Double) {
        let tt = CGFloat(t)
        // море утихает: спокойная вода и свет приходят справа налево
        let calm = nvEase((t - 3) / 6)
        NoahPainter.sky(&ctx, s, c(0x2A3350), c(0x8A93AD), c(0xF1DCAE))
        NoahPainter.halo(&ctx, 330, 170, radius: 180, color: c(0xFFF3C4), alpha: 0.55 + 0.30 * calm)
        BaptismPainter.ray(&ctx, from: pt(330, 160), left: 250, right: 390, to: 520, color: c(0xFFEAB0), alpha: 0.06 + 0.10 * calm)
        NoahPainter.cloud(&ctx, 50 + tt * 2, 120, scale: 2.0, color: c(0x323C5C), alpha: 0.95)
        NoahPainter.cloud(&ctx, 150 + tt * 2, 230, scale: 1.8, color: c(0x434E70), alpha: 0.9)
        NoahPainter.cloud(&ctx, 350 - tt * 2, 250, scale: 1.1, color: c(0xE8D0B4), alpha: 0.5)
        JonahPainter.rainPatch(&ctx, ambient: amb, count: 80, x0: s.left, x1: nvLerp(230, 110, calm), y0: 0, y1: 520, seed: 5, alpha: 0.45 * (1 - 0.8 * calm), speed: 1.4)
        NoahPainter.water(&ctx, s, y: 414, amp: 8, wave: 90, shift: amb * 10 + 14, top: c(0x6A86A8), bottom: c(0x243A5E), foam: 0.5)

        let tilt = -4 + 3 * (1 - calm) * sin(amb * 1.3)
        let lift = CGFloat(sin(amb * 1.0)) * 3 * CGFloat(1 - calm * 0.6)
        JonahPainter.ship(&ctx, x: 150, y: 506 + lift, length: 300, tilt: tilt, sail: .furled)
        let deckY: CGFloat = -0.19 * 300 + 4
        let places: [(CGFloat, Int, BaptismArm)] = [(-54, 1, .up), (18, 2, .up), (76, 0, .front)]
        let heights: [CGFloat] = [54, 56, 58]
        for (index, item) in places.enumerated() {
            let spot = JonahPainter.onShip(x: 150, y: 506 + lift, tilt: tilt, dx: item.0, dy: deckY)
            BaptismPainter.figure(&ctx, crew[item.1], at: spot, height: heights[index], arm: item.2, lean: rad(tilt))
        }

        // Иону подхватили и перебросили через борт; к концу он уходит под воду
        let flight = nvEase((t - 1.2) / 3.0)
        let sinking = nvEase((t - 4.2) / 2.4)
        let jx = nvLerp(230, 270, flight)
        let jy = 444 - 140 * CGFloat(sin(flight * Double.pi * 0.85)) + 190 * CGFloat(sinking)
        let jlean = rad(Double(nvLerp(10, 156, flight)))
        var thrown = ctx
        thrown.opacity = 1 - sinking
        if t > 1.2 {
            BaptismPainter.figure(&thrown, .jonah, at: pt(jx, jy), height: 92, arm: .up, beard: beardColor, lean: jlean)
        } else {
            BaptismPainter.figure(&thrown, .jonah, at: pt(226, 444 + lift), height: 92, arm: .both, beard: beardColor, lean: rad(tilt))
        }

        // спокойная вода справа: край размыт, чтобы море утихало плавно
        let edge = nvLerp(330, 196, calm)
        var calmLayer = ctx
        calmLayer.clipToLayer { mask in
            mask.fill(Path(stageRect(s)), with: .linearGradient(Gradient(colors: [Color.black.opacity(0), Color.black]), startPoint: pt(edge, 0), endPoint: pt(edge + 107, 0)))
        }
        NoahPainter.water(&calmLayer, s, y: 498, amp: 3, wave: 70, shift: amb * 5 + 8, top: c(0xA9CFE0), bottom: c(0x2F5F8F), foam: 0.5)
        NoahPainter.halo(&calmLayer, 330, 520, radius: 140, color: c(0xFFF6D8), alpha: 0.5)
        BaptismPainter.sparkles(&calmLayer, s, ambient: amb, count: 20, y0: 500, y1: 640, seed: 14, alpha: 0.7)

        JonahPainter.splash(&ctx, x: 276, y: 498, progress: (t - 4.3) / 2.4)
        if t > 5 {
            BaptismPainter.ripples(&ctx, x: 300, y: 538, radius: 26, ambient: amb, alpha: 0.5 * calm)
        }
        NoahPainter.bird(&ctx, at: pt(300 - tt * 3, 252), size: 7, flap: CGFloat(0.6 + 0.6 * sin(amb * 7)))
    }

    // MARK: 3. Большая рыба

    private static func whaleRises(_ ctx: inout GraphicsContext, _ s: NoahStage, _ t: Double, _ amb: Double) {
        let tt = CGFloat(t)
        NoahPainter.sky(&ctx, s, c(0x5A86C8), c(0xBCD3E6), c(0xFDECC8))
        NoahPainter.halo(&ctx, 310, 120, radius: 150, color: c(0xFFF6D8), alpha: 0.8)
        NoahPainter.dot(&ctx, 310, 120, 13, c(0xFFFBE8))
        NoahPainter.cloud(&ctx, 80 + tt * 2, 150, scale: 1.2, color: .white, alpha: 0.85)
        NoahPainter.cloud(&ctx, 290 - tt * 2, 230, scale: 0.9, color: .white, alpha: 0.75)

        // корабль вдали, на нём спокойно
        let bob = CGFloat(sin(amb * 1.2)) * 1.6
        JonahPainter.ship(&ctx, x: 86, y: 312 + bob, length: 118, tilt: sin(amb * 1.0), sail: .full)
        let deckers: [(CGFloat, Int)] = [(-18, 2), (4, 0), (24, 1)]
        for item in deckers {
            BaptismPainter.figure(&ctx, crew[item.1], at: pt(86 + item.0, 296 + bob), height: 22)
        }

        // толща воды: у поверхности светлее, внизу темнее
        let sea = Gradient(stops: [
            Gradient.Stop(color: c(0x7FD0E0), location: 0),
            Gradient.Stop(color: c(0x2F8CB4), location: 0.22),
            Gradient.Stop(color: c(0x145284), location: 0.60),
            Gradient.Stop(color: c(0x0A2A52), location: 1)
        ])
        let body = CGRect(x: s.left, y: 314, width: s.right - s.left, height: s.bottom - 314)
        ctx.fill(Path(body), with: .linearGradient(sea, startPoint: pt(0, 314), endPoint: pt(0, 1158)))
        NoahPainter.water(&ctx, s, y: 314, amp: 2.5, wave: 60, shift: amb * 8, top: Color.clear, bottom: Color.clear, foam: 0.8)
        let beams: [(CGFloat, CGFloat, Double)] = [(250, 350, 0.18), (170, 250, 0.12), (310, 390, 0.12)]
        for (index, beam) in beams.enumerated() {
            let shimmer = 0.8 + 0.2 * sin(amb * 0.9 + Double(index) * 2)
            BaptismPainter.ray(&ctx, from: pt((beam.0 + beam.1) / 2, 314), left: beam.0 - 80, right: beam.1 - 30, to: 700, color: c(0xE8FAFF), alpha: beam.2 * shimmer)
        }
        JonahPainter.seaweed(&ctx, x: 40, y: 640, height: 120, seed: 4, color: c(0x3F8F5A), width: 4, ambient: amb)
        JonahPainter.seaweed(&ctx, x: 350, y: 650, height: 130, seed: 7, color: c(0x2F7A52), width: 4, ambient: amb)
        JonahPainter.fish(&ctx, x: 60 + 16 * CGFloat(sin(amb * 0.5)), y: 470, size: 26, color: c(0xF2A248), facing: 1, flick: CGFloat(sin(amb * 6)))
        JonahPainter.fish(&ctx, x: 330 - 12 * CGFloat(sin(amb * 0.4)), y: 600, size: 20, color: c(0xE8C858), facing: -1, flick: CGFloat(sin(amb * 6 + 1)))

        // кит поднимается из глубины; пасть раскрывается; потом смыкается, и кит уходит вниз
        let rise = nvEase(t / 4.5)
        let dive = nvEase((t - 10) / 2)
        let whaleY = nvLerp(900, 584, rise) + 140 * CGFloat(dive)
        let jaw: Double
        if t < 8.5 {
            jaw = Double(nvLerp(10, 50, nvEase((t - 2.5) / 2.5)))
        } else {
            jaw = Double(nvLerp(50, 4, nvEase((t - 8.5) / 2.5)))
        }
        let rot = Double(nvLerp(-24, -62, nvEase(t / 4.5)))
        JonahPainter.whale(&ctx, x: 204, y: whaleY, length: 430, open: jaw, rot: rot, tail: 4 * sin(amb * 2))

        // Иона падает в воду и уходит в пасть
        let drop = nvEase((t - 3) / 6)
        JonahPainter.splash(&ctx, x: 292, y: 314, progress: (t - 2.6) / 2.5)
        var falling = ctx
        falling.opacity = 1 - nvEase((t - 8.2) / 1.2)
        if t > 3 {
            BaptismPainter.figure(&falling, .jonah, at: pt(nvLerp(296, 290, drop), nvLerp(290, 368, drop)), height: 72, arm: .up, beard: beardColor, lean: rad(174))
        }
        JonahPainter.bubbles(&ctx, ambient: amb, count: 16, x0: 40, x1: 360, y0: 330, y1: 700, seed: 5, alpha: 0.55)
    }

    // MARK: 4. Во чреве рыбы

    private static func inside(_ ctx: inout GraphicsContext, _ s: NoahStage, _ t: Double, _ amb: Double) {
        let area = Path(stageRect(s))
        ctx.fill(area, with: NoahPainter.vertical(c(0x2A0A1A), c(0x1C0612), from: s.top, to: s.bottom))
        // стены изнутри: свет у горла, дальше всё темнее
        let wall = Gradient(stops: [
            Gradient.Stop(color: c(0xCFEEFA), location: 0),
            Gradient.Stop(color: c(0xE79AB0), location: 0.05),
            Gradient.Stop(color: c(0xB24F72), location: 0.30),
            Gradient.Stop(color: c(0x6A1D3A), location: 0.65),
            Gradient.Stop(color: c(0x2A0A1A), location: 1)
        ])
        ctx.fill(area, with: .radialGradient(wall, center: pt(195, 330), startRadius: 0, endRadius: 560))

        // три дня и три ночи: свет у горла то разгорается, то гаснет
        let day = 0.5 + 0.5 * sin(t * 1.37 - 1.0)
        NoahPainter.halo(&ctx, 195, 330, radius: 70, color: c(0xDFF6FF), alpha: 0.35 + 0.55 * day)

        // рёбра: арки вдоль стен, ближние крупные, дальние мелкие
        for i in 0..<9 {
            let k = CGFloat(i)
            let breathe = 1 + 0.012 * CGFloat(sin(amb * 1.1 + Double(i) * 0.4))
            let rx = (34 + k * 40 + k * k * 2.0) * breathe
            let cy = 318 + k * 24 + k * k * 1.6
            let ry = rx * 1.05
            var arch = Path()
            arch.move(to: pt(195 - rx, cy + 520))
            arch.addLine(to: pt(195 - rx, cy))
            arch.addCurve(to: pt(195, cy - ry), control1: pt(195 - rx, cy - ry * 0.5523), control2: pt(195 - rx * 0.5523, cy - ry))
            arch.addCurve(to: pt(195 + rx, cy), control1: pt(195 + rx * 0.5523, cy - ry), control2: pt(195 + rx, cy - ry * 0.5523))
            arch.addLine(to: pt(195 + rx, cy + 520))
            let shadow = arch.offsetBy(dx: 0, dy: 5)
            ctx.stroke(arch, with: .color(c(0xF4E6CF, 0.22 + Double(i) * 0.05)), lineWidth: 3 + k * 1.8)
            ctx.stroke(shadow, with: .color(c(0x4A1228, 0.30)), lineWidth: 1.4 + k * 0.5)
        }
        // ночью темнее
        ctx.fill(area, with: .color(c(0x0A0410, 0.38 * (1 - day))))

        let weeds: [(CGFloat, Int)] = [(60, 2), (140, 4), (250, 6), (330, 8)]
        for weed in weeds {
            JonahPainter.seaweed(&ctx, x: weed.0, y: 150, height: -95, seed: weed.1, color: c(0x4F9A62), width: 5, ambient: amb)
        }

        // Иона молится; вокруг него тёплый свет
        NoahPainter.halo(&ctx, 195, 560, radius: 200, color: c(0xFFE39A), alpha: 0.80 + 0.12 * sin(amb * 1.6))
        let floor = CGRect(x: 60, y: 628, width: 270, height: 70)
        ctx.fill(Path(ellipseIn: floor), with: NoahPainter.vertical(c(0x6E2442), c(0x2A0A1A), from: floor.minY, to: floor.maxY))
        BaptismPainter.ripples(&ctx, x: 195, y: 650, radius: 54, ambient: amb, alpha: 0.35)
        BaptismPainter.figure(&ctx, .jonah, at: pt(195, 650), height: 124, arm: .wide, beard: beardColor, lean: CGFloat(sin(amb * 0.7)) * 0.012)
        JonahPainter.bubbles(&ctx, ambient: amb, count: 14, x0: 30, x1: 360, y0: 380, y1: 620, seed: 12, alpha: 0.5)
        BaptismPainter.sparkles(&ctx, s, ambient: amb, count: 18, y0: 400, y1: 660, seed: 31, alpha: 0.55)
    }

    // MARK: 5. На суше

    private static func shore(_ ctx: inout GraphicsContext, _ s: NoahStage, _ t: Double, _ amb: Double) {
        let tt = CGFloat(t)
        NoahPainter.sky(&ctx, s, c(0x4A5A96), c(0xF0A07A), c(0xFFE0A8))
        let rise = nvEase(t / 8)
        NoahPainter.halo(&ctx, 292, nvLerp(430, 418, rise), radius: 190, color: c(0xFFF0C4), alpha: 0.80 + 0.15 * rise)
        NoahPainter.dot(&ctx, 292, nvLerp(430, 418, rise), 17, c(0xFFF6DC))
        let fan: [CGFloat] = [-60, 10, 80]
        for dx in fan {
            BaptismPainter.ray(&ctx, from: pt(292, 416), left: 292 + dx - 60, right: 292 + dx + 60, to: 250, color: c(0xFFE9AE), alpha: 0.07 + 0.02 * sin(amb * 0.8))
        }
        NoahPainter.cloud(&ctx, 72 + tt * 2, 150, scale: 1.4, color: c(0xF3C2AE), alpha: 0.65)
        NoahPainter.cloud(&ctx, 300 - tt * 2, 240, scale: 1.0, color: c(0xF4CFB0), alpha: 0.5)
        NoahPainter.hills(&ctx, s, base: 396, amplitude: 24, wave: 96, phase: 1.1, top: c(0xD9A58A), bottom: c(0xA8707A))
        NoahPainter.hills(&ctx, s, base: 428, amplitude: 14, wave: 74, phase: 0.4, top: c(0xCF9A62), bottom: c(0x8C5A3A))
        JonahPainter.city(&ctx, x: 290, y: 442, scale: 0.92, wall: c(0xE8BD90), dark: c(0xA97A58), glow: 0.6 + 0.4 * sin(amb * 1.5))
        NoahPainter.hills(&ctx, s, base: 470, amplitude: 6, wave: 90, phase: 2.0, top: c(0xC58F58), bottom: c(0x8A5A38))
        BaptismPainter.palm(&ctx, x: 366, y: 476, scale: 0.9, lean: -6, ambient: amb)

        // море слева: кит выбросил Иону и закрывает пасть, фонтан над головой
        NoahPainter.water(&ctx, s, y: 470, amp: 3, wave: 64, shift: amb * 5 + 18, top: c(0xF0C4A0), bottom: c(0x6A78A8), foam: 0.5)
        let jaw = Double(nvLerp(34, 4, nvEase(t / 4)))
        let spout = max(0, sin(amb * 1.1))
        JonahPainter.whale(&ctx, x: 70, y: 520 + CGFloat(sin(amb * 1.2)) * 3, length: 320, open: jaw, spout: spout, tail: 5 * sin(amb * 1.8))
        NoahPainter.water(&ctx, s, y: 518, amp: 3.2, wave: 70, shift: amb * 6 + 8, top: c(0xE8BFAE), bottom: c(0x58689A), foam: 0.7, alpha: 0.9)
        BaptismPainter.sparkles(&ctx, s, ambient: amb, count: 14, y0: 480, y1: 560, seed: 8, alpha: 0.7)

        // песчаный берег и тропа к городу
        var beach = Path()
        beach.move(to: pt(118, 548))
        beach.addQuadCurve(to: pt(260, 530), control: pt(170, 520))
        beach.addQuadCurve(to: pt(400, 528), control: pt(340, 534))
        beach.addLine(to: pt(400, s.bottom))
        beach.addLine(to: pt(-10, s.bottom))
        beach.addQuadCurve(to: pt(118, 548), control: pt(44, 704))
        beach.closeSubpath()
        ctx.fill(beach, with: NoahPainter.vertical(c(0xECC88C), c(0x9B7344), from: 520, to: 844))
        var trail = Path()
        trail.move(to: pt(214, 560))
        trail.addQuadCurve(to: pt(330, 470), control: pt(290, 520))
        trail.addLine(to: pt(346, 470))
        trail.addQuadCurve(to: pt(276, 574), control: pt(320, 530))
        trail.closeSubpath()
        ctx.fill(trail, with: .color(c(0xF6DFAE, 0.5)))
        BaptismPainter.reeds(&ctx, x: 362, y: 536, count: 5, height: 28, seed: 3, ambient: amb)

        // Иона вылетает из пасти на берег, встаёт и идёт к Ниневии
        let fly = nvEase(t / 1.6)
        let walk = nvEase((t - 3.5) / 9.5)
        if t < 1.7 {
            let jx = nvLerp(232, 236, fly)
            let jy = 586 - 116 * CGFloat(sin(fly * Double.pi))
            BaptismPainter.figure(&ctx, .jonah, at: pt(jx, jy), height: 124, arm: .up, beard: beardColor, lean: rad(Double(nvLerp(-100, 0, fly))))
        } else {
            let pace: Double? = (t > 3.5 && walk < 0.995) ? t * 3.6 : nil
            let arm: BaptismArm = t < 3.5 ? .both : .front
            let height = nvLerp(124, 94, walk)
            BaptismPainter.figure(&ctx, .jonah, at: pt(nvLerp(236, 300, walk), nvLerp(586, 512, walk)), height: height, arm: arm, beard: beardColor, walk: pace)
        }
        JonahPainter.splash(&ctx, x: 205, y: 520, progress: (t - 0.2) / 2.2)

        NoahPainter.bird(&ctx, at: pt(86 + tt * 4, 200), size: 8, flap: CGFloat(0.6 + 0.6 * sin(amb * 7)))
        NoahPainter.bird(&ctx, at: pt(120 + tt * 4, 224), size: 6.5, flap: CGFloat(0.6 + 0.6 * sin(amb * 7 + 1)))
        NoahPainter.bird(&ctx, at: pt(330 - tt * 3, 150), size: 7, flap: CGFloat(0.6 + 0.6 * sin(amb * 7 + 2)))
    }
}
