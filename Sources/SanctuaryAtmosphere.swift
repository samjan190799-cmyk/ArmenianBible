import SwiftUI
import UIKit

// MARK: - Атмосфера экранов: «Sacred Dark» и «Пергамент»
// Единый фон всех экранов. Тёмная тема: тёмный камень (#17120E), над ним едва заметный янтарный
// свет сверху, мягкие пятна света и тонкое зерно. Светлая тема: пергамент (#F0E6D3), тёплый свет
// сверху, коричневатая виньетка и тёплое зерно. Узора нет: зерно — случайный шум, свет — крупные
// пятна на весь экран. Фон статичен: ни анимаций, ни размытия, поэтому прокрутка его не перерисовывает.
//
// Карточки (`.paperSheet`) везде получают одну «тёплую поверхность» с тонкой золотой рамкой.

// MARK: - Палитра
enum SanctuaryPalette {
    /// Основной фон: тёплая темнота / бумага
    static let uiBase = dynamic(light: 0xF0E6D3, dark: 0x17120E)
    /// Поверхность карточек
    static let uiSurface = dynamic(light: 0xF9F3E6, dark: 0x292019)
    /// Верх поверхности карточки: на тон светлее, будто на неё падает свет сверху
    static let uiSurfaceLit = dynamic(light: 0xFEFAF1, dark: 0x2C231B)
    /// Тонкие золотые рамки низкой интенсивности
    static let uiBorder = dynamic(light: 0x8A6830, lightAlpha: 0.24, dark: 0xB69A68, darkAlpha: 0.20)
    /// Тёплое золото: свет сверху, выбранная вкладка
    static let uiGold = dynamic(light: 0xC9A45C, dark: 0xB69A68)
    /// Глубина у нижнего края экрана: в этот тон уходит содержимое под панелью вкладок
    static let uiDepth = dynamic(light: 0xEDE1CB, dark: 0x100D0A)

    static let base = Color(uiColor: uiBase)
    static let surface = Color(uiColor: uiSurface)
    static let surfaceLit = Color(uiColor: uiSurfaceLit)
    static let border = Color(uiColor: uiBorder)
    static let gold = Color(uiColor: uiGold)
    static let depth = Color(uiColor: uiDepth)

    private static func dynamic(light: UInt32, lightAlpha: CGFloat = 1, dark: UInt32, darkAlpha: CGFloat = 1) -> UIColor {
        UIColor { traits in
            let isDark = traits.userInterfaceStyle == .dark
            let rgb = isDark ? dark : light
            return UIColor(
                red: CGFloat((rgb >> 16) & 0xFF) / 255,
                green: CGFloat((rgb >> 8) & 0xFF) / 255,
                blue: CGFloat(rgb & 0xFF) / 255,
                alpha: isDark ? darkAlpha : lightAlpha
            )
        }
    }
}

// MARK: - Фон экрана
/// Единый фон всех экранов (на большинстве — через `PaperBackground`)
struct SanctuaryBackground: View {
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        let dark = colorScheme == .dark
        GeometryReader { proxy in
            let size = proxy.size
            let span = max(size.width, size.height)

            ZStack {
                SanctuaryPalette.base

                if dark {
                    nightLight(span: span)
                } else {
                    parchmentLight(span: span)
                }

                // Тонкое зерно: одна маленькая плитка, размноженная по экрану
                Image(uiImage: dark ? SanctuaryGrain.tile : SanctuaryGrain.parchmentTile)
                    .resizable(resizingMode: .tile)
                    .opacity(0.55)
            }
            .frame(width: size.width, height: size.height)
        }
        .ignoresSafeArea()
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    /// Свет тёмной темы: свеча над тёмным камнем
    @ViewBuilder
    private func nightLight(span: CGFloat) -> some View {
        // Мягкий переход тонов сверху вниз: верх чуть теплее, низ уходит в глубину
        LinearGradient(
            colors: [Color(red: 0.11, green: 0.085, blue: 0.065).opacity(0.6), Color.clear, Color.black.opacity(0.22)],
            startPoint: .top,
            endPoint: .bottom
        )

        // Янтарный свет сверху, как от свечи над страницей
        RadialGradient(
            colors: [SanctuaryPalette.gold.opacity(0.11), SanctuaryPalette.gold.opacity(0)],
            center: UnitPoint(x: 0.5, y: -0.06),
            startRadius: 0,
            endRadius: span * 0.62
        )

        // Едва заметные пятна света: неровное, «живое» освещение без явных форм
        RadialGradient(
            colors: [Color(red: 0.80, green: 0.55, blue: 0.28).opacity(0.06), Color.clear],
            center: UnitPoint(x: 0.08, y: 0.38),
            startRadius: 0,
            endRadius: span * 0.42
        )
        RadialGradient(
            colors: [Color(red: 0.72, green: 0.50, blue: 0.30).opacity(0.045), Color.clear],
            center: UnitPoint(x: 0.95, y: 0.70),
            startRadius: 0,
            endRadius: span * 0.45
        )

        // Виньетка: края темнее, взгляд остаётся в центре
        RadialGradient(
            colors: [Color.clear, Color.black.opacity(0.30)],
            center: UnitPoint(x: 0.5, y: 0.42),
            startRadius: span * 0.30,
            endRadius: span * 0.85
        )
    }

    /// Свет светлой темы: тёплый свет сверху и коричневатые (не серые) края пергамента
    @ViewBuilder
    private func parchmentLight(span: CGFloat) -> some View {
        let warmLight = Color(red: 1.0, green: 0.933, blue: 0.776)
        RadialGradient(
            colors: [warmLight.opacity(0.95), warmLight.opacity(0)],
            center: UnitPoint(x: 0.5, y: -0.08),
            startRadius: 0,
            endRadius: span * 0.57
        )
        RadialGradient(
            colors: [Color.clear, Color(red: 0.50, green: 0.353, blue: 0.157).opacity(0.07)],
            center: UnitPoint(x: 0.5, y: 0.40),
            startRadius: span * 0.31,
            endRadius: span * 0.90
        )
    }
}

// MARK: - Зерно
/// Плитка шума 128×128 px (64×64 pt): создаётся один раз при первом показе, в бандл ничего не добавляет.
/// Точки светлые и тёмные с прозрачностью 2–5 %, поэтому зерно видно только вблизи и не спорит с текстом.
enum SanctuaryGrain {
    /// Тёмная тема: белые и чёрные точки
    static let tile: UIImage = makeTile(lightTone: (255, 255, 255), darkTone: (0, 0, 0))
    /// Светлая тема: тёплые точки — чёрные на пергаменте выглядят грязью
    static let parchmentTile: UIImage = makeTile(lightTone: (255, 250, 236), darkTone: (96, 66, 28))

    private static func makeTile(lightTone: (UInt32, UInt32, UInt32), darkTone: (UInt32, UInt32, UInt32)) -> UIImage {
        let side = 128
        var pixels = [UInt8](repeating: 0, count: side * side * 4)
        // Детерминированный генератор: зерно одинаковое при каждом запуске
        var state: UInt64 = 0x4C75_7973_5361_6E63
        func next() -> UInt64 {
            state &+= 0x9E37_79B9_7F4A_7C15
            var z = state
            z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
            z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
            return z ^ (z >> 31)
        }
        for index in stride(from: 0, to: pixels.count, by: 4) {
            let random = next()
            let light = random & 1 == 0
            // Прозрачность 5…13 из 255 (2–5 %), цвет уже умножен на неё (premultiplied)
            let alpha = UInt8(5 + (random >> 8) % 9)
            let tone = light ? lightTone : darkTone
            pixels[index] = UInt8(tone.0 * UInt32(alpha) / 255)
            pixels[index + 1] = UInt8(tone.1 * UInt32(alpha) / 255)
            pixels[index + 2] = UInt8(tone.2 * UInt32(alpha) / 255)
            pixels[index + 3] = alpha
        }
        let image: CGImage? = pixels.withUnsafeMutableBytes { buffer in
            CGContext(
                data: buffer.baseAddress,
                width: side,
                height: side,
                bitsPerComponent: 8,
                bytesPerRow: side * 4,
                space: CGColorSpaceCreateDeviceRGB(),
                bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
            )?.makeImage()
        }
        guard let image else { return UIImage() }
        return UIImage(cgImage: image, scale: 2, orientation: .up)
    }
}

// MARK: - Мягкий край у панели вкладок
/// Уводит содержимое в тон фона у нижнего края экрана. Зона под панелью вкладок заливается почти
/// сплошь, над ней — короткий плавный переход. На iOS 26 панель вкладок — стекло поверх содержимого:
/// без этой подложки карточки и фото просвечивают сквозь панель, а подписи вкладок теряются.
/// Слой не перехватывает нажатия и не меняет размеры содержимого.
struct SacredTabBarFade: ViewModifier {
    /// Высота плавного перехода над панелью (0 — заливается только зона под панелью)
    var reach: CGFloat
    /// Номер вкладки: снегу на панели нужно знать, где её верхний край (WinterViews.swift)
    let tab: Int

    func body(content: Content) -> some View {
        content.overlay(
            GeometryReader { proxy in
                // Панель спрятана (открыта глава Библии): внизу только полоска жеста, текст под ней не затемняем
                let bottom = proxy.safeAreaInsets.bottom
                let inset = bottom > 40 ? bottom : 0
                VStack(spacing: 0) {
                    Spacer(minLength: 0)
                    LinearGradient(
                        colors: [SanctuaryPalette.depth.opacity(0), SanctuaryPalette.depth.opacity(0.88)],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                    .frame(height: reach)
                    SanctuaryPalette.depth.opacity(0.88)
                        .frame(height: inset)
                }
                // Слой выше содержимого на высоту безопасной зоны: его низ совпадает с низом экрана
                .frame(width: proxy.size.width, height: proxy.size.height + inset, alignment: .top)
                .onAppear { WinterBar.shared.heights[tab] = bottom }
                .onChange(of: bottom) { WinterBar.shared.heights[tab] = $0 }
            }
            .allowsHitTesting(false)
            .accessibilityHidden(true)
        )
    }
}

extension View {
    /// Мягкий край у панели вкладок (см. `SacredTabBarFade`)
    func sacredTabBarFade(reach: CGFloat = 28, tab: Int) -> some View {
        modifier(SacredTabBarFade(reach: reach, tab: tab))
    }
}

// MARK: - Поверхность карточек
/// Тёплая поверхность карточки: свет падает сверху, рамка тонкая, тень сдержанная
struct SanctuarySurface: View {
    let cornerRadius: CGFloat
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
        shape
            .fill(
                LinearGradient(
                    colors: [SanctuaryPalette.surfaceLit, SanctuaryPalette.surface],
                    startPoint: .top,
                    endPoint: .bottom
                )
            )
            .shadow(
                color: colorScheme == .dark ? Color.black.opacity(0.32) : Color(red: 0.353, green: 0.239, blue: 0.094).opacity(0.11),
                radius: 12, x: 0, y: 6
            )
    }
}

/// Рамка тёплой поверхности: ровная линия и чуть более светлый верхний край
struct SanctuarySurfaceBorder: View {
    let cornerRadius: CGFloat

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
        ZStack {
            shape.strokeBorder(SanctuaryPalette.border, lineWidth: 1)
            shape.strokeBorder(
                LinearGradient(
                    colors: [SanctuaryPalette.gold.opacity(0.16), Color.clear],
                    startPoint: .top,
                    endPoint: .center
                ),
                lineWidth: 1
            )
        }
        .allowsHitTesting(false)
    }
}
