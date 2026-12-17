import SwiftUI
import UIKit

// MARK: - Узорный крест в духе хачкара
// Нарисован кодом: расцветший крест с почками на концах ветвей. Под крестом ничего нет (листья и розетку владелец убрал).
// Только заливки без тонких линий, поэтому крест читается и в одноцветном режиме экрана блокировки.
// Два вида: полный (круглый виджет, с лепестками между ветвями) и узкий (слева от цитаты, во всю высоту цитаты).

struct KhachkarCross: View {
    enum Variant {
        case full, slim
    }

    let variant: Variant
    var color: Color = .white

    var body: some View {
        switch variant {
        case .full:
            ZStack {
                // лепестки чуть тусклее креста
                KhachkarFullShape(layer: .petals).fill(color).opacity(0.7)
                KhachkarFullShape(layer: .cross).fill(color)
            }
            .aspectRatio(1, contentMode: .fit)
            .accessibilityHidden(true)
        case .slim:
            KhachkarSlimShape()
                .fill(color)
                .accessibilityHidden(true)
        }
    }
}

/// Крест круглого виджета: холст 100×100, растянутый под отведённое место
private struct KhachkarFullShape: Shape {
    enum Layer {
        case petals, cross
    }

    let layer: Layer

    func path(in rect: CGRect) -> Path {
        let centre = CGPoint(x: 50, y: 44.75)
        var pen = KhachkarPen()
        switch layer {
        case .petals:
            for degrees in [45.0, 135.0, 225.0, 315.0] {
                pen.petal(around: centre, degrees: degrees, from: 12.5, middle: 18, to: 25.5, width: 7)
            }
        case .cross:
            pen.arm(from: centre, dx: 0, dy: -1, start: 7.8, length: 30, inner: 3.8, outer: 8, bud: 4, tip: 3.2)
            pen.arm(from: centre, dx: -1, dy: 0, start: 7.8, length: 28, inner: 3.8, outer: 8, bud: 4, tip: 3.2)
            pen.arm(from: centre, dx: 1, dy: 0, start: 7.8, length: 28, inner: 3.8, outer: 8, bud: 4, tip: 3.2)
            pen.arm(from: centre, dx: 0, dy: 1, start: 7.8, length: 42, inner: 3.8, outer: 7.8, bud: 4, tip: 0)
            pen.circle(centre, radius: 10)
            pen.circle(centre, radius: 6.4, hole: true)
            pen.circle(centre, radius: 3.4)
        }
        let scale = min(rect.width, rect.height) / 100
        let transform = CGAffineTransform(translationX: rect.midX - 50 * scale, y: rect.midY - 50 * scale)
            .scaledBy(x: scale, y: scale)
        return pen.path.applying(transform)
    }
}

/// Узкий крест: ширина 34 единицы, высота любая. Верх и перекладина держат пропорции, под высоту цитаты
/// растягивается нижняя ветвь
private struct KhachkarSlimShape: Shape {
    func path(in rect: CGRect) -> Path {
        guard rect.width > 0, rect.height > 0 else { return Path() }
        let unit = rect.width / 34
        let height = rect.height / unit
        // Перекладина на трети высоты, но верхняя ветвь не короче 14 единиц
        let centre = CGPoint(x: 17, y: max(14 + 2.4 * 1.9 + 0.4, 0.3 * height))
        let top = centre.y - 2.4 * 1.9 - 0.4
        let bottom = height - centre.y - 2.8 * 1.15 - 0.4

        var pen = KhachkarPen()
        pen.arm(from: centre, dx: 0, dy: -1, start: 3.4, length: top, inner: 2.5, outer: 5.4, bud: 2.9, tip: 2.4)
        pen.arm(from: centre, dx: -1, dy: 0, start: 3.4, length: 11.4, inner: 2.5, outer: 5.4, bud: 2.9, tip: 2.2)
        pen.arm(from: centre, dx: 1, dy: 0, start: 3.4, length: 11.4, inner: 2.5, outer: 5.4, bud: 2.9, tip: 2.2)
        pen.arm(from: centre, dx: 0, dy: 1, start: 3.4, length: bottom, inner: 2.5, outer: 5.0, bud: 2.8, tip: 0)
        pen.circle(centre, radius: 5.8)
        pen.circle(centre, radius: 2.7, hole: true)

        let transform = CGAffineTransform(translationX: rect.minX, y: rect.minY).scaledBy(x: unit, y: unit)
        return pen.path.applying(transform)
    }
}

// MARK: - Перо
/// Копит заливки одной фигуры. Заливка идёт по правилу ненулевой намотки: сплошные контуры обходятся в одну сторону,
/// вырезы (отверстие кольца) в обратную. Поэтому наложения сплошных частей не дают дыр.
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

    /// Миндалевидный лепесток по лучу из `centre`
    mutating func petal(around centre: CGPoint, degrees: Double, from: CGFloat, middle: CGFloat, to: CGFloat, width: CGFloat) {
        let angle = CGFloat(degrees) * .pi / 180
        let a = Self.point(centre, radius: from, angle: angle)
        let b = Self.point(centre, radius: middle, angle: angle)
        let c = Self.point(centre, radius: to, angle: angle)
        let spine = Self.curve(a, b, b, c, steps: 40)
        var left: [CGPoint] = []
        var right: [CGPoint] = []
        for (index, p) in spine.enumerated() {
            let share = CGFloat(index) / CGFloat(spine.count - 1)
            let wave: CGFloat = max(0, sin(.pi * share))
            let half = width / 2 * pow(wave, 0.9)
            let n = Self.normal(spine, at: index)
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
}

// MARK: - Крест вместо системного значка
// Значок Apple «cross» — толстый плюс, как вывеска аптеки. Там, где по имени значка выходит крест, рисуем узкий хачкар.

extension Image {
    /// `size` — тот же размер, что у шрифта значка. Картинка шаблонная: цвет задаёт `foregroundColor`.
    init(appSymbol name: String, size: CGFloat) {
        if KhachkarIcon.names.contains(name) {
            self.init(uiImage: KhachkarIcon.image(size: size))
        } else {
            self.init(systemName: name)
        }
    }
}

enum KhachkarIcon {
    static let names: Set<String> = ["cross", "cross.fill", "cross.circle.fill"]

    private static let cache = NSCache<NSNumber, UIImage>()

    static func image(size: CGFloat) -> UIImage {
        let key = NSNumber(value: Double(size))
        if let cached = cache.object(forKey: key) { return cached }
        let height = (size * 1.2).rounded()
        let rect = CGRect(x: 0, y: 0, width: (height * 0.74).rounded(), height: height)
        let drawn = UIGraphicsImageRenderer(size: rect.size).image { context in
            context.cgContext.addPath(KhachkarSlimShape().path(in: rect).cgPath)
            context.cgContext.fillPath()
        }
        let image = drawn.withRenderingMode(.alwaysTemplate)
        cache.setObject(image, forKey: key)
        return image
    }
}
