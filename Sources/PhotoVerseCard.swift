import SwiftUI
import UIKit

// MARK: - «Стих по фото»: открытка и вопрос Проводнику

// MARK: Открытка: снимок, стих и подпись «Luys»
/// Рисуется напрямую в картинку 1080 на 1350 (а не через ImageRenderer: с затемнением и снимком он иногда возвращает nil,
/// см. комментарий у shareVerseAsImage в ContentView). Показывается на экране и уходит в «Поделиться» одна и та же картинка
enum PhotoVerseCardRenderer {
    static let size = CGSize(width: 1080, height: 1350)

    private static let gold = UIColor(red: 0.89, green: 0.74, blue: 0.45, alpha: 1)

    static func render(photo: UIImage, text: String, reference: String) -> UIImage {
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        format.opaque = true
        let renderer = UIGraphicsImageRenderer(size: size, format: format)
        return renderer.image { context in
            let rect = CGRect(origin: .zero, size: size)
            drawFilled(photo, in: rect)
            drawShade(context.cgContext, in: rect)

            // Снизу вверх: подпись «Luys», место в Библии (книга и глава), тонкая линия, стих
            let watermarkTop = size.height - 150
            drawWatermark(context.cgContext, top: watermarkTop)

            let placeAttributes = referenceAttributes()
            let referenceHeight = ceil((reference as NSString).size(withAttributes: placeAttributes).height)
            let referenceTop = watermarkTop - 44 - referenceHeight
            drawCentered(reference, attributes: placeAttributes, top: referenceTop, height: referenceHeight)

            let lineY = referenceTop - 36
            context.cgContext.setFillColor(gold.withAlphaComponent(0.9).cgColor)
            context.cgContext.fill(CGRect(x: (size.width - 72) / 2, y: lineY, width: 72, height: 3))

            drawVerse(text, bottom: lineY - 40)
        }
    }

    // MARK: Рисование
    /// Снимок во весь лист: заполняет всё, лишнее по краям обрезается
    private static func drawFilled(_ photo: UIImage, in rect: CGRect) {
        guard photo.size.width > 0, photo.size.height > 0 else { return }
        let scale = max(rect.width / photo.size.width, rect.height / photo.size.height)
        let width = photo.size.width * scale
        let height = photo.size.height * scale
        photo.draw(in: CGRect(x: (rect.width - width) / 2, y: (rect.height - height) / 2, width: width, height: height))
    }

    /// Тёмный переход снизу, чтобы белый текст читался на любом снимке
    private static func drawShade(_ cg: CGContext, in rect: CGRect) {
        let colors = [
            UIColor.black.withAlphaComponent(0.0).cgColor,
            UIColor.black.withAlphaComponent(0.38).cgColor,
            UIColor.black.withAlphaComponent(0.84).cgColor
        ] as CFArray
        let locations: [CGFloat] = [0, 0.5, 1]
        guard let gradient = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: colors, locations: locations) else { return }
        cg.drawLinearGradient(
            gradient,
            start: CGPoint(x: 0, y: rect.height * 0.30),
            end: CGPoint(x: 0, y: rect.height),
            options: []
        )
    }

    private static func verseAttributes(fontSize: CGFloat) -> [NSAttributedString.Key: Any] {
        let paragraph = NSMutableParagraphStyle()
        paragraph.alignment = .center
        paragraph.lineBreakMode = .byWordWrapping
        paragraph.lineSpacing = fontSize * 0.2
        return [
            .font: PaperFont.uiFont(size: fontSize, weight: .regular),
            .foregroundColor: UIColor.white,
            .paragraphStyle: paragraph
        ]
    }

    private static func referenceAttributes() -> [NSAttributedString.Key: Any] {
        let paragraph = NSMutableParagraphStyle()
        paragraph.alignment = .center
        return [
            .font: PaperFont.uiFont(size: 38, weight: .semibold),
            .foregroundColor: gold,
            .kern: 1.5,
            .paragraphStyle: paragraph
        ]
    }

    /// Стих: шрифт уменьшается, пока текст не уместится по высоте. Нижний край текста стоит на `bottom`
    private static func drawVerse(_ text: String, bottom: CGFloat) {
        let marginX: CGFloat = 96
        let width = size.width - marginX * 2
        let maxHeight: CGFloat = 640
        var fontSize: CGFloat = 68
        var height: CGFloat = 0
        while true {
            let bounds = (text as NSString).boundingRect(
                with: CGSize(width: width, height: .greatestFiniteMagnitude),
                options: [.usesLineFragmentOrigin, .usesFontLeading],
                attributes: verseAttributes(fontSize: fontSize),
                context: nil
            )
            height = ceil(bounds.height)
            if height <= maxHeight || fontSize <= 30 { break }
            fontSize -= 3
        }
        (text as NSString).draw(
            with: CGRect(x: marginX, y: bottom - height, width: width, height: height),
            options: [.usesLineFragmentOrigin, .usesFontLeading],
            attributes: verseAttributes(fontSize: fontSize),
            context: nil
        )
    }

    private static func drawCentered(_ text: String, attributes: [NSAttributedString.Key: Any], top: CGFloat, height: CGFloat) {
        (text as NSString).draw(
            with: CGRect(x: 40, y: top, width: size.width - 80, height: height),
            options: [.usesLineFragmentOrigin],
            attributes: attributes,
            context: nil
        )
    }

    /// Крестик (рисуется, а не буквой, чтобы не зависеть от шрифта) и слово «Luys» по центру
    private static func drawWatermark(_ cg: CGContext, top: CGFloat) {
        let attributes: [NSAttributedString.Key: Any] = [
            .font: PaperFont.uiFont(size: 40, weight: .semibold),
            .foregroundColor: UIColor.white.withAlphaComponent(0.88),
            .kern: 2.0
        ]
        let word = "Luys" as NSString
        let wordSize = word.size(withAttributes: attributes)
        let crossWidth: CGFloat = 24
        let crossHeight: CGFloat = 38
        let gap: CGFloat = 16
        let total = crossWidth + gap + wordSize.width
        let left = (size.width - total) / 2

        cg.setFillColor(gold.cgColor)
        let crossTop = top + (wordSize.height - crossHeight) / 2
        cg.fill(CGRect(x: left + (crossWidth - 5) / 2, y: crossTop, width: 5, height: crossHeight))
        cg.fill(CGRect(x: left, y: crossTop + crossHeight * 0.30, width: crossWidth, height: 5))

        word.draw(at: CGPoint(x: left + crossWidth + gap, y: top), withAttributes: attributes)
    }
}

// MARK: Вопрос Проводнику
/// Вопрос готовится текстом, фото в него не входит: только названия тем и сам стих.
/// Он ложится в поле ввода в чате, человек видит его и отправляет сам (бесплатные вопросы не тратятся втихую)
enum PhotoVerseAsk {
    static func question(verse: String, reference: String, themes: [PhotoTheme], language: AppLanguage) -> String {
        let names = themes.map { $0.title(language).lowercased() }.joined(separator: ", ")
        switch language {
        case .russian:
            let intro = names.isEmpty ? "" : "На моём фото: \(names). "
            return intro + "Мне подобрался стих: «\(verse)» (\(reference)). Расскажи, что он значит и как мне применить его сегодня."
        case .english:
            let intro = names.isEmpty ? "" : "My photo shows: \(names). "
            return intro + "The verse I got: “\(verse)” (\(reference)). What does it mean, and how can I apply it today?"
        case .armenian:
            let intro = names.isEmpty ? "" : "Իմ լուսանկարում՝ \(names)։ "
            return intro + "Ինձ համար ընտրված տողը՝ «\(verse)» (\(reference))։ Բացատրիր, թե ինչ է նշանակում և ինչպես կարող եմ կիրառել այսօր։"
        }
    }
}

/// Вопрос, который ждёт в чате: экран «Стих по фото» кладёт его сюда, вкладка Проводника подхватывает и вставляет в поле ввода
final class AIQuestionPrefill: ObservableObject {
    static let shared = AIQuestionPrefill()
    @Published var text: String? = nil
    private init() {}
}
