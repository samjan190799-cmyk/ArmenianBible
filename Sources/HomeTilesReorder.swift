import SwiftUI
import UIKit

// MARK: - Перестановка плиток на Главной
// Плитку надо подержать пальцем около трети секунды и повести: она поднимается (крупнее, с тенью), идёт за пальцем,
// остальные расступаются, а у края экрана список сам прокручивается. Отпустили: плитка садится на ближайшее место.
// Порядок тот же, что у списка (HomeSectionOrder.storageKey): переставили в одном виде, в другом он такой же.
// Быстрое касание открывает раздел, быстрый свайп листает экран, как и раньше.

// MARK: - Числа плиток в одном месте
enum HomeTilesLayoutNumbers {
    /// Промежуток между плитками
    static let spacing: CGFloat = 12
    /// Сколько подержать палец на плитке, чтобы она поднялась
    static let holdDuration: Double = 0.35
    /// На сколько палец может уйти за это время: дальше это уже листание, а не «взять плитку»
    static let holdTolerance: CGFloat = 10
    /// На сколько ближе должно быть новое место, чтобы плитка на него перешла (чтобы порядок не дрожал на границе)
    static let switchMargin: CGFloat = 8
    /// Сколько после посадки плитка не открывает раздел: палец как раз поднимается с неё
    static let tapBlockAfterLanding: Double = 0.4
}

// MARK: - Геометрия плиток (чистые функции: раскладка и перетаскивание считают одинаково)
enum HomeTilesGeometry {
    struct Metrics: Equatable {
        var width: CGFloat
        var columns: Int
        var spacing: CGFloat
        /// Высота широкой плитки (её задаёт содержимое)
        var wideHeight: CGFloat

        /// Сторона квадратной плитки
        var side: CGFloat {
            let gaps = spacing * CGFloat(max(columns - 1, 0))
            return max(0, (width - gaps) / CGFloat(max(columns, 1)))
        }
    }

    struct Result {
        var frames: [CGRect]
        var height: CGFloat
    }

    /// Рамки плиток по порядку. Квадратные плитки идут рядами по `columns` штук, широкая закрывает неполный ряд и встаёт одна.
    static func layout(wide: [Bool], metrics m: Metrics) -> Result {
        var frames: [CGRect] = []
        var y: CGFloat = 0
        var column = 0
        var rowIsOpen = false
        let side = m.side

        for isWide in wide {
            if isWide {
                if rowIsOpen {
                    y += side + m.spacing
                    column = 0
                    rowIsOpen = false
                }
                frames.append(CGRect(x: 0, y: y, width: m.width, height: m.wideHeight))
                y += m.wideHeight + m.spacing
            } else {
                let x = CGFloat(column) * (side + m.spacing)
                frames.append(CGRect(x: x, y: y, width: side, height: side))
                rowIsOpen = true
                column += 1
                if column >= max(m.columns, 1) {
                    y += side + m.spacing
                    column = 0
                    rowIsOpen = false
                }
            }
        }

        var height = y
        if rowIsOpen {
            height += side
        } else if !wide.isEmpty {
            height -= m.spacing
        }
        return Result(frames: frames, height: max(0, height))
    }
}

// MARK: - Раскладка плиток
/// Ставит плитки по `HomeTilesGeometry`. Плитки остаются теми же видами, когда меняется порядок, поэтому они плавно переезжают.
private struct HomeTileIsWideKey: LayoutValueKey {
    static let defaultValue = false
}

struct HomeTilesFlowLayout: Layout {
    var columns: Int
    var spacing: CGFloat

    private static func usableWidth(_ proposed: CGFloat?) -> CGFloat {
        if let proposed, proposed.isFinite, proposed > 0 { return proposed }
        return 350
    }

    private func metrics(width: CGFloat, subviews: Subviews) -> HomeTilesGeometry.Metrics {
        var wideHeight: CGFloat = 0
        for subview in subviews where subview[HomeTileIsWideKey.self] {
            let height = subview.sizeThatFits(ProposedViewSize(width: width, height: nil)).height
            wideHeight = max(wideHeight, height)
        }
        return HomeTilesGeometry.Metrics(width: width, columns: columns, spacing: spacing, wideHeight: wideHeight)
    }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let width = Self.usableWidth(proposal.width)
        let result = HomeTilesGeometry.layout(
            wide: subviews.map { $0[HomeTileIsWideKey.self] },
            metrics: metrics(width: width, subviews: subviews)
        )
        return CGSize(width: width, height: result.height)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let result = HomeTilesGeometry.layout(
            wide: subviews.map { $0[HomeTileIsWideKey.self] },
            metrics: metrics(width: bounds.width, subviews: subviews)
        )
        for (index, subview) in subviews.enumerated() where index < result.frames.count {
            let frame = result.frames[index]
            subview.place(
                at: CGPoint(x: bounds.minX + frame.minX, y: bounds.minY + frame.minY),
                anchor: .topLeading,
                proposal: ProposedViewSize(width: frame.width, height: frame.height)
            )
        }
    }
}

// MARK: - Замок нажатий
/// Пока плитку несут (и мгновение после посадки), она не должна открывать раздел, когда палец отрывается от экрана
final class HomeTileTapGate {
    var isHolding = false
    private var blockedUntil = Date.distantPast

    func block(for seconds: TimeInterval) {
        blockedUntil = Date().addingTimeInterval(seconds)
    }

    var isBlocked: Bool {
        isHolding || Date() < blockedUntil
    }
}

private struct HomeTileTapGateKey: EnvironmentKey {
    static let defaultValue: HomeTileTapGate? = nil
}

extension EnvironmentValues {
    /// Есть только внутри сетки плиток
    var homeTileTapGate: HomeTileTapGate? {
        get { self[HomeTileTapGateKey.self] }
        set { self[HomeTileTapGateKey.self] = newValue }
    }
}

// MARK: - Одно касание плитки
/// Класс, а не поля вида: меняется на каждый сдвиг пальца, а перерисовывать из-за этого плитку не нужно
private final class HomeTileTouch {
    var isActive = false
    /// Это касание подняло плитку
    var isLifted = false
    /// Палец ушёл раньше времени: человек листает, а не берёт плитку
    var isAbandoned = false
    var fingerY: CGFloat = 0
    var translation: CGSize = .zero
    var timer: DispatchWorkItem?

    func reset() {
        timer?.cancel()
        timer = nil
        isActive = false
        isLifted = false
        isAbandoned = false
    }
}

// MARK: - Жест: подержать и вести
/// Подключён вместе с прокруткой экрана и с нажатием на плитку, а не вместо них: быстрый тап открывает раздел,
/// быстрый свайп листает. Плитка поднимается, только если палец продержался на месте.
private struct HomeTileHoldModifier: ViewModifier {
    /// Сколько подержать палец, чтобы плитка поднялась (на ручке из трёх точек меньше, чем на всей плитке)
    var holdDuration: Double = HomeTilesLayoutNumbers.holdDuration
    /// Подъём: положение пальца на экране и сдвиг от места касания. true: плитка поднята
    let onLift: (CGFloat, CGSize) -> Bool
    /// Палец двинулся: положение на экране по вертикали и сдвиг от места касания
    let onDrag: (CGFloat, CGSize) -> Void
    let onDrop: () -> Void

    /// Сбрасывается сам, когда жест кончился или его отменили: по этому ловим и отмену
    @GestureState private var isTouching = false
    @State private var touch = HomeTileTouch()

    private var grab: some Gesture {
        DragGesture(minimumDistance: 0, coordinateSpace: .global)
            .updating($isTouching) { _, state, _ in
                state = true
            }
            .onChanged { value in
                touchChanged(value)
            }
            .onEnded { _ in
                touchEnded()
            }
    }

    func body(content: Content) -> some View {
        content
            .simultaneousGesture(grab)
            .onChange(of: isTouching) { touching in
                if !touching { touchEnded() }
            }
    }

    private func touchChanged(_ value: DragGesture.Value) {
        touch.fingerY = value.location.y
        touch.translation = value.translation

        if touch.isLifted {
            onDrag(value.location.y, value.translation)
            return
        }
        if touch.isAbandoned { return }

        if !touch.isActive {
            // Палец лёг на плитку: если он продержится на месте, плитка поднимется
            touch.isActive = true
            let item = DispatchWorkItem {
                liftNow()
            }
            touch.timer = item
            DispatchQueue.main.asyncAfter(deadline: .now() + holdDuration, execute: item)
            return
        }

        // Палец ушёл раньше времени: это листание, плитку не берём
        let drift = hypot(value.translation.width, value.translation.height)
        if drift > HomeTilesLayoutNumbers.holdTolerance {
            touch.timer?.cancel()
            touch.timer = nil
            touch.isAbandoned = true
        }
    }

    private func liftNow() {
        guard touch.isActive, !touch.isLifted, !touch.isAbandoned else { return }
        touch.timer = nil
        if onLift(touch.fingerY, touch.translation) {
            touch.isLifted = true
        } else {
            touch.isAbandoned = true
        }
    }

    private func touchEnded() {
        let wasLifted = touch.isLifted
        touch.reset()
        if wasLifted { onDrop() }
    }
}

// MARK: - Прокрутка у края экрана
/// Невидимый помощник внутри прокрутки: от него движок находит саму прокрутку
private struct HomeTilesScrollProbe: UIViewRepresentable {
    let engine: HomeTilesDragEngine

    func makeUIView(context: Context) -> HomeScrollProbeView {
        let view = HomeScrollProbeView()
        view.isUserInteractionEnabled = false
        view.backgroundColor = .clear
        engine.probe = view
        return view
    }

    func updateUIView(_ uiView: HomeScrollProbeView, context: Context) {
        engine.probe = uiView
    }
}

// MARK: - Ход перетаскивания
/// Хранит всё, что нужно, пока плитку несут. Сетка его не наблюдает (иначе все плитки перерисовывались бы
/// на каждый кадр): наблюдает только поднятая плитка, которая читает `origin`, `isRaised` и `isLanding`.
final class HomeTilesDragEngine: ObservableObject {
    /// Левый верхний угол поднятой плитки в сетке (меняется на каждый кадр)
    @Published private(set) var origin: CGPoint = .zero
    /// Плитка поднята: крупнее и с тенью
    @Published private(set) var isRaised = false
    /// Плитка садится на своё место
    @Published private(set) var isLanding = false

    /// Кого несут сейчас (nil: никого)
    private(set) var section: HomeSection?
    /// Размер поднятой плитки
    private(set) var size: CGSize = .zero

    /// Порядок изменился: сохранить
    var onReorder: (([String]) -> Void)?
    /// Плитка села: показать настоящую
    var onLanded: (() -> Void)?
    /// Невидимый помощник внутри прокрутки: от него ищется сама прокрутка
    weak var probe: HomeScrollProbeView?

    private var order: [String] = []
    private var metrics = HomeTilesGeometry.Metrics(width: 0, columns: 2, spacing: HomeTilesLayoutNumbers.spacing, wideHeight: 0)
    private var startOrigin: CGPoint = .zero
    /// Сдвиг пальца в момент подъёма: плитка идёт за пальцем от этого места, а не прыгает
    private var anchor: CGSize = .zero
    private var translation: CGSize = .zero
    private var fingerY: CGFloat = 0
    private var hasMoved = false
    /// Номер перетаскивания: отложенное завершение прошлого не должно закончить следующее
    private var generation = 0

    private weak var scrollView: UIScrollView?
    private var scrollStart: CGFloat = 0
    private let scroller = HomeAutoScroller()

    private func isWide(_ id: String) -> Bool {
        HomeSection(rawValue: id)?.isWideTile ?? false
    }

    private func geometry(for order: [String]) -> HomeTilesGeometry.Result {
        HomeTilesGeometry.layout(wide: order.map { isWide($0) }, metrics: metrics)
    }

    /// Подъём. false: поднять не вышло (нет размеров или уже что-то несут)
    func begin(
        section: HomeSection,
        order: [String],
        metrics: HomeTilesGeometry.Metrics,
        fingerY: CGFloat,
        translation: CGSize
    ) -> Bool {
        guard self.section == nil else { return false }
        guard let index = order.firstIndex(of: section.rawValue), metrics.width > 0 else { return false }
        if order.contains(where: { isWide($0) }) && metrics.wideHeight <= 0 { return false }

        generation += 1
        self.section = section
        self.order = order
        self.metrics = metrics
        let slot = geometry(for: order).frames[index]
        size = slot.size
        startOrigin = slot.origin
        anchor = translation
        self.translation = translation
        self.fingerY = fingerY
        hasMoved = false
        origin = slot.origin
        isLanding = false
        isRaised = false

        if let found = probe?.enclosingScrollView {
            scrollView = found
            scrollStart = found.contentOffset.y
            scroller.start(found) { [weak self] in
                self?.refresh()
            }
        } else {
            scrollView = nil
            scrollStart = 0
        }

        Haptics.impact(.medium)
        return true
    }

    /// Плитка появилась над сеткой: поднять (увеличение и тень)
    func raise() {
        guard section != nil, !isLanding else { return }
        isRaised = true
    }

    /// Палец двинулся. `translation`: сдвиг от места касания; `fingerY`: положение пальца на экране
    func drag(section: HomeSection, fingerY: CGFloat, translation: CGSize) {
        guard self.section == section, !isLanding else { return }
        self.fingerY = fingerY
        self.translation = translation
        if hypot(translation.width - anchor.width, translation.height - anchor.height) > 6 { hasMoved = true }
        refresh()
    }

    /// Палец поднят: плитка садится на своё место
    func drop(section: HomeSection) {
        guard self.section == section, !isLanding else { return }
        scroller.stop()
        isLanding = true
        isRaised = false
        if let index = order.firstIndex(of: section.rawValue) {
            origin = geometry(for: order).frames[index].origin
        }
        Haptics.impact(.light)
        let token = generation
        let delay = PaperMotion.reduceMotion ? 0.02 : HomeSectionLayout.landingDelay
        DispatchQueue.main.asyncAfter(deadline: .now() + delay) { [weak self] in
            guard let self = self, self.generation == token else { return }
            self.finish()
        }
    }

    /// Сразу, без посадки: экран ушёл в фон или закрылся
    func cancel() {
        guard section != nil else { return }
        finish()
    }

    private func finish() {
        guard section != nil else { return }
        scroller.stop()
        let landed = onLanded
        section = nil
        isLanding = false
        isRaised = false
        onReorder = nil
        onLanded = nil
        scrollView = nil
        landed?()
    }

    /// Пересчёт: где плитка (с учётом прокрутки), не пора ли соседям уступить место, не пора ли катить список
    private func refresh() {
        guard let section = section, !isLanding else { return }
        let movedX = translation.width - anchor.width
        let movedY = translation.height - anchor.height
        let scrolled = (scrollView?.contentOffset.y ?? scrollStart) - scrollStart
        let totalHeight = geometry(for: order).height

        let maxX = max(0, metrics.width - size.width)
        let maxY = max(0, totalHeight - size.height)
        let newOrigin = CGPoint(
            x: min(max(startOrigin.x + movedX, 0), maxX),
            y: min(max(startOrigin.y + movedY + scrolled, 0), maxY)
        )
        if newOrigin != origin {
            origin = newOrigin
        }

        let center = CGPoint(x: newOrigin.x + size.width / 2, y: newOrigin.y + size.height / 2)
        let updated = bestOrder(for: section.rawValue, center: center)
        if updated != order {
            order = updated
            Haptics.selection()
            onReorder?(updated)
        }
        updateAutoScroll()
    }

    /// Порядок, при котором место плитки ближе всего к её центру. Новое место берётся, только если оно заметно ближе нынешнего
    private func bestOrder(for id: String, center: CGPoint) -> [String] {
        guard let current = order.firstIndex(of: id) else { return order }
        var rest = order
        rest.remove(at: current)

        var bestIndex = current
        var bestDistance = CGFloat.greatestFiniteMagnitude
        var currentDistance = CGFloat.greatestFiniteMagnitude
        for slot in 0...rest.count {
            var candidate = rest
            candidate.insert(id, at: slot)
            let frame = geometry(for: candidate).frames[slot]
            let distance = hypot(frame.midX - center.x, frame.midY - center.y)
            if slot == current { currentDistance = distance }
            if distance < bestDistance {
                bestDistance = distance
                bestIndex = slot
            }
        }

        guard bestIndex != current, currentDistance - bestDistance > HomeTilesLayoutNumbers.switchMargin else { return order }
        var result = rest
        result.insert(id, at: bestIndex)
        return result
    }

    private func updateAutoScroll() {
        guard hasMoved, let scrollView = scrollView else {
            scroller.velocity = 0
            return
        }
        let visible = scrollView.convert(scrollView.bounds, to: nil)
        let insets = scrollView.safeAreaInsets
        let zone = HomeSectionLayout.edgeZone
        let upperLine = visible.minY + insets.top + zone
        let lowerLine = visible.maxY - insets.bottom - zone
        var speed: CGFloat = 0
        if fingerY < upperLine {
            speed = -HomeSectionLayout.maxScrollSpeed * ramp((upperLine - fingerY) / zone)
        } else if fingerY > lowerLine {
            speed = HomeSectionLayout.maxScrollSpeed * ramp((fingerY - lowerLine) / zone)
        }
        scroller.velocity = speed
    }

    /// Чем глубже палец в полосе у края, тем быстрее прокрутка; у входа в полосу она медленная
    private func ramp(_ depth: CGFloat) -> CGFloat {
        0.15 + 0.85 * min(max(depth, 0), 1)
    }
}

// MARK: - Поднятая плитка
/// Полноразмерная копия плитки над сеткой: идёт за пальцем, на настоящем месте в это время пусто.
private struct HomeTileGhost<Content: View>: View {
    @ObservedObject var engine: HomeTilesDragEngine
    let content: Content

    var body: some View {
        content
            .frame(width: engine.size.width, height: engine.size.height)
            .scaleEffect(engine.isRaised ? HomeSectionLayout.liftScale : 1)
            .shadow(
                color: Color.black.opacity(engine.isRaised ? 0.28 : 0),
                radius: engine.isRaised ? 18 : 0,
                x: 0,
                y: engine.isRaised ? 12 : 0
            )
            .animation(PaperMotion.animation(HomeSectionLayout.liftAnimation), value: engine.isRaised)
            .offset(x: engine.origin.x, y: engine.origin.y)
            // За пальцем идёт без задержки; плавно движется только при посадке
            .animation(engine.isLanding ? PaperMotion.animation(HomeSectionLayout.landAnimation) : nil, value: engine.origin)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
            .onAppear {
                engine.raise()
            }
    }
}

// MARK: - Размеры, которые плитки сообщают сетке
private struct HomeTilesWidthKey: PreferenceKey {
    static let defaultValue: CGFloat = 0

    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) {
        value = max(value, nextValue())
    }
}

private struct HomeTilesWideHeightKey: PreferenceKey {
    static let defaultValue: CGFloat = 0

    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) {
        value = max(value, nextValue())
    }
}

// MARK: - Сетка плиток
/// Разделы в том же порядке, что и в списке, по две плитки в ряд (на iPad по три). Широкая плитка занимает ряд целиком.
/// Плитку можно подержать и перетащить на другое место.
struct HomeTilesGrid<Card: View>: View {
    let language: AppLanguage
    /// Пока несут плитку, листание главного экрана выключено (его выключает сам экран: `.scrollDisabled`)
    @Binding private var isReordering: Bool
    private let card: (HomeSection) -> Card

    init(language: AppLanguage, isReordering: Binding<Bool>, @ViewBuilder card: @escaping (HomeSection) -> Card) {
        self.language = language
        self._isReordering = isReordering
        self.card = card
    }

    @AppStorage(HomeSectionOrder.storageKey) private var savedOrderRaw: String = ""
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    @Environment(\.scenePhase) private var scenePhase
    /// Ход перетаскивания. Сетка его не наблюдает, поэтому плитки не перерисовываются на каждый кадр
    @State private var engine = HomeTilesDragEngine()
    @State private var gate = HomeTileTapGate()
    /// Какую плитку несут (её настоящее место пусто, сама она идёт над сеткой)
    @State private var lifted: HomeSection? = nil
    @State private var gridWidth: CGFloat = 0
    @State private var wideHeight: CGFloat = 0

    private var columns: Int { horizontalSizeClass == .regular ? 3 : 2 }

    /// Разделы в порядке пользователя: сохранённый порядок слит с порядком по умолчанию
    private var orderedSections: [HomeSection] {
        HomeSectionOrder.merge(saved: HomeSectionOrder.decode(savedOrderRaw), defaults: HomeSection.defaultOrder)
            .compactMap { HomeSection(rawValue: $0) }
    }

    var body: some View {
        let sections = orderedSections
        HomeTilesFlowLayout(columns: columns, spacing: HomeTilesLayoutNumbers.spacing) {
            ForEach(Array(sections.enumerated()), id: \.element) { position, section in
                tile(section, position: position, total: sections.count)
            }
        }
        // Остальные плитки расступаются плавно: анимация привязана к самому порядку
        .animation(PaperMotion.animation(HomeSectionLayout.reorderAnimation), value: savedOrderRaw)
        .background(
            GeometryReader { proxy in
                Color.clear.preference(key: HomeTilesWidthKey.self, value: proxy.size.width)
            }
        )
        .overlay(alignment: .topLeading) {
            ghost
        }
        .background(HomeTilesScrollProbe(engine: engine))
        .onPreferenceChange(HomeTilesWidthKey.self) { value in
            gridWidth = value
        }
        .onPreferenceChange(HomeTilesWideHeightKey.self) { value in
            wideHeight = value
        }
        .onChange(of: scenePhase) { phase in
            if phase != .active { engine.cancel() }
        }
        .onDisappear {
            engine.cancel()
        }
        .padding(.horizontal, 20)
        .environment(\.homeTileMode, true)
        .environment(\.homeTileTapGate, gate)
    }

    // MARK: Одна плитка
    @ViewBuilder
    private func tile(_ section: HomeSection, position: Int, total: Int) -> some View {
        let isLifted = lifted == section
        card(section)
            // VoiceOver: перестановка без жестов перетаскивания
            .accessibilityAction(named: Text(language.pick(hy: "Տեղափոխել վերև", ru: "Переместить выше", en: "Move up"))) {
                moveWithoutDragging(section, by: -1)
            }
            .accessibilityAction(named: Text(language.pick(hy: "Տեղափոխել ներքև", ru: "Переместить ниже", en: "Move down"))) {
                moveWithoutDragging(section, by: 1)
            }
            .opacity(isLifted ? 0 : 1)
            .background(
                GeometryReader { proxy in
                    Color.clear.preference(
                        key: HomeTilesWideHeightKey.self,
                        value: section.isWideTile ? proxy.size.height : 0
                    )
                }
            )
            .overlay(alignment: .topTrailing) {
                // Ручка: три точки рисует сама плитка, здесь только область нажатия над ними (как у карточек списка)
                Color.clear
                    .frame(width: HomeSectionLayout.handleSide, height: HomeSectionLayout.handleSide)
                    .contentShape(Rectangle())
                    .modifier(holdModifier(for: section, holdDuration: HomeSectionLayout.holdDuration))
                    .offset(x: -2, y: -3)
                    .accessibilityHidden(true)
            }
            // Ещё можно подержать палец на самой плитке
            .modifier(holdModifier(for: section, holdDuration: HomeTilesLayoutNumbers.holdDuration))
            .layoutValue(key: HomeTileIsWideKey.self, value: section.isWideTile)
    }

    private func holdModifier(for section: HomeSection, holdDuration: Double) -> HomeTileHoldModifier {
        HomeTileHoldModifier(
            holdDuration: holdDuration,
            onLift: { fingerY, translation in
                lift(section, fingerY: fingerY, translation: translation)
            },
            onDrag: { fingerY, translation in
                engine.drag(section: section, fingerY: fingerY, translation: translation)
            },
            onDrop: { engine.drop(section: section) }
        )
    }

    // MARK: Поднятая плитка
    @ViewBuilder
    private var ghost: some View {
        if let section = lifted {
            HomeTileGhost(engine: engine, content: card(section))
        }
    }

    // MARK: Подъём и перестановка
    /// true: плитка поднята
    private func lift(_ section: HomeSection, fingerY: CGFloat, translation: CGSize) -> Bool {
        // Пока несут одну плитку (или она садится), другую не поднять
        guard engine.section == nil else { return false }
        let metrics = HomeTilesGeometry.Metrics(
            width: gridWidth,
            columns: columns,
            spacing: HomeTilesLayoutNumbers.spacing,
            wideHeight: wideHeight
        )
        let order = orderedSections.map { $0.rawValue }
        guard engine.begin(
            section: section,
            order: order,
            metrics: metrics,
            fingerY: fingerY,
            translation: translation
        ) else { return false }
        engine.onReorder = { updated in
            savedOrderRaw = HomeSectionOrder.encode(updated)
        }
        engine.onLanded = {
            lifted = nil
            isReordering = false
            gate.isHolding = false
            gate.block(for: HomeTilesLayoutNumbers.tapBlockAfterLanding)
        }
        gate.isHolding = true
        lifted = section
        isReordering = true
        return true
    }

    /// Сдвиг на одну позицию без перетаскивания (для VoiceOver)
    private func moveWithoutDragging(_ section: HomeSection, by delta: Int) {
        guard engine.section == nil else { return }
        let current = orderedSections.map { $0.rawValue }
        let updated = HomeSectionOrder.shift(current, id: section.rawValue, by: delta)
        guard updated != current else { return }
        savedOrderRaw = HomeSectionOrder.encode(updated)
        Haptics.impact(.light)
        let newPosition = (updated.firstIndex(of: section.rawValue) ?? 0) + 1
        let message = language.pick(
            hy: "Բաժինը տեղափոխվեց. դիրք \(newPosition)՝ \(updated.count)-ից",
            ru: "Раздел перемещён: позиция \(newPosition) из \(updated.count)",
            en: "Section moved: position \(newPosition) of \(updated.count)"
        )
        UIAccessibility.post(notification: .announcement, argument: message)
    }
}
