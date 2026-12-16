import Foundation
import UIKit
import Vision
import ImageIO

// MARK: - «Стих по фото»: что на снимке и какие стихи к нему подходят
// Снимок разбирает сам телефон (Vision, без сети): фото никуда не отправляется.
// Из подписей Vision получаются темы (горы, вода, люди…), по темам из готовых стихов приложения
// подбираются подходящие: по словам в тексте стиха, а недостающее добирается по настроению (QuoteMood.swift).

// MARK: Темы
enum PhotoTheme: String, CaseIterable, Identifiable {
    case mountains, water, sky, sunrise, light, nature, flowers, night, people, road, birds, home, snow, church

    var id: String { rawValue }

    /// Название темы на экране (плашки «На фото»)
    func title(_ language: AppLanguage) -> String {
        switch self {
        case .mountains: return language.pick(hy: "Լեռներ", ru: "Горы", en: "Mountains")
        case .water: return language.pick(hy: "Ջուր", ru: "Вода", en: "Water")
        case .sky: return language.pick(hy: "Երկինք", ru: "Небо", en: "Sky")
        case .sunrise: return language.pick(hy: "Արշալույս", ru: "Рассвет и закат", en: "Sunrise and sunset")
        case .light: return language.pick(hy: "Լույս", ru: "Свет", en: "Light")
        case .nature: return language.pick(hy: "Բնություն", ru: "Природа", en: "Nature")
        case .flowers: return language.pick(hy: "Ծաղիկներ", ru: "Цветы", en: "Flowers")
        case .night: return language.pick(hy: "Գիշեր", ru: "Ночь", en: "Night")
        case .people: return language.pick(hy: "Մարդիկ", ru: "Люди", en: "People")
        case .road: return language.pick(hy: "Ճանապարհ", ru: "Дорога", en: "Road")
        case .birds: return language.pick(hy: "Թռչուններ", ru: "Птицы", en: "Birds")
        case .home: return language.pick(hy: "Տուն", ru: "Дом", en: "Home")
        case .snow: return language.pick(hy: "Ձյուն", ru: "Снег и зима", en: "Snow")
        case .church: return language.pick(hy: "Եկեղեցի", ru: "Храм", en: "Church")
        }
    }

    /// Насколько тема «главная»: на любом снимке на улице есть «небо», а храм или люди говорят о снимке больше.
    /// Уверенность подписи умножается на этот вес, чтобы общие темы не оттесняли точные
    var weight: Double {
        switch self {
        case .church: return 1.3
        case .people, .flowers, .birds: return 1.2
        case .snow: return 1.15
        case .mountains, .sunrise: return 1.1
        case .home, .water, .road, .night: return 1.0
        case .nature, .light: return 0.9
        case .sky: return 0.85
        }
    }

    /// Настроение стихов (QuoteMood.swift): по нему добираются стихи, когда слов-подсказок в текстах мало
    var mood: QuoteMood {
        switch self {
        case .mountains: return .strength
        case .water, .nature, .night, .birds, .snow: return .peace
        case .sky, .sunrise, .light: return .light
        case .flowers, .people, .home: return .love
        case .road: return .wisdom
        case .church: return .prayer
        }
    }

    /// Подписи Vision (английские). «слово*» = любое слово с таким началом (до звёздочки не короче пяти букв),
    /// без звёздочки = слово целиком. Подпись вроде sunrise_sunset делится на слова по знакам препинания
    var visionKeys: [String] {
        switch self {
        case .mountains:
            return ["mountain*", "volcan*", "glacier*", "canyon*", "valley*", "highland*", "hill", "hills", "cliff", "cliffs",
                    "peak", "ridge", "rock", "rocks", "alps", "plateau"]
        case .water:
            return ["ocean*", "river*", "waterfall*", "beach*", "coast*", "shore*", "lake*", "lagoon*", "harbor*", "harbour*",
                    "stream*", "island*", "fountain*", "sailboat*", "raindrop*", "sea", "water", "wave", "waves", "pond", "bay",
                    "boat", "boats", "ship", "ships", "swimming", "surf", "surfing", "rain"]
        case .sky:
            return ["cloud*", "rainbow*", "balloon*", "airplane*", "sky", "cloudy", "horizon", "aerial", "kite", "aircraft"]
        case .sunrise:
            return ["sunrise*", "sunset*", "twilight*", "sunbeam*", "sunshine*", "dawn", "dusk", "sun", "daybreak", "morning"]
        case .light:
            return ["lamp*", "lantern*", "glow*", "sunlight*", "chandelier*", "flashlight*", "light", "lights", "lighting", "bright"]
        case .nature:
            return ["forest*", "woodland*", "jungle*", "grass*", "meadow*", "garden*", "farm*", "pasture*", "bush*", "shrub*",
                    "orchard*", "vineyard*", "vegetable*", "harvest*", "tree", "trees", "wood", "woods",
                    "plant", "plants", "leaf", "leaves", "field", "fields", "park", "countryside", "hay", "wheat",
                    "crop", "crops", "palm", "palms", "fruit", "fruits", "tropical",
                    "sheep", "lamb", "flock", "shepherd", "cow", "cattle", "horse", "horses", "donkey"]
        case .flowers:
            return ["flower*", "blossom*", "tulip*", "bouquet*", "petal*", "sunflower*", "lavender*", "orchid*", "wildflower*",
                    "magnolia*", "bloom*", "daisy", "daisies", "lily", "lilies", "floral", "rose", "roses", "poppy", "poppies"]
        case .night:
            return ["night*", "moon*", "firework*", "starry", "darkness", "galaxy", "nebula", "astronomy", "milky",
                    "star", "stars", "dark", "evening", "candlelight"]
        case .people:
            return ["child*", "portrait*", "toddler*", "selfie*", "couple*", "bride*", "groom*", "wedding*", "friend*", "teenager*",
                    "senior*", "student*", "priest*", "monk*", "crowd*", "people", "person", "adult", "adults", "children",
                    "baby", "babies", "boy", "girl", "man", "men", "woman", "women", "family", "face", "kid", "kids",
                    "hug", "hugging", "smile", "smiling", "handshake", "elderly", "nun", "nuns"]
        case .road:
            return ["road*", "street*", "path*", "trail*", "highway*", "footpath*", "bridge*", "railroad*", "railway*",
                    "sidewalk*", "alley*", "journey*", "travel*", "traveler*", "backpack*", "bicycle*", "tunnel*",
                    "track", "lane", "walking", "hiking"]
        case .birds:
            return ["bird*", "eagle*", "pigeon*", "dove*", "duck*", "swan*", "seagull*", "parrot*", "sparrow*", "feather*",
                    "hawk*", "flamingo*", "peacock*", "chicken*", "rooster*", "owl", "owls", "wing", "wings", "crow",
                    "goose", "geese", "hen"]
        case .home:
            return ["house*", "kitchen*", "bedroom*", "furniture*", "interior*", "cottage*", "apartment*", "village*", "indoor*",
                    "home", "room", "table", "door", "window", "roof", "sofa", "couch", "bed", "food", "bread", "meal",
                    "dinner", "breakfast", "lunch", "dining"]
        case .snow:
            return ["snow*", "winter*", "frost*", "icicle*", "blizzard*", "iceberg*", "snowboard*", "skiing", "ice", "icy", "frozen"]
        case .church:
            return ["church*", "cathedral*", "chapel*", "temple*", "monastery*", "abbey*", "castle*", "crucifix*", "altar*",
                    "candle*", "steeple*", "cemetery*", "historic*", "cross", "bell", "bells", "tower", "dome", "religion",
                    "religious", "prayer", "praying", "bible", "ruin", "ruins"]
        }
    }

    /// Начала слов в русском тексте стиха (слово начинается так)
    var verseStems: [String] {
        switch self {
        case .mountains: return ["скал", "холм", "вершин"]
        case .water: return ["морск", "источник", "поток", "волн", "озер", "родник", "дожд", "водо", "водн", "потоп", "бездн", "пучин", "океан"]
        case .sky: return ["небес", "облак", "звезд", "звёзд"]
        case .sunrise: return ["утренн", "рассвет", "восход", "закат"]
        case .light: return ["свет", "сияни", "сиял", "сияет", "солнц", "лампад", "светил", "светит", "светл"]
        case .nature: return ["дерев", "листь", "ветв", "лоз", "виноград", "кедр", "маслин", "смоков", "пальм", "плод", "посев",
                              "жатв", "пшениц", "зерн", "колос", "пастбищ", "пастух", "пажит", "овц", "агн", "стад"]
        case .flowers: return ["цвет", "лили", "полев", "луг", "трав", "полях"]
        case .night: return ["ноч", "тьм", "мрак", "луна", "луны", "сон", "спит", "почив", "тишин", "покой", "вечер"]
        case .people: return ["дет", "младен", "друг", "брат", "ближн", "семь", "сын", "дочь", "дочер", "мать", "матер",
                              "отец", "отц", "родител", "любите", "любим"]
        case .road: return ["путь", "пути", "путе", "дорог", "стез", "шаг", "иди", "иду", "ходи", "странник", "стопы", "скитал"]
        case .birds: return ["птиц", "орл", "голуб", "воробь", "крыл", "ворон", "ласточ"]
        case .home: return ["дом", "жилищ", "скини", "чертог", "хлеб", "трапез", "пищ", "стол", "очаг"]
        case .snow: return ["снег", "снеж", "зим", "иней", "льд"]
        case .church: return ["храм", "церк", "алтар", "святилищ", "молитв", "молись", "хвалите", "славьте", "пойте", "поклон"]
        }
    }

    /// Слова целиком (там, где короткий корень задел бы лишние слова: «горе» и «горы»)
    var verseWords: [String] {
        switch self {
        case .mountains: return ["гора", "горы", "гору", "горой", "горах", "горам", "горами", "гор", "камень", "камня", "камню"]
        case .water: return ["вода", "воды", "воду", "водой", "водах", "водам", "водами", "вод", "море", "моря", "морю", "морем",
                             "морей", "река", "реки", "реку", "рекой", "рек", "реках", "рекам"]
        case .sky: return ["небо", "неба", "небу", "небом", "небе"]
        case .sunrise: return ["утро", "утра", "утру", "утром", "заря", "зари", "зарю", "зарей", "зарёй"]
        case .light: return ["луч", "лучи", "лучей", "лучам"]
        case .nature: return ["древо", "древа", "древу", "древом", "лес", "леса", "лесу", "лесах", "сад", "сады", "саду"]
        case .flowers: return ["розы", "роза", "роз", "цветы", "поле", "поля"]
        case .night: return ["луну", "луне"]
        case .people: return ["люди", "людей", "людям", "людьми", "друг", "друзья", "друзей"]
        case .road, .birds, .snow, .church: return []
        case .home: return ["кров"]
        }
    }

    /// Какие подписи Vision относятся к теме
    func matches(visionWords words: [String]) -> Bool {
        for key in visionKeys {
            if key.hasSuffix("*") {
                let stem = String(key.dropLast())
                if words.contains(where: { $0.hasPrefix(stem) }) { return true }
            } else if words.contains(key) {
                return true
            }
        }
        return false
    }

    /// Какие слова стиха относятся к теме
    func matches(verseWords words: [String]) -> Bool {
        let exact = verseWords
        let stems = verseStems
        return words.contains { word in
            exact.contains(word) || stems.contains(where: { word.hasPrefix($0) })
        }
    }
}

// MARK: Разбор снимка и подбор стихов
enum PhotoVerseEngine {
    // MARK: Темы по подписям Vision
    /// Подпись ниже этой уверенности не берётся в расчёт
    private static let minLabelConfidence = 0.08
    /// Тема попадает в ответ, если её лучшая подпись не слабее этого
    private static let minThemeScore = 0.15

    /// Темы снимка: до трёх, самые уверенные первыми. Пусто, если ни одна подпись не подошла
    static func themes(from labels: [(name: String, confidence: Double)]) -> [PhotoTheme] {
        var scores: [PhotoTheme: Double] = [:]
        for label in labels where label.confidence >= minLabelConfidence {
            let words = splitWords(label.name)
            for theme in PhotoTheme.allCases where theme.matches(visionWords: words) {
                scores[theme] = max(scores[theme] ?? 0, label.confidence * theme.weight)
            }
        }
        let ranked = scores
            .filter { $0.value >= minThemeScore }
            .sorted { $0.value != $1.value ? $0.value > $1.value : $0.key.rawValue < $1.key.rawValue }
        guard let best = ranked.first?.value else { return [] }
        return ranked.filter { $0.value >= best * 0.4 }.prefix(3).map { $0.key }
    }

    /// Разбирает снимок на телефоне. Если Vision ничего не узнал (или недоступен), тема берётся по яркости снимка
    static func analyze(_ image: UIImage) async -> [PhotoTheme] {
        await withCheckedContinuation { continuation in
            DispatchQueue.global(qos: .userInitiated).async {
                continuation.resume(returning: analyzeSync(image))
            }
        }
    }

    private static func analyzeSync(_ image: UIImage) -> [PhotoTheme] {
        guard let cgImage = image.cgImage else { return [.light] }
        var labels: [(name: String, confidence: Double)] = []
        let request = VNClassifyImageRequest()
        let handler = VNImageRequestHandler(cgImage: cgImage, options: [:])
        if (try? handler.perform([request])) != nil {
            let results = request.results ?? []
            labels = results.prefix(60).map { (name: $0.identifier, confidence: Double($0.confidence)) }
        }
        let found = themes(from: labels)
        if !found.isEmpty { return found }
        return [brightness(of: cgImage) < 0.3 ? .night : .light]
    }

    /// Средняя яркость снимка от 0 (чёрный) до 1 (белый): картинка сжимается до 8 на 8 точек
    private static func brightness(of image: CGImage) -> Double {
        let side = 8
        var pixels = [UInt8](repeating: 0, count: side * side)
        let drawn: Bool = pixels.withUnsafeMutableBytes { buffer in
            guard let context = CGContext(
                data: buffer.baseAddress,
                width: side,
                height: side,
                bitsPerComponent: 8,
                bytesPerRow: side,
                space: CGColorSpaceCreateDeviceGray(),
                bitmapInfo: CGImageAlphaInfo.none.rawValue
            ) else { return false }
            context.interpolationQuality = .medium
            context.draw(image, in: CGRect(x: 0, y: 0, width: side, height: side))
            return true
        }
        guard drawn else { return 0.5 }
        let total = pixels.reduce(0) { $0 + Int($1) }
        return Double(total) / Double(pixels.count * 255)
    }

    // MARK: Стихи под темы
    private struct PoolEntry {
        let verse: BibleVerse
        let words: [String]
        let mood: QuoteMood
    }

    /// Все стихи с указанием главы и стиха (не молитвы, не изречения), без повторов (по тексту и по месту: один и тот же стих
    /// лежит в базе в нескольких видах), не слишком длинные для открытки. Собирается один раз при первом обращении
    private static let pool: [PoolEntry] = {
        var seen = Set<String>()
        var seenPlaces = Set<String>()
        var entries: [PoolEntry] = []
        let sources = BibleVerse.database + BibleVerse.lockQuotes + BibleVerse.lockPearls + BibleVerse.shortFaith2
        for verse in sources where !verse.isPrayer {
            let ru = VerseTextCleaner.clean(verse.textRu)
            guard ru.count >= 20, ru.count <= 230 else { continue }
            guard verse.refRu.range(of: #"\d+:\d+"#, options: .regularExpression) != nil else { continue }
            guard seen.insert(ru).inserted, seenPlaces.insert(verse.refRu).inserted else { continue }
            entries.append(PoolEntry(verse: verse, words: splitWords(ru), mood: QuoteMood.of(verse)))
        }
        return entries
    }()

    /// Стихи под темы снимка: лучшие первыми, дальше по убыванию; среди равных порядок каждый раз немного другой.
    /// Стих без текста на выбранном языке пропускается, на открытке он остался бы пустым
    static func verses(for themes: [PhotoTheme], language: AppLanguage, limit: Int = 12) -> [BibleVerse] {
        var scored: [(verse: BibleVerse, score: Double)] = []
        for entry in pool {
            var score = 0.0
            for (rank, theme) in themes.enumerated() {
                let weight = rank == 0 ? 1.0 : (rank == 1 ? 0.6 : 0.4)
                if theme.matches(verseWords: entry.words) { score += weight }
                if entry.mood == theme.mood { score += weight * 0.3 }
            }
            guard score > 0 else { continue }
            let shown = VerseTextCleaner.clean(entry.verse.text(for: language))
            guard shown.count >= 8, shown.count <= 300 else { continue }
            scored.append((verse: entry.verse, score: score + Double.random(in: 0..<0.25)))
        }
        scored.sort { $0.score > $1.score }
        return scored.prefix(limit).map { $0.verse }
    }

    // MARK: Слова
    /// Слова из строки: только буквы, всё строчными
    static func splitWords(_ text: String) -> [String] {
        text.lowercased().split(whereSeparator: { !$0.isLetter }).map { String($0) }
    }
}

// MARK: - Снимок из «Фото»
enum PhotoVerseImage {
    /// Снимок, уменьшенный до разумного размера (длинная сторона до 1600 точек) и повёрнутый как надо.
    /// Так даже снимок в 48 мегапикселей не забьёт память
    static func downsample(_ data: Data, maxPixel: CGFloat = 1600) -> UIImage? {
        let sourceOptions: [CFString: Any] = [kCGImageSourceShouldCache: false]
        guard let source = CGImageSourceCreateWithData(data as CFData, sourceOptions as CFDictionary) else { return nil }
        let thumbnailOptions: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceShouldCacheImmediately: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceThumbnailMaxPixelSize: maxPixel
        ]
        guard let cgImage = CGImageSourceCreateThumbnailAtIndex(source, 0, thumbnailOptions as CFDictionary) else { return nil }
        return UIImage(cgImage: cgImage)
    }

    /// То же, но не на главном потоке
    static func prepare(_ data: Data) async -> UIImage? {
        await withCheckedContinuation { continuation in
            DispatchQueue.global(qos: .userInitiated).async {
                continuation.resume(returning: downsample(data))
            }
        }
    }
}
