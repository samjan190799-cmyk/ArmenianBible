import SwiftUI
import UIKit
import Combine

// MARK: - Погода
/// Одна на всё приложение: лежит ли снег и идёт ли он сейчас. Снег виден на каждом экране, поэтому решает это не Главная,
/// а этот класс. Он сам следит за датой, выключателем в Настройках, «Уменьшением движения» и экономией заряда.
@MainActor
final class WinterWeather: ObservableObject {
    static let shared = WinterWeather()

    /// Дни подошли, и человек оформление не выключил: снег лежит на карточках и кнопках
    @Published private(set) var isOn: Bool
    /// Снег падает. Без движения (меньше движения в настройках iPhone, экономия заряда) остаётся только тот, что лежит
    @Published private(set) var isSnowing: Bool
    /// Снег над экранами виден. Новогодняя записка закрывает всё, и под ней он ни к чему
    @Published private(set) var isSkyOpen = false

    /// Пока идёт эта задача, сугробы растут
    private var growth: Task<Void, Never>?
    private var subscriptions = Set<AnyCancellable>()

    private init() {
        let season = WinterSeason.isAllowed && WinterSeason.isNow()
        let canMove = WinterWeather.canMove
        isOn = season
        isSnowing = season && canMove
    }

    private static var canMove: Bool {
        !UIAccessibility.isReduceMotionEnabled && !ProcessInfo.processInfo.isLowPowerModeEnabled
    }

    /// Вызывается один раз при запуске приложения
    func start() {
        guard subscriptions.isEmpty else { return }
        let news: [Notification.Name] = [
            UIApplication.didBecomeActiveNotification,
            UIApplication.willResignActiveNotification,
            UIApplication.didEnterBackgroundNotification,
            UIApplication.significantTimeChangeNotification,
            UIAccessibility.reduceMotionStatusDidChangeNotification,
            .NSProcessInfoPowerStateDidChange
        ]
        for name in news {
            NotificationCenter.default.publisher(for: name)
                // Об экономии заряда система сообщает не с главного потока
                .receive(on: DispatchQueue.main)
                .sink { [weak self] _ in self?.refresh() }
                .store(in: &subscriptions)
        }
        WinterNoteWindow.shared.$isShown
            .receive(on: DispatchQueue.main)
            .sink { [weak self] _ in self?.refresh() }
            .store(in: &subscriptions)
        refresh()
    }

    /// Смотрит, что сейчас на дворе. Настройки зовут его, когда человек трогает выключатель
    func refresh() {
        let season = WinterSeason.isAllowed && WinterSeason.isNow()
        let snowing = season && Self.canMove
        let open = snowing && !WinterNoteWindow.shared.isShown
        if isOn != season { isOn = season }
        if isSnowing != snowing { isSnowing = snowing }
        if isSkyOpen != open { isSkyOpen = open }

        // Сугробы растут на любом экране, лишь бы приложение было открыто
        let isGrowing = open && UIApplication.shared.applicationState == .active
        if isGrowing && growth == nil {
            growth = Task { await WinterPile.shared.fall() }
        } else if !isGrowing {
            growth?.cancel()
            growth = nil
        }
    }
}

// MARK: - Снегопад поверх всего приложения
/// Стоит под корневым экраном и ставит снег в его окно: выше карточек, кнопок, листов и окон на весь экран
struct WinterSkyAnchor: UIViewRepresentable {
    func makeUIView(context: Context) -> WinterSkyAnchorView { WinterSkyAnchorView(frame: .zero) }

    func updateUIView(_ uiView: WinterSkyAnchorView, context: Context) {}
}

final class WinterSkyAnchorView: UIView {
    private var sky: WinterSkyView?
    private var subscription: AnyCancellable?

    override init(frame: CGRect) {
        super.init(frame: frame)
        isUserInteractionEnabled = false
        backgroundColor = .clear
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func didMoveToWindow() {
        super.didMoveToWindow()
        // Из прежнего окна снег уходит вместе с экраном
        subscription = nil
        sky?.removeFromSuperview()
        sky = nil
        guard window != nil else { return }
        // Окно в эту секунду ещё собирает свои экраны, поэтому снег встаёт сразу после них
        subscription = WinterWeather.shared.$isSkyOpen
            .receive(on: DispatchQueue.main)
            .sink { [weak self] isOpen in self?.show(isOpen) }
    }

    private func show(_ isOpen: Bool) {
        if isOpen {
            guard sky == nil, let window else { return }
            let fresh = WinterSkyView(frame: window.bounds)
            fresh.alpha = 0
            window.addSubview(fresh)
            sky = fresh
            UIView.animate(withDuration: 1.2) { fresh.alpha = 1 }
        } else if let old = sky {
            sky = nil
            UIView.animate(withDuration: 0.4, animations: {
                old.alpha = 0
            }, completion: { _ in
                old.removeFromSuperview()
            })
        }
    }
}

/// Сам снег. Снежинки двигает система (Core Animation), а не приложение, поэтому прокрутка и набор текста от него
/// не замедляются. Нажатия проходят сквозь него, VoiceOver о нём не читает.
final class WinterSkyView: UIView {
    /// Сколько точек площади приходится на одну снежинку
    private static let spacing: CGFloat = 3000
    /// Насколько снежинка уходит за верхний и нижний край
    private static let margin: CGFloat = 14

    private let air = CALayer()
    private var built = CGSize.zero

    override init(frame: CGRect) {
        super.init(frame: frame)
        isUserInteractionEnabled = false
        accessibilityElementsHidden = true
        backgroundColor = .clear
        autoresizingMask = [.flexibleWidth, .flexibleHeight]
        // Листы и окна на весь экран приложение ставит в то же окно позже, но по высоте снег всегда над ними
        layer.zPosition = 1_000
        layer.addSublayer(air)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        // Экран повернули или окно на iPad растянули: снег раскладывается заново
        guard bounds.size != built, bounds.width > 0, bounds.height > 0 else { return }
        built = bounds.size
        fill()
    }

    /// Телефон встряхнули: всё, что было в воздухе, качнуло и подбросило
    func gust() {
        let aside = CAKeyframeAnimation(keyPath: "transform.translation.x")
        aside.values = [0, 20, -15, 9, -4, 0]
        let up = CAKeyframeAnimation(keyPath: "transform.translation.y")
        up.values = [0, -13, 6, -4, 1, 0]
        for (key, push) in [("aside", aside), ("up", up)] {
            push.keyTimes = [0, 0.1, 0.32, 0.56, 0.8, 1]
            push.timingFunctions = Array(repeating: CAMediaTimingFunction(name: .easeInEaseOut), count: 5)
            push.duration = 1.7
            // Поверх лёгкого ветра, а не вместо него
            push.isAdditive = true
            air.add(push, forKey: key)
        }
    }

    private func fill() {
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        defer { CATransaction.commit() }
        air.sublayers?.forEach { $0.removeFromSuperlayer() }
        let size = bounds.size
        let scale = max(2, traitCollection.displayScale)
        let count = min(WinterArt.pageFlakes.count, Int(size.width * size.height / Self.spacing))
        var pictures: [Int: UIImage] = [:]
        for flake in WinterArt.pageFlakes.prefix(count) {
            // Снежинки одного вида и почти одного размера берут один рисунок на всех
            let quarters = Int((flake.radius * 4).rounded())
            let key = flake.isCrystal ? -quarters : quarters
            let picture = pictures[key] ?? Self.picture(radius: CGFloat(quarters) / 4, isCrystal: flake.isCrystal, scale: scale)
            pictures[key] = picture
            air.addSublayer(Self.snowflake(flake, picture: picture, in: size))
        }
        // Лёгкий ветер качает весь снег вместе
        air.add(Self.swing("transform.translation.x", from: -7, to: 7, seconds: 13.6, phase: 0), forKey: "breeze")
    }

    /// Белая, с голубым ободком: её видно и на светлой бумаге, и на тёмной странице. Такая же и снежная пыль (WinterFall.swift)
    static func picture(radius: CGFloat, isCrystal: Bool, scale: CGFloat) -> UIImage {
        let side = radius * 2 + 4
        let center = CGPoint(x: side / 2, y: side / 2)
        let rim = ManuscriptPalette.uiColor(0x7E99BC, 0.6).cgColor
        let format = UIGraphicsImageRendererFormat()
        format.scale = scale
        format.opaque = false
        return UIGraphicsImageRenderer(size: CGSize(width: side, height: side), format: format).image { renderer in
            let ctx = renderer.cgContext
            if isCrystal {
                let rays = WinterArt.crystalPath(at: center, radius: radius, angle: 0).cgPath
                ctx.setLineCap(.round)
                ctx.setStrokeColor(rim)
                ctx.setLineWidth(2.1)
                ctx.addPath(rays)
                ctx.strokePath()
                ctx.setStrokeColor(UIColor.white.cgColor)
                ctx.setLineWidth(1.1)
                ctx.addPath(rays)
                ctx.strokePath()
            } else {
                ctx.setFillColor(rim)
                ctx.fillEllipse(in: ManuscriptRenderer.circle(center, radius + 0.6))
                ctx.setFillColor(UIColor.white.cgColor)
                ctx.fillEllipse(in: ManuscriptRenderer.circle(center, radius))
            }
        }
    }

    private static func snowflake(_ flake: WinterArt.Flake, picture: UIImage, in size: CGSize) -> CALayer {
        let x = flake.x * (size.width + 30) - 15
        let speck = CALayer()
        speck.contents = picture.cgImage
        speck.contentsScale = picture.scale
        speck.bounds = CGRect(origin: .zero, size: picture.size)
        speck.position = CGPoint(x: x, y: -margin)
        speck.opacity = Float(flake.alpha)

        let fall = CABasicAnimation(keyPath: "position.y")
        fall.fromValue = -margin
        fall.toValue = size.height + margin
        fall.duration = Double((size.height + margin * 2) / flake.speed)
        speck.add(endless(fall, from: fall.duration * Double(flake.start)), forKey: "fall")
        speck.add(swing("position.x", from: x - flake.sway, to: x + flake.sway, seconds: .pi / Double(flake.beat), phase: Double(flake.x)),
                  forKey: "sway")
        if flake.isCrystal {
            let spin = CABasicAnimation(keyPath: "transform.rotation.z")
            spin.fromValue = 0.0
            spin.toValue = flake.start > 0.5 ? 2 * Double.pi : -2 * Double.pi
            spin.duration = 26 + 24 * Double(flake.x)
            speck.add(endless(spin, from: spin.duration * Double(flake.x)), forKey: "spin")
        }
        return speck
    }

    /// Туда и обратно, с плавной остановкой по краям. `phase` — с какого места начинает, 0…1
    private static func swing(_ path: String, from: CGFloat, to: CGFloat, seconds: Double, phase: Double) -> CAAnimation {
        let animation = CABasicAnimation(keyPath: path)
        animation.fromValue = from
        animation.toValue = to
        animation.duration = seconds
        animation.autoreverses = true
        animation.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
        return endless(animation, from: seconds * 2 * phase)
    }

    private static func endless(_ animation: CAAnimation, from start: Double) -> CAAnimation {
        // Каждая снежинка сразу на своей высоте: снег с первой секунды идёт по всему экрану
        animation.timeOffset = start
        animation.repeatCount = .infinity
        // Иначе после возвращения в приложение снег замер бы
        animation.isRemovedOnCompletion = false
        // Снег медленный, частые кадры ему не нужны, а батарею берегут
        animation.preferredFrameRateRange = CAFrameRateRange(minimum: 30, maximum: 60, preferred: 30)
        return animation
    }
}
