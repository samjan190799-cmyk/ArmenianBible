import SwiftUI
import WidgetKit

// MARK: - Виджеты экрана блокировки: узорный крест и цитата
// Экран блокировки красит виджет одним цветом (vibrant): важна только яркость, поэтому украшения сделаны белым
// с разной прозрачностью. В цветном режиме (StandBy, предпросмотр) появляется золото.
// Своей плиты и рамки у прямоугольного виджета нет: на экране блокировки они выглядели чужеродно рядом с часами
// и чужими виджетами. Крест (KhachkarCross.swift) стоит в своей узкой колонке слева и на строки не наезжает.

/// Цвета украшений: белый с прозрачностью в режиме экрана блокировки, золото и слоновая кость в цветном
private struct LockPalette {
    let mono: Bool

    var ink: Color { mono ? .white : Color(red: 0.97, green: 0.93, blue: 0.84) }
    var rule: Color { mono ? .white : Color(red: 0.88, green: 0.70, blue: 0.36) }
    var caption: Color { ink.opacity(0.80) }
}

/// Прямоугольный виджет (около 160×72 pt): слева узкий крест высотой с цитату, правее цитата максимально крупно
/// на всю высоту, до трёх строк (подписи с номером нет: она отнимала место у третьей строки)
struct LockQuoteCard: View {
    let text: String
    let reference: String
    var design: Font.Design = .serif
    /// Макет внутри приложения: рисуем так, как увидит экран блокировки (белым), хотя среда цветная
    var forceMono: Bool = false

    // Размеры карточки. Их же использует подбор цитат в виджете (`quoteArea`, `fitsAtSmallestSize`),
    // поэтому менять их надо здесь, а не в разметке ниже: иначе подбор будет считать место по-старому.
    /// Колонка креста
    static let crossWidth: CGFloat = 17
    /// Крест повторяет высоту цитаты в этих пределах: у одной строки не мельчает, у трёх не растягивается без меры
    static let crossHeights: ClosedRange<CGFloat> = 34...60
    /// Зазор между крестом и цитатой. Вместе с колонкой креста это 19 pt: шире нельзя, на виджете 160×72
    /// с системным шрифтом отсеиваются армянские фразы (проверяет Tools/LockQuoteFitTest)
    static let columnSpacing: CGFloat = 2
    static let verticalPadding: CGFloat = 2
    static let maxFontSize: CGFloat = 24
    /// 0,5 даёт 12 pt: при таком размере в виджет высотой около 55 pt помещаются три строки (при 14 pt только две)
    static let minScale: CGFloat = 0.5
    static let lineSpacing: CGFloat = -0.5
    /// Выше этой высоты цитату не подбираем: три строки мелким шрифтом (армянская строка при 12 pt около 16,3 pt,
    /// латинская и русская около 14,3). Раньше подбор брал всю высоту виджета, и на высоте 72 pt «помещалась»
    /// четвёртая строка с запасом в 1 pt: на деле конец фразы обрезался.
    static let maxFittingHeight: CGFloat = 56
    /// Запас при замере: замер (UIKit) и рисунок (SwiftUI) расходятся на доли пункта
    static let measureReserve = CGSize(width: 2, height: 4)

    /// Цитата в том виде, в каком она стоит в виджете. Этим же объектом меряет проверка (Tools/LockQuoteFitTest)
    static func quoteText(_ text: String, design: Font.Design) -> FittedQuoteText {
        FittedQuoteText(
            text: text,
            maxSize: maxFontSize,
            minScale: minScale,
            weight: .semibold,
            design: design,
            lineSpacing: lineSpacing,
            alignment: .leading,
            reserve: measureReserve,
            measureWeight: .bold,
            safetyScale: 0.7
        )
    }

    @Environment(\.widgetRenderingMode) private var renderingMode

    private var palette: LockPalette {
        LockPalette(mono: forceMono || renderingMode != .fullColor)
    }

    /// Высота креста рядом с цитатой высотой `textHeight` в месте высотой `available`
    static func crossHeight(forTextHeight textHeight: CGFloat, available: CGFloat) -> CGFloat {
        // На 2 pt меньше блока текста: у строк есть пустые поля над и под буквами
        min(max(textHeight - 2, crossHeights.lowerBound), min(crossHeights.upperBound, available))
    }

    var body: some View {
        GeometryReader { geo in
            let quote = Self.quoteText(text, design: design)
            let textArea = CGSize(width: geo.size.width - Self.crossWidth - Self.columnSpacing, height: geo.size.height)
            HStack(alignment: .center, spacing: Self.columnSpacing) {
                KhachkarCross(variant: .slim, color: palette.rule)
                    .frame(
                        width: Self.crossWidth,
                        height: Self.crossHeight(forTextHeight: quote.blockHeight(in: textArea), available: geo.size.height)
                    )
                    .widgetAccentable()

                // Номер цитаты с экрана убран: место отдано третьей строке. Ссылка остаётся в описании для VoiceOver.
                // Текст стоит по центру высоты рядом с крестом: у короткой фразы внизу не остаётся пустого места
                quote
                    .foregroundColor(palette.ink)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
            }
        }
        .padding(.vertical, Self.verticalPadding)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("\(text) \(reference)"))
    }
}

// MARK: - Сколько места у цитаты в прямоугольном виджете
extension LockQuoteCard {
    /// Область под цитату внутри виджета заданного размера: без колонки креста и отступов
    static func quoteArea(in widget: CGSize) -> CGSize {
        CGSize(
            width: widget.width - crossWidth - columnSpacing,
            height: widget.height - verticalPadding * 2
        )
    }

    /// Помещается ли цитата в виджет самым мелким из допустимых размеров, не выше трёх строк и с запасом.
    /// По числу знаков этого не понять: армянские слова длинные и широкие, а места по высоте на две-три строки.
    static func fitsAtSmallestSize(_ text: String, design: Font.Design, widget: CGSize) -> Bool {
        let size = (maxFontSize * minScale).rounded()
        let font = QuoteFont.uiFont(size: size, weight: .bold, design: design)
        let area = quoteArea(in: widget)
        let limited = CGSize(width: area.width - measureReserve.width, height: min(area.height, maxFittingHeight))
        return QuoteFit.fits(text, font: font, lineSpacing: lineSpacing * minScale, in: limited)
    }
}

/// Круглый виджет: узорный хачкар на системной плите, а когда молитва прочитана — галочка
struct LockQuoteCircle: View {
    let prayerDone: Bool
    var systemPlate: Bool = true
    var forceMono: Bool = false

    @Environment(\.widgetRenderingMode) private var renderingMode

    private var palette: LockPalette {
        LockPalette(mono: forceMono || renderingMode != .fullColor)
    }

    var body: some View {
        ZStack {
            if systemPlate {
                AccessoryWidgetBackground()
            }
            if prayerDone {
                Image(systemName: "checkmark")
                    .font(.system(size: 22, weight: .bold, design: .serif))
                    .foregroundColor(palette.ink)
            } else {
                KhachkarCross(variant: .full, color: palette.rule)
                    .padding(5)
                    .widgetAccentable()
            }
        }
    }
}

/// Макет виджета на экране блокировки внутри приложения: обои, часы и сам виджет
struct LockWidgetPreviewScene: View {
    /// Размер виджета в макете (iPhone с экраном 390–414 pt)
    static let widgetSize = CGSize(width: 160, height: 72)

    let text: String
    let reference: String
    var design: Font.Design = .serif
    var showsClock: Bool = true

    var body: some View {
        ZStack {
            LinearGradient(
                colors: [
                    Color(red: 0.09, green: 0.10, blue: 0.24),
                    Color(red: 0.33, green: 0.16, blue: 0.34),
                    Color(red: 0.88, green: 0.47, blue: 0.33)
                ],
                startPoint: .top,
                endPoint: .bottom
            )
            VStack(spacing: showsClock ? 10 : 0) {
                if showsClock {
                    Text("9:41")
                        .font(.system(size: 46, weight: .semibold, design: .serif))
                        .foregroundColor(.white.opacity(0.88))
                }
                LockQuoteCard(text: text, reference: reference, design: design, forceMono: true)
                    .frame(width: Self.widgetSize.width, height: Self.widgetSize.height)
            }
            .padding(.vertical, 14)
        }
    }
}
