// Подписи рекламного ролика, концовка и кружок нажатия (.github/workflows/promo-video.yml).
// Шрифты те же, что в приложении (PaperFont в PaperTheme.swift): New York для латиницы и цифр,
// Noto Serif Armenian для армянских букв. В армянском шрифте нет латиницы и знака «․»,
// поэтому строку собирает CoreText с каскадом шрифтов, как приложение.
// Запуск (macOS): swift promo/captions.swift <captions.json> <папка шрифтов> <папка вывода> <значок 1024.png>
import AppKit
import CoreText
import Foundation
import ImageIO

struct Line: Decodable {
    let text: String
    let size: CGFloat
    let color: String?
}

struct Caption: Decodable {
    let id: String
    let plate: Bool
    /// Наименьшая ширина плашки: чтобы она закрывала всю строку экрана под ней, а не торчали края
    let minWidth: Int?
    let lines: [Line]
}

struct Spec: Decodable {
    let captions: [Caption]
}

struct Failure: Error, CustomStringConvertible {
    let description: String
}

let arguments = CommandLine.arguments
guard arguments.count == 5 else {
    FileHandle.standardError.write(Data("usage: captions.swift <captions.json> <fonts dir> <out dir> <icon.png>\n".utf8))
    exit(2)
}
let specURL = URL(fileURLWithPath: arguments[1])
let fontsURL = URL(fileURLWithPath: arguments[2], isDirectory: true)
let outURL = URL(fileURLWithPath: arguments[3], isDirectory: true)
let iconURL = URL(fileURLWithPath: arguments[4])
try FileManager.default.createDirectory(at: outURL, withIntermediateDirectories: true)

// MARK: - Шрифты

let armenianName = "NotoSerifArmenian-SemiBold"
do {
    var error: Unmanaged<CFError>?
    let url = fontsURL.appendingPathComponent("\(armenianName).ttf") as CFURL
    if !CTFontManagerRegisterFontsForURL(url, .process, &error) {
        let message = error.map { CFErrorCopyDescription($0.takeRetainedValue()) as String } ?? "?"
        print("⚠️ \(armenianName).ttf: \(message)")
    }
}
guard NSFont(name: armenianName, size: 20) != nil else {
    print("❌ Шрифт \(armenianName) не подключился")
    exit(1)
}

/// Как PaperFont в приложении: системный serif (New York) с армянским шрифтом в каскаде
func paperFont(_ size: CGFloat) -> CTFont {
    let system = NSFont.systemFont(ofSize: size, weight: .semibold)
    let serif = system.fontDescriptor.withDesign(.serif) ?? system.fontDescriptor
    let armenian = NSFontDescriptor(name: armenianName, size: size)
    let descriptor = serif.addingAttributes([.cascadeList: [armenian]])
    let font = NSFont(descriptor: descriptor, size: size) ?? system
    return font as CTFont
}

// MARK: - Цвета (тёплые, как бумага и золото приложения)

let sRGB = CGColorSpace(name: CGColorSpace.sRGB)!
let plateInk = CGColor(srgbRed: 0.075, green: 0.059, blue: 0.043, alpha: 1)
let plateEdge = CGColor(srgbRed: 0.86, green: 0.71, blue: 0.42, alpha: 0.5)
let paperWhite = CGColor(srgbRed: 1.0, green: 0.973, blue: 0.925, alpha: 1)
let gold = CGColor(srgbRed: 0.87, green: 0.72, blue: 0.44, alpha: 1)

// MARK: - Строки

struct Row {
    let line: CTLine
    let text: String
    let width: CGFloat
    let ascent: CGFloat
    let descent: CGFloat
    let box: CGFloat
    let gapBefore: CGFloat
}

/// Перенос по словам с ровными строками: самая узкая ширина, при которой строк не больше
func breakLines(_ text: String, font: CTFont, color: CGColor, maxWidth: CGFloat) -> [(CTLine, String)] {
    let attributed = NSAttributedString(string: text, attributes: [
        NSAttributedString.Key(kCTFontAttributeName as String): font,
        NSAttributedString.Key(kCTForegroundColorAttributeName as String): color,
    ])
    let typesetter = CTTypesetterCreateWithAttributedString(attributed as CFAttributedString)
    let string = attributed.string as NSString
    func wrap(_ width: CGFloat) -> [(CTLine, String)] {
        var result: [(CTLine, String)] = []
        var start = 0
        while start < attributed.length {
            let count = CTTypesetterSuggestLineBreak(typesetter, start, Double(width))
            guard count > 0 else { break }
            let line = CTTypesetterCreateLine(typesetter, CFRange(location: start, length: count))
            result.append((line, string.substring(with: NSRange(location: start, length: count))))
            start += count
        }
        return result
    }
    let widest = wrap(maxWidth)
    guard widest.count > 1 else { return widest }
    var best = widest
    var width = maxWidth - 6
    while width > maxWidth * 0.45 {
        let trial = wrap(width)
        if trial.count > widest.count { break }
        best = trial
        width -= 6
    }
    return best
}

func measure(_ line: CTLine) -> (width: CGFloat, ascent: CGFloat, descent: CGFloat) {
    var ascent: CGFloat = 0
    var descent: CGFloat = 0
    var leading: CGFloat = 0
    let total = CGFloat(CTLineGetTypographicBounds(line, &ascent, &descent, &leading))
    let trailing = CGFloat(CTLineGetTrailingWhitespaceWidth(line))
    return (total - trailing, ascent, descent)
}

/// Какими шрифтами набрана строка: видно в логе, что армянские буквы взяты из Noto, а латиница из New York
func fontsUsed(_ line: CTLine) -> [String] {
    var names: [String] = []
    for run in CTLineGetGlyphRuns(line) as! [CTRun] {
        let attributes = CTRunGetAttributes(run) as NSDictionary
        if let value = attributes[kCTFontAttributeName as String] {
            let name = CTFontCopyPostScriptName(value as! CTFont) as String
            if !names.contains(name) { names.append(name) }
        }
    }
    return names
}

// MARK: - Картинки

func makeContext(width: Int, height: Int) throws -> CGContext {
    guard let context = CGContext(
        data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0,
        space: sRGB, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
    ) else { throw Failure(description: "нет холста \(width)×\(height)") }
    context.setShouldAntialias(true)
    context.setAllowsFontSmoothing(false)
    context.setShouldSmoothFonts(false)
    context.setAllowsFontSubpixelPositioning(true)
    context.setShouldSubpixelPositionFonts(true)
    context.interpolationQuality = .high
    context.textMatrix = .identity
    return context
}

func writePNG(_ context: CGContext, name: String) throws {
    guard let image = context.makeImage() else { throw Failure(description: "\(name): нет картинки") }
    let url = outURL.appendingPathComponent(name) as CFURL
    guard let destination = CGImageDestinationCreateWithURL(url, "public.png" as CFString, 1, nil) else {
        throw Failure(description: "\(name): не создать файл")
    }
    CGImageDestinationAddImage(destination, image, nil)
    guard CGImageDestinationFinalize(destination) else { throw Failure(description: "\(name): не записан") }
}

func even(_ value: CGFloat) -> Int {
    let n = Int(ceil(value))
    return n % 2 == 0 ? n : n + 1
}

/// Подпись: светлый текст на тёмной плашке с золотой каймой (или без плашки, для концовки)
func renderCaption(_ caption: Caption) throws -> (Int, Int) {
    let padX: CGFloat = caption.plate ? 46 : 8
    let padY: CGFloat = caption.plate ? 28 : 8
    let maxText: CGFloat = caption.plate ? 868 : 980
    var rows: [Row] = []
    for (index, item) in caption.lines.enumerated() {
        let font = paperFont(item.size)
        let color = item.color == "gold" ? gold : paperWhite
        for (number, (line, text)) in breakLines(item.text, font: font, color: color, maxWidth: maxText).enumerated() {
            let metrics = measure(line)
            let gap: CGFloat = (number == 0 && index > 0) ? item.size * 0.16 : 0
            rows.append(Row(line: line, text: text, width: metrics.width, ascent: metrics.ascent,
                            descent: metrics.descent, box: item.size * 1.32, gapBefore: gap))
            let fonts = fontsUsed(line)
            print("  \(caption.id): «\(text)» — \(fonts.joined(separator: ", "))")
            if fonts.contains(where: { $0.hasPrefix("LastResort") }) {
                throw Failure(description: "\(caption.id): в строке «\(text)» есть буквы без шрифта")
            }
        }
    }
    let textWidth = rows.map(\.width).max() ?? 0
    let textHeight = rows.reduce(CGFloat(0)) { $0 + $1.box + $1.gapBefore }
    let width = max(even(textWidth + 2 * padX), caption.minWidth ?? 0)
    let height = even(textHeight + 2 * padY)
    let context = try makeContext(width: width, height: height)

    if caption.plate {
        let rect = CGRect(x: 0, y: 0, width: width, height: height)
        let radius = min(34, CGFloat(height) / 2)
        context.addPath(CGPath(roundedRect: rect, cornerWidth: radius, cornerHeight: radius, transform: nil))
        context.setFillColor(plateInk)
        context.fillPath()
        let edge = rect.insetBy(dx: 1, dy: 1)
        context.addPath(CGPath(roundedRect: edge, cornerWidth: radius - 1, cornerHeight: radius - 1, transform: nil))
        context.setStrokeColor(plateEdge)
        context.setLineWidth(2)
        context.strokePath()
    }

    var top = padY
    for row in rows {
        top += row.gapBefore
        let baseline = top + (row.box - (row.ascent + row.descent)) / 2 + row.ascent
        context.textPosition = CGPoint(x: (CGFloat(width) - row.width) / 2, y: CGFloat(height) - baseline)
        CTLineDraw(row.line, context)
        top += row.box
    }
    try writePNG(context, name: "\(caption.id).png")
    print("✅ \(caption.id).png \(width)×\(height)")
    return (width, height)
}

/// Концовка 2160×3840 (вдвое больше кадра, чтобы медленное приближение было чётким): тёмный фон и значок
func renderEndcard() throws {
    let scale: CGFloat = 2
    let width = Int(1080 * scale)
    let height = Int(1920 * scale)
    let context = try makeContext(width: width, height: height)
    let top = CGColor(srgbRed: 0.090, green: 0.071, blue: 0.055, alpha: 1)
    let bottom = CGColor(srgbRed: 0.027, green: 0.022, blue: 0.018, alpha: 1)
    let background = CGGradient(colorsSpace: sRGB, colors: [top, bottom] as CFArray, locations: [0, 1])!
    context.drawLinearGradient(background, start: CGPoint(x: 0, y: CGFloat(height)), end: CGPoint(x: 0, y: 0), options: [])

    let center = CGPoint(x: 540 * scale, y: CGFloat(height) - 720 * scale)
    let glowColors = [
        CGColor(srgbRed: 0.87, green: 0.62, blue: 0.36, alpha: 0.24),
        CGColor(srgbRed: 0.87, green: 0.62, blue: 0.36, alpha: 0),
    ] as CFArray
    let glow = CGGradient(colorsSpace: sRGB, colors: glowColors, locations: [0, 1])!
    context.drawRadialGradient(glow, startCenter: center, startRadius: 0, endCenter: center, endRadius: 560 * scale, options: [])

    guard let source = CGImageSourceCreateWithURL(iconURL as CFURL, nil),
          let icon = CGImageSourceCreateImageAtIndex(source, 0, nil) else {
        throw Failure(description: "значок не читается: \(iconURL.path)")
    }
    let side = 400 * scale
    let rect = CGRect(x: center.x - side / 2, y: center.y - side / 2, width: side, height: side)
    let path = CGPath(roundedRect: rect, cornerWidth: side * 0.2237, cornerHeight: side * 0.2237, transform: nil)
    context.saveGState()
    context.setShadow(offset: CGSize(width: 0, height: -22 * scale), blur: 56 * scale,
                      color: CGColor(srgbRed: 0, green: 0, blue: 0, alpha: 0.7))
    context.addPath(path)
    context.setFillColor(CGColor(srgbRed: 0, green: 0, blue: 0, alpha: 1))
    context.fillPath()
    context.restoreGState()
    context.saveGState()
    context.addPath(path)
    context.clip()
    context.draw(icon, in: rect)
    context.restoreGState()
    try writePNG(context, name: "endcard.png")
    print("✅ endcard.png \(width)×\(height)")
}

/// Кружок нажатия (tap.png) и он же в миг касания (tap_down.png): виден и на светлой бумаге, и на тёмной теме
func renderTap() throws {
    let size = 180
    let c = CGFloat(size) / 2
    let r: CGFloat = 60
    func circle(_ radius: CGFloat) -> CGRect { CGRect(x: c - radius, y: c - radius, width: radius * 2, height: radius * 2) }
    for pressed in [false, true] {
        let context = try makeContext(width: size, height: size)
        context.addEllipse(in: circle(r))
        context.setFillColor(CGColor(srgbRed: 0.10, green: 0.08, blue: 0.06, alpha: pressed ? 0.30 : 0.20))
        context.fillPath()
        if pressed {
            context.addEllipse(in: circle(r - 14))
            context.setFillColor(CGColor(srgbRed: 1, green: 1, blue: 1, alpha: 0.55))
            context.fillPath()
        }
        context.addEllipse(in: circle(r + 1))
        context.setStrokeColor(CGColor(srgbRed: 0, green: 0, blue: 0, alpha: 0.35))
        context.setLineWidth(2)
        context.strokePath()
        context.addEllipse(in: circle(r - 3))
        context.setStrokeColor(CGColor(srgbRed: 1, green: 1, blue: 1, alpha: 0.95))
        context.setLineWidth(6)
        context.strokePath()
        let name = pressed ? "tap_down.png" : "tap.png"
        try writePNG(context, name: name)
        print("✅ \(name) \(size)×\(size)")
    }
}

// MARK: - Запуск

do {
    let spec = try JSONDecoder().decode(Spec.self, from: Data(contentsOf: specURL))
    var meta: [String: [String: Int]] = [:]
    for caption in spec.captions {
        let size = try renderCaption(caption)
        meta[caption.id] = ["w": size.0, "h": size.1]
    }
    try renderEndcard()
    try renderTap()
    let data = try JSONSerialization.data(withJSONObject: meta, options: [.prettyPrinted, .sortedKeys])
    try data.write(to: outURL.appendingPathComponent("captions_meta.json"))
} catch {
    print("❌ \(error)")
    exit(1)
}
