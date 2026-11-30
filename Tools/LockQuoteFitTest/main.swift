// Проверка цитат экрана блокировки в симуляторе iOS: настоящими шрифтами Apple и настоящей вёрсткой SwiftUI.
// Компилируется вместе с файлами приложения (см. .github/workflows/lock-quote-fit.yml) и запускается через `simctl spawn`:
//   lockfit <папка со шрифтами> <папка для картинок>
//
// Что проверяется для каждой категории, шрифта виджета, размера iPhone, языка и армянского издания:
//   1. цитата, которую пропустил отбор виджета, действительно помещается: высота текста в SwiftUI не больше места
//      и ни одно слово не шире строки;
//   2. цитаты из BibleVerseDatabase+LockQuotes.swift проходят отбор на телефонах от 160×72 с обычными шрифтами
//      (две самые длинные английские виджет может отсеять и там: они перечислены в `allowedToBeFiltered`);
//   3. в любой комбинации остаётся хотя бы три цитаты.
// Картинки креста и всех цитат в том виде, в каком их рисует виджет, складываются в папку для просмотра глазами.

import CoreText
import SwiftUI
import UIKit

/// В приложении и виджете эту функцию дают их собственные файлы; проверке переводы интерфейса не нужны
extension String {
    func localized(for language: AppLanguage) -> String { self }
}

/// Прямоугольный виджет экрана блокировки на разных iPhone (таблица размеров Apple HIG)
let widgetSizes = [
    CGSize(width: 153, height: 68), CGSize(width: 157, height: 72), CGSize(width: 160, height: 72),
    CGSize(width: 170, height: 76), CGSize(width: 172, height: 76)
]

let texts: [(name: String, of: (BibleVerse) -> String)] = [
    ("hy-ararat", { ArmenianText.forWidget($0.textHyArarat.isEmpty ? $0.textHy : $0.textHyArarat) }),
    ("hy-echmiadzin", { ArmenianText.forWidget($0.textHy) }),
    ("ru", { $0.textRu }),
    ("en", { $0.textEn })
]

/// Английские тексты длиннее 55 знаков: на части телефонов виджет их не показывает, и это допустимо
let allowedToBeFiltered: Set<String> = ["Isaiah 40:31", "Philippians 4:13", "Hebrews 13:8", "Matthew 28:20"]

@MainActor
func idealSize<Content: View>(_ view: Content) -> CGSize {
    let renderer = ImageRenderer(content: view)
    var measured = CGSize.zero
    renderer.render { size, _ in measured = size }
    return measured
}

/// Что увидит человек: `nil`, если цитата стоит целиком, иначе описание, что не так
@MainActor
func clipping(_ text: String, design: Font.Design, widget: CGSize) -> String? {
    let area = LockQuoteCard.quoteArea(in: widget)
    let quote = LockQuoteCard.quoteText(text, design: design)
    let step = quote.bestStep(in: area)

    let height = idealSize(quote.label(step).fixedSize(horizontal: false, vertical: true).frame(width: area.width)).height
    if height <= 0 { return "SwiftUI не измерил текст" }
    if height > area.height + 0.5 { return "высота \(height) при месте \(area.height), ступень \(step)" }

    for word in text.split(whereSeparator: { $0.isWhitespace }) {
        let single = LockQuoteCard.quoteText(String(word), design: design)
        let width = idealSize(single.label(step).fixedSize()).width
        if width > area.width + 0.5 { return "слово «\(word)» шириной \(width) при месте \(area.width), ступень \(step)" }
    }
    return nil
}

@MainActor
func writePicture<Content: View>(_ content: Content, to url: URL) {
    let renderer = ImageRenderer(content: content)
    renderer.scale = 2
    if let data = renderer.uiImage?.pngData() {
        try? data.write(to: url)
    } else {
        print("картинка не нарисована: \(url.lastPathComponent)")
    }
}

/// Крест крупно: белый, как на экране блокировки, и золотой, как в цветном режиме
@MainActor
func writeCross(to url: URL) {
    let sheet = HStack(spacing: 30) {
        KhachkarCross(variant: .full).frame(width: 360, height: 360)
        KhachkarCross(variant: .slim).frame(width: 84, height: 360)
        KhachkarCross(variant: .slim, color: Color(red: 0.88, green: 0.70, blue: 0.36)).frame(width: 84, height: 360)
    }
    .padding(30)
    .background(Color.black)
    writePicture(sheet, to: url)
}

@MainActor
func writeSheet(_ quotes: [BibleVerse], text: @escaping (BibleVerse) -> String, to url: URL) {
    let columns = 4
    let rows = stride(from: 0, to: quotes.count, by: columns).map { Array(quotes[$0..<min($0 + columns, quotes.count)]) }
    let sheet = VStack(alignment: .leading, spacing: 8) {
        ForEach(rows.indices, id: \.self) { row in
            HStack(spacing: 12) {
                ForEach(rows[row]) { verse in
                    LockQuoteCard(text: text(verse), reference: verse.refEn, design: .serif, forceMono: true)
                        .frame(width: 160, height: 72)
                        .border(Color.white.opacity(0.25), width: 0.5)
                }
            }
        }
    }
    .padding(12)
    .background(Color.black)
    writePicture(sheet, to: url)
}

@MainActor
func run() -> Int32 {
    let arguments = CommandLine.arguments
    guard arguments.count >= 3 else {
        print("запуск: lockfit <папка со шрифтами> <папка для картинок>")
        return 2
    }
    for name in ["NotoSerifArmenian-Regular", "NotoSerifArmenian-Medium", "NotoSerifArmenian-SemiBold"] {
        let url = URL(fileURLWithPath: arguments[1]).appendingPathComponent("\(name).ttf")
        CTFontManagerRegisterFontsForURL(url as CFURL, .process, nil)
        guard UIFont(name: name, size: 12) != nil else {
            print("шрифт не загружен: \(name)")
            return 1
        }
    }

    var failures: [String] = []

    // Сама проверка должна уметь находить обрезку: заведомо длинный отрывок не помещается никуда
    let long = BibleVerse.libraryQuotes[0].textRu
    if LockQuoteCard.fitsAtSmallestSize(long, design: .serif, widget: widgetSizes[4]) {
        failures.append("отбор пропустил длинный отрывок")
    }
    if clipping(long, design: .serif, widget: widgetSizes[0]) == nil {
        failures.append("замер SwiftUI не заметил, что длинный отрывок не помещается")
    }

    let curated = Set(BibleVerse.lockQuotes.map { $0.refEn })
    for category in LockScreenCategory.allCases {
        let pool = BibleVerse.lockWidgetQuotes(for: category)
        for design in LockScreenFontDesign.allCases {
            for size in widgetSizes {
                for language in texts {
                    var shown = 0
                    for verse in pool {
                        let text = language.of(verse)
                        let place = "\(category.rawValue) \(design.rawValue) \(Int(size.width))×\(Int(size.height)) \(language.name) \(verse.refEn)"
                        if LockQuoteCard.fitsAtSmallestSize(text, design: design.fontDesign, widget: size) {
                            shown += 1
                            if let problem = clipping(text, design: design.fontDesign, widget: size) {
                                failures.append("обрежется: \(place): \(problem) :: \(text)")
                            }
                        } else if category != .narekatsi, curated.contains(verse.refEn), design != .monospaced, size.width >= 160,
                                  !allowedToBeFiltered.contains(verse.refEn) {
                            failures.append("не проходит отбор: \(place) :: \(text)")
                        }
                    }
                    print("\(category.rawValue) \(design.rawValue) \(Int(size.width))×\(Int(size.height)) \(language.name): \(shown) из \(pool.count)")
                    if shown < 3 { failures.append("меньше трёх цитат: \(category.rawValue) \(design.rawValue) \(Int(size.width)) \(language.name)") }
                }
            }
        }
    }

    let output = URL(fileURLWithPath: arguments[2])
    try? FileManager.default.createDirectory(at: output, withIntermediateDirectories: true)
    writeCross(to: output.appendingPathComponent("khachkar-cross.png"))
    for language in texts {
        writeSheet(BibleVerse.lockQuotes, text: language.of, to: output.appendingPathComponent("lock-quotes-\(language.name).png"))
    }

    if failures.isEmpty {
        print("ПРОЙДЕНО: все показываемые цитаты помещаются целиком")
        return 0
    }
    print("ОШИБОК: \(failures.count)")
    for failure in failures.prefix(200) { print(failure) }
    return 1
}

exit(MainActor.assumeIsolated { run() })
