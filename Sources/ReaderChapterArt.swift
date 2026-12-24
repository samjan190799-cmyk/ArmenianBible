import SwiftUI

// MARK: - Краски главы
/// Цвета и птицы заставки по месту книги в Библии. Взяты у трёх миниатюр «Рукописи»
enum ReaderChapterStyle: Equatable {
    /// Новый Завет: синее поле, павлины у креста
    case newTestament
    /// Иов, Псалтирь, Притчи, Екклесиаст, Песнь Песней: багряное поле, гранаты
    case wisdom
    /// Остальной Ветхий Завет: зелёное поле, павлины
    case oldTestament

    init(bookId: Int) {
        if bookId >= 40 {
            self = .newTestament
        } else if (18...22).contains(bookId) {
            self = .wisdom
        } else {
            self = .oldTestament
        }
    }

    var look: ManuscriptLook {
        switch self {
        case .newTestament: return ManuscriptLook(style: .roslin, surface: .parchment)
        case .wisdom: return ManuscriptLook(style: .cilicia, surface: .parchment)
        case .oldTestament: return ManuscriptLook(style: .narek, surface: .parchment)
        }
    }

    /// Листья светлее, чем в «Рукописи»: здесь они лежат на тёмном поле, а не на пергаменте
    var palette: ManuscriptPalette {
        switch self {
        case .newTestament: return look.palette.with(leaf: 0x4C8060)
        case .wisdom: return look.palette.with(leaf: 0x4A7F6C)
        case .oldTestament: return look.palette.with(leaf: 0x7C9E4E)
        }
    }

    /// Птицы стоят прямо на странице: в тёмной теме синие и зелёные перья нужны светлее, иначе их не видно
    func birdPalette(dark: Bool) -> ManuscriptPalette {
        guard dark else { return palette }
        switch self {
        case .newTestament: return palette.with(field: 0x4570BE)
        case .wisdom: return palette
        case .oldTestament: return palette.with(field: 0x4B8A70)
        }
    }

    /// Цветные листья и ягоды лозы. `onDark` — на поле заставки и на тёмной странице
    func vineAccent(onDark: Bool) -> UInt32 {
        guard onDark else { return palette.fieldAccent }
        switch self {
        case .newTestament: return 0xC24A3A
        case .wisdom: return 0x6D8CC7
        case .oldTestament: return 0xB5503F
        }
    }

    /// Ягоды всегда красные, даже там, где цветные листья синие
    func berry(onDark: Bool) -> UInt32 {
        guard self == .wisdom else { return vineAccent(onDark: onDark) }
        return onDark ? 0xC24A3A : 0xA8291F
    }
}

private extension ManuscriptPalette {
    /// Те же краски, но с другим полем или листом
    func with(field newField: UInt32? = nil, leaf newLeaf: UInt32? = nil) -> ManuscriptPalette {
        ManuscriptPalette(
            parchment: parchment, parchmentEdge: parchmentEdge, ink: ink, rubric: rubric,
            field: newField ?? field, fieldAccent: fieldAccent, leaf: newLeaf ?? leaf,
            goldDark: goldDark, gold: gold, goldLight: goldLight, goldHighlight: goldHighlight, pearl: pearl
        )
    }
}

// MARK: - Рисунки главы
/// Большая арка открывает книгу, малая стоит над остальными главами, буквица начинает первый стих.
/// Листья, павлины, крест и золото те же, что в «Рукописи».
enum ReaderChapterArt {
    /// Большая арка. Сам рисунок шириной 392; по 8 точек с боков оставлено, чтобы не срезались навершия на углах
    static let openingSize = CGSize(width: 408, height: 167)
    /// На какой высоте рисунка стоит номер главы
    static let openingNumberY: CGFloat = 134

    /// Малая арка с лозой по бокам
    static let compactSize = CGSize(width: 392, height: 86)
    static let compactNumberY: CGFloat = 47

    private static let artWidth: CGFloat = 392
    private static let centerX: CGFloat = 196

    // MARK: Большая арка

    private static let plate = CGRect(x: 0.8, y: 46, width: 390.4, height: 118)

    static func drawOpening(style: ReaderChapterStyle, dark: Bool, size: CGSize, in context: GraphicsContext) {
        let palette = style.palette
        let gold = ManuscriptGold(palette: palette, sheen: CGPoint(x: 0.2, y: -0.1), span: CGSize(width: 411.6, height: 246))
        let scale = size.width / openingSize.width
        var ctx = context
        ctx.scaleBy(x: scale, y: scale)
        ctx.translateBy(x: (openingSize.width - artWidth) / 2, y: 0)

        // Золотая плита с проёмом, на ней цветное поле с тонкой золотой линией по краю
        let slab = panel(plate, around: openingArch(grow: 0))
        ctx.fill(slab, with: gold.shading)
        ctx.stroke(slab, with: .color(ManuscriptRenderer.c(palette.goldDark, 0.8)), lineWidth: 0.6)
        let field = plate.insetBy(dx: 5.5, dy: 5.5)
        let fieldShape = panel(field, around: openingArch(grow: 5.5))
        ctx.fill(fieldShape, with: .color(ManuscriptRenderer.c(palette.field)))
        let border = panel(field.insetBy(dx: 2.5, dy: 2.5), around: openingArch(grow: 8.2))
        ctx.stroke(border, with: gold.shading, lineWidth: 0.6)

        // Жемчуг по раме и вокруг проёма
        let rim = plate.insetBy(dx: 2.7, dy: 2.7)
        let frame = [CGPoint(x: rim.minX, y: rim.maxY), CGPoint(x: rim.minX, y: rim.minY),
                     CGPoint(x: rim.maxX, y: rim.minY), CGPoint(x: rim.maxX, y: rim.maxY)]
        drawPearls(along: frame, spacing: 5.5, radius: 0.8, palette: palette, in: ctx)
        drawPearls(along: openingArch(grow: 2.7), spacing: 5.5, radius: 0.8, palette: palette, in: ctx)

        // Лоза: левая половина и её отражение
        var vines = ctx
        vines.clip(to: fieldShape)
        drawOpeningVine(field: field, style: style, gold: gold, in: vines)
        drawOpeningVine(field: field, style: style, gold: gold, in: mirrored(vines))
        drawRosette(at: CGPoint(x: centerX, y: field.minY + 17), radius: 7.5, disc: palette.fieldAccent, gold: gold, in: vines)

        drawCrown(style: style, dark: dark, gold: gold, in: ctx)
    }

    /// Трёхлопастная арка снизу слева направо: плечо, свод, плечо. `grow` отодвигает контур наружу:
    /// из одной арки получаются проём, жемчуг, край поля и тонкая линия на поле
    private static func openingArch(grow: CGFloat) -> [CGPoint] {
        let base = plate.maxY
        let halfWidth: CGFloat = 54
        let lobe: CGFloat = 16
        let shoulderY = base - 17
        let vaultRadius = halfWidth - lobe
        let left = CGPoint(x: centerX - vaultRadius, y: shoulderY)
        let right = CGPoint(x: centerX + vaultRadius, y: shoulderY)
        let vault = CGPoint(x: centerX, y: shoulderY - lobe)

        // Отодвинутые дуги заходят друг за друга: лишнее, что попало внутрь соседней дуги, выбрасываем
        func isOutside(_ point: CGPoint, _ center: CGPoint, _ radius: CGFloat) -> Bool {
            hypot(point.x - center.x, point.y - center.y) >= radius - 0.01
        }
        let leftArc = arc(center: left, radius: lobe + grow, from: .pi, to: .pi * 1.5, steps: 24)
            .filter { isOutside($0, vault, vaultRadius + grow) }
        let vaultArc = arc(center: vault, radius: vaultRadius + grow, from: .pi, to: .pi * 2, steps: 72)
            .filter { isOutside($0, left, lobe + grow) && isOutside($0, right, lobe + grow) }
        let rightArc = arc(center: right, radius: lobe + grow, from: .pi * 1.5, to: .pi * 2, steps: 24)
            .filter { isOutside($0, vault, vaultRadius + grow) }

        var points = [CGPoint(x: centerX - halfWidth - grow, y: base)]
        points.append(contentsOf: leftArc)
        points.append(contentsOf: vaultArc)
        points.append(contentsOf: rightArc)
        points.append(CGPoint(x: centerX + halfWidth + grow, y: base))
        return points
    }

    /// Прямоугольник с вырезом под арку в нижнем крае
    private static func panel(_ rect: CGRect, around arch: [CGPoint]) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: rect.minX, y: rect.maxY))
        path.addLine(to: CGPoint(x: rect.minX, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY))
        for point in arch.reversed() {
            path.addLine(to: CGPoint(x: point.x, y: min(point.y, rect.maxY)))
        }
        path.closeSubpath()
        return path
    }

    /// Стебель от подножия арки, большой виток, ветвь над аркой с малым витком и листья в углах поля
    private static func drawOpeningVine(field: CGRect, style: ReaderChapterStyle, gold: ManuscriptGold, in ctx: GraphicsContext) {
        let palette = style.palette
        let leaf = palette.leaf
        let accent = style.vineAccent(onDark: true)
        let top = field.minY
        let bottom = field.maxY
        let mid = field.midY

        let stem = curve(from: CGPoint(x: 128, y: bottom), CGPoint(x: 120, y: bottom - 16),
                         CGPoint(x: 108, y: mid + 30), to: CGPoint(x: 103, y: mid + 4))
        drawStem(stem, width: 1.5, gold: gold, in: ctx)
        drawLeaf(120, bottom - 12, angle: -2.55, length: 15, width: 5, color: leaf, gold: gold, in: ctx)
        drawLeaf(113, bottom - 26, angle: -0.5, length: 12, width: 4, color: accent, gold: gold, in: ctx)
        let large = Scroll(center: CGPoint(x: 60, y: mid + 1), radius: 43, start: 0.06, direction: -1, turns: 1.62, inner: 0.30,
                           rosette: 11.5, leafCount: 6, leafLength: 17, lineWidth: 1.6)
        drawScroll(large, leaves: [leaf, accent, leaf], disc: palette.fieldAccent, gold: gold, in: ctx)

        // Ветвь входит в малый виток по касательной
        let branch = curve(from: CGPoint(x: 103, y: mid + 4), CGPoint(x: 103, y: mid - 22),
                           CGPoint(x: 118, y: top + 19), to: CGPoint(x: 140.7, y: top + 9.6))
        drawStem(branch, width: 1.5, gold: gold, in: ctx)
        drawLeaf(106, mid - 22, angle: -2.6, length: 14, width: 4.6, color: leaf, gold: gold, in: ctx)
        drawLeaf(114, mid - 34, angle: 0.35, length: 13, width: 4.2, color: accent, gold: gold, in: ctx)
        let small = Scroll(center: CGPoint(x: 146, y: top + 22), radius: 13.5, start: -1.97, direction: 1, turns: 1.2, inner: 0.36,
                           rosette: 5.2, leafCount: 3, leafLength: 8.5, lineWidth: 1.2)
        drawScroll(small, leaves: [leaf], disc: palette.fieldAccent, gold: gold, in: ctx)

        drawLeaf(field.minX + 6, top + 6, angle: 0.78, length: 15, width: 4.6, color: leaf, gold: gold, in: ctx)
        drawLeaf(field.minX + 6, bottom - 6, angle: -0.78, length: 15, width: 4.6, color: leaf, gold: gold, in: ctx)

        // Перемычка от малого витка к розетке над аркой
        let link = curve(from: CGPoint(x: 156.6, y: top + 17.6), CGPoint(x: 166, y: top + 6),
                         CGPoint(x: 182, y: top + 9), to: CGPoint(x: centerX, y: top + 14))
        drawStem(link, width: 1.2, gold: gold, in: ctx)
        drawLeaf(170, top + 10.6, angle: 1.25, length: 11, width: 3.6, color: leaf, gold: gold, in: ctx)
    }

    /// Навершия на углах, купол с цветущим крестом, по сторонам павлины или гранаты
    private static func drawCrown(style: ReaderChapterStyle, dark: Bool, gold: ManuscriptGold, in ctx: GraphicsContext) {
        let palette = style.palette
        let ground = plate.minY
        let rubric = ManuscriptRenderer.c(palette.rubric)

        for x in [plate.minX + 1, plate.maxX - 1] {
            for turn in [0, -0.55, 0.55] as [CGFloat] {
                let petal = ManuscriptRenderer.leafPath(at: CGPoint(x: x, y: ground), angle: turn - .pi / 2, length: 13, width: 3.6)
                ManuscriptRenderer.fillGold(petal, gold: gold, in: ctx)
            }
            ctx.fill(Path(ellipseIn: ManuscriptRenderer.circle(CGPoint(x: x, y: ground - 1), 1.5)), with: .color(rubric))
        }

        var dome = Path()
        dome.addArc(center: CGPoint(x: centerX, y: ground), radius: 9, startAngle: .degrees(180), endAngle: .degrees(360), clockwise: false)
        dome.closeSubpath()
        ManuscriptRenderer.fillGold(dome, gold: gold, in: ctx)
        let heart = CGPoint(x: centerX, y: ground - 24)
        let cross = ManuscriptRenderer.blossomCross(center: heart, size: 31)
        ctx.stroke(cross, with: .color(ManuscriptRenderer.c(palette.goldDark, 0.55)), lineWidth: 1)
        ctx.fill(cross, with: gold.shading)
        ctx.fill(Path(ellipseIn: ManuscriptRenderer.circle(heart, 1.7)), with: .color(rubric))

        for side in [-1, 1] as [CGFloat] {
            if style.look.hasBirds {
                let feathers = style.birdPalette(dark: dark)
                // У птицы свой блик: по общему золоту хвост попал бы в тёмный край и вышел бурым
                let plumage = ManuscriptGold(palette: feathers, sheen: CGPoint(x: 0.32, y: 0),
                                             origin: CGPoint(x: -34, y: -22), span: CGSize(width: 46, height: 30))
                var bird = ctx
                bird.translateBy(x: centerX + side * 46, y: ground)
                bird.scaleBy(x: 1.12, y: 1.12)
                ManuscriptRenderer.drawPeacock(foot: .zero, facingRight: side < 0, palette: feathers, gold: plumage, in: bird)
            } else {
                let x = centerX + side * 44
                drawLeaf(x, ground, angle: -.pi / 2 - side, length: 14, width: 4, color: palette.leaf, gold: gold, in: ctx)
                let fruit = PomegranateTreeLayout.Fruit(x: x, y: ground - 15, r: 10.5, stemX: x, stemY: ground - 25, isOpen: true)
                PomegranateRenderer.drawFruit(fruit, palette: .light, lineWidth: 0.6, withStem: false, in: ctx)
            }
        }
    }

    // MARK: Малая арка

    static func drawCompact(style: ReaderChapterStyle, dark: Bool, size: CGSize, in context: GraphicsContext) {
        let palette = style.palette
        let gold = ManuscriptGold(palette: palette, sheen: .zero, span: CGSize(width: artWidth, height: 218.4))
        let scale = size.width / compactSize.width
        var ctx = context
        ctx.scaleBy(x: scale, y: scale)
        // Кайма толще контура: опускаем рисунок на точку, чтобы верх арки не срезался
        ctx.translateBy(x: 0, y: 1)

        drawCompactVine(style: style, dark: dark, gold: gold, in: ctx)
        drawCompactVine(style: style, dark: dark, gold: gold, in: mirrored(ctx))

        let niche = polygon(nichePoints(base: 82, halfWidth: 27, height: 53))
        ctx.fill(niche, with: .color(ManuscriptRenderer.c(palette.field)))
        ctx.stroke(niche, with: .color(ManuscriptRenderer.c(palette.goldDark, 0.6)), lineWidth: 5.6)
        ctx.stroke(niche, with: gold.shading, lineWidth: 4.2)
        ctx.stroke(polygon(nichePoints(base: 76.8, halfWidth: 21.8, height: 47.8)), with: gold.shading, lineWidth: 0.7)
        drawPearls(along: nichePoints(base: 82, halfWidth: 27, height: 53), spacing: 5.6, radius: 0.75, palette: palette, in: ctx)
    }

    /// Полукруглая ниша: стенки высотой `height`, над ними свод
    private static func nichePoints(base: CGFloat, halfWidth: CGFloat, height: CGFloat) -> [CGPoint] {
        var points = [CGPoint(x: centerX - halfWidth, y: base)]
        points.append(contentsOf: arc(center: CGPoint(x: centerX, y: base - height), radius: halfWidth, from: .pi, to: .pi * 2, steps: 60))
        points.append(CGPoint(x: centerX + halfWidth, y: base))
        return points
    }

    /// Лоза слева от ниши: волна с листьями и ягодами, на конце виток
    private static func drawCompactVine(style: ReaderChapterStyle, dark: Bool, gold: ManuscriptGold, in ctx: GraphicsContext) {
        let leaf = style.palette.leaf
        let accent = style.vineAccent(onDark: dark)
        let berry = style.berry(onDark: dark)
        let axis: CGFloat = 50.4

        let wave = (0...60).map { step -> CGPoint in
            let part = CGFloat(step) / 60
            let turn: CGFloat = part * 3 * .pi
            return CGPoint(x: 166 - 144 * part, y: axis + 5.5 * sin(turn))
        }
        var stem = Path()
        stem.addLines(wave)
        drawStem(stem, width: 1.4, gold: gold, in: ctx)

        for (index, step) in [6, 14, 22, 31, 39, 48].enumerated() {
            let base = wave[step]
            let side: CGFloat = index % 2 == 0 ? 1 : -1
            drawLeaf(base.x, base.y, angle: .pi - side * 0.75, length: 13, width: 4.1,
                     color: index % 3 == 2 ? accent : leaf, gold: gold, in: ctx)
            if index % 3 == 1 {
                var stalk = Path()
                stalk.move(to: base)
                stalk.addLine(to: CGPoint(x: base.x - 1, y: base.y + side * 9))
                ctx.stroke(stalk, with: gold.shading, lineWidth: 0.8)
                let fruit = ManuscriptRenderer.circle(CGPoint(x: base.x - 1, y: base.y + side * 10), 2.3)
                ctx.fill(Path(ellipseIn: fruit), with: .color(ManuscriptRenderer.c(berry)))
            }
        }

        // Виток продолжает стебель: начинается в его конце и в ту же сторону
        let curl = Scroll(center: CGPoint(x: 25.85, y: 40.6), radius: 10.5, start: 1.947, direction: 1, turns: 1.25, inner: 0.36,
                          rosette: 4.6, leafCount: 3, leafLength: 8, lineWidth: 1.4)
        drawScroll(curl, leaves: [leaf], disc: accent, gold: gold, in: ctx)
    }

    // MARK: Буквица

    /// Буквица «Рукописи» без веточки на поле
    static func drawInitial(_ letter: String, style: ReaderChapterStyle, size: CGSize, in context: GraphicsContext) {
        let box = ManuscriptGeometry.initialBox
        let look = style.look
        let gold = ManuscriptGold(palette: look.palette, sheen: CGPoint(x: 0.2, y: -0.1),
                                  origin: box.origin, span: CGSize(width: 88.2, height: 105))
        let scale = size.width / box.width
        var ctx = context
        ctx.scaleBy(x: scale, y: scale)
        ctx.translateBy(x: -box.minX, y: -box.minY)
        ManuscriptRenderer.drawInitial(letter, progress: 1, offsetY: 0, style: look, gold: gold, withSprig: false, in: ctx)
    }

    // MARK: Детали
    // Стебли, листья, витки и жемчуг рисуют ещё и окно со стихом на Главной (HomeVerseWindow.swift)

    private static func mirrored(_ context: GraphicsContext) -> GraphicsContext {
        var ctx = context
        ctx.translateBy(x: artWidth, y: 0)
        ctx.scaleBy(x: -1, y: 1)
        return ctx
    }

    static func arc(center: CGPoint, radius: CGFloat, from start: CGFloat, to end: CGFloat, steps: Int) -> [CGPoint] {
        (0...steps).map { step -> CGPoint in
            let angle = start + (end - start) * CGFloat(step) / CGFloat(steps)
            return CGPoint(x: center.x + cos(angle) * radius, y: center.y + sin(angle) * radius)
        }
    }

    private static func polygon(_ points: [CGPoint]) -> Path {
        var path = Path()
        path.addLines(points)
        path.closeSubpath()
        return path
    }

    private static func curve(from start: CGPoint, _ control1: CGPoint, _ control2: CGPoint, to end: CGPoint) -> Path {
        var path = Path()
        path.move(to: start)
        path.addCurve(to: end, control1: control1, control2: control2)
        return path
    }

    static func drawStem(_ path: Path, width: CGFloat, gold: ManuscriptGold, in ctx: GraphicsContext) {
        ctx.stroke(path, with: gold.shading, style: StrokeStyle(lineWidth: width, lineCap: .round, lineJoin: .round))
    }

    static func drawLeaf(_ x: CGFloat, _ y: CGFloat, angle: CGFloat, length: CGFloat, width: CGFloat,
                                 color: UInt32, gold: ManuscriptGold, in ctx: GraphicsContext) {
        ManuscriptRenderer.drawLeaf(at: CGPoint(x: x, y: y), angle: angle, length: length, width: width,
                                    color: ManuscriptRenderer.c(color), gold: gold, in: ctx)
    }

    /// Жемчуг вдоль ломаной через равные промежутки
    static func drawPearls(along points: [CGPoint], spacing: CGFloat, radius: CGFloat,
                                   palette: ManuscriptPalette, in ctx: GraphicsContext) {
        guard points.count > 1 else { return }
        // Путь от начала ломаной до каждой её точки
        var reach: [CGFloat] = [0]
        for index in 1..<points.count {
            let step = hypot(points[index].x - points[index - 1].x, points[index].y - points[index - 1].y)
            reach.append(reach[index - 1] + step)
        }
        let total = reach[points.count - 1]
        guard total > 0 else { return }

        let count = max(2, Int(total / spacing))
        var pearls = Path()
        var segment = 0
        for index in 0..<count {
            let distance = (CGFloat(index) + 0.5) * total / CGFloat(count)
            while segment < points.count - 2, reach[segment + 1] < distance {
                segment += 1
            }
            let length = reach[segment + 1] - reach[segment]
            let part = length > 0 ? (distance - reach[segment]) / length : 0
            let from = points[segment]
            let to = points[segment + 1]
            let pearl = CGPoint(x: from.x + (to.x - from.x) * part, y: from.y + (to.y - from.y) * part)
            pearls.addEllipse(in: ManuscriptRenderer.circle(pearl, radius))
        }
        ctx.fill(pearls, with: .color(ManuscriptRenderer.c(palette.pearl, 0.92)))
    }

    /// Виток лозы: стебель закручивается к розетке, снаружи листья
    struct Scroll {
        let center: CGPoint
        let radius: CGFloat
        /// Угол, с которого виток начинается
        let start: CGFloat
        /// 1 — по часовой стрелке, −1 — против
        let direction: CGFloat
        let turns: CGFloat
        /// До какой доли радиуса виток сходится к розетке
        let inner: CGFloat
        let rosette: CGFloat
        let leafCount: Int
        let leafLength: CGFloat
        let lineWidth: CGFloat
    }

    static func drawScroll(_ scroll: Scroll, leaves: [UInt32], disc: UInt32, gold: ManuscriptGold, in ctx: GraphicsContext) {
        let steps = 64
        let sweep: CGFloat = scroll.direction * scroll.turns * 2 * .pi
        // Листья наклонены от стебля по ходу витка
        let lean: CGFloat = scroll.direction * (.pi / 2 - 0.62)
        var points: [CGPoint] = []
        var angles: [CGFloat] = []
        for step in 0...steps {
            let part = CGFloat(step) / CGFloat(steps)
            let angle = scroll.start + sweep * part
            let shrink = (1 - scroll.inner) * pow(part, 0.85)
            let radius = scroll.radius * (1 - shrink)
            points.append(CGPoint(x: scroll.center.x + cos(angle) * radius, y: scroll.center.y + sin(angle) * radius))
            angles.append(angle)
        }

        for index in 0..<scroll.leafCount {
            let part = 0.10 + 0.52 * CGFloat(index) / CGFloat(max(1, scroll.leafCount - 1))
            let step = Int(part * CGFloat(steps))
            drawLeaf(points[step].x, points[step].y, angle: angles[step] + lean, length: scroll.leafLength * (1 - 0.35 * part),
                     width: scroll.leafLength * 0.30, color: leaves[index % leaves.count], gold: gold, in: ctx)
        }

        var stem = Path()
        stem.addLines(points)
        drawStem(stem, width: scroll.lineWidth, gold: gold, in: ctx)
        drawRosette(at: scroll.center, radius: scroll.rosette, disc: disc, gold: gold, in: ctx)
    }

    private static func drawRosette(at center: CGPoint, radius: CGFloat, disc: UInt32, gold: ManuscriptGold, in ctx: GraphicsContext) {
        let circle = Path(ellipseIn: ManuscriptRenderer.circle(center, radius))
        ctx.fill(circle, with: .color(ManuscriptRenderer.c(disc)))
        ctx.stroke(circle, with: gold.shading, lineWidth: max(0.9, radius * 0.2))
        let ring = radius * 0.62
        var petals = Path()
        for index in 0..<6 {
            let angle: CGFloat = CGFloat(index) / 3 * .pi
            let petal = CGPoint(x: center.x + cos(angle) * ring, y: center.y + sin(angle) * ring)
            petals.addEllipse(in: ManuscriptRenderer.circle(petal, radius * 0.16))
        }
        ctx.fill(petals, with: .color(ManuscriptRenderer.c(gold.palette.pearl, 0.95)))
        ctx.fill(Path(ellipseIn: ManuscriptRenderer.circle(center, radius * 0.3)), with: gold.shading)
    }
}
