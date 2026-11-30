import SwiftUI
import UIKit
import WidgetKit

// MARK: - Длина цитаты по месту показа
/// Экран блокировки и малый виджет — короткие фразы, средний — фраза в две-три строки, большой — целые отрывки.
/// Длина считается в знаках на том языке, который показывает виджет: по-армянски текст короче, по-русски и по-английски длиннее.
enum QuoteTier {
    case lockScreen
    case small
    case medium
    case large

    init?(family: WidgetFamily) {
        switch family {
        case .accessoryRectangular, .accessoryInline, .accessoryCircular: self = .lockScreen
        case .systemSmall: self = .small
        case .systemMedium: self = .medium
        case .systemLarge: self = .large
        default: return nil
        }
    }

    /// Желаемая длина цитаты
    var range: ClosedRange<Int> {
        switch self {
        // Экран блокировки вмещает три строки мелким шрифтом (по-армянски около 70 знаков), а что реально поместится, решает замер в виджете
        // (`fitsWidget`): так в подборку попадают и законченные стихи подлиннее, а не только обрывки до 40 знаков
        case .lockScreen: return 10...72
        case .small: return 14...40
        case .medium: return 56...90
        case .large: return 101...340
        }
    }

    /// Допустимая длина, если в подборке мало цитат нужной длины: крупнее буквы уже не получить, но и не помещаться она не будет
    var limit: ClosedRange<Int> {
        switch self {
        case .lockScreen: return 10...80
        case .small: return 12...55
        case .medium: return 45...110
        case .large: return 80...430
        }
    }

    /// Имя места показа в общих настройках: у каждого своя очередь цитат (`QuoteSchedule`)
    var storageScope: String {
        switch self {
        case .lockScreen: return "lockScreen"
        case .small: return "small"
        case .medium: return "medium"
        case .large: return "large"
        }
    }

    /// Сколько цитат нужно иметь «в самый раз», чтобы не расширять подборку
    private static let enoughQuotes = 6

    private func distance(of length: Int) -> Int {
        if length < range.lowerBound { return range.lowerBound - length }
        if length > range.upperBound { return length - range.upperBound }
        return 0
    }

    /// Оставляет из подборки цитаты, подходящие по длине на языке показа.
    /// Если таких мало, добавляет допустимые по длине (подходящие встречаются чаще); если и их нет, берёт ближайшие.
    func pick(from pool: [BibleVerse], lang: AppLanguage) -> [BibleVerse] {
        let sized = pool.map { (verse: $0, length: QuoteLength.of($0, lang: lang)) }
        let exact = sized.filter { range.contains($0.length) }.map { $0.verse }
        if exact.count >= Self.enoughQuotes { return exact }
        let near = sized.filter { limit.contains($0.length) }.map { $0.verse }
        if !near.isEmpty { return exact + near }
        let closest = sized.sorted { distance(of: $0.length) < distance(of: $1.length) }
        return closest.prefix(Self.enoughQuotes).map { $0.verse }
    }
}

// MARK: - Ручная смена цитаты
extension QuoteTier {
    /// Сколько раз человек просил следующую цитату: прибавляется к номеру отрезка в `QuoteSchedule`
    var shiftKey: String { "quoteShift_\(storageScope)" }

    /// Переводит виджеты этих размеров к следующей цитате
    static func advance(_ tiers: [QuoteTier]) {
        for tier in tiers {
            let next = AppGroupConstants.sharedDefaults.integer(forKey: tier.shiftKey) + 1
            AppGroupConstants.syncToAll { defaults in
                defaults.set(next, forKey: tier.shiftKey)
            }
        }
    }
}

// MARK: - Длина текста на языке показа
/// Длина запоминается: в приложении для армянского текста без своей записи (старые подборки) `text(for:)` каждый раз
/// спрашивает базу, а подборка из сотен цитат просматривается несколько раз при каждой синхронизации виджетов.
enum QuoteLength {
    private static var cache: [String: Int] = [:]
    private static let lock = NSLock()

    static func of(_ verse: BibleVerse, lang: AppLanguage) -> Int {
        let edition = lang == .armenian ? isAraratEditionSelected() : false
        let key = "\(verse.id.uuidString)|\(lang.rawValue)|\(edition)"
        lock.lock()
        let known = cache[key]
        lock.unlock()
        if let known { return known }
        let length = verse.text(for: lang).count
        lock.lock()
        if cache.count > 4000 { cache.removeAll() }  // избранное создаёт стихи с новыми id при каждом запросе
        cache[key] = length
        lock.unlock()
        return length
    }
}

extension BibleVerse {
    /// Постоянный ключ стиха для памяти о показанном. `id` для этого не годится: он новый в каждом запуске процесса,
    /// а виджет запускается заново на каждый график, поэтому по `id` один и тот же стих не узнать.
    var rotationKey: String {
        QuoteKey.make(refEn, textHy, textRu, textEn)
    }

    /// Подборка цитат для места показа. Экран блокировки и малый виджет берут короткие подборки (lockCategory),
    /// средний и большой — подборки домашних виджетов (homeCategory). У экрана блокировки свой набор цитат.
    static func quotes(
        for tier: QuoteTier,
        lang: AppLanguage,
        isPremium: Bool,
        lockCategory: LockScreenCategory,
        homeCategory: HomeWidgetCategory
    ) -> [BibleVerse] {
        let category = (isPremium || !lockCategory.isPremiumRequired) ? lockCategory : .pearls
        switch tier {
        case .lockScreen:
            // Свои цитаты, каждая помещается в виджет целиком (BibleVerseDatabase+LockQuotes.swift)
            let pool = tier.pick(from: lockWidgetQuotes(for: category), lang: lang)
            return pool.isEmpty ? lockQuotes : pool
        case .small:
            var pool = tier.pick(from: lockScreenVerses(for: category), lang: lang)
            if pool.isEmpty { pool = tier.pick(from: shortPearls, lang: lang) }
            return pool.isEmpty ? shortPearls : pool
        case .medium, .large:
            var pool = tier.pick(from: verses(for: homeCategory, isPremium: isPremium), lang: lang)
            if pool.isEmpty { pool = tier.pick(from: database, lang: lang) }
            return pool.isEmpty ? database : pool
        }
    }
}

// MARK: - Язык, на котором виджет показывает цитаты
/// Язык виджета из общих настроек: свой, если выбран, иначе язык приложения
func sharedWidgetLanguage() -> AppLanguage {
    let defaults = AppGroupConstants.sharedDefaults

    if let widgetLangRaw = defaults.string(forKey: "widget_language"),
       let widgetLang = WidgetLanguage(rawValue: widgetLangRaw) {
        switch widgetLang {
        case .followApp:
            break
        case .armenian:
            return .armenian
        case .russian:
            return .russian
        case .english:
            return .english
        }
    }

    if let savedRaw = defaults.string(forKey: "app_language"),
       let lang = AppLanguage(rawValue: savedRaw) {
        return lang
    }

    // Если настройки не найдены (или нет доступа к App Group), по умолчанию для ArmenianBible используем армянский язык
    return .armenian
}

// MARK: - Шрифт цитат
/// Системный serif (New York) для латиницы, кириллицы и цифр и Noto Serif Armenian для армянских букв.
/// Без второго армянский текст в виджете шёл системным рубленым шрифтом, а подпись рядом — с засечками, и виджет выглядел разнородно.
/// Если шрифта нет в пакете, остаётся системная подмена.
enum QuoteFont {
    static func serif(size: CGFloat, weight: Font.Weight) -> Font {
        Font(uiFont(size: size, weight: weight, design: .serif) as CTFont)
    }

    /// Тот же шрифт как `UIFont`: по нему считаем, помещается ли цитата (см. `QuoteFit`), чтобы замер и рисунок не расходились
    static func uiFont(size: CGFloat, weight: Font.Weight, design: Font.Design) -> UIFont {
        let ui = uiWeight(weight)
        let system = UIFont.systemFont(ofSize: size, weight: ui)
        if design == .serif {
            let serif = system.fontDescriptor.withDesign(.serif) ?? system.fontDescriptor
            let armenian = UIFontDescriptor(name: armenianName(for: ui), size: size)
            let descriptor = serif.addingAttributes([.cascadeList: [armenian]])
            return UIFont(descriptor: descriptor, size: size)
        }
        let systemDesign: UIFontDescriptor.SystemDesign
        switch design {
        case .rounded: systemDesign = .rounded
        case .monospaced: systemDesign = .monospaced
        default: systemDesign = .default
        }
        guard let descriptor = system.fontDescriptor.withDesign(systemDesign) else { return system }
        return UIFont(descriptor: descriptor, size: size)
    }

    private static func uiWeight(_ weight: Font.Weight) -> UIFont.Weight {
        switch weight {
        case .ultraLight: return .ultraLight
        case .thin: return .thin
        case .light: return .light
        case .medium: return .medium
        case .semibold: return .semibold
        case .bold: return .bold
        case .heavy: return .heavy
        case .black: return .black
        default: return .regular
        }
    }

    private static func armenianName(for weight: UIFont.Weight) -> String {
        if weight.rawValue >= UIFont.Weight.semibold.rawValue { return "NotoSerifArmenian-SemiBold" }
        if weight.rawValue >= UIFont.Weight.medium.rawValue { return "NotoSerifArmenian-Medium" }
        return "NotoSerifArmenian-Regular"
    }
}

// MARK: - Помещается ли цитата в отведённое место
/// Замер текста тем же шрифтом, каким он рисуется.
/// Раньше размер подбирал `ViewThatFits(in: .vertical)`: он смотрит только на высоту. Длинное слово, которое не влезает
/// в строку (по-армянски «արքայությունը» — 13 букв), SwiftUI не переносит, а обрезает многоточием, и высота от этого
/// не растёт. Выходило, что размер «подходил», а фраза обрывалась на полуслове.
enum QuoteFit {
    /// Запас в пунктах: замер (UIKit) и рисунок (SwiftUI) расходятся на доли пункта, а обрезанная фраза хуже лишнего запаса
    private static let slack: CGFloat = 1

    /// `true`, если текст целиком помещается в `area` этим шрифтом: каждое слово по ширине и все строки по высоте.
    /// Когда места нет совсем (размер ещё неизвестен), отвечает `true`: прятать цитату из-за неизвестного размера нельзя.
    /// Запас на расхождение с рисунком вызывающий задаёт сам, уменьшая `area`.
    static func fits(_ text: String, font: UIFont, lineSpacing: CGFloat, in area: CGSize) -> Bool {
        guard !text.isEmpty, area.width > slack * 2, area.height > slack * 2 else { return true }
        let width = area.width - slack

        // 1. Ни одно слово не шире строки
        for word in text.split(whereSeparator: { $0.isWhitespace }) {
            let wordWidth = (String(word) as NSString).size(withAttributes: [.font: font]).width
            if wordWidth > width { return false }
        }

        // 2. Все строки по высоте при этой ширине
        return height(of: text, font: font, lineSpacing: lineSpacing, width: width) + slack <= area.height
    }

    /// Высота текста при переносе по словам в строки заданной ширины
    static func height(of text: String, font: UIFont, lineSpacing: CGFloat, width: CGFloat) -> CGFloat {
        let style = NSMutableParagraphStyle()
        style.lineSpacing = max(0, lineSpacing)  // UIKit отрицательный межстрочный интервал не принимает: замер чуть строже рисунка
        style.lineBreakMode = .byWordWrapping
        let box = (text as NSString).boundingRect(
            with: CGSize(width: width, height: .greatestFiniteMagnitude),
            options: [.usesLineFragmentOrigin, .usesFontLeading],
            attributes: [.font: font, .paragraphStyle: style],
            context: nil
        )
        return ceil(box.height)
    }
}

// MARK: - Текст, который занимает всё отведённое место
/// Берёт самый крупный размер, при котором цитата помещается целиком: короткая фраза выходит огромной, длинная — помельче.
/// Место задаёт вызывающий (frame с maxHeight: .infinity), поэтому на любом телефоне буквы максимально крупные.
/// Помещается ли цитата, решает замер (`QuoteFit`) по ширине слов и высоте строк. Если не помещается и самым мелким
/// размером, рисуется он с уменьшением: сюда цитаты, которые не помещаются, подборка виджета не пропускает.
struct FittedQuoteText: View {
    let text: String
    /// Размер для самой короткой фразы
    let maxSize: CGFloat
    /// Во сколько раз можно уменьшить размер для самой длинной фразы (maxSize * minScale — нижний предел)
    var minScale: CGFloat = 0.5
    var weight: Font.Weight = .bold
    var design: Font.Design = .default
    var lineSpacing: CGFloat = 2
    /// Где в отведённом месте стоит текст: сверху слева (по умолчанию) или по центру высоты
    var alignment: Alignment = .topLeading
    /// Запас при подборе размера: на столько пунктов место считается меньше настоящего
    var reserve: CGSize = .zero
    /// Начертание для замера, если нужен запас по ширине букв (например, «жирный шрифт» в настройках телефона)
    var measureWeight: Font.Weight? = nil
    /// Наименьшее уменьшение, если замер всё же разошёлся с рисунком: SwiftUI сожмёт текст, а не поставит многоточие.
    /// nil — как раньше: уменьшение только на самой мелкой ступени
    var safetyScale: CGFloat? = nil

    /// Девять равных ступеней от крупного к мелкому
    private static let lastStep = 8

    private func scale(_ step: Int) -> CGFloat {
        1 - (1 - minScale) * CGFloat(step) / CGFloat(Self.lastStep)
    }

    private func pointSize(_ step: Int) -> CGFloat {
        (maxSize * scale(step)).rounded()
    }

    /// Текст на выбранной ступени. Доступен проверке (Tools/LockQuoteFitTest): она меряет то же, что рисуется
    func label(_ step: Int) -> some View {
        let size = pointSize(step)
        let font: Font = design == .serif ? QuoteFont.serif(size: size, weight: weight) : .system(size: size, weight: weight, design: design)
        return Text(text)
            .font(font)
            .lineSpacing(lineSpacing * scale(step))
            .multilineTextAlignment(.leading)
            .frame(maxWidth: .infinity, alignment: .leading)
    }

    /// Самая крупная ступень, на которой цитата помещается целиком; если таких нет, самая мелкая
    func bestStep(in area: CGSize) -> Int {
        let measured = CGSize(width: area.width - reserve.width, height: area.height - reserve.height)
        for step in 0..<Self.lastStep {
            let font = QuoteFont.uiFont(size: pointSize(step), weight: measureWeight ?? weight, design: design)
            if QuoteFit.fits(text, font: font, lineSpacing: lineSpacing * scale(step), in: measured) {
                return step
            }
        }
        return Self.lastStep
    }

    /// Высота блока цитаты в этом месте: по ней рядом рисуется крест
    func blockHeight(in area: CGSize) -> CGFloat {
        let step = bestStep(in: area)
        let font = QuoteFont.uiFont(size: pointSize(step), weight: weight, design: design)
        return min(area.height, QuoteFit.height(of: text, font: font, lineSpacing: lineSpacing * scale(step), width: area.width))
    }

    var body: some View {
        GeometryReader { geo in
            let step = bestStep(in: geo.size)
            Group {
                if let safetyScale {
                    label(step).minimumScaleFactor(safetyScale)
                } else if step == Self.lastStep {
                    label(step).minimumScaleFactor(0.85)
                } else {
                    label(step)
                }
            }
            .frame(width: geo.size.width, height: geo.size.height, alignment: alignment)
        }
    }
}
