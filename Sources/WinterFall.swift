import SwiftUI
import UIKit

// MARK: - Встряхнули телефон, и снег осыпался
// Сугробы на карточках, кнопках, ветвях и панели вкладок трескаются на куски, срываются с края и летят вниз, а за ними сыплется
// снежная пыль. О встряске сообщает сама система, датчики приложению не нужны. Где на экране какой снег, в эту секунду отвечают
// метки (WinterMark), форму и путь каждого куска считает WinterFallArt, а двигает куски Core Animation (WinterFallView).
// При «Уменьшении движения» снег не падает, а тает на месте. Потом он ложится заново (WinterPile.swift).

extension UIWindow {
    open override func motionBegan(_ motion: UIEvent.EventSubtype, with event: UIEvent?) {
        super.motionBegan(motion, with: event)
        // У замка, новогодней записки и летящей свечи свои окна, выше обычного: под ними снегу падать незачем
        guard motion == .motionShake, windowLevel == .normal else { return }
        WinterShake.begin(in: self)
    }
}

// MARK: - Что происходит после встряски
@MainActor
enum WinterShake {
    /// Метки под лежащим снегом. Живут один миг, пока считается падение
    private static let marks = NSHashTable<WinterMarkView>.weakObjects()
    private static var isFalling = false

    static func add(_ mark: WinterMarkView) {
        marks.add(mark)
    }

    static func begin(in window: UIWindow) {
        guard WinterWeather.shared.isOn else { return }
        // Снежинки в воздухе качнёт от каждой встряски, а осыпаться есть чему не всегда
        for case let sky as WinterSkyView in window.subviews {
            sky.gust()
        }
        guard !isFalling, WinterPile.shared.hasSnow else { return }
        isFalling = true
        Task {
            await shakeOff(in: window)
            isFalling = false
        }
    }

    private static func shakeOff(in window: UIWindow) async {
        let pile = WinterPile.shared
        Haptics.impact(.medium)
        guard !UIAccessibility.isReduceMotionEnabled else {
            pile.clear(melting: true)
            return
        }
        // Под каждым сугробом появляется метка. Обычно она встаёт к следующему кадру, на старом телефоне чуть позже
        pile.startBreaking()
        var lying: [WinterLyingSnow] = []
        for _ in 0..<5 where lying.isEmpty {
            try? await Task.sleep(nanoseconds: 40_000_000)
            lying = lyingSnow(in: window)
        }
        guard !lying.isEmpty else {
            pile.clear(melting: true)
            return
        }
        let fall = WinterFallView(frame: window.bounds)
        window.addSubview(fall)
        let seconds = fall.drop(lying)
        // Куски уже стоят ровно на месте сугробов, поэтому подмены не видно
        pile.clear(melting: false)
        for pause in [0.17, 0.14, 0.18] {
            try? await Task.sleep(nanoseconds: UInt64(pause * 1_000_000_000))
            Haptics.impact(.soft)
        }
        try? await Task.sleep(nanoseconds: UInt64(max(0, seconds - 0.4) * 1_000_000_000))
        fall.removeFromSuperview()
    }

    /// Снег, который сейчас видно. Под открытым листом и под панелью вкладок его не видно, и оттуда ничего не падает
    private static func lyingSnow(in window: UIWindow) -> [WinterLyingSnow] {
        var top = window.rootViewController
        // Вопрос системы закрывает только середину экрана
        while let next = top?.presentedViewController, !next.isBeingDismissed, !(next is UIAlertController) {
            top = next
        }
        guard let screen = top?.view else { return [] }
        let bar = top === window.rootViewController ? WinterBar.shared.height(tab: BibleManager.shared.activeTabSelection) : 0
        return marks.allObjects
            .filter { $0.isDescendant(of: screen) }
            .flatMap { $0.lyingSnow(in: window, above: $0.isOnBar ? 0 : bar) }
    }
}

/// Сугроб в координатах окна и та часть экрана, где его видно
struct WinterLyingSnow {
    let snow: WinterArt.Snow
    let seen: CGRect
}

// MARK: - Метка под сугробом
/// Сама ничего не показывает, только знает, какой здесь лежит снег и где это на экране
struct WinterMark: UIViewRepresentable {
    /// Снег лежит на самой панели вкладок
    var isOnBar = false
    /// Снег в этом месте, если оно такой ширины
    let snow: (CGFloat) -> [WinterArt.Snow]

    func makeUIView(context: Context) -> WinterMarkView {
        WinterMarkView(isOnBar: isOnBar, snow: snow)
    }

    func updateUIView(_ uiView: WinterMarkView, context: Context) {
        uiView.snow = snow
    }
}

final class WinterMarkView: UIView {
    let isOnBar: Bool
    var snow: (CGFloat) -> [WinterArt.Snow]

    init(isOnBar: Bool, snow: @escaping (CGFloat) -> [WinterArt.Snow]) {
        self.isOnBar = isOnBar
        self.snow = snow
        super.init(frame: .zero)
        isUserInteractionEnabled = false
        backgroundColor = .clear
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func didMoveToWindow() {
        super.didMoveToWindow()
        guard window != nil else { return }
        WinterShake.add(self)
    }

    /// `bar` — сколько места внизу занимает панель вкладок
    func lyingSnow(in window: UIWindow, above bar: CGFloat) -> [WinterLyingSnow] {
        // Сколько места на экране оставили панели, прокрутка и всё, что срезает края
        var seen = window.bounds
        seen.size.height -= bar
        var next = superview
        while let view = next, view !== window {
            if view.isHidden || view.alpha < 0.05 { return [] }
            if view.clipsToBounds {
                var frame = view.convert(view.bounds, to: window)
                if let scroll = view as? UIScrollView {
                    // Под верхней полосой и под клавиатурой лежащего снега тоже почти не видно. Часы и полоска жеста ничего не закрывают
                    let over = scroll.adjustedContentInset
                    let edges = window.safeAreaInsets
                    frame = frame.inset(by: UIEdgeInsets(
                        top: over.top > edges.top + 1 ? over.top : 0,
                        left: 0,
                        bottom: over.bottom > edges.bottom + 1 ? over.bottom : 0,
                        right: 0
                    ))
                }
                seen = seen.intersection(frame)
            }
            next = view.superview
        }
        // Высоко поднявшийся снег верхней карточки чуть выходит за край
        let place = convert(bounds, to: window)
        guard bounds.width > 0, !seen.isNull, seen.intersects(place) else { return [] }
        return snow(bounds.width).map { WinterLyingSnow(snow: $0.placed(at: place.origin), seen: seen) }
    }
}

// MARK: - На что распадается сугроб и как летит
/// Здесь только счёт, по нему WinterFallView расставляет куски
enum WinterFallArt {
    /// Путь куска или пылинки: вбок ровно, вниз с разгоном
    struct Flight {
        let from: CGPoint
        let to: CGPoint
        /// Через сколько секунд после встряски срывается и сколько летит
        let delay: CGFloat
        let time: CGFloat
        /// Начальная скорость вниз, если за единицу взять весь путь за всё время. Меньше нуля — сначала подпрыгивает
        let push: CGFloat
        /// На какой угол успевает повернуться
        let turn: CGFloat
        /// Каким он срывается и каким долетает: комок крошится и мельчает, облачко пыли расходится
        let size: (from: CGFloat, to: CGFloat)
    }

    /// Комок снега. Обе его формы считаются от его середины
    struct Clod {
        /// Пока лежит, это ровный ломоть сугроба: ряд ломтей выглядит целым
        let slice: WinterArt.Snow
        /// Верх и низ всего сугроба: между ними белое переходит в голубое
        let high: CGFloat
        let deep: CGFloat
        /// Сорвавшись, ломоть крошится в такой комок
        let lump: WinterArt.Snow
        let radius: CGFloat
        let width: CGFloat
        let flight: Flight
    }

    /// Снежная пыль: отдельная крупинка или облачко
    struct Speck {
        /// Радиус крупинки, у облачка 0
        let radius: CGFloat
        /// Какое из облачков, если это оно
        let cloud: Int?
        let alpha: CGFloat
        let flight: Flight
    }

    /// Где кусок, когда прошла такая часть его пути по времени, 0…1
    static func place(on flight: Flight, at part: CGFloat) -> CGPoint {
        let way: CGFloat = flight.push * part + (1 - flight.push) * part * part
        let x = flight.from.x + (flight.to.x - flight.from.x) * part
        let y = flight.from.y + (flight.to.y - flight.from.y) * way
        return CGPoint(x: x, y: y)
    }

    /// Точка ломаной на таком расстоянии от её начала
    private static func point(on line: [CGPoint], along: [CGFloat], at distance: CGFloat) -> CGPoint {
        var index = 1
        while index < line.count - 1 && along[index] < distance {
            index += 1
        }
        let gap = max(0.001, along[index] - along[index - 1])
        let part = min(1, max(0, (distance - along[index - 1]) / gap))
        let back = line[index - 1]
        let next = line[index]
        return CGPoint(x: back.x + (next.x - back.x) * part, y: back.y + (next.y - back.y) * part)
    }

    /// Часть сугроба от `start` до `end`
    private static func slice(of snow: WinterArt.Snow, along: [CGFloat], from start: CGFloat, to end: CGFloat) -> WinterArt.Snow {
        var top: [CGPoint] = []
        var low: [CGPoint] = []
        for step in 0...16 {
            let distance: CGFloat = start + (end - start) * CGFloat(step) / 16
            top.append(point(on: snow.top, along: along, at: distance))
            low.append(point(on: snow.low, along: along, at: distance))
        }
        return WinterArt.Snow(top: top, low: low, shade: snow.shade, alpha: snow.alpha)
    }

    /// Точка на неровном крае комка
    private static func edge(_ turn: CGFloat, radius: CGFloat, seed: CGFloat) -> CGPoint {
        let first = WinterArt.noise(seed + 7) * 6
        let second = WinterArt.noise(seed + 8) * 6
        let wide: CGFloat = 0.15 * sin(turn * 2 + first)
        let middle: CGFloat = 0.1 * sin(turn * 3 + second)
        let small: CGFloat = 0.05 * sin(turn * 5 + first)
        let reach: CGFloat = radius * (1 + wide + middle + small)
        return CGPoint(x: cos(turn) * reach * 1.1, y: sin(turn) * reach * 0.92)
    }

    private static func lump(radius: CGFloat, alpha: CGFloat, seed: CGFloat) -> WinterArt.Snow {
        var top: [CGPoint] = []
        var low: [CGPoint] = []
        for step in 0...14 {
            let turn: CGFloat = CGFloat(step) / 14 * .pi
            top.append(edge(.pi + turn, radius: radius, seed: seed))
            low.append(edge(.pi - turn, radius: radius, seed: seed))
        }
        return WinterArt.Snow(top: top, low: low, shade: min(1.2, radius * 0.16), alpha: alpha)
    }

    /// Делит сугроб на комки шириной около `grain`. `size` — размер экрана
    static func clods(of snow: WinterArt.Snow, grain: CGFloat, seed: CGFloat, in size: CGSize) -> [Clod] {
        let last = min(snow.top.count, snow.low.count) - 1
        guard last > 1, let high = snow.top.map(\.y).min(), let deep = snow.low.map(\.y).max() else { return [] }
        // Длина сугроба до каждой точки и самое толстое его место
        var along: [CGFloat] = [0]
        var thick: CGFloat = 0
        for index in 1...last {
            let here = snow.top[index]
            let back = snow.top[index - 1]
            along.append(along[index - 1] + hypot(here.x - back.x, here.y - back.y))
            thick = max(thick, hypot(here.x - snow.low[index].x, here.y - snow.low[index].y))
        }
        let length = along[last]
        guard length > 4, thick > 0.4 else { return [] }

        let count = max(1, Int((length / grain).rounded()))
        // Трещина бежит по сугробу от этого места в обе стороны
        let crack = WinterArt.noise(seed)
        var clods: [Clod] = []
        var from: CGFloat = 0
        for number in 1...count {
            let key: CGFloat = seed + CGFloat(number) * 5.7
            // Ширина у всех разная
            let shift: CGFloat = number == count ? 0 : (WinterArt.noise(key) - 0.5) * 0.8
            let to: CGFloat = length * (CGFloat(number) + shift) / CGFloat(count)
            // Ломти чуть заходят друг на друга, иначе между ними светились бы щели
            let part = slice(of: snow, along: along, from: max(0, from - 0.4), to: min(length, to + 0.4))
            var body: CGFloat = 0
            for step in 0...16 {
                body += hypot(part.top[step].x - part.low[step].x, part.top[step].y - part.low[step].y) / 17
            }
            // В комке столько же снега, сколько было в ломте
            let amount: CGFloat = (to - from) * body
            let radius: CGFloat = min(9, max(1.2, sqrt(amount / .pi)))
            let center = CGPoint(x: (part.top[8].x + part.low[8].x) / 2, y: (part.top[8].y + part.low[8].y) / 2)
            let middle: CGFloat = (CGFloat(number) - 0.5) / CGFloat(count)
            let away: CGFloat = abs(middle - crack) / max(crack, 1 - crack)
            clods.append(Clod(
                slice: part.placed(at: CGPoint(x: -center.x, y: -center.y)),
                high: high - center.y,
                deep: deep - center.y,
                lump: lump(radius: radius, alpha: snow.alpha, seed: key),
                radius: radius,
                width: to - from,
                flight: fall(from: center, wait: 0.24 * away, seed: key, in: size)
            ))
            from = to
        }
        return clods
    }

    /// Комок чуть подпрыгивает и падает за нижний край. Сначала сыплется сверху, чуть позже снизу
    private static func fall(from start: CGPoint, wait: CGFloat, seed: CGFloat, in size: CGSize) -> Flight {
        let pull: CGFloat = 900 + 450 * WinterArt.noise(seed + 1)
        let jump: CGFloat = 20 + 90 * WinterArt.noise(seed + 2)
        let way: CGFloat = max(60, size.height + 40 - start.y)
        let speed: CGFloat = sqrt(jump * jump + 2 * pull * way)
        let time: CGFloat = (jump + speed) / pull
        let aside: CGFloat = 60 * (WinterArt.noise(seed + 3) - 0.5)
        let wave: CGFloat = 0.16 * max(0, start.y) / max(1, size.height)
        let late: CGFloat = 0.08 + 0.08 * WinterArt.noise(seed + 4)
        let turn: CGFloat = 5 * (WinterArt.noise(seed + 5) - 0.5)
        let rest: CGFloat = 0.4 + 0.25 * WinterArt.noise(seed + 6)
        return Flight(
            from: start,
            to: CGPoint(x: start.x + aside, y: start.y + way),
            delay: late + wait + wave,
            time: time,
            push: -jump * time / way,
            turn: turn,
            size: (from: 1, to: rest)
        )
    }

    /// За каждым комком тянется снежная пыль: облачко и крупинка там, где он оторвался, и ещё столько же по дороге
    static func dust(of clod: Clod, seed: CGFloat) -> [Speck] {
        (0..<4).map { index -> Speck in
            let key: CGFloat = seed + CGFloat(index) * 2.9
            let chance = WinterArt.noise(key)
            let isCloud = index < 2
            let isTrail = index % 2 == 1
            let part: CGFloat = isTrail ? 0.12 + 0.38 * chance : 0
            let spot = place(on: clod.flight, at: part)
            let shift: CGFloat = (WinterArt.noise(key + 1) - 0.5) * clod.width
            let above: CGFloat = 6 * WinterArt.noise(key + 2) - 2
            let start = CGPoint(x: spot.x + shift, y: spot.y + above)
            let near: CGFloat = isCloud ? 60 : 110
            let way: CGFloat = near + 170 * WinterArt.noise(key + 3)
            let aside: CGFloat = 60 * (WinterArt.noise(key + 4) - 0.5)
            let time: CGFloat = 0.9 + 0.8 * WinterArt.noise(key + 5)
            let turn: CGFloat = isCloud ? 2 * (WinterArt.noise(key + 6) - 0.5) : 0
            let small: CGFloat = isCloud ? 0.5 : 1
            let large: CGFloat = isCloud ? 1.5 + 0.7 * chance : 0.7
            let radius: CGFloat = isCloud ? 0 : 0.9 + 2.4 * chance * chance * chance
            let flight = Flight(
                from: start,
                to: CGPoint(x: start.x + aside, y: start.y + way),
                delay: clod.flight.delay + clod.flight.time * part,
                time: time,
                push: isTrail ? 0.9 : -0.2,
                turn: turn,
                size: (from: small, to: large)
            )
            return Speck(radius: radius, cloud: isCloud ? Int(chance * CGFloat(clouds)) : nil, alpha: 0.95, flight: flight)
        }
    }

    /// Сколько разных облачков
    static let clouds = 6
    /// Половина стороны рисунка облачка
    static let cloudReach: CGFloat = 16

    /// Крупинки одного облачка: место от его середины и радиус. Гуще в середине
    static func cloudGrains(_ cloud: Int) -> [(place: CGPoint, radius: CGFloat)] {
        (0..<13).map { index -> (place: CGPoint, radius: CGFloat) in
            let key: CGFloat = CGFloat(cloud) * 41.3 + CGFloat(index) * 3.7
            let turn: CGFloat = WinterArt.noise(key) * .pi * 2
            let away: CGFloat = (cloudReach - 3) * WinterArt.noise(key + 1)
            let spot = CGPoint(x: cos(turn) * away, y: sin(turn) * away * 0.8)
            return (place: spot, radius: 0.35 + 0.6 * WinterArt.noise(key + 2))
        }
    }
}

// MARK: - Летящий вниз снег
/// Стоит поверх всего пару секунд, пока падает последняя пылинка. Нажатия пропускает, VoiceOver о нём не читает
final class WinterFallView: UIView {
    /// Больше комков телефону не нужно: на большом экране они просто крупнее
    private static let limit: CGFloat = 140

    private let air = CALayer()

    override init(frame: CGRect) {
        super.init(frame: frame)
        isUserInteractionEnabled = false
        accessibilityElementsHidden = true
        backgroundColor = .clear
        // Сразу над снегопадом
        layer.zPosition = 1_001
        layer.addSublayer(air)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    /// Роняет снег. Возвращает, через сколько секунд на экране ничего не останется
    func drop(_ lying: [WinterLyingSnow]) -> Double {
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        defer { CATransaction.commit() }
        let scale = max(2, traitCollection.displayScale)
        var length: CGFloat = 0
        for ledge in lying {
            guard let first = ledge.snow.top.first, let last = ledge.snow.top.last else { continue }
            length += abs(last.x - first.x)
        }
        let grain: CGFloat = max(18, length / Self.limit)
        // `slice` — рисунок лежащего ломтя, у пыли его нет
        var layers: [(layer: CALayer, flight: WinterFallArt.Flight, slice: UIImage?)] = []
        var pictures: [Int: UIImage] = [:]
        let clouds = (0..<WinterFallArt.clouds).map { Self.picture(cloud: $0, scale: scale) }
        for (number, ledge) in lying.enumerated() {
            let clods = WinterFallArt.clods(of: ledge.snow, grain: grain, seed: CGFloat(number) * 13.7 + 0.9, in: bounds.size)
            for (index, clod) in clods.enumerated() where ledge.seen.contains(clod.flight.from) {
                let half = Self.halfSize(of: clod)
                let slice = Self.picture(clod.slice, from: clod.high, to: clod.deep, half: half, scale: scale)
                let lump = Self.picture(clod.lump, from: -clod.radius, to: clod.radius, half: half, scale: scale)
                layers.append((layer: Self.piece(lump, at: clod.flight.from, alpha: 1), flight: clod.flight, slice: slice))
                for speck in WinterFallArt.dust(of: clod, seed: CGFloat(number * 31 + index) * 3.3) {
                    let picture: UIImage
                    if let cloud = speck.cloud {
                        picture = clouds[min(cloud, clouds.count - 1)]
                    } else {
                        let quarters = max(3, Int((speck.radius * 4).rounded()))
                        picture = pictures[quarters] ?? WinterSkyView.picture(radius: CGFloat(quarters) / 4, isCrystal: false, scale: scale)
                        pictures[quarters] = picture
                    }
                    layers.append((layer: Self.piece(picture, at: speck.flight.from, alpha: speck.alpha), flight: speck.flight, slice: nil))
                }
            }
        }
        // Рисунки готовы, и только теперь пошло время
        let now = CACurrentMediaTime()
        for item in layers {
            item.layer.add(Self.animation(item.flight, of: item.layer, slice: item.slice, from: now), forKey: "fall")
            // Дальше слой стоит там, куда прилетел: за краем экрана или уже прозрачный
            item.layer.position = item.flight.to
            if item.slice == nil { item.layer.opacity = 0 }
            air.addSublayer(item.layer)
        }
        air.add(Self.tremble(), forKey: "tremble")
        return Double(layers.map { $0.flight.delay + $0.flight.time }.max() ?? 0)
    }

    /// Сколько места нужно комку в каждую сторону от середины
    private static func halfSize(of clod: WinterFallArt.Clod) -> CGSize {
        let points = clod.slice.top + clod.slice.low + clod.lump.top + clod.lump.low
        let width = points.map { abs($0.x) }.max() ?? 0
        let height = points.map { abs($0.y) }.max() ?? 0
        return CGSize(width: width + 2, height: height + clod.slice.shade + 2)
    }

    private static func picture(_ snow: WinterArt.Snow, from high: CGFloat, to deep: CGFloat, half: CGSize, scale: CGFloat) -> UIImage {
        let format = UIGraphicsImageRendererFormat()
        format.scale = scale
        format.opaque = false
        format.preferredRange = .standard
        let size = CGSize(width: half.width * 2, height: half.height * 2)
        return UIGraphicsImageRenderer(size: size, format: format).image { renderer in
            renderer.cgContext.translateBy(x: half.width, y: half.height)
            WinterArt.paint(snow, from: high, to: deep, in: renderer.cgContext)
        }
    }

    /// Облачко пыли: мелкие крупинки в лёгкой дымке
    private static func picture(cloud: Int, scale: CGFloat) -> UIImage {
        let reach = WinterFallArt.cloudReach
        let center = CGPoint(x: reach, y: reach)
        let format = UIGraphicsImageRendererFormat()
        // Облачко расходится вдвое, крупинки при этом не должны размыться
        format.scale = scale * 1.5
        format.opaque = false
        format.preferredRange = .standard
        return UIGraphicsImageRenderer(size: CGSize(width: reach * 2, height: reach * 2), format: format).image { renderer in
            let ctx = renderer.cgContext
            let mist = [UIColor.white.withAlphaComponent(0.1).cgColor, UIColor.white.withAlphaComponent(0).cgColor] as CFArray
            if let gradient = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: mist, locations: nil) {
                ctx.drawRadialGradient(gradient, startCenter: center, startRadius: 0, endCenter: center, endRadius: reach, options: [])
            }
            for grain in WinterFallArt.cloudGrains(cloud) {
                let place = CGPoint(x: center.x + grain.place.x, y: center.y + grain.place.y)
                ctx.setFillColor(ManuscriptPalette.uiColor(0x7E99BC, 0.5).cgColor)
                ctx.fillEllipse(in: ManuscriptRenderer.circle(place, grain.radius + 0.35))
                ctx.setFillColor(UIColor.white.cgColor)
                ctx.fillEllipse(in: ManuscriptRenderer.circle(place, grain.radius))
            }
        }
    }

    private static func piece(_ picture: UIImage, at place: CGPoint, alpha: CGFloat) -> CALayer {
        let piece = CALayer()
        piece.contents = picture.cgImage
        piece.contentsScale = picture.scale
        piece.bounds = CGRect(origin: .zero, size: picture.size)
        piece.position = place
        piece.opacity = Float(alpha)
        return piece
    }

    private static func animation(_ flight: WinterFallArt.Flight, of piece: CALayer, slice: UIImage?, from now: Double) -> CAAnimation {
        let isDust = slice == nil
        let alpha = piece.opacity
        let down = CABasicAnimation(keyPath: "position.y")
        down.fromValue = flight.from.y
        down.toValue = flight.to.y
        // Эта кривая и есть падение с постоянным ускорением: way = push · t + (1 − push) · t² (WinterFallArt.place)
        let push = Float(flight.push)
        down.timingFunction = CAMediaTimingFunction(controlPoints: 1 / 3, push / 3, 2 / 3, (1 + push) / 3)
        let aside = CABasicAnimation(keyPath: "position.x")
        aside.fromValue = flight.from.x
        aside.toValue = flight.to.x
        let turn = CABasicAnimation(keyPath: "transform.rotation.z")
        turn.fromValue = 0.0
        turn.toValue = flight.turn
        let size = CABasicAnimation(keyPath: "transform.scale")
        size.fromValue = flight.size.from
        size.toValue = flight.size.to
        let fade = CAKeyframeAnimation(keyPath: "opacity")
        // Пыль тает в воздухе, комок виден до самого низа
        let last: Float = isDust ? 0 : alpha * 0.8
        fade.values = [alpha, alpha, last]
        fade.keyTimes = [0, 0.4, 1]
        var parts: [CAAnimation] = [down, aside, turn, size, fade]
        for part in parts {
            part.duration = Double(flight.time)
        }
        if let slice {
            // Ломоть, едва отколовшись, теряет края и становится комком
            let crumble = CABasicAnimation(keyPath: "contents")
            crumble.fromValue = slice.cgImage
            crumble.toValue = piece.contents
            crumble.duration = 0.11
            crumble.fillMode = .forwards
            parts.append(crumble)
        }
        let group = CAAnimationGroup()
        group.animations = parts
        group.duration = Double(flight.time)
        group.beginTime = now + Double(flight.delay)
        // Пока кусок не сорвался, он лежит на месте. Пылинки до своей секунды не видно
        group.fillMode = isDust ? .removed : .backwards
        return group
    }

    /// Пока снег не сорвался, он дрожит вместе с телефоном
    private static func tremble() -> CAAnimation {
        let tremble = CAKeyframeAnimation(keyPath: "transform.translation.x")
        tremble.values = [0, -2.6, 2.6, -2.2, 1.8, -1.2, 0.6, 0]
        tremble.duration = 0.42
        return tremble
    }
}
