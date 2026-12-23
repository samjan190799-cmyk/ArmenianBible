import SwiftUI

// MARK: - Зимнее убранство на экране
// Снег падает позади карточек и за аркой окна, поэтому ни один текст он не закрывает. Пока Главная открыта, он копится
// на всём, на что может лечь (WinterPile.swift). Рисунки в WinterArt.swift, сроки и выключатель в WinterSeason.swift.
// Нажатия всё это пропускает, VoiceOver о нём не читает.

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

/// Снег на странице Главной: между фоном и карточками
struct WinterPageSnow: View {
    @Environment(\.winterMood) private var mood
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        if mood.isOn && mood.isSnowing {
            let dark = colorScheme == .dark
            WinterSnowfall(
                flakes: WinterArt.pageFlakes,
                spacing: 2700,
                tint: dark ? 0xE9EEF6 : 0xFFFFFF,
                rim: 0x8FA8C6,
                // На светлой бумаге белую снежинку видно только с ободком
                rimAlpha: dark ? 0 : 0.55,
                isMoving: mood.isMoving
            )
            .ignoresSafeArea()
        }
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
        let depth = pile.depth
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
        .frame(height: 98 * zoom)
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
/// На что на Главной ложится снег
private enum WinterPlace {
    /// Карточка раздела или полоса «Сегодня». Где на ней первый снег и какой он формы, решает название:
    /// у одной и той же карточки он всегда одинаковый
    case card(String)
    /// Кнопка в шапке
    case button
    /// Панель вкладок: на iOS 26 стеклянная капсула, раньше полоса во всю ширину экрана
    case bar(isCapsule: Bool)

    func ledge(width: CGFloat) -> WinterArt.Ledge {
        switch self {
        case .card(let name):
            let number = name.unicodeScalars.reduce(0) { $0 + Int($1.value) }
            let first: (from: CGFloat, to: CGFloat)
            switch number % 3 {
            case 0: first = (from: 4, to: width * 0.46)
            case 1: first = (from: width * 0.40, to: width - 4)
            default: first = (from: 4, to: width * 0.72)
            }
            return WinterArt.Ledge(width: width, corner: HomeSectionCard.cornerRadius, first: first, full: (from: 3, to: width - 3),
                                   hang: 6.5, seed: CGFloat(number % 17) * 1.7 + 0.6)
        case .button:
            return WinterArt.Ledge(width: width, corner: 22, first: (from: width * 0.25, to: width * 0.75), full: (from: 4, to: width - 4),
                                   hang: 2.6, seed: 0.9, isBare: true)
        case .bar(let isCapsule):
            let gap: CGFloat = isCapsule ? 14 : -24
            // На обычной панели значки стоят у самого края: снегу там свисать некуда
            return WinterArt.Ledge(width: width, corner: isCapsule ? 31 : 0, first: (from: width * 0.2, to: width * 0.8),
                                   full: (from: gap, to: width - gap), hang: isCapsule ? 3.4 : 1.6, seed: 2.2, isBare: true)
        }
    }
}

/// Верх этого вида стоит на самом крае: снег поднимается над ним и свисает под ним
private struct WinterDrift: View {
    let place: WinterPlace

    @ObservedObject private var pile = WinterPile.shared

    private static let above: CGFloat = 13
    static let height: CGFloat = 38

    var body: some View {
        let depth = pile.depth
        Canvas { context, size in
            var ctx = context
            ctx.translateBy(x: 0, y: Self.above)
            WinterArt.drawDrift(on: place.ledge(width: size.width), pile: depth, in: ctx)
        }
        .frame(height: Self.height)
        .offset(y: -Self.above)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

private struct WinterDriftModifier: ViewModifier {
    let place: WinterPlace

    @Environment(\.winterMood) private var mood

    func body(content: Content) -> some View {
        content.overlay(alignment: .top) {
            if mood.isOn {
                WinterDrift(place: place)
            }
        }
    }
}

extension View {
    /// В новогодние дни на верхнем крае карточки лежит снег
    func winterDrift(_ name: String) -> some View {
        modifier(WinterDriftModifier(place: .card(name)))
    }

    /// На кнопках в шапке сначала пусто: снежная шапка на них нарастает, пока идёт снег
    func winterCap() -> some View {
        modifier(WinterDriftModifier(place: .button))
    }
}

// MARK: - Снег на панели вкладок
/// Стоит поверх всех вкладок: внутри Главной панель закрыла бы его. Виден, пока открыта Главная
struct WinterBarSnow: View {
    let isHome: Bool

    @ObservedObject private var pile = WinterPile.shared

    /// Насколько стеклянная панель отступает от краёв экрана
    private static let glassMargin: CGFloat = 21

    private var isCapsule: Bool {
        if #available(iOS 26.0, *) { return true }
        return false
    }

    var body: some View {
        // Меньше 40 внизу только полоска жеста (на iPad панель вкладок бывает вверху), больше 130 там уже клавиатура
        if isHome && pile.barHeight > 40 && pile.barHeight < 130 {
            VStack(spacing: 0) {
                Spacer(minLength: 0)
                WinterDrift(place: .bar(isCapsule: isCapsule))
                    .padding(.horizontal, isCapsule ? Self.glassMargin : 0)
                    .padding(.bottom, max(0, pile.barHeight - WinterDrift.height))
            }
            .ignoresSafeArea()
            .allowsHitTesting(false)
        }
    }
}
