import SwiftUI

// MARK: - Зимнее убранство: рисунки
// Еловые ветви с гранатами на золотой арке окна, снег на краях карточек и сам снегопад.
// Гранат на армянском новогоднем столе стоит вместо ёлочного шара, поэтому он и здесь в середине.
// Окно описано на карточке шириной 400, как и его рама (HomeVerseWindow.swift), и растёт вместе с ней.
// Когда всё это показывать, решает WinterSeason.swift, на экран ставит WinterViews.swift.
enum WinterArt {
    private static let snow: UInt32 = 0xF7FAFE
    private static let snowShade: UInt32 = 0xA3B8D2
    private static let firDark: UInt32 = 0x173B2C
    private static let fir: UInt32 = 0x2F6A4A
    private static let firLight: UInt32 = 0x79A876
    private static let bark: UInt32 = 0x5C4530
    private static let berry: UInt32 = 0xB8281F
    private static let lamp: UInt32 = 0xFFE7A6

    /// Насколько ветви выходят за край карточки
    static let bleed: CGFloat = 22
    /// Высота рисунка с ветвями и игрушками вместе с тем, что выше края. Хватает и самой крупной карточке (iPad)
    static let garlandHeight: CGFloat = 134

    /// Одно и то же «случайное» число от 0 до 1 для одного и того же номера
    static func noise(_ seed: CGFloat) -> CGFloat {
        let wave = sin(seed * 12.9898 + 4.1414) * 43758.5453
        return wave - floor(wave)
    }

    // MARK: Ветви на арке

    /// Точка на своде: 0 — вершина, со знаком минус влево
    private static func vault(_ turn: CGFloat, lift: CGFloat, width: CGFloat) -> CGPoint {
        let reach = width / 2 - 10
        let rise = min(reach, 190)
        return CGPoint(x: width / 2 + sin(turn) * (reach + lift), y: 10 + rise - cos(turn) * (rise + lift))
    }

    /// Ломаная вдоль изогнутой ветки
    private static func bend(from start: CGPoint, _ control: CGPoint, to end: CGPoint, steps: Int) -> [CGPoint] {
        (0...steps).map { step -> CGPoint in
            let part = CGFloat(step) / CGFloat(steps)
            let rest = 1 - part
            let first = rest * rest
            let second = 2 * rest * part
            let third = part * part
            let x = first * start.x + second * control.x + third * end.x
            let y = first * start.y + second * control.y + third * end.y
            return CGPoint(x: x, y: y)
        }
    }

    /// Еловая ветка: иглы смотрят к её концу и к нему же становятся короче. На верхней стороне лежит снег
    private static func drawFir(along points: [CGPoint], needle: CGFloat, seed: CGFloat, in ctx: GraphicsContext) {
        let last = points.count - 1
        var dark = Path()
        var middle = Path()
        var light = Path()
        var caps = Path()
        var shades = Path()
        for index in 0..<last {
            let from = points[index]
            let next = points[index + 1]
            let heading = atan2(next.y - from.y, next.x - from.x)
            let part = CGFloat(index) / CGFloat(last)
            let reach = needle * (1 - 0.52 * part)
            for side in [-1, 1] as [CGFloat] {
                let chance = noise(seed + CGFloat(index) * 3.7 + side)
                let spread = heading + side * (0.58 + 0.34 * chance)
                let long = reach * (0.86 + 0.28 * noise(seed + CGFloat(index) * 1.9 - side))
                dark.move(to: from)
                dark.addLine(to: CGPoint(x: from.x + cos(spread) * long, y: from.y + sin(spread) * long))
                let near = spread - side * 0.16
                middle.move(to: from)
                middle.addLine(to: CGPoint(x: from.x + cos(near) * long * 0.92, y: from.y + sin(near) * long * 0.92))
                if chance > 0.45 {
                    let inner = heading + side * 0.36
                    light.move(to: from)
                    light.addLine(to: CGPoint(x: from.x + cos(inner) * long * 0.7, y: from.y + sin(inner) * long * 0.7))
                }
                // Снег держится там, где игла смотрит вверх
                let snowy = noise(seed + CGFloat(index) * 5.3 + side * 2)
                if sin(spread) < 0.2, snowy > 0.36 {
                    let root = CGPoint(x: from.x + cos(spread) * long * 0.30, y: from.y + sin(spread) * long * 0.30)
                    let tip = CGPoint(x: from.x + cos(near) * long * 0.80, y: from.y + sin(near) * long * 0.80)
                    caps.move(to: CGPoint(x: root.x, y: root.y - 0.5))
                    caps.addLine(to: CGPoint(x: tip.x, y: tip.y - 0.5))
                    shades.move(to: CGPoint(x: root.x, y: root.y + 0.6))
                    shades.addLine(to: CGPoint(x: tip.x, y: tip.y + 0.6))
                }
            }
        }
        var stem = Path()
        stem.addLines(points)
        ctx.stroke(dark, with: .color(ManuscriptRenderer.c(firDark)), style: StrokeStyle(lineWidth: 2.4, lineCap: .round))
        ctx.stroke(middle, with: .color(ManuscriptRenderer.c(fir)), style: StrokeStyle(lineWidth: 1.5, lineCap: .round))
        ctx.stroke(stem, with: .color(ManuscriptRenderer.c(bark)), style: StrokeStyle(lineWidth: 1.6, lineCap: .round))
        ctx.stroke(light, with: .color(ManuscriptRenderer.c(firLight)), style: StrokeStyle(lineWidth: 0.9, lineCap: .round))
        ctx.stroke(shades, with: .color(ManuscriptRenderer.c(snowShade)), style: StrokeStyle(lineWidth: 2.6, lineCap: .round))
        ctx.stroke(caps, with: .color(ManuscriptRenderer.c(snow)), style: StrokeStyle(lineWidth: 2.6, lineCap: .round))
    }

    // С каждой стороны три ветки: `side` −1 слева, 1 справа

    /// Лежит на своде
    private static func mainBranch(_ side: CGFloat, width: CGFloat) -> [CGPoint] {
        (0...38).map { step -> CGPoint in
            let part = CGFloat(step) / 38
            return vault(side * (0.03 + 0.62 * part), lift: 2 * sin(part * .pi), width: width)
        }
    }

    /// Свисает в окно
    private static func lowerBranch(_ side: CGFloat, width: CGFloat) -> [CGPoint] {
        let middle = width / 2
        return bend(from: CGPoint(x: middle + side * 6, y: 14), CGPoint(x: middle + side * 38, y: 26),
                    to: CGPoint(x: middle + side * 76, y: 54), steps: 26)
    }

    /// Поднимается над краем карточки
    private static func upperBranch(_ side: CGFloat, width: CGFloat) -> [CGPoint] {
        let middle = width / 2
        return bend(from: CGPoint(x: middle + side * 6, y: 12), CGPoint(x: middle + side * 34, y: -2),
                    to: CGPoint(x: middle + side * 72, y: -1), steps: 22)
    }

    // Игрушки: звезда ближе к середине, шар дальше

    private static func starPlace(_ side: CGFloat, middle: CGFloat) -> CGPoint {
        CGPoint(x: middle + side * 36, y: 74)
    }

    private static func ballPlace(_ side: CGFloat, middle: CGFloat) -> CGPoint {
        CGPoint(x: middle + side * 66, y: 86)
    }

    /// Всё, что не движется. `real` — ширина карточки на экране
    static func drawBranches(width real: CGFloat, in context: GraphicsContext) {
        let zoom = HomeWindowArt.scale(for: real)
        let width = real / zoom
        let middle = width / 2
        var ctx = context
        ctx.scaleBy(x: zoom, y: zoom)
        let gold = ManuscriptGold(palette: ReaderChapterStyle.newTestament.palette, sheen: CGPoint(x: 0, y: 0),
                                  origin: CGPoint(x: middle - 90, y: -10), span: CGSize(width: 180, height: 110))

        for side in [-1, 1] as [CGFloat] {
            // Игрушки на золотых нитях: ближе к середине висит ниже
            let star = starPlace(side, middle: middle)
            let ball = ballPlace(side, middle: middle)
            var threads = Path()
            threads.move(to: CGPoint(x: star.x, y: 22))
            threads.addLine(to: star)
            threads.move(to: CGPoint(x: ball.x, y: 44))
            threads.addLine(to: ball)
            ctx.stroke(threads, with: gold.shading, lineWidth: 0.7)
            drawStar(at: star, radius: 9, gold: gold, in: ctx)
            drawBall(at: ball, radius: 6.5, gold: gold, in: ctx)

            let seed: CGFloat = side * 40
            drawFir(along: upperBranch(side, width: width), needle: 13, seed: seed + 7, in: ctx)
            drawFir(along: lowerBranch(side, width: width), needle: 14, seed: seed + 3, in: ctx)
            drawFir(along: mainBranch(side, width: width), needle: 17, seed: seed, in: ctx)
        }

        // Гранаты и ягоды в середине
        for side in [-1, 1] as [CGFloat] {
            let small = PomegranateTreeLayout.Fruit(x: middle + side * 19, y: 17, r: 10, stemX: middle + side * 12, stemY: 4, isOpen: false)
            PomegranateRenderer.drawFruit(small, palette: .light, lineWidth: 0.6, withStem: false, in: ctx)
            for spot in [CGPoint(x: 33, y: 9), CGPoint(x: 38, y: 15), CGPoint(x: 31.5, y: 16.5)] {
                drawBerry(at: CGPoint(x: middle + side * spot.x, y: spot.y), radius: 2.9, in: ctx)
            }
        }
        let fruit = PomegranateTreeLayout.Fruit(x: middle, y: 22, r: 15, stemX: middle, stemY: 6, isOpen: true)
        PomegranateRenderer.drawFruit(fruit, palette: .light, lineWidth: 0.6, withStem: false, in: ctx)
    }

    /// Снег на верхнем крае окна, под ветвями: от углов к середине. `width` — в точках рисунка
    static func windowEdgeSnow(width: CGFloat, pile: CGFloat) -> [Snow] {
        let middle = width / 2
        let left = Ledge(width: width, corner: HomeWindowArt.corner, first: (from: 5, to: middle - 40),
                         full: (from: 3, to: middle - 26), hang: 8, seed: 1.3)
        let right = Ledge(width: width, corner: HomeWindowArt.corner, first: (from: middle + 40, to: width - 5),
                          full: (from: middle + 26, to: width - 3), hang: 8, seed: 4.1)
        return [left, right].compactMap { driftSnow(on: $0, pile: pile) }
    }

    static func drawWindowEdge(width real: CGFloat, pile: CGFloat, in context: GraphicsContext) {
        let zoom = HomeWindowArt.scale(for: real)
        var ctx = context
        ctx.scaleBy(x: zoom, y: zoom)
        for snow in windowEdgeSnow(width: real / zoom, pile: pile) {
            fillSnow(snow, in: ctx)
        }
    }

    /// Снег, который намело на ветви, гранаты и игрушки. `width` — в точках рисунка
    static func garlandSnow(width: CGFloat, pile: CGFloat) -> [Snow] {
        guard pile > 0.02 else { return [] }
        let middle = width / 2
        var snow: [Snow] = []
        for side in [-1, 1] as [CGFloat] {
            // У самых гранатов на ветвях пусто: туда снег не достаёт
            let seed: CGFloat = side * 40
            snow.append(padSnow(along: Array(upperBranch(side, width: width).dropFirst(5)), thick: 6.5 * pile, seed: seed + 7))
            snow.append(padSnow(along: Array(lowerBranch(side, width: width).dropFirst(6)), thick: 7 * pile, seed: seed + 3))
            snow.append(padSnow(along: Array(mainBranch(side, width: width).dropFirst(6)), thick: 9 * pile, seed: seed))
            snow.append(capSnow(on: CGPoint(x: middle + side * 19, y: 17), radius: 10, pile: pile, seed: 1 + side))
            snow.append(capSnow(on: starPlace(side, middle: middle), radius: 6, pile: pile, seed: 2 + side))
            snow.append(capSnow(on: ballPlace(side, middle: middle), radius: 6.5, pile: pile, seed: 3 + side))
        }
        snow.append(capSnow(on: CGPoint(x: middle, y: 22), radius: 15, pile: pile, seed: 0.4))
        return snow
    }

    static func drawGarlandSnow(width real: CGFloat, pile: CGFloat, in context: GraphicsContext) {
        let zoom = HomeWindowArt.scale(for: real)
        var ctx = context
        ctx.scaleBy(x: zoom, y: zoom)
        for snow in garlandSnow(width: real / zoom, pile: pile) {
            fillSnow(snow, in: ctx)
        }
    }

    /// Две ветки с гранатами на верхнем валике новогодней записки (WinterNoteView.swift)
    static func drawSprig(at middle: CGPoint, in ctx: GraphicsContext) {
        for side in [-1, 1] as [CGFloat] {
            let points = bend(from: CGPoint(x: middle.x + side * 6, y: middle.y + 3), CGPoint(x: middle.x + side * 40, y: middle.y - 9),
                              to: CGPoint(x: middle.x + side * 92, y: middle.y + 1), steps: 26)
            drawFir(along: points, needle: 14, seed: side * 40 + 21, in: ctx)
        }
        for side in [-1, 1] as [CGFloat] {
            let small = PomegranateTreeLayout.Fruit(x: middle.x + side * 16, y: middle.y + 1, r: 8.5,
                                                    stemX: middle.x + side * 11, stemY: middle.y - 10, isOpen: false)
            PomegranateRenderer.drawFruit(small, palette: .light, lineWidth: 0.6, withStem: false, in: ctx)
            for spot in [CGPoint(x: 28, y: -4), CGPoint(x: 32, y: 2), CGPoint(x: 27, y: 6)] {
                drawBerry(at: CGPoint(x: middle.x + side * spot.x, y: middle.y + spot.y), radius: 2.6, in: ctx)
            }
        }
        let fruit = PomegranateTreeLayout.Fruit(x: middle.x, y: middle.y + 3, r: 12, stemX: middle.x, stemY: middle.y - 11, isOpen: true)
        PomegranateRenderer.drawFruit(fruit, palette: .light, lineWidth: 0.6, withStem: false, in: ctx)
    }

    /// Огоньки гирлянды: тёплые, как свечи, и разгораются по очереди
    static func drawLamps(at time: CGFloat, width real: CGFloat, in context: GraphicsContext) {
        let zoom = HomeWindowArt.scale(for: real)
        let width = real / zoom
        var ctx = context
        ctx.scaleBy(x: zoom, y: zoom)
        var places: [CGPoint] = []
        for side in [-1, 1] as [CGFloat] {
            let main = mainBranch(side, width: width)
            let lower = lowerBranch(side, width: width)
            let upper = upperBranch(side, width: width)
            places.append(contentsOf: [main[13], main[23], main[34], lower[14], lower[23], upper[17]])
        }
        for (index, place) in places.enumerated() {
            let glow = Double(0.60 + 0.40 * sin(time * 1.7 + CGFloat(index) * 2.4))
            ctx.fill(Path(ellipseIn: ManuscriptRenderer.circle(place, 10)), with: .radialGradient(
                Gradient(colors: [ManuscriptRenderer.c(lamp, 0.80 * glow), ManuscriptRenderer.c(lamp, 0.22 * glow), ManuscriptRenderer.c(lamp, 0)]),
                center: place,
                startRadius: 0,
                endRadius: 10
            ))
            ctx.fill(Path(ellipseIn: ManuscriptRenderer.circle(place, 2.5)), with: .color(ManuscriptRenderer.c(0xC98A2B)))
            ctx.fill(Path(ellipseIn: ManuscriptRenderer.circle(place, 1.9)), with: .color(ManuscriptRenderer.c(0xFFF6D8, 0.55 + 0.45 * glow)))
        }
    }

    private static func drawBerry(at center: CGPoint, radius: CGFloat, in ctx: GraphicsContext) {
        ctx.fill(Path(ellipseIn: ManuscriptRenderer.circle(center, radius)), with: .color(ManuscriptRenderer.c(0x6A1410)))
        ctx.fill(Path(ellipseIn: ManuscriptRenderer.circle(center, radius * 0.84)), with: .color(ManuscriptRenderer.c(berry)))
        let shine = CGPoint(x: center.x - radius * 0.3, y: center.y - radius * 0.35)
        ctx.fill(Path(ellipseIn: ManuscriptRenderer.circle(shine, radius * 0.26)), with: .color(ManuscriptRenderer.c(0xFFD9CF, 0.9)))
    }

    /// Золотая звезда о восьми лучах
    private static func drawStar(at center: CGPoint, radius: CGFloat, gold: ManuscriptGold, in ctx: GraphicsContext) {
        var star = Path()
        for index in 0..<16 {
            let angle = CGFloat(index) * .pi / 8 - .pi / 2
            let reach = index % 2 == 1 ? radius * 0.40 : (index % 4 == 0 ? radius : radius * 0.72)
            let point = CGPoint(x: center.x + cos(angle) * reach, y: center.y + sin(angle) * reach)
            if index == 0 {
                star.move(to: point)
            } else {
                star.addLine(to: point)
            }
        }
        star.closeSubpath()
        ManuscriptRenderer.fillGold(star, gold: gold, in: ctx)
        ctx.fill(Path(ellipseIn: ManuscriptRenderer.circle(center, radius * 0.2)), with: .color(ManuscriptRenderer.c(berry)))
    }

    /// Красный шар с золотым пояском
    private static func drawBall(at center: CGPoint, radius: CGFloat, gold: ManuscriptGold, in ctx: GraphicsContext) {
        let ball = Path(ellipseIn: ManuscriptRenderer.circle(center, radius))
        ctx.fill(ball, with: .radialGradient(
            Gradient(colors: [ManuscriptRenderer.c(0xE4705C), ManuscriptRenderer.c(berry), ManuscriptRenderer.c(0x6A1410)]),
            center: CGPoint(x: center.x - radius * 0.35, y: center.y - radius * 0.4),
            startRadius: 0,
            endRadius: radius * 1.5
        ))
        var belt = ctx
        belt.clip(to: ball)
        belt.stroke(Path(CGRect(x: center.x - radius - 2, y: center.y - radius * 0.24, width: radius * 2 + 4, height: radius * 0.5)),
                    with: gold.shading, lineWidth: 0.9)
        let cap = CGRect(x: center.x - 1.7, y: center.y - radius - 1.8, width: 3.4, height: 2.6)
        ManuscriptRenderer.fillGold(Path(cap), gold: gold, in: ctx)
    }

    // MARK: Снег на краях

    /// Верхний край карточки со скруглёнными углами
    private static func edge(_ x: CGFloat, width: CGFloat, corner: CGFloat) -> CGFloat {
        let side = min(x, width - x)
        guard side < corner else { return 0 }
        let rest = corner - max(0, side)
        return corner - sqrt(max(0, corner * corner - rest * rest))
    }

    /// Лежащий снег: верхняя и нижняя линии, точка под точкой. По ним его рисуют, по ним же он осыпается (WinterFall.swift)
    struct Snow {
        let top: [CGPoint]
        let low: [CGPoint]
        /// Толщина голубой тени снизу
        let shade: CGFloat
        /// Самый первый снег проступает понемногу, а не ложится сразу голубой чертой
        var alpha: CGFloat = 1

        /// Тот же снег на другом месте и в другом масштабе
        func placed(at origin: CGPoint, zoom: CGFloat = 1) -> Snow {
            let move = { (point: CGPoint) -> CGPoint in
                CGPoint(x: origin.x + point.x * zoom, y: origin.y + point.y * zoom)
            }
            return Snow(top: top.map(move), low: low.map(move), shade: shade * zoom, alpha: alpha)
        }
    }

    /// Место, куда ложится снег: верхний край карточки, кнопки или панели
    struct Ledge {
        let width: CGFloat
        let corner: CGFloat
        /// Где лежит первый снег и докуда он расходится потом
        let first: (from: CGFloat, to: CGFloat)
        let full: (from: CGFloat, to: CGFloat)
        /// Насколько первый снег свисает с края
        let hang: CGFloat
        let seed: CGFloat
        /// Сначала здесь пусто: снег появляется, только когда его намело
        var isBare = false
        /// Насколько он поднимается над краем: 1 на Главной, меньше там, где сверху тесно
        var lift: CGFloat = 1
    }

    static func drawDrift(on ledge: Ledge, pile: CGFloat, in ctx: GraphicsContext) {
        if let snow = driftSnow(on: ledge, pile: pile) {
            fillSnow(snow, in: ctx)
        }
    }

    /// Снег на верхнем крае: сверху ровный, снизу волнистый, к концам сходит на нет.
    /// `amount` — сколько намело, −1…1: до нуля ложится первый снег, потом он расходится до углов, становится выше и пышнее
    static func driftSnow(on ledge: Ledge, pile amount: CGFloat) -> Snow? {
        let start: CGFloat = min(1, ledge.isBare ? amount * 4 : 1 + amount)
        guard start > 0 else { return nil }
        let pile: CGFloat = max(0, amount)
        let spread: CGFloat = min(1, pile / 0.4)
        let from = ledge.first.from + (ledge.full.from - ledge.first.from) * spread
        let to = ledge.first.to + (ledge.full.to - ledge.first.to) * spread
        // Толстый снег лежит ровной шапкой и круче обрывается по концам
        let power: CGFloat = 0.42 - 0.2 * pile
        let seed = ledge.seed
        let steps = max(16, Int((to - from) / 1.4))
        var top: [CGPoint] = []
        var low: [CGPoint] = []
        for step in 0...steps {
            // К концам точки чаще: там снег закругляется
            let turn: CGFloat = CGFloat(step) / CGFloat(steps) * .pi
            let part: CGFloat = 0.5 - 0.5 * cos(turn)
            let x = from + (to - from) * part
            let base = edge(x, width: ledge.width, corner: ledge.corner)
            let body: CGFloat = pow(max(0, sin(part * .pi)), power) * start
            let lobe = x * 0.155 + seed
            // Каждый зубец свисает по-своему, а толстый снег ещё и обвисает широкими складками
            let own: CGFloat = 0.45 + 0.55 * noise(floor(lobe / .pi) + seed)
            let wavy: CGFloat = 0.34 + 0.66 * abs(sin(lobe)) * own
            let sag: CGFloat = 0.5 + 0.5 * sin(x * 0.047 + seed * 2.3)
            let drop: CGFloat = ledge.hang * (wavy * (1 - 0.2 * pile) + sag * 0.9 * pile)
            let slope: CGFloat = sin(x * 0.043 + seed * 3) * sin(x * 0.019 + seed)
            let crust: CGFloat = 2.6 + 0.9 * sin(x * 0.07 + seed * 2)
            let rise: CGFloat = ledge.lift * (crust + pile * (5.2 + 1.8 * slope))
            top.append(CGPoint(x: x, y: base - body * rise))
            low.append(CGPoint(x: x, y: base + body * drop))
        }
        return Snow(top: top, low: low, shade: (1.1 + 0.7 * pile) * start, alpha: min(1, start * 3))
    }

    /// Подушка снега поверх еловой ветки. На пологой части её больше, на крутой меньше
    private static func padSnow(along points: [CGPoint], thick: CGFloat, seed: CGFloat) -> Snow {
        let last = points.count - 1
        var top: [CGPoint] = []
        var low: [CGPoint] = []
        for index in 0...last {
            let here = points[index]
            let back = points[max(0, index - 1)]
            let next = points[min(last, index + 1)]
            let run = max(0.01, hypot(next.x - back.x, next.y - back.y))
            // Куда от ветки смотрит верх
            let turn: CGFloat = next.x < back.x ? -1 : 1
            let up = CGPoint(x: turn * (next.y - back.y) / run, y: -abs(next.x - back.x) / run)
            let part = CGFloat(index) / CGFloat(last)
            let body: CGFloat = pow(max(0, sin(part * .pi)), 0.5)
            let lump: CGFloat = 0.55 + 0.45 * abs(sin(CGFloat(index) * 0.5 + seed))
            let swell: CGFloat = thick * body * lump * (0.4 - 0.6 * up.y)
            top.append(CGPoint(x: here.x + up.x * swell, y: here.y + up.y * swell))
            low.append(CGPoint(x: here.x - up.x * swell * 0.35, y: here.y - up.y * swell * 0.35))
        }
        return Snow(top: top, low: low, shade: 0.9)
    }

    /// Шапка снега на круглом: гранате, шаре, звезде
    private static func capSnow(on center: CGPoint, radius: CGFloat, pile: CGFloat, seed: CGFloat) -> Snow {
        let steps = 20
        var top: [CGPoint] = []
        var low: [CGPoint] = []
        for step in 0...steps {
            let part = CGFloat(step) / CGFloat(steps)
            let angle: CGFloat = (-155 + 130 * part) * .pi / 180
            let body: CGFloat = pow(max(0, sin(part * .pi)), 0.5) * pile
            let wavy: CGFloat = 0.26 + 0.24 * abs(sin(part * .pi * 2.5 + seed))
            let far = radius + body * (1 + radius * 0.24)
            let near = radius - body * radius * wavy
            top.append(CGPoint(x: center.x + cos(angle) * far, y: center.y + sin(angle) * far))
            low.append(CGPoint(x: center.x + cos(angle) * near, y: center.y + sin(angle) * near))
        }
        return Snow(top: top, low: low, shade: 0.8)
    }

    /// Снизу голубая тень, сверху тонкий край: без него белое не видно на светлой бумаге
    private static func fillSnow(_ pad: Snow, in context: GraphicsContext) {
        let top = pad.top
        let low = pad.low
        guard let high = top.map(\.y).min(), let deep = low.map(\.y).max() else { return }
        var ctx = context
        ctx.opacity = Double(pad.alpha)
        var cap = Path()
        cap.addLines(top + low.reversed())
        cap.closeSubpath()
        var under = ctx
        under.translateBy(x: 0, y: pad.shade)
        under.fill(cap, with: .color(ManuscriptRenderer.c(snowShade, 0.9)))
        ctx.fill(cap, with: .linearGradient(
            Gradient(colors: [ManuscriptRenderer.c(0xFFFFFF), ManuscriptRenderer.c(snow), ManuscriptRenderer.c(0xDCE7F3)]),
            startPoint: CGPoint(x: 0, y: high),
            endPoint: CGPoint(x: 0, y: deep)
        ))
        var rim = Path()
        rim.addLines(top)
        ctx.stroke(rim, with: .color(ManuscriptRenderer.c(snowShade, 0.6)), lineWidth: 0.6)
    }

    /// То же самое, но для куска, который сорвался: он рисуется в картинку, а не на холсте экрана (WinterFall.swift).
    /// `high` и `deep` — верх и низ сугроба, от которого он откололся
    static func paint(_ pad: Snow, from high: CGFloat, to deep: CGFloat, in ctx: CGContext) {
        let cap = CGMutablePath()
        cap.addLines(between: pad.top + pad.low.reversed())
        cap.closeSubpath()
        ctx.setAlpha(pad.alpha)
        ctx.saveGState()
        ctx.translateBy(x: 0, y: pad.shade)
        ctx.setFillColor(ManuscriptPalette.uiColor(snowShade, 0.9).cgColor)
        ctx.addPath(cap)
        ctx.fillPath()
        ctx.restoreGState()
        ctx.saveGState()
        ctx.addPath(cap)
        ctx.clip()
        let tones: [UInt32] = [0xFFFFFF, snow, 0xDCE7F3]
        let colors = tones.map { ManuscriptPalette.uiColor($0).cgColor } as CFArray
        if let gradient = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: colors, locations: nil) {
            ctx.drawLinearGradient(gradient, start: CGPoint(x: 0, y: high), end: CGPoint(x: 0, y: deep),
                                   options: [.drawsBeforeStartLocation, .drawsAfterEndLocation])
        }
        ctx.restoreGState()
        ctx.setStrokeColor(ManuscriptPalette.uiColor(snowShade, 0.6).cgColor)
        ctx.setLineWidth(0.6)
        ctx.addLines(between: pad.top)
        ctx.strokePath()
    }

    /// Сугроб на подоконнике окна: в углах выше, в середине почти сходит на нет. Низ его прячется под рамой.
    /// `amount` — сколько намело, −1…1: до нуля ложится первый снег, потом у стенок он поднимается выше всего,
    /// `heap` там и `swell` в середине
    static func drawSill(size: CGSize, floorY: CGFloat, side: CGFloat, height full: CGFloat, pile amount: CGFloat, heap: CGFloat,
                         swell: CGFloat, in ctx: GraphicsContext) {
        guard amount > -1 else { return }
        let height: CGFloat = full * min(1, 1 + amount)
        let pile: CGFloat = max(0, amount)
        let steps = 90
        var top: [CGPoint] = []
        for step in 0...steps {
            let part = CGFloat(step) / CGFloat(steps)
            let x = side + (size.width - side * 2) * part
            let away = abs(part - 0.5) * 2
            let wave: CGFloat = 0.5 + 0.5 * sin(x * 0.045 + 1.2) * sin(x * 0.021)
            let first: CGFloat = 0.22 + 0.20 * wave + 0.58 * away * away * away
            // У стенки снег держится узкой горкой, чтобы не дойти до стиха и кнопок
            let gap = min(x - side, size.width - side - x)
            let wall: CGFloat = max(0, 1 - gap / (heap * 1.15))
            let grown: CGFloat = heap * wall * wall * wall + swell * (0.55 + 0.45 * wave)
            top.append(CGPoint(x: x, y: floorY - height * first - pile * grown))
        }
        var bank = Path()
        bank.move(to: CGPoint(x: side, y: floorY + 4))
        for point in top {
            bank.addLine(to: point)
        }
        bank.addLine(to: CGPoint(x: size.width - side, y: floorY + 4))
        bank.closeSubpath()
        ctx.fill(bank, with: .linearGradient(
            Gradient(colors: [ManuscriptRenderer.c(snow, 0.97), ManuscriptRenderer.c(0xDCE7F3, 0.96), ManuscriptRenderer.c(snowShade, 0.92)]),
            startPoint: CGPoint(x: 0, y: floorY - height * 0.7 - pile * swell),
            endPoint: CGPoint(x: 0, y: floorY + 4)
        ))
    }

    // MARK: Снегопад

    /// Одна снежинка. Где она сейчас, считается из времени: хранить и двигать ничего не нужно
    struct Flake {
        /// Место по ширине, 0…1
        let x: CGFloat
        /// С какой высоты начинает, 0…1
        let start: CGFloat
        /// Точек в секунду
        let speed: CGFloat
        let radius: CGFloat
        /// Качание вбок и его частота
        let sway: CGFloat
        let beat: CGFloat
        let alpha: CGFloat
        /// Крупная снежинка с шестью лучами
        let isCrystal: Bool
    }

    /// Запас снежинок на странице и за окном. Сколько из них падает, решает площадь
    static let pageFlakes = flakes(320, seed: 11)
    static let windowFlakes = flakes(190, seed: 3)

    /// Дальние снежинки мелкие и медленные, ближние крупнее и быстрее. Узор снегопада при каждом запуске один
    static func flakes(_ count: Int, seed: CGFloat) -> [Flake] {
        (0..<count).map { index -> Flake in
            let key = seed + CGFloat(index) * 7.31
            let chance = noise(key + 3)
            let kind = index % 8
            var speed = 13 + 6 * chance
            var radius = 1 + 0.6 * chance
            var alpha: CGFloat = 0.66
            if kind == 0 {
                speed = 27 + 9 * chance
                radius = 4.4 + 1.8 * chance
                alpha = 0.92
            } else if kind > 5 {
                speed = 21 + 7 * chance
                radius = 1.9 + 0.8 * chance
                alpha = 0.88
            }
            return Flake(
                x: noise(key),
                start: noise(key + 1),
                speed: speed,
                radius: radius,
                sway: 5 + 9 * noise(key + 4),
                beat: 0.35 + 0.45 * noise(key + 5),
                alpha: alpha,
                isCrystal: kind == 0
            )
        }
    }

    /// `rim` — тонкий ободок: без него белую снежинку не видно на светлом. `calmBelow` — ниже этого места снег почти
    /// прозрачный: там стоит стих
    static func drawSnowfall(_ flakes: [Flake], at time: CGFloat, size: CGSize, tint: UInt32, rim: UInt32, rimAlpha: Double,
                             calmBelow: CGFloat, in ctx: GraphicsContext) {
        let margin: CGFloat = 10
        let drop = size.height + margin * 2
        let breeze = sin(time * 0.23) * 7
        for flake in flakes {
            let fall = flake.start + time * flake.speed / drop
            let y = (fall - floor(fall)) * drop - margin
            let swing = sin(time * flake.beat + flake.start * 40) * flake.sway
            let x = flake.x * (size.width + 30) - 15 + swing + breeze
            let calm = min(1, max(0, (y - calmBelow) / 60))
            let alpha = Double(flake.alpha * (1 - 0.72 * calm))
            let place = CGPoint(x: x, y: y)
            if flake.isCrystal {
                let crystal = crystalPath(at: place, radius: flake.radius, angle: time * 0.25 * (flake.start - 0.5) + flake.x * 6)
                if rimAlpha > 0 {
                    ctx.stroke(crystal, with: .color(ManuscriptRenderer.c(rim, rimAlpha * alpha)), style: StrokeStyle(lineWidth: 1.9, lineCap: .round))
                }
                ctx.stroke(crystal, with: .color(ManuscriptRenderer.c(tint, alpha)), style: StrokeStyle(lineWidth: 0.95, lineCap: .round))
            } else {
                if rimAlpha > 0 {
                    ctx.fill(Path(ellipseIn: ManuscriptRenderer.circle(place, flake.radius + 0.6)), with: .color(ManuscriptRenderer.c(rim, rimAlpha * alpha)))
                }
                ctx.fill(Path(ellipseIn: ManuscriptRenderer.circle(place, flake.radius)), with: .color(ManuscriptRenderer.c(tint, alpha)))
            }
        }
    }

    /// Шесть лучей с зубцами
    static func crystalPath(at center: CGPoint, radius: CGFloat, angle: CGFloat) -> Path {
        var path = Path()
        for ray in 0..<6 {
            let turn = angle + CGFloat(ray) * .pi / 3
            path.move(to: center)
            path.addLine(to: CGPoint(x: center.x + cos(turn) * radius, y: center.y + sin(turn) * radius))
            let knot = CGPoint(x: center.x + cos(turn) * radius * 0.56, y: center.y + sin(turn) * radius * 0.56)
            for side in [-1, 1] as [CGFloat] {
                let twig = turn + side * 0.9
                path.move(to: knot)
                path.addLine(to: CGPoint(x: knot.x + cos(twig) * radius * 0.34, y: knot.y + sin(twig) * radius * 0.34))
            }
        }
        return path
    }
}
