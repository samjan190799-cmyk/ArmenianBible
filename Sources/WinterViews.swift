import SwiftUI

// MARK: - Зимнее убранство на экране
// Падающий снег идёт поверх всего приложения (WinterSky.swift). Здесь снег за окном со стихом, еловые ветви и всё, что уже
// легло: на карточки, кнопки, поля и панель вкладок на любом экране. Чем дольше идёт снег, тем его больше (WinterPile.swift).
// Встряхнули телефон, и он осыпается (WinterFall.swift).
// До текста лежащий снег не доходит, нажатия пропускает, VoiceOver о нём не читает. Рисунки в WinterArt.swift, сроки и
// выключатель в WinterSeason.swift.

// MARK: - Часы снегопада
/// После паузы время идёт с того же места: снежинки продолжают путь, а не перескакивают
private final class WinterClock {
    private var last: Double?
    private var seconds: Double = 0

    func tick(_ date: Date) -> CGFloat {
        let now = date.timeIntervalSinceReferenceDate
        if let last {
            seconds += min(0.1, max(0, now - last))
        }
        last = now
        return CGFloat(seconds)
    }
}

// MARK: - Падающий снег
private struct WinterSnowfall: View {
    /// Запас: из него берётся столько, сколько нужно для этой площади
    let flakes: [WinterArt.Flake]
    /// Сколько точек площади приходится на одну снежинку
    let spacing: CGFloat
    let tint: UInt32
    let rim: UInt32
    let rimAlpha: Double
    var calmBelow: CGFloat = .infinity
    let isMoving: Bool

    @State private var clock = WinterClock()

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 30.0, paused: !isMoving)) { timeline in
            let time = clock.tick(timeline.date)
            Canvas { context, size in
                let count = min(flakes.count, Int(size.width * size.height / spacing))
                WinterArt.drawSnowfall(Array(flakes.prefix(count)), at: time, size: size, tint: tint, rim: rim, rimAlpha: rimAlpha,
                                       calmBelow: calmBelow, in: context)
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

/// Снег в новогоднюю ночь, на весь экран записки (WinterNoteView.swift)
struct WinterNightSnow: View {
    let isMoving: Bool

    var body: some View {
        WinterSnowfall(flakes: WinterArt.pageFlakes, spacing: 2400, tint: 0xF1F5FB, rim: 0x8FA8C6, rimAlpha: 0, isMoving: isMoving)
    }
}

// MARK: - Зима за окном
/// Лежит на фото, под рамой и стихом: снег падает, на подоконнике сугроб.
/// `textTop` — где на карточке начинается стих: ниже снег почти прозрачный
struct WinterWindowView: View {
    let isClosed: Bool
    var textTop: CGFloat? = nil

    @Environment(\.winterMood) private var mood
    /// Окно ушло за верх экрана: считать снег незачем
    @State private var isScrolledAway = false

    var body: some View {
        if mood.isOn {
            GeometryReader { proxy in
                let zoom = HomeWindowArt.scale(for: proxy.size.width)
                let inset = HomeWindowArt.photoInset * zoom
                ZStack(alignment: .bottom) {
                    if mood.isSnowing {
                        WinterSnowfall(
                            flakes: WinterArt.windowFlakes,
                            spacing: 1500,
                            tint: 0xFFFFFF,
                            rim: 0x5E7896,
                            rimAlpha: 0.50,
                            calmBelow: textTop.map { $0 - inset - 50 } ?? .infinity,
                            isMoving: mood.isMoving && !isScrolledAway
                        )
                    }
                    WinterSill(isClosed: isClosed, zoom: zoom)
                }
                // Без падающего снега сугроб остаётся один, и место ему по-прежнему внизу
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom)
                .padding(EdgeInsets(top: inset, leading: inset, bottom: isClosed ? inset : 0, trailing: inset))
            }
            .background(scrollWatch)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
        }
    }

    /// Отдельно от снега: при прокрутке пересчитывается только это место
    private var scrollWatch: some View {
        GeometryReader { proxy in
            let isAway = proxy.frame(in: .global).maxY < 0
            Color.clear
                .onAppear { isScrolledAway = isAway }
                .onChange(of: isAway) { isScrolledAway = $0 }
        }
    }
}

/// Сугроб на подоконнике. Под стихом он ниже, чем под открытым фото
private struct WinterSill: View {
    let isClosed: Bool
    let zoom: CGFloat

    @ObservedObject private var pile = WinterPile.shared

    var body: some View {
        WinterSillDrawing(isClosed: isClosed, zoom: zoom, depth: pile.depth)
            // Падать ему некуда, он уже внизу: от встряски сугроб оседает
            .animation(.easeIn(duration: 0.55), value: pile.clearings)
            .frame(height: 98 * zoom)
    }
}

private struct WinterSillDrawing: View, Animatable {
    let isClosed: Bool
    let zoom: CGFloat
    var depth: CGFloat

    var animatableData: CGFloat {
        get { depth }
        set { depth = newValue }
    }

    var body: some View {
        Canvas { context, size in
            WinterArt.drawSill(
                size: size,
                floorY: size.height - (isClosed ? 4 : 2) * zoom,
                side: isClosed ? 2 * zoom : 0,
                height: (isClosed ? 17 : 20) * zoom,
                pile: depth,
                heap: (isClosed ? 40 : 54) * zoom,
                swell: (isClosed ? 8 : 16) * zoom,
                in: context
            )
        }
    }
}

// MARK: - Ветви над окном
/// Стоят поверх рамы и чуть выше края карточки
struct WinterGarland: View {
    @Environment(\.winterMood) private var mood

    var body: some View {
        if mood.isOn {
            ZStack {
                WinterWindowEdge()
                WinterBranches()
                WinterGarlandSnow()
                WinterLamps(isMoving: mood.isMoving)
            }
            .frame(height: WinterArt.garlandHeight)
            .padding(.horizontal, -WinterArt.bleed)
            .offset(y: -WinterArt.bleed)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
        }
    }
}

/// Неподвижная часть: рисуется один раз, пока не сменится ширина карточки
private struct WinterBranches: View {
    var body: some View {
        Canvas { context, size in
            var ctx = context
            ctx.translateBy(x: WinterArt.bleed, y: WinterArt.bleed)
            WinterArt.drawBranches(width: size.width - WinterArt.bleed * 2, in: ctx)
        }
    }
}

/// Снег на верхнем крае окна. Стоит под ветвями
private struct WinterWindowEdge: View {
    @ObservedObject private var pile = WinterPile.shared

    var body: some View {
        let depth = pile.depth
        Canvas { context, size in
            var ctx = context
            ctx.translateBy(x: WinterArt.bleed, y: WinterArt.bleed)
            WinterArt.drawWindowEdge(width: size.width - WinterArt.bleed * 2, pile: depth, in: ctx)
        }
        .modifier(WinterWindowMark { WinterArt.windowEdgeSnow(width: $0, pile: depth) })
    }
}

/// Снег на самих ветвях, гранатах и игрушках
private struct WinterGarlandSnow: View {
    @ObservedObject private var pile = WinterPile.shared

    var body: some View {
        let depth = pile.depth
        Canvas { context, size in
            var ctx = context
            ctx.translateBy(x: WinterArt.bleed, y: WinterArt.bleed)
            WinterArt.drawGarlandSnow(width: size.width - WinterArt.bleed * 2, pile: depth, in: ctx)
        }
        .modifier(WinterWindowMark { WinterArt.garlandSnow(width: $0, pile: depth) })
    }
}

/// Метка под снегом над окном. Рисунок окна описан в своём масштабе, `snow` получает его ширину
private struct WinterWindowMark: ViewModifier {
    let snow: (CGFloat) -> [WinterArt.Snow]

    @ObservedObject private var pile = WinterPile.shared

    func body(content: Content) -> some View {
        content.background {
            if pile.isBreaking {
                WinterMark { width in
                    let real = width - WinterArt.bleed * 2
                    let zoom = HomeWindowArt.scale(for: real)
                    let corner = CGPoint(x: WinterArt.bleed, y: WinterArt.bleed)
                    return snow(real / zoom).map { $0.placed(at: corner, zoom: zoom) }
                }
            }
        }
    }
}

/// Огоньки разгораются медленно, двенадцати кадров в секунду им хватает
private struct WinterLamps: View {
    let isMoving: Bool

    @State private var clock = WinterClock()

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 12.0, paused: !isMoving)) { timeline in
            let time = clock.tick(timeline.date)
            Canvas { context, size in
                var ctx = context
                ctx.translateBy(x: WinterArt.bleed, y: WinterArt.bleed)
                WinterArt.drawLamps(at: time, width: size.width - WinterArt.bleed * 2, in: ctx)
            }
        }
    }
}

// MARK: - Снег на краях
/// На что ложится снег
private enum WinterPlace: Equatable {
    /// Карточка раздела на Главной или полоса «Сегодня». Где на ней первый снег и какой он формы, решает название:
    /// у одной и той же карточки он всегда одинаковый
    case card(String)
    /// Лист на любом другом экране: карточка, группа настроек, поле ввода. Форму снега задаёт `seed`
    case sheet(corner: CGFloat, lift: CGFloat, seed: CGFloat)
    /// Круглая кнопка, капсула или арка с номером. `side` — меньшая её сторона: чем меньше кнопка, тем меньше на ней снега
    case button(side: CGFloat, seed: CGFloat)
    /// Чип: он низкий и часто стоит в ленте, а она срезает всё, что выше
    case chip(corner: CGFloat)
    /// Панель вкладок: на iOS 26 стеклянная капсула, раньше полоса во всю ширину экрана
    case bar(isCapsule: Bool)

    func ledge(width: CGFloat) -> WinterArt.Ledge {
        switch self {
        case .card(let name):
            let number = name.unicodeScalars.reduce(0) { $0 + Int($1.value) }
            return WinterArt.Ledge(width: width, corner: HomeSectionCard.cornerRadius, first: Self.start(number, width: width),
                                   full: (from: 3, to: width - 3), hang: 6.5, seed: CGFloat(number % 17) * 1.7 + 0.6)
        case .sheet(let corner, let lift, let seed):
            // Текст на листе бывает у самого верха, поэтому свисает снег меньше, чем на Главной
            return WinterArt.Ledge(width: width, corner: corner, first: Self.start(Int(seed), width: width),
                                   full: (from: 3, to: width - 3), hang: 4.2, seed: seed, lift: lift)
        case .button(let side, let seed):
            let size = min(1, side / 52)
            // На круглом снегу держаться не на чем: шапка ниже, чем на капсуле
            let isRound = width < side * 1.4
            return WinterArt.Ledge(width: width, corner: side / 2, first: (from: width * 0.25, to: width * 0.75),
                                   full: (from: 4, to: width - 4), hang: 2.8 * size, seed: seed, isBare: true, lift: isRound ? size * 0.8 : size)
        case .chip(let corner):
            return WinterArt.Ledge(width: width, corner: corner, first: (from: width * 0.3, to: width * 0.7),
                                   full: (from: 5, to: width - 5), hang: 1.8, seed: 1.7, isBare: true, lift: 0.36)
        case .bar(let isCapsule):
            let gap: CGFloat = isCapsule ? 14 : -24
            // На обычной панели значки стоят у самого края: снегу там свисать некуда
            return WinterArt.Ledge(width: width, corner: isCapsule ? 31 : 0, first: (from: width * 0.2, to: width * 0.8),
                                   full: (from: gap, to: width - gap), hang: isCapsule ? 3.4 : 1.6, seed: 2.2, isBare: true)
        }
    }

    /// На Главной снег растёт на глазах. На других экранах карточек и кнопок бывает десятка два сразу, поэтому там
    /// он прибавляет по четверти точки: на вид то же самое, а перерисовывается втрое реже
    var isWatched: Bool {
        switch self {
        case .card, .bar: return true
        case .sheet, .button, .chip: return false
        }
    }

    var isBar: Bool {
        if case .bar = self { return true }
        return false
    }

    /// Первый снег лежит не во всю ширину: слева, справа или почти до конца
    private static func start(_ number: Int, width: CGFloat) -> (from: CGFloat, to: CGFloat) {
        switch number % 3 {
        case 0: return (from: 4, to: width * 0.46)
        case 1: return (from: width * 0.40, to: width - 4)
        default: return (from: 4, to: width * 0.72)
        }
    }
}

/// Верх этого вида стоит на самом крае: снег поднимается над ним и свисает под ним
private struct WinterDrift: View {
    let place: WinterPlace

    @ObservedObject private var pile = WinterPile.shared

    static let above: CGFloat = 13
    static let height: CGFloat = 38

    var body: some View {
        let depth = place.isWatched ? pile.depth : (pile.depth * 40).rounded(.down) / 40
        WinterDriftDrawing(place: place, depth: depth)
            .equatable()
            // Упавший снег пропадает отсюда сразу: вместо него уже летят куски. Без движения он тает на месте
            .animation(pile.isMelting ? .easeOut(duration: 0.5) : nil, value: pile.clearings)
            .frame(height: Self.height)
            .background {
                if pile.isBreaking {
                    WinterMark(isOnBar: place.isBar) { width in
                        guard let snow = WinterArt.driftSnow(on: place.ledge(width: width), pile: depth) else { return [] }
                        return [snow.placed(at: CGPoint(x: 0, y: Self.above))]
                    }
                }
            }
            .offset(y: -Self.above)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }
}

/// Перерисовывается, только когда снега прибавилось
private struct WinterDriftDrawing: View, Animatable, Equatable {
    let place: WinterPlace
    var depth: CGFloat

    var animatableData: CGFloat {
        get { depth }
        set { depth = newValue }
    }

    var body: some View {
        Canvas { context, size in
            var ctx = context
            ctx.translateBy(x: 0, y: WinterDrift.above)
            WinterArt.drawDrift(on: place.ledge(width: size.width), pile: depth, in: ctx)
        }
    }
}

private struct WinterDriftModifier: ViewModifier {
    let place: WinterPlace

    @ObservedObject private var weather = WinterWeather.shared

    func body(content: Content) -> some View {
        content.overlay(alignment: .top) {
            if weather.isOn {
                WinterDrift(place: place)
            }
        }
    }
}

/// Снег на листе. Форма у него случайная, но, пока лист на экране, одна и та же
private struct WinterSheetModifier: ViewModifier {
    let cornerRadius: CGFloat
    let lift: CGFloat

    @State private var seed = CGFloat.random(in: 0..<30)

    func body(content: Content) -> some View {
        content.modifier(WinterDriftModifier(place: .sheet(corner: cornerRadius, lift: lift, seed: seed)))
    }
}

/// Снег на кнопке. Какого она размера, видно по ней самой
private struct WinterCapModifier: ViewModifier {
    @ObservedObject private var weather = WinterWeather.shared
    @State private var seed = CGFloat.random(in: 0..<30)

    func body(content: Content) -> some View {
        content.overlay {
            if weather.isOn {
                GeometryReader { proxy in
                    WinterDrift(place: .button(side: min(proxy.size.width, proxy.size.height), seed: seed))
                }
                .allowsHitTesting(false)
            }
        }
    }
}

extension View {
    /// В новогодние дни на верхнем крае карточки Главной лежит снег
    func winterDrift(_ name: String) -> some View {
        modifier(WinterDriftModifier(place: .card(name)))
    }

    /// То же на листе любого другого экрана. У `paperSheet` и `paperField` снег уже есть, отдельно он нужен только листу со своим
    /// фоном или с рамкой поверх. `lift` — насколько снег поднимается над краем: меньше там, где сразу над листом стоит текст
    func winterDrift(cornerRadius: CGFloat, lift: CGFloat = 0.8) -> some View {
        modifier(WinterSheetModifier(cornerRadius: cornerRadius, lift: lift))
    }

    /// На круглых кнопках, капсулах и арках с номером сначала пусто: снежная шапка нарастает, пока идёт снег
    func winterCap() -> some View {
        modifier(WinterCapModifier())
    }

    /// Тонкий слой снега на низком чипе
    func winterDust(cornerRadius: CGFloat) -> some View {
        modifier(WinterDriftModifier(place: .chip(corner: cornerRadius)))
    }
}

// MARK: - Снег на панели вкладок
/// Сколько места внизу у каждой вкладки занимает панель: сообщают сами вкладки (SacredTabBarFade)
@MainActor
final class WinterBar: ObservableObject {
    static let shared = WinterBar()

    @Published var heights: [Int: CGFloat] = [:]

    private init() {}

    /// Высота панели на этой вкладке, 0 — панели нет
    func height(tab: Int) -> CGFloat {
        // Вкладку ещё не открывали: панель на ней та же, что на Главной
        let height = heights[tab] ?? heights[0] ?? 0
        // Меньше 40 внизу только полоска жеста: читают главу Библии, или это iPad с панелью вверху. Больше 130 там уже клавиатура
        return height > 40 && height < 130 ? height : 0
    }
}

/// Стоит поверх всех вкладок: внутри вкладки панель закрыла бы его
struct WinterBarSnow: View {
    /// Открытая вкладка
    let tab: Int

    @ObservedObject private var weather = WinterWeather.shared
    @ObservedObject private var bar = WinterBar.shared

    /// Насколько стеклянная панель отступает от краёв экрана
    private static let glassMargin: CGFloat = 21

    private var isCapsule: Bool {
        if #available(iOS 26.0, *) { return true }
        return false
    }

    var body: some View {
        let height = bar.height(tab: tab)
        let isShown = weather.isOn && height > 0
        ZStack {
            if isShown {
                VStack(spacing: 0) {
                    Spacer(minLength: 0)
                    WinterDrift(place: .bar(isCapsule: isCapsule))
                        .padding(.horizontal, isCapsule ? Self.glassMargin : 0)
                        .padding(.bottom, max(0, height - WinterDrift.height))
                }
                .transition(.opacity)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .ignoresSafeArea()
        .allowsHitTesting(false)
        .animation(.easeInOut(duration: 0.25), value: isShown)
    }
}
