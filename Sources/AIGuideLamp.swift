import SwiftUI

// MARK: - Лампада помощника
/// Лампада над раскрытой Библией в золотой нише. Горит на начальном экране чата и пока ждём ответ; погасла, если ответ не пришёл
struct AIGuideLamp: View {
    let width: CGFloat
    var isLit = true
    /// Огонь колышется, пока ждём ответ. В остальное время рисунок стоит и не тратит батарею
    var isAlive = false

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let scale = width / HomeNichePainter.field.width
        let moves = isAlive && isLit && !reduceMotion
        TimelineView(.animation(minimumInterval: 1.0 / 30.0, paused: !moves)) { timeline in
            Canvas { context, _ in
                var ctx = context
                ctx.scaleBy(x: scale, y: scale)
                AIGuideLampArt.draw(isLit: isLit, time: moves ? timeline.date.timeIntervalSinceReferenceDate : nil, in: ctx)
            }
        }
        .frame(width: width, height: HomeNichePainter.field.height * scale)
        .accessibilityHidden(true)
    }
}

// MARK: - Рисунок
/// Описан на том же поле 108×112, что и ниши разделов на Главной (HomeNiche.swift)
private enum AIGuideLampArt {
    /// Свет вокруг огня
    static let glow = HomeTileArtParser.parse("""
        f=rg(54,42,58,#FFA94A@0.46,#F08A3C@0.20,#C8602E@0) ; c 54 42 58
        f=rg(54,43,27,#FFE7AE@0.85,#FFC465@0.34,#FFB04A@0) ; c 54 43 27
        """)

    static let chain = HomeTileArtParser.parse("""
        s=#F1DDA4@0.95 w=1.2 cap ; p M 54 0 L 54 11
        s=#E7CB86@0.9 w=1 cap ; p M 53.2 14 C 47 25 40 38 37 53 M 54.8 14 C 61 25 68 38 71 53
        f=#F4DE9E ; c 54 13 2.4
        f=#7A5520 ; c 54 13 1
        """)

    static let flame = HomeTileArtParser.parse("""
        f=#F2972F ; p M 54 25 C 60.5 34.5 63 39.5 63 44.3 C 63 49.6 59 53 54 53 C 49 53 45 49.6 45 44.3 C 45 39.5 47.5 34.5 54 25 Z
        f=#FFD067 ; p M 54 31.5 C 58.6 38.5 60 42 60 45.4 C 60 49.8 57.3 52.4 54 52.4 C 50.7 52.4 48 49.8 48 45.4 C 48 42 49.4 38.5 54 31.5 Z
        f=#FFF8E2 ; p M 54 39 C 56.3 43 57 45.1 57 47.2 C 57 50 55.7 51.8 54 51.8 C 52.3 51.8 51 50 51 47.2 C 51 45.1 51.7 43 54 39 Z
        """)

    /// Золотая чаша с камнями и тёмная кожа переплёта под ней
    static let bowl = HomeTileArtParser.parse("""
        f=lg(35,0,73,0,#80591F,#E2BD6C,#FBE9B4,#C79A45,#6E4A18) ; p M 35.5 54 L 72.5 54 C 71.5 64.5 64 71.5 54 71.5 C 44 71.5 36.5 64.5 35.5 54 Z
        s=#6B4715@0.65 w=0.9 ; p M 38.4 61 C 46 64 62 64 69.6 61
        f=#A8291F ; c 54 63.2 2.1
        f=#F7C8B8@0.8 ; c 53.4 62.6 0.6
        f=#1E5B45 ; c 45.4 61.9 1.4
        f=#1E5B45 ; c 62.6 61.9 1.4
        s=#FFF3CC w=2 cap ; p M 35 54 L 73 54
        f=lg(50,0,58,0,#9A6E29,#F4DE9E,#8A6123) ; p M 50.6 71 L 57.4 71 L 55.2 75.6 L 52.8 75.6 Z
        f=#F1DDA4 ; c 54 77.4 1.8
        f=#000000@0.34 ; e 54 107 40 5
        f=#7E2128 ; p M 18.5 88.5 L 18.5 106 C 32 103 46 104 54 108.6 C 62 104 76 103 89.5 106 L 89.5 88.5 Z
        """)

    /// Свет лампады на книге
    static let bookLight = HomeTileArtParser.parse("""
        f=rg(54,88,40,#FFC465@0.22,#FFB04A@0) ; e 54 90 46 18
        """)

    static let pages = HomeTileArtParser.parse("""
        f=lg(20,0,54,0,#E9D8B0,#FFF6DE,#D9C393) ; p M 54 90.5 C 46.5 85 33.5 84 21 87 L 21 103.4 C 33.5 100.4 46.5 101.4 54 106.6 Z
        f=lg(54,0,88,0,#D3BC8A,#FFF3D6,#E3D0A4) ; p M 54 90.5 C 61.5 85 74.5 84 87 87 L 87 103.4 C 74.5 100.4 61.5 101.4 54 106.6 Z
        f=#A8291F ; p M 25.4 88.7 L 30 88.2 L 30 92.9 L 25.4 93.4 Z
        s=#5C4023@0.6 w=1 cap ; p M 32.6 90 C 38 89.6 43.6 90.4 48.8 92.6 M 32.6 93.3 C 38 92.9 43.6 93.7 48.8 95.9 M 25.6 96.9 C 33.5 95.6 42 96.6 48.8 99.2 M 25.6 100.2 C 32 99.2 38 99.4 43 100.7
        s=#5C4023@0.6 w=1 cap ; p M 59.2 92.6 C 66 89.8 74 89 82.6 90 M 59.2 95.9 C 66 93.1 74 92.3 82.6 93.3 M 59.2 99.2 C 66 96.4 74 95.6 82.6 96.6 M 59.2 102.5 C 63 100.9 67 100 71.5 99.6
        """)

    /// Дымок над погасшим фитилём
    static let smoke = HomeTileArtParser.parse("""
        s=#D9C79C@0.55 w=1.2 cap ; p M 54 51 C 51.5 46 57 43 54 38 C 51.5 34 56.5 31 54.5 27
        """)

    /// `time` в секундах; nil — огонь стоит
    static func draw(isLit: Bool, time: TimeInterval?, in ctx: GraphicsContext) {
        let pigment: (top: UInt32, bottom: UInt32) = isLit ? (top: 0x1F3A74, bottom: 0x0F1C40) : (top: 0x3A3F4C, bottom: 0x1C2029)
        let inside = HomeNichePainter.ground(pigment: pigment, in: ctx)
        if isLit {
            var light = inside
            if let time {
                light.opacity = 0.9 + 0.1 * sin(time * 3.1) * cos(time * 1.3)
            }
            draw(glow, in: light)
        }
        draw(chain, in: inside)
        draw(isLit ? flame : smoke, in: isLit ? fire(at: time, in: inside) : inside)
        draw(bowl, in: inside)
        if isLit {
            draw(bookLight, in: inside)
        }
        draw(pages, in: inside)
        HomeNichePainter.drawRim(in: ctx)
    }

    private static func draw(_ shapes: [HomeTileShape], in ctx: GraphicsContext) {
        for shape in shapes {
            HomeArtTile.draw(shape, in: ctx)
        }
    }

    /// Огонь тянется вверх и клонится, а его основание остаётся на фитиле (54, 53)
    private static func fire(at time: TimeInterval?, in ctx: GraphicsContext) -> GraphicsContext {
        guard let time else { return ctx }
        let stretch = 0.05 * sin(time * 5.3) + 0.03 * sin(time * 8.9 + 1.3)
        let lean = 0.05 * sin(time * 2.1) + 0.02 * sin(time * 5.7)
        var moved = ctx
        moved.translateBy(x: 54, y: 53)
        moved.concatenate(CGAffineTransform(a: 1 - stretch / 2, b: 0, c: lean, d: 1 + stretch, tx: 0, ty: 0))
        moved.translateBy(x: -54, y: -53)
        return moved
    }
}
