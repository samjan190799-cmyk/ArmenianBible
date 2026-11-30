import SwiftUI

// MARK: - Узорный крест в духе хачкара
// Нарисован кодом: расцветший крест с почками на концах ветвей, листья у подножия и знак вечности.
// Только заливки без тонких линий, поэтому крест читается и в одноцветном режиме экрана блокировки:
// там важна лишь яркость, листья и лепестки сделаны полупрозрачными.
// Два вида: полный (холст 100×100, круглый виджет) и узкий (28×120, слева от цитаты).

struct KhachkarCross: View {
    enum Variant {
        case full, slim

        /// Холст, в единицах которого записан рисунок
        var canvas: CGSize {
            self == .full ? CGSize(width: 100, height: 100) : CGSize(width: 28, height: 120)
        }
    }

    let variant: Variant
    var color: Color = .white

    var body: some View {
        let layers = variant == .full ? KhachkarArt.full : KhachkarArt.slim
        ZStack {
            ForEach(layers.indices, id: \.self) { index in
                KhachkarShape(drawing: layers[index].drawing, canvas: variant.canvas)
                    .fill(color)
                    .opacity(layers[index].opacity)
            }
        }
        .aspectRatio(variant.canvas.width / variant.canvas.height, contentMode: .fit)
        .accessibilityHidden(true)
    }
}

/// Фигура в единицах рисунка, растянутая под отведённое место с сохранением пропорций
private struct KhachkarShape: Shape {
    let drawing: Path
    let canvas: CGSize

    func path(in rect: CGRect) -> Path {
        let scale = min(rect.width / canvas.width, rect.height / canvas.height)
        let transform = CGAffineTransform(
            translationX: rect.midX - canvas.width * scale / 2,
            y: rect.midY - canvas.height * scale / 2
        ).scaledBy(x: scale, y: scale)
        return drawing.applying(transform)
    }
}

// MARK: - Сам рисунок
private enum KhachkarArt {
    struct Layer {
        let drawing: Path
        let opacity: Double
    }

    static let full: [Layer] = {
        let centre = CGPoint(x: 50, y: 35)
        var nearLeaves = KhachkarPen()
        var farLeaves = KhachkarPen()
        var petals = KhachkarPen()
        var cross = KhachkarPen()

        // Листья у подножия: по два с каждой стороны, правые зеркальны левым
        for mirrored in [false, true] {
            let axis: CGFloat? = mirrored ? 50 : nil
            nearLeaves.leaf([(49, 67), (34, 68), (27, 60), (28.5, 47)], mirror: axis, width: 9.5, rib: 0.9, bead: 2.1)
            farLeaves.leaf([(41, 66.5), (33, 75), (22, 73), (17.5, 61)], mirror: axis, width: 7.4, rib: 0.8, bead: 1.7)
        }
        // Лепестки между ветвями
        for degrees in [45.0, 135.0, 225.0, 315.0] {
            petals.petal(around: centre, degrees: degrees, from: 8.6, middle: 12.3, to: 17.5, width: 4.8)
        }

        cross.arm(from: centre, dx: 0, dy: -1, start: 5.2, length: 22.5, inner: 2.6, outer: 5.5, bud: 2.7, tip: 2.2)
        cross.arm(from: centre, dx: -1, dy: 0, start: 5.2, length: 21.5, inner: 2.6, outer: 5.5, bud: 2.7, tip: 2.2)
        cross.arm(from: centre, dx: 1, dy: 0, start: 5.2, length: 21.5, inner: 2.6, outer: 5.5, bud: 2.7, tip: 2.2)
        cross.arm(from: centre, dx: 0, dy: 1, start: 5.2, length: 27, inner: 2.6, outer: 5.2, bud: 2.5, tip: 0)
        cross.circle(centre, radius: 6.8)
        cross.circle(centre, radius: 4.4, hole: true)
        cross.circle(centre, radius: 2.3)
        cross.eternity(CGPoint(x: 50, y: 81.5), radius: 13.8, blades: 8, ring: 2.3)

        return [
            Layer(drawing: nearLeaves.path, opacity: 0.76),
            Layer(drawing: farLeaves.path, opacity: 0.59),
            Layer(drawing: petals.path, opacity: 0.70),
            Layer(drawing: cross.path, opacity: 1)
        ]
    }()

    static let slim: [Layer] = {
        let centre = CGPoint(x: 14, y: 29)
        var leaves = KhachkarPen()
        var cross = KhachkarPen()

        for mirrored in [false, true] {
            let axis: CGFloat? = mirrored ? 14 : nil
            leaves.leaf([(13.5, 82.5), (1.5, 82), (9.5, 69), (2.6, 57)], mirror: axis, width: 7.6, rib: 0.9, bead: 1.7)
        }

        cross.arm(from: centre, dx: 0, dy: -1, start: 3, length: 20.5, inner: 2.1, outer: 4.7, bud: 2.5, tip: 2.1)
        cross.arm(from: centre, dx: -1, dy: 0, start: 3, length: 9.4, inner: 2.1, outer: 4.5, bud: 2.4, tip: 0)
        cross.arm(from: centre, dx: 1, dy: 0, start: 3, length: 9.4, inner: 2.1, outer: 4.5, bud: 2.4, tip: 0)
        cross.arm(from: centre, dx: 0, dy: 1, start: 3, length: 49, inner: 2.1, outer: 3.8, bud: 2.1, tip: 0)
        cross.circle(centre, radius: 4.9)
        cross.circle(centre, radius: 2.3, hole: true)
        cross.eternity(CGPoint(x: 14, y: 99.5), radius: 13.6, blades: 6, ring: 2.5)

        return [
            Layer(drawing: leaves.path, opacity: 0.75),
            Layer(drawing: cross.path, opacity: 1)
        ]
    }()
}

// MARK: - Перо
/// Копит заливки одного слоя. Заливка идёт по правилу ненулевой намотки: сплошные контуры обходятся в одну сторону,
/// вырезы (отверстие кольца, жилка листа) в обратную. Поэтому наложения сплошных частей не дают дыр.
private struct KhachkarPen {
    private(set) var path = Path()

    mutating func polygon(_ points: [CGPoint], hole: Bool = false) {
        guard points.count > 2 else { return }
        var doubledArea: CGFloat = 0
        for (index, a) in points.enumerated() {
            let b = points[(index + 1) % points.count]
            doubledArea += a.x * b.y - b.x * a.y
        }
        path.addLines((doubledArea > 0) != hole ? points : Array(points.reversed()))
        path.closeSubpath()
    }

    mutating func circle(_ centre: CGPoint, radius: CGFloat, hole: Bool = false) {
        let steps = 48
        polygon((0..<steps).map { step in
            Self.point(centre, radius: radius, angle: 2 * .pi * CGFloat(step) / CGFloat(steps))
        }, hole: hole)
    }

    /// Расширяющаяся ветвь креста: от `start` до `length` по направлению (dx, dy), на конце вырез, две почки и средняя (`tip`)
    mutating func arm(
        from centre: CGPoint, dx: CGFloat, dy: CGFloat, start: CGFloat, length: CGFloat,
        inner: CGFloat, outer: CGFloat, bud: CGFloat, tip: CGFloat
    ) {
        func at(_ along: CGFloat, _ side: CGFloat) -> CGPoint {
            CGPoint(x: centre.x + dx * along - dy * side, y: centre.y + dy * along + dx * side)
        }
        let left = Self.curve(at(start, inner), at(length * 0.55, inner * 0.8), at(length * 0.8, outer * 0.75), at(length, outer))
        let notch = length - outer * 0.55
        let end = Self.curve(at(length, outer), at(notch, outer * 0.35), at(notch, -outer * 0.35), at(length, -outer))
        let right = Self.curve(at(length, -outer), at(length * 0.8, -outer * 0.75), at(length * 0.55, -inner * 0.8), at(start, -inner))
        polygon(left + end + right)
        circle(at(length + bud * 0.15, outer), radius: bud)
        circle(at(length + bud * 0.15, -outer), radius: bud)
        if tip > 0 {
            circle(at(length + tip * 0.9, 0), radius: tip)
        }
    }

    /// Изогнутый лист с прорезанной жилкой и каплей на кончике: средняя линия задана кривой Безье
    mutating func leaf(_ spine: [(CGFloat, CGFloat)], mirror axis: CGFloat?, width: CGFloat, rib: CGFloat, bead: CGFloat) {
        let p = spine.map { pair in
            CGPoint(x: axis.map { 2 * $0 - pair.0 } ?? pair.0, y: pair.1)
        }
        let middle = Self.curve(p[0], p[1], p[2], p[3], steps: 40)
        // Ширина плавно растёт от черенка и сходит в остриё
        blade(middle, width: width) { t in
            let wave: CGFloat = sin(.pi * min(1, t * 0.92 + 0.04))
            let tail: CGFloat = 1 - t * t * t * t
            return pow(wave, 0.9) * tail
        }
        polygon(Self.stripe(Array(middle[6..<30]), width: rib), hole: true)
        circle(middle[middle.count - 1], radius: bead)
    }

    /// Миндалевидный лепесток по лучу из `centre`
    mutating func petal(around centre: CGPoint, degrees: Double, from: CGFloat, middle: CGFloat, to: CGFloat, width: CGFloat) {
        let angle = CGFloat(degrees) * .pi / 180
        let a = Self.point(centre, radius: from, angle: angle)
        let b = Self.point(centre, radius: middle, angle: angle)
        let c = Self.point(centre, radius: to, angle: angle)
        blade(Self.curve(a, b, b, c, steps: 40), width: width) { t in
            pow(max(0, sin(.pi * t)), 0.9)
        }
    }

    /// Знак вечности: закрученные лопасти в кольце
    mutating func eternity(_ centre: CGPoint, radius: CGFloat, blades: Int, ring: CGFloat) {
        circle(centre, radius: radius)
        circle(centre, radius: radius - ring, hole: true)
        let reach = radius - ring - ring * 0.45
        let step = 2 * CGFloat.pi / CGFloat(blades)
        for index in 0..<blades {
            let base = step * CGFloat(index)
            func polar(_ part: CGFloat, _ angle: CGFloat) -> CGPoint {
                Self.point(centre, radius: reach * part, angle: angle)
            }
            let front = Self.curve(polar(0.12, base), polar(0.55, base - step * 0.15), polar(0.95, base + step * 0.35), polar(1, base + step))
            let back = Self.curve(polar(1, base + step), polar(0.72, base + step), polar(0.45, base + step * 0.75), polar(0.12, base))
            polygon(front + back)
        }
        circle(centre, radius: ring * 0.55)
    }

    /// Контур вокруг средней линии: на доле пути `t` ширина равна `width * profile(t)`
    private mutating func blade(_ middle: [CGPoint], width: CGFloat, profile: (CGFloat) -> CGFloat) {
        var left: [CGPoint] = []
        var right: [CGPoint] = []
        for (index, p) in middle.enumerated() {
            let half = width / 2 * profile(CGFloat(index) / CGFloat(middle.count - 1))
            let n = Self.normal(middle, at: index)
            left.append(CGPoint(x: p.x + n.dx * half, y: p.y + n.dy * half))
            right.append(CGPoint(x: p.x - n.dx * half, y: p.y - n.dy * half))
        }
        polygon(left + right.reversed())
    }

    private static func point(_ centre: CGPoint, radius: CGFloat, angle: CGFloat) -> CGPoint {
        CGPoint(x: centre.x + radius * cos(angle), y: centre.y + radius * sin(angle))
    }

    /// Точки кубической кривой Безье
    private static func curve(_ p0: CGPoint, _ p1: CGPoint, _ p2: CGPoint, _ p3: CGPoint, steps: Int = 28) -> [CGPoint] {
        (0...steps).map { step in
            let t = CGFloat(step) / CGFloat(steps)
            let u = 1 - t
            let a = u * u * u, b = 3 * u * u * t, c = 3 * u * t * t, d = t * t * t
            return CGPoint(
                x: a * p0.x + b * p1.x + c * p2.x + d * p3.x,
                y: a * p0.y + b * p1.y + c * p2.y + d * p3.y
            )
        }
    }

    /// Единичная нормаль к ломаной в точке `index`
    private static func normal(_ line: [CGPoint], at index: Int) -> CGVector {
        let a = line[max(index - 1, 0)]
        let b = line[min(index + 1, line.count - 1)]
        let length = max(hypot(b.x - a.x, b.y - a.y), 0.0001)
        return CGVector(dx: -(b.y - a.y) / length, dy: (b.x - a.x) / length)
    }

    /// Полоска вдоль ломаной с круглыми концами, одним контуром (наложенные друг на друга вырезы дали бы заливку)
    private static func stripe(_ line: [CGPoint], width: CGFloat) -> [CGPoint] {
        let half = width / 2
        var left: [CGPoint] = []
        var right: [CGPoint] = []
        for (index, p) in line.enumerated() {
            let n = normal(line, at: index)
            left.append(CGPoint(x: p.x + n.dx * half, y: p.y + n.dy * half))
            right.append(CGPoint(x: p.x - n.dx * half, y: p.y - n.dy * half))
        }
        /// Полукруг от угла `start` назад на пол-оборота, без крайних точек
        func cap(_ centre: CGPoint, from start: CGFloat) -> [CGPoint] {
            (1..<8).map { Self.point(centre, radius: half, angle: start - .pi * CGFloat($0) / 8) }
        }
        let first = normal(line, at: 0)
        let last = normal(line, at: line.count - 1)
        let endCap = cap(line[line.count - 1], from: atan2(last.dy, last.dx))
        let startCap = cap(line[0], from: atan2(first.dy, first.dx) + .pi)
        return left + endCap + right.reversed() + startCap
    }
}
