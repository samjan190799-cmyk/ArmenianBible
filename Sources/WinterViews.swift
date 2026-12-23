import SwiftUI

// MARK: - Зимнее убранство на экране
// Снег падает позади карточек и за аркой окна, поэтому ни один текст он не закрывает. Рисунки в WinterArt.swift,
// сроки и выключатель в WinterSeason.swift. Нажатия всё это пропускает, VoiceOver о нём не читает.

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

/// Сугроб на подоконнике
private struct WinterSill: View {
    let isClosed: Bool
    let zoom: CGFloat

    private static let height: CGFloat = 40

    var body: some View {
        Canvas { context, size in
            WinterArt.drawSill(
                size: size,
                floorY: size.height - (isClosed ? 4 : 2) * zoom,
                side: isClosed ? 2 * zoom : 0,
                height: (isClosed ? 17 : 20) * zoom,
                in: context
            )
        }
        .frame(height: Self.height)
    }
}

// MARK: - Ветви над окном
/// Стоят поверх рамы и чуть выше края карточки
struct WinterGarland: View {
    @Environment(\.winterMood) private var mood

    var body: some View {
        if mood.isOn {
            ZStack {
                WinterBranches()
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

// MARK: - Снег на карточке
/// Лежит на верхнем крае. Где именно и какой формы, решает название карточки: у одной и той же он всегда одинаковый
private struct WinterDrift: View {
    let name: String

    /// Сколько места нужно снегу над краем и под ним (у скруглённого угла край ниже)
    private static let above: CGFloat = 5
    private static let height: CGFloat = 26

    var body: some View {
        Canvas { context, size in
            let number = name.unicodeScalars.reduce(0) { $0 + Int($1.value) }
            let width = size.width
            let ends: (from: CGFloat, to: CGFloat)
            switch number % 3 {
            case 0: ends = (4, width * 0.46)
            case 1: ends = (width * 0.40, width - 4)
            default: ends = (4, width * 0.72)
            }
            var ctx = context
            ctx.translateBy(x: 0, y: Self.above)
            WinterArt.drawDrift(from: ends.from, to: ends.to, width: width, corner: HomeSectionCard.cornerRadius, depth: 6.5,
                                seed: CGFloat(number % 17) * 1.7 + 0.6, in: ctx)
        }
        .frame(height: Self.height)
        .offset(y: -Self.above)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

private struct WinterDriftModifier: ViewModifier {
    let name: String

    @Environment(\.winterMood) private var mood

    func body(content: Content) -> some View {
        content.overlay(alignment: .top) {
            if mood.isOn {
                WinterDrift(name: name)
            }
        }
    }
}

extension View {
    /// В новогодние дни на верхнем крае карточки лежит снег
    func winterDrift(_ name: String) -> some View {
        modifier(WinterDriftModifier(name: name))
    }
}
