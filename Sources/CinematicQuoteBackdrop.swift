import SwiftUI
import UIKit

// MARK: - Кинематографический фон карточки цитаты
// Фотографии лежат в Assets.xcassets (QuoteLight1…QuoteWisdom12): они уже уменьшены до 1080×1350 и сжаты,
// поэтому работают без интернета и не тянут тяжёлых оригиналов. Список авторов: PHOTO_CREDITS.md.
//
// Как устроено (пункты 1–3 лежат в QuoteMood.swift: он общий с виджетами):
// 1. QuoteMood: настроение цитаты (свет, любовь, мудрость, испытание, молитва, сила, покой) и её фотографии.
// 2. QuoteMood.of(_:): настроение определяется по смыслу русского и английского текста стиха и по книге.
//    Армянский текст не трогается и не анализируется: у каждого стиха есть все три перевода.
// 3. QuoteBackdrop.choice(for:avoiding:): фотография выбирается по стабильному ключу стиха,
//    поэтому один и тот же стих всегда получает один и тот же кадр (и на экране, и в открытке).
// 4. QuoteBackdropCache: раскодирует фото в фоне, кэширует и считает его яркость, чтобы затемнение
//    подстраивалось под кадр: на светлом небе темнее, на ночных свечах легче.
// 5. CinematicQuoteBackground: само изображение с плавным появлением, сменой кадров, медленным
//    наездом камеры и лёгким параллаксом при прокрутке; без фото остаётся градиент настроения.
//    На Главной оно стоит в арке (HomeVerseWindow.swift) и темнеет только под стихом (QuotePhotoScrim).
//
// Чтобы добавить фото: порядок описан в начале QuoteMood.swift.

// MARK: - Кэш раскодированных фотографий
final class QuoteBackdropCache {
    static let shared = QuoteBackdropCache()

    /// Неизменяемый после создания: его можно передавать из фоновой задачи раскодирования
    final class Entry: @unchecked Sendable {
        let image: UIImage
        /// Средняя яркость кадра 0…1: по ней подбирается сила затемнения под текстом на открытке
        let luminance: CGFloat
        /// Краски низа кадра: ими он темнеет под стихом на Главной
        let tone: QuotePhotoTone

        init(image: UIImage, luminance: CGFloat, tone: QuotePhotoTone) {
            self.image = image
            self.luminance = luminance
            self.tone = tone
        }
    }

    private let cache: NSCache<NSString, Entry> = {
        let cache = NSCache<NSString, Entry>()
        // Кадр 1080×1350 в памяти занимает около 5,8 МБ: держим до восьми последних
        cache.countLimit = 8
        return cache
    }()

    /// Уже раскодированное фото, без ожидания (для мгновенного показа)
    func cached(_ name: String) -> Entry? {
        cache.object(forKey: name as NSString)
    }

    /// Раскодирует фото вне главного потока и кладёт в кэш. Повторное открытие экрана берёт его из памяти.
    func load(_ name: String) async -> Entry? {
        if let entry = cached(name) { return entry }
        let entry = await Task.detached(priority: .userInitiated) { () -> Entry? in
            Self.decode(name)
        }.value
        if let entry {
            cache.setObject(entry, forKey: name as NSString)
        }
        return entry
    }

    /// Синхронная загрузка для открытки: она рисуется один раз по нажатию «Поделиться»
    func loadNow(_ name: String) -> Entry? {
        if let entry = cached(name) { return entry }
        guard let entry = Self.decode(name) else { return nil }
        cache.setObject(entry, forKey: name as NSString)
        return entry
    }

    private static func decode(_ name: String) -> Entry? {
        guard let image = UIImage(named: name) else { return nil }
        // preparingForDisplay раскодирует JPEG сразу, а не при первом кадре прокрутки
        let prepared = image.preparingForDisplay() ?? image
        let cells = thumbnail(of: prepared)
        return Entry(image: prepared, luminance: averageLuminance(of: cells), tone: QuotePhotoTone(cells: cells))
    }

    /// Уменьшенная до 12×15 копия кадра, ряды сверху вниз. Этого хватает, чтобы отличить светлое небо от ночи
    private static func thumbnail(of image: UIImage) -> [QuotePhotoCell] {
        guard let cgImage = image.cgImage else { return [] }
        let width = QuotePhotoTone.columns, height = QuotePhotoTone.rows
        var pixels = [UInt8](repeating: 0, count: width * height * 4)
        let drawn: Bool = pixels.withUnsafeMutableBytes { buffer -> Bool in
            guard let context = CGContext(
                data: buffer.baseAddress,
                width: width,
                height: height,
                bitsPerComponent: 8,
                bytesPerRow: width * 4,
                space: CGColorSpaceCreateDeviceRGB(),
                bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
            ) else { return false }
            context.interpolationQuality = .high
            context.draw(cgImage, in: CGRect(x: 0, y: 0, width: width, height: height))
            return true
        }
        guard drawn else { return [] }
        return stride(from: 0, to: pixels.count, by: 4).map { index in
            QuotePhotoCell(
                red: Double(pixels[index]) / 255,
                green: Double(pixels[index + 1]) / 255,
                blue: Double(pixels[index + 2]) / 255
            )
        }
    }

    private static func averageLuminance(of cells: [QuotePhotoCell]) -> CGFloat {
        guard !cells.isEmpty else { return 0.5 }
        return CGFloat(cells.reduce(0) { $0 + $1.luminance } / Double(cells.count))
    }
}

/// Клетка уменьшенного кадра
struct QuotePhotoCell {
    let red: Double
    let green: Double
    let blue: Double

    var luminance: Double { 0.2126 * red + 0.7152 * green + 0.0722 * blue }
}

// MARK: - Краски низа кадра
/// Под стихом фото уходит не в чёрное, а в собственный тёмный тон: небо в синюю глубину, осенний лес в бурую
struct QuotePhotoTone {
    static let columns = 12
    static let rows = 15

    /// Средняя краска нижней половины, приглушённая почти до темноты
    let red: Double
    let green: Double
    let blue: Double
    /// Насколько светлы места, на которые может лечь стих, 0…1: чем светлее, тем плотнее затемнение
    let highlight: Double

    /// Пока фото нет: тёмно-синий, как у градиента настроения
    static let empty = QuotePhotoTone(red: 0.04, green: 0.05, blue: 0.07, highlight: 0.3)

    private init(red: Double, green: Double, blue: Double, highlight: Double) {
        self.red = red
        self.green = green
        self.blue = blue
        self.highlight = highlight
    }

    /// `cells` — кадр 12×15, ряды сверху вниз
    init(cells: [QuotePhotoCell]) {
        guard cells.count == Self.columns * Self.rows else {
            self = .empty
            return
        }
        // Нижние девять рядов из пятнадцати: здесь стоит текст
        let low = cells[(6 * Self.columns)...]
        let count = Double(low.count)
        let red = low.reduce(0) { $0 + $1.red } / count
        let green = low.reduce(0) { $0 + $1.green } / count
        let blue = low.reduce(0) { $0 + $1.blue } / count
        let luminance = QuotePhotoCell(red: red, green: green, blue: blue).luminance
        let dim = min(1, 0.10 / max(luminance, 0.001))
        // Почти самое светлое место: одинокий блик не в счёт
        let bright = cells[(3 * Self.columns)...].map(\.luminance).sorted()
        let highlight = bright[Int(Double(bright.count) * 0.88)]
        self.init(red: red * dim, green: green * dim, blue: blue * dim, highlight: highlight)
    }
}

// MARK: - Цвета текста поверх фотографии
enum CinematicPalette {
    /// Старое золото ссылки (#D6BD87): светлее золота интерфейса, чтобы читаться на затемнённом кадре,
    /// но без яркой желтизны
    static let gold = Color(red: 0.84, green: 0.74, blue: 0.53)
    /// Тёплый светлый текст (#F5EDDE) вместо чистого белого
    static let text = Color(red: 0.96, green: 0.93, blue: 0.87)
    static let secondary = text.opacity(0.78)
    static let textShadow = Color.black.opacity(0.45)
    /// В окне на Главной фото темнеет только под стихом, поэтому краски там светлее, чем на открытке:
    /// стих (#FBF5E8) и подпись (#F1DDA4)
    static let windowText = Color(red: 0.984, green: 0.961, blue: 0.910)
    static let windowGold = Color(red: 0.945, green: 0.867, blue: 0.643)
}

// MARK: - Затемнение под текстом
/// Тёмный градиент сверху вниз плюс виньетка. Чем светлее кадр, тем он плотнее: текст читается на любом фото.
struct CinematicScrim: View {
    /// Средняя яркость кадра 0…1 (для градиента без фото — 0)
    let luminance: CGFloat

    private var boost: Double {
        Double(max(0, min(1, luminance) - 0.30)) * 0.55
    }

    var body: some View {
        ZStack {
            LinearGradient(
                stops: [
                    .init(color: Color.black.opacity(0.30 + boost * 0.6), location: 0),
                    .init(color: Color.black.opacity(0.42 + boost), location: 0.45),
                    .init(color: Color.black.opacity(0.62 + boost * 0.6), location: 0.80),
                    .init(color: Color.black.opacity(0.78 + boost * 0.4), location: 1)
                ],
                startPoint: .top,
                endPoint: .bottom
            )
            RadialGradient(
                colors: [Color.clear, Color.black.opacity(0.35)],
                center: .center,
                startRadius: 80,
                endRadius: 420
            )
        }
        .allowsHitTesting(false)
    }
}

// MARK: - Затемнение под стихом на Главной
/// Верх кадра остаётся открытым, а под стихом темнеет. Затемнение начинается чуть выше первой строки
/// и ведёт до низа фото. Сила проверена на всех фотографиях приложения: стих виден и на самых светлых.
private struct QuotePhotoScrim: View, Animatable {
    let tone: QuotePhotoTone
    /// Где на кадре начинается стих
    var textTop: CGFloat

    /// Насколько выше стиха начинает темнеть и за сколько набирается основная сила
    private static let lead: CGFloat = 57
    private static let ramp: CGFloat = 64

    /// При смене стиха граница переезжает плавно
    var animatableData: CGFloat {
        get { textTop }
        set { textTop = newValue }
    }

    var body: some View {
        GeometryReader { proxy in
            let top = textTop - Self.lead
            let height = max(Self.ramp + 1, proxy.size.height - top)
            LinearGradient(stops: stops(height: height), startPoint: .top, endPoint: .bottom)
                .frame(width: proxy.size.width, height: height)
                .offset(y: top)
        }
        .allowsHitTesting(false)
    }

    /// Книзу тон ещё темнее: там мелкие значки
    private static func depth(at place: Double) -> Double {
        if place < 0.46 {
            return 1 - 0.15 * (place / 0.46)
        }
        return 0.85 - 0.20 * ((place - 0.46) / 0.54)
    }

    private func stops(height: CGFloat) -> [Gradient.Stop] {
        let strength = max(0, min(1, (tone.highlight - 0.15) / 0.45))
        func stop(at y: CGFloat, _ soft: Double, _ strong: Double) -> Gradient.Stop {
            let place = y / height
            let depth = Self.depth(at: Double(place))
            let color = Color(red: tone.red * depth, green: tone.green * depth, blue: tone.blue * depth)
            return Gradient.Stop(color: color.opacity(soft + (strong - soft) * strength), location: place)
        }
        return [
            stop(at: 0, 0, 0),
            stop(at: Self.ramp * 0.42, 0.12, 0.32),
            stop(at: Self.ramp, 0.46, 0.80),
            stop(at: Self.ramp + (height - Self.ramp) * 0.30, 0.62, 0.86),
            stop(at: height, 0.82, 0.94)
        ]
    }
}

// MARK: - Фон карточки цитаты
struct CinematicQuoteBackground: View {
    let choice: QuoteBackdropChoice?
    /// Медленный наезд камеры и параллакс при прокрутке. Выключаются в режиме «Уменьшение движения»
    var animated: Bool = true
    /// Где на кадре начинается стих: ниже этого места фото темнеет. Без текста поверх кадра nil
    var textTop: CGFloat? = nil

    @State private var entry: QuoteBackdropCache.Entry?
    @State private var shownName: String?

    private var mood: QuoteMood { choice?.mood ?? .light }
    private var motionAllowed: Bool { animated && !PaperMotion.reduceMotion }

    var body: some View {
        GeometryReader { proxy in
            let size = proxy.size
            // Параллакс: кадр чуть отстаёт от карточки при прокрутке (не больше 14 pt в обе стороны)
            let shift = motionAllowed ? max(-14, min(14, -proxy.frame(in: .global).minY * 0.05)) : 0

            ZStack {
                LinearGradient(colors: mood.fallbackColors, startPoint: .topLeading, endPoint: .bottomTrailing)
                scrim(.empty)

                if let entry, let shownName {
                    // У каждого кадра своё затемнение: при смене они растворяются вместе, и стих всё время виден
                    ZStack {
                        DriftingPhoto(image: entry.image, size: size, drifts: motionAllowed)
                            .offset(y: shift)
                        scrim(entry.tone)
                    }
                    .frame(width: size.width, height: size.height)
                    .id(shownName)
                    .transition(.opacity)
                }
            }
            .frame(width: size.width, height: size.height)
            .clipped()
        }
        .accessibilityHidden(true)
        .onAppear {
            // Уже раскодированный кадр показываем сразу, без мигания градиента
            if entry == nil, let name = choice?.imageName, let cached = QuoteBackdropCache.shared.cached(name) {
                entry = cached
                shownName = name
            }
        }
        .task(id: choice?.imageName) {
            guard let name = choice?.imageName else {
                withAnimation(.easeInOut(duration: 0.6)) {
                    entry = nil
                    shownName = nil
                }
                return
            }
            guard name != shownName else { return }
            let loaded = await QuoteBackdropCache.shared.load(name)
            guard !Task.isCancelled, choice?.imageName == name else { return }
            // Плавное появление и мягкая смена кадров: старый растворяется, новый проступает
            withAnimation(Animation.easeInOut(duration: PaperMotion.reduceMotion ? 0.3 : 0.9)) {
                entry = loaded
                shownName = loaded == nil ? nil : name
            }
        }
    }

    @ViewBuilder
    private func scrim(_ tone: QuotePhotoTone) -> some View {
        if let textTop {
            QuotePhotoScrim(tone: tone, textTop: textTop)
                .animation(.easeInOut(duration: 0.35), value: textTop)
        }
    }
}

// MARK: - Кадр с медленным наездом камеры
/// Каждый новый кадр начинает свой наезд заново: 5 % → 10 % увеличения за 22 секунды туда и обратно.
/// Запас увеличения нужен ещё и параллаксу: при сдвиге на 14 pt края кадра не открываются.
private struct DriftingPhoto: View {
    let image: UIImage
    let size: CGSize
    let drifts: Bool

    @State private var drift = false

    var body: some View {
        Image(uiImage: image)
            .resizable()
            .scaledToFill()
            .frame(width: size.width, height: size.height)
            .scaleEffect(drift ? 1.10 : 1.05)
            .onAppear {
                guard drifts, !drift else { return }
                withAnimation(Animation.easeInOut(duration: 22).loops()) {
                    drift = true
                }
            }
    }
}
