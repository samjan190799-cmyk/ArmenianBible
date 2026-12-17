import WidgetKit
import SwiftUI
import AppIntents

// MARK: - AppEntity для выбора конкретной свечи в виджете (по долгому нажатию)
@available(iOS 17.0, *)
struct CandleAppEntity: AppEntity, Identifiable {
    static var typeDisplayRepresentation: TypeDisplayRepresentation = "Молитвенная свеча"
    static var defaultQuery = CandleAppEntityQuery()
    
    var id: String
    var title: String
    var subtitle: String
    
    var displayRepresentation: DisplayRepresentation {
        DisplayRepresentation(
            title: "\(title)",
            subtitle: "\(subtitle)"
        )
    }
}

@available(iOS 17.0, *)
struct CandleAppEntityQuery: EntityQuery {
    func entities(for identifiers: [String]) async throws -> [CandleAppEntity] {
        let all = loadActiveCandleEntities()
        return all.filter { identifiers.contains($0.id) }
    }
    
    func suggestedEntities() async throws -> [CandleAppEntity] {
        return loadActiveCandleEntities()
    }
    
    func defaultResult() async -> CandleAppEntity? {
        let all = loadActiveCandleEntities()
        if let savedId = AppGroupConstants.sharedString(forKey: CandleConstants.selectedWidgetCandleKey),
           let found = all.first(where: { $0.id == savedId }) {
            return found
        }
        return all.first
    }
    
    private func loadActiveCandleEntities() -> [CandleAppEntity] {
        let lang = getLanguage()
        var result: [CandleAppEntity] = [
            CandleAppEntity(
                id: "latest",
                title: lang == .armenian ? "🔥 Վերջին մոմը" : (lang == .russian ? "🔥 Последняя свеча" : "🔥 Latest Candle"),
                subtitle: lang == .armenian ? "Ավտոմատ կերպով" : (lang == .russian ? "Автоматически" : "Automatic")
            )
        ]
        
        guard let data = AppGroupConstants.sharedData(forKey: CandleConstants.candlesStorageKey)
                ?? UserDefaults.standard.data(forKey: CandleConstants.candlesStorageKey),
              let list = try? JSONDecoder().decode([PrayerCandle].self, from: data) else {
            return result
        }
        
        let now = Date()
        let active = list.filter { $0.litDate.addingTimeInterval($0.duration) > now }
        
        for candle in active {
            let name = candle.personName.trimmingCharacters(in: .whitespacesAndNewlines)
            let intentTitle = candle.intention.title(for: lang)
            let candleTitle = name.isEmpty ? intentTitle : name
            let timeRemaining = candle.remainingTimeText(for: lang)
            
            result.append(
                CandleAppEntity(
                    id: candle.id.uuidString,
                    title: "🕯️ \(candleTitle)",
                    subtitle: "\(intentTitle) • \(timeRemaining)"
                )
            )
        }
        return result
    }
    
    private func getLanguage() -> AppLanguage {
        if let langStr = AppGroupConstants.sharedString(forKey: "app_language"),
           let lang = AppLanguage(rawValue: langStr) {
            return lang
        }
        return .armenian
    }
}

// MARK: - Намерение конфигурации виджета свечи (WidgetConfigurationIntent)
@available(iOS 17.0, *)
struct SelectPrayerCandleIntent: WidgetConfigurationIntent {
    static var title: LocalizedStringResource = "Выбор свечи"
    static var description: LocalizedStringResource = "Выберите, какую зажженную свечу показывать в виджете."
    
    @Parameter(title: "Молитвенная свеча")
    var selectedCandle: CandleAppEntity?
}

// MARK: - Модель записи временной шкалы виджета свечи (PrayerCandleEntry)
struct PrayerCandleEntry: TimelineEntry {
    let date: Date
    let candle: PrayerCandle?
    let language: AppLanguage
    var burnProgress: Double = 0.0
}

// MARK: - Провайдер временной шкалы с поддержкой конфигурации (AppIntentTimelineProvider)
@available(iOS 17.0, *)
struct PrayerCandleAppIntentProvider: AppIntentTimelineProvider {
    typealias Entry = PrayerCandleEntry
    typealias Intent = SelectPrayerCandleIntent
    
    func placeholder(in context: Context) -> PrayerCandleEntry {
        let sample = PrayerCandle(
            personName: "Աննա",
            intention: .health,
            customPrayer: "Տէր, պահպանեա և օրհնեա զՔո ծառային:",
            tier: .rewarded,
            litDate: Date()
        )
        return PrayerCandleEntry(date: Date(), candle: sample, language: getSharedLanguage(), burnProgress: 0.15)
    }
    
    func snapshot(for configuration: SelectPrayerCandleIntent, in context: Context) async -> PrayerCandleEntry {
        let candle = resolveCandle(for: configuration) ?? placeholder(in: context).candle
        let progress = candle?.burnProgress(at: Date()) ?? 0.0
        return PrayerCandleEntry(date: Date(), candle: candle, language: getSharedLanguage(), burnProgress: progress)
    }
    
    func timeline(for configuration: SelectPrayerCandleIntent, in context: Context) async -> Timeline<PrayerCandleEntry> {
        let currentCandle = resolveCandle(for: configuration)
        let language = getSharedLanguage()
        let now = Date()
        
        var entries: [PrayerCandleEntry] = []
        
        if let candle = currentCandle {
            let expirationDate = candle.litDate.addingTimeInterval(candle.duration)
            if expirationDate > now {
                // Текущая запись со свежим расчетом таяния
                entries.append(PrayerCandleEntry(
                    date: now,
                    candle: candle,
                    language: language,
                    burnProgress: candle.burnProgress(at: now)
                ))
                
                // Промежуточные срезы каждые 15 минут для постепенного таяния свечи на экране
                let stepSeconds: TimeInterval = 900 // 15 минут
                var intermediate = now.addingTimeInterval(stepSeconds)
                var count = 0
                while intermediate < expirationDate && count < 40 {
                    entries.append(PrayerCandleEntry(
                        date: intermediate,
                        candle: candle,
                        language: language,
                        burnProgress: candle.burnProgress(at: intermediate)
                    ))
                    intermediate = intermediate.addingTimeInterval(stepSeconds)
                    count += 1
                }
                
                // Запись в момент угасания свечи (полностью растаяла)
                entries.append(PrayerCandleEntry(
                    date: expirationDate,
                    candle: nil,
                    language: language,
                    burnProgress: 1.0
                ))
            } else {
                entries.append(PrayerCandleEntry(date: now, candle: nil, language: language, burnProgress: 1.0))
            }
        } else {
            entries.append(PrayerCandleEntry(date: now, candle: nil, language: language, burnProgress: 0.0))
        }
        
        let nextUpdate = currentCandle != nil
            ? min(now.addingTimeInterval(900), currentCandle!.litDate.addingTimeInterval(currentCandle!.duration))
            : now.addingTimeInterval(900)
        
        return Timeline(entries: entries, policy: .after(nextUpdate))
    }
    
    private func resolveCandle(for configuration: SelectPrayerCandleIntent) -> PrayerCandle? {
        guard let data = AppGroupConstants.sharedData(forKey: CandleConstants.candlesStorageKey)
                ?? UserDefaults.standard.data(forKey: CandleConstants.candlesStorageKey),
              let list = try? JSONDecoder().decode([PrayerCandle].self, from: data) else {
            return nil
        }
        
        let now = Date()
        let litCandles = list.filter { $0.litDate.addingTimeInterval($0.duration) > now }
        guard !litCandles.isEmpty else { return nil }
        
        // 1. Если свеча выбрана в системной конфигурации конкретного виджета (через долгое нажатие)
        if let intentId = configuration.selectedCandle?.id, intentId != "latest" {
            if let match = litCandles.first(where: { $0.id.uuidString == intentId }) {
                return match
            }
        }
        
        // 2. Если свеча выбрана пользователем в самом приложении (в Настройках или в Притворе)
        if let appSelectedId = AppGroupConstants.sharedString(forKey: CandleConstants.selectedWidgetCandleKey),
           appSelectedId != "latest" {
            if let match = litCandles.first(where: { $0.id.uuidString == appSelectedId }) {
                return match
            }
        }
        
        // 3. По умолчанию — последняя зажженная активная свеча
        return litCandles.first
    }
    
    private func getSharedLanguage() -> AppLanguage {
        if let langStr = AppGroupConstants.sharedString(forKey: "app_language"),
           let lang = AppLanguage(rawValue: langStr) {
            return lang
        }
        return .armenian
    }
}

// MARK: - Главное представление виджета свечи (PrayerCandleWidgetEntryView)
struct PrayerCandleWidgetEntryView: View {
    @Environment(\.widgetFamily) var family
    let entry: PrayerCandleEntry
    
    var body: some View {
        Group {
            switch family {
            case .accessoryCircular:
                CandleAccessoryCircularView(entry: entry)
            case .accessoryRectangular:
                CandleAccessoryRectangularView(entry: entry)
            case .accessoryInline:
                CandleAccessoryInlineView(entry: entry)
            case .systemSmall:
                CandleSystemSmallView(entry: entry)
            case .systemMedium:
                CandleSystemMediumView(entry: entry)
            case .systemLarge:
                CandleSystemLargeView(entry: entry)
            default:
                CandleSystemSmallView(entry: entry)
            }
        }
        .widgetBackground(Color(hex: "090A0F"))
        .widgetURL(URL(string: "armenianbible://sanctuary"))
    }
}

// MARK: - 1. Экран блокировки: Круглый виджет (Accessory Circular)
struct CandleAccessoryCircularView: View {
    let entry: PrayerCandleEntry
    
    var body: some View {
        if let candle = entry.candle, candle.isLit {
            let progress = max(0.0, min(1.0, 1.0 - entry.burnProgress))
            let remaining = candle.expirationDate.timeIntervalSince(Date())
            Gauge(value: progress, in: 0...1) {
                Image(systemName: "flame.fill")
            } currentValueLabel: {
                if remaining < 3600 {
                    Text("\(max(1, Int(ceil(remaining / 60.0))))m")
                        .font(.system(size: 9, weight: .bold, design: .rounded))
                } else {
                    Text("\(candle.hoursRemaining)h")
                        .font(.system(size: 9, weight: .bold, design: .rounded))
                }
            }
            .gaugeStyle(.accessoryCircularCapacity)
            .tint(Color(hex: "F59E0B"))
        } else {
            ZStack {
                AccessoryWidgetBackground()
                VStack(spacing: 1) {
                    Image(systemName: "flame")
                        .font(.system(size: 16))
                    Text(entry.language == .armenian ? "Մոմ" : (entry.language == .russian ? "Свеча" : "Vigil"))
                        .font(.system(size: 8, weight: .bold))
                }
            }
        }
    }
}

// MARK: - 2. Экран блокировки: Прямоугольный виджет (Accessory Rectangular)
struct CandleAccessoryRectangularView: View {
    let entry: PrayerCandleEntry
    
    var body: some View {
        if let candle = entry.candle, candle.isLit {
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 4) {
                    Image(systemName: "flame.fill")
                        .font(.system(size: 11))
                    Text(candle.personName.isEmpty ? candle.intention.title(for: entry.language) : candle.personName)
                        .font(.system(size: 13, weight: .bold, design: .serif))
                        .lineLimit(1)
                }
                
                HStack(spacing: 4) {
                    Text(candle.intention.title(for: entry.language))
                        .font(.system(size: 10, weight: .medium))
                    Text("•")
                        .font(.system(size: 9))
                    Text(candle.expirationDate, style: .timer)
                        .font(.system(size: 10, weight: .bold, design: .monospaced))
                }
                .opacity(0.85)
                
                // Тонкий индикатор остатка воска свечи
                GeometryReader { geo in
                    ZStack(alignment: .leading) {
                        Capsule()
                            .fill(Color.white.opacity(0.18))
                            .frame(height: 2)
                        Capsule()
                            .fill(Color(hex: "F59E0B"))
                            .frame(width: max(2, geo.size.width * CGFloat(1.0 - entry.burnProgress)), height: 2)
                    }
                }
                .frame(height: 2)
                .padding(.vertical, 1)
                
                // Молитву видно без разблокировки только с разрешения человека
                if AppGroupConstants.sharedBool(forKey: CandleConstants.showPrayerOnLockKey) {
                    Text(prayerSummary(for: candle, language: entry.language))
                        .font(.system(size: 9))
                        .opacity(0.65)
                        .lineLimit(1)
                        .privacySensitive()
                }
            }
        } else {
            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 4) {
                    Image(systemName: "flame")
                        .font(.system(size: 12))
                    Text(entry.language == .armenian ? "Տաճարային Մոմ" : (entry.language == .russian ? "Храмовая Свеча" : "Sanctuary Candle"))
                        .font(.system(size: 12, weight: .bold, design: .serif))
                }
                Text(entry.language == .armenian ? "Վառեք մոմ սրտի լռության մեջ" : (entry.language == .russian ? "Зажгите свечу в притворе" : "Light a candle in sanctuary"))
                    .font(.system(size: 10))
                    .opacity(0.75)
            }
        }
    }
}

// MARK: - 3. Экран блокировки: Строка над часами (Accessory Inline)
struct CandleAccessoryInlineView: View {
    let entry: PrayerCandleEntry
    
    var body: some View {
        if let candle = entry.candle, candle.isLit {
            let name = candle.personName.isEmpty ? candle.intention.title(for: entry.language) : candle.personName
            ViewThatFits {
                HStack(spacing: 3) {
                    Text("🕯️ \(name):")
                    Text(candle.expirationDate, style: .timer)
                }
                Text("🕯️ \(name)")
            }
        } else {
            Text(entry.language == .armenian ? "🕯️ Տաճարային Մոմ" : (entry.language == .russian ? "🕯️ Храмовая Свеча" : "🕯️ Sacred Vigil"))
        }
    }
}

// MARK: - 4. Главный экран: Квадратный виджет (System Small)
struct CandleSystemSmallView: View {
    let entry: PrayerCandleEntry
    
    var body: some View {
        ZStack {
            Color(hex: "090A0F")
            
            RadialGradient(
                colors: [
                    Color(hex: "F59E0B").opacity(entry.candle != nil ? 0.35 : 0.08),
                    Color(hex: "D97706").opacity(entry.candle != nil ? 0.12 : 0.03),
                    Color.clear
                ],
                center: .top,
                startRadius: 10,
                endRadius: 90
            )
            
            if let candle = entry.candle, candle.isLit {
                VStack(spacing: 5) {
                    WidgetWaxCandleView(tier: candle.tier, isLit: true, burnProgress: entry.burnProgress)
                        .padding(.top, 4)
                    
                    Text(candle.personName.isEmpty ? candle.intention.title(for: entry.language) : candle.personName)
                        .font(.system(size: 13, weight: .bold, design: .serif))
                        .foregroundColor(.white)
                        .lineLimit(1)
                        .padding(.horizontal, 6)
                    
                    HStack(spacing: 3) {
                        Image(appSymbol: candle.intention.icon, size: 8)
                            .font(.system(size: 8))
                        Text(candle.intention.title(for: entry.language))
                            .font(.system(size: 9, weight: .medium))
                    }
                    .foregroundColor(Color(hex: "F59E0B"))
                    .lineLimit(1)
                    
                    HStack(spacing: 4) {
                        Text("⏳")
                            .font(.system(size: 8))
                        Text(candle.expirationDate, style: .timer)
                            .font(.system(size: 10, weight: .bold, design: .monospaced))
                    }
                    .foregroundColor(.white.opacity(0.85))
                    .padding(.horizontal, 8)
                    .padding(.vertical, 2.5)
                    .background(Color.white.opacity(0.08))
                    .clipShape(Capsule())
                    .padding(.bottom, 4)
                }
            } else {
                VStack(spacing: 7) {
                    Image(systemName: "flame")
                        .font(.system(size: 28))
                        .foregroundColor(Color(hex: "F59E0B").opacity(0.55))
                    
                    Text(entry.language == .armenian ? "Տաճարային Մոմ" : (entry.language == .russian ? "Храмовая Свеча" : "Sanctuary Candle"))
                        .font(.system(size: 13, weight: .bold, design: .serif))
                        .foregroundColor(.white)
                    
                    Text(entry.language == .armenian ? "Վառեք մոմ սրտի լռության մեջ" : (entry.language == .russian ? "Зажгите свечу в тишине сердца" : "Light a candle in silent prayer"))
                        .font(.system(size: 10))
                        .foregroundColor(.white.opacity(0.65))
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 8)
                    
                    HStack(spacing: 4) {
                        Text(entry.language == .armenian ? "Վառել" : (entry.language == .russian ? "Зажечь" : "Light"))
                            .font(.system(size: 11, weight: .bold, design: .serif))
                        Image(systemName: "sparkles")
                            .font(.system(size: 9))
                    }
                    .foregroundColor(.black)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 4.5)
                    .background(
                        LinearGradient(
                            colors: [Color(hex: "FDE68A"), Color(hex: "F59E0B")],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                    .clipShape(Capsule())
                }
                .padding(8)
            }
        }
    }
}

// MARK: - 5. Главный экран: Средний виджет (System Medium)
struct CandleSystemMediumView: View {
    let entry: PrayerCandleEntry
    
    var body: some View {
        ZStack {
            Color(hex: "090A0F")
            
            HStack(spacing: 14) {
                // Левая колонка со свечой
                ZStack {
                    RadialGradient(
                        colors: [
                            Color(hex: "F59E0B").opacity(entry.candle != nil ? 0.38 : 0.08),
                            Color.clear
                        ],
                        center: .top,
                        startRadius: 8,
                        endRadius: 75
                    )
                    
                    VStack(spacing: 5) {
                        if let candle = entry.candle, candle.isLit {
                            WidgetWaxCandleView(tier: candle.tier, isLit: true, burnProgress: entry.burnProgress)
                                .padding(.top, 2)
                            
                            HStack(spacing: 3) {
                                Text("⏳")
                                    .font(.system(size: 7))
                                Text(candle.expirationDate, style: .timer)
                                    .font(.system(size: 9, weight: .bold, design: .monospaced))
                            }
                            .foregroundColor(.white.opacity(0.85))
                            .padding(.horizontal, 6)
                            .padding(.vertical, 2.5)
                            .background(Color.white.opacity(0.08))
                            .clipShape(Capsule())
                        } else {
                            Image(systemName: "flame")
                                .font(.system(size: 34))
                                .foregroundColor(Color(hex: "F59E0B").opacity(0.45))
                                .padding(.top, 10)
                            
                            Text(entry.language == .armenian ? "Մոմավառություն" : (entry.language == .russian ? "Притвор" : "Sanctuary"))
                                .font(.system(size: 11, weight: .bold, design: .serif))
                                .foregroundColor(.white.opacity(0.6))
                        }
                    }
                }
                .frame(width: 82)
                
                // Вертикальный разделитель
                Rectangle()
                    .fill(Color.white.opacity(0.08))
                    .frame(width: 1)
                    .padding(.vertical, 14)
                
                // Правая колонка с молитвой и именем
                VStack(alignment: .leading, spacing: 6) {
                    if let candle = entry.candle, candle.isLit {
                        HStack {
                            Text(candle.personName.isEmpty ? candle.intention.title(for: entry.language) : candle.personName)
                                .font(.system(size: 16, weight: .bold, design: .serif))
                                .foregroundColor(.white)
                                .lineLimit(1)
                            
                            Spacer()
                            
                            HStack(spacing: 3) {
                                Image(appSymbol: candle.intention.icon, size: 8)
                                    .font(.system(size: 8))
                                Text(candle.intention.title(for: entry.language))
                                    .font(.system(size: 9, weight: .bold))
                            }
                            .foregroundColor(Color(hex: "F59E0B"))
                            .padding(.horizontal, 6)
                            .padding(.vertical, 2.5)
                            .background(Color(hex: "F59E0B").opacity(0.12))
                            .clipShape(Capsule())
                        }
                        
                        Text(prayerSummary(for: candle, language: entry.language))
                            .font(.system(size: 11.5, weight: .medium, design: .serif))
                            .foregroundColor(.white.opacity(0.85))
                            .lineSpacing(3)
                            .lineLimit(3)
                            // Когда устройство заблокировано, система закрывает текст молитвы (StandBy, экран блокировки)
                            .privacySensitive()
                        
                        Spacer(minLength: 0)
                        
                        HStack {
                            Text(entry.language == .armenian ? "Տաճարային Աղոթք" : (entry.language == .russian ? "Храмовая Молитва" : "Sanctuary Vigil"))
                                .font(.system(size: 9, weight: .bold, design: .monospaced))
                                .foregroundColor(.white.opacity(0.4))
                            
                            Spacer()
                            
                            HStack(spacing: 3) {
                                Text(entry.language == .armenian ? "Բացել" : (entry.language == .russian ? "Открыть" : "Open"))
                                    .font(.system(size: 10, weight: .bold))
                                Image(systemName: "chevron.right")
                                    .font(.system(size: 8))
                            }
                            .foregroundColor(Color(hex: "F59E0B"))
                        }
                    } else {
                        VStack(alignment: .leading, spacing: 6) {
                            Text(entry.language == .armenian ? "Տաճարային Մոմավառություն" : (entry.language == .russian ? "Храмовая Молитва и Свечи" : "Sacred Sanctuary & Vigil"))
                                .font(.system(size: 15, weight: .bold, design: .serif))
                                .foregroundColor(.white)
                            
                            Text(entry.language == .armenian ? "Վառեք մոմ սրտի լռության մեջ՝ աղոթելով հարազատների առողջության, խաղաղության համար:" : (entry.language == .russian ? "Зажгите свечу в благоговейной тишине сердца о здравии и мире близких." : "Light a vigil candle in quiet prayer for loved ones and peace."))
                                .font(.system(size: 11))
                                .foregroundColor(.white.opacity(0.75))
                                .lineLimit(2)
                            
                            Spacer()
                            
                            HStack(spacing: 6) {
                                Image(systemName: "flame.fill")
                                    .font(.system(size: 11))
                                Text(entry.language == .armenian ? "Վառել Մոմ" : (entry.language == .russian ? "Зажечь свечу" : "Light Candle"))
                                    .font(.system(size: 12, weight: .bold, design: .serif))
                            }
                            .foregroundColor(.black)
                            .padding(.horizontal, 14)
                            .padding(.vertical, 6)
                            .background(
                                LinearGradient(
                                    colors: [Color(hex: "FDE68A"), Color(hex: "F59E0B")],
                                    startPoint: .topLeading,
                                    endPoint: .bottomTrailing
                                )
                            )
                            .clipShape(Capsule())
                        }
                    }
                }
                .padding(.trailing, 14)
                .padding(.vertical, 12)
            }
        }
    }
}

// MARK: - Большой виджет: молитва на пергаменте (картинка листа из приложения)
struct CandleSystemLargeView: View {
    let entry: PrayerCandleEntry

    private var pageImage: UIImage? {
        guard let candle = entry.candle, candle.isLit, let file = candle.pageImageFile,
              let data = AppGroupConstants.sharedFile(named: file) else { return nil }
        return UIImage(data: data)
    }

    var body: some View {
        if let candle = entry.candle, candle.isLit, let image = pageImage {
            ZStack(alignment: .bottom) {
                Color(hex: "090A0F")

                Image(uiImage: image)
                    .resizable()
                    .scaledToFill()
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
                    .clipped()
                    .privacySensitive()

                // Полоса внизу: чья свеча и сколько ей гореть
                HStack(spacing: 8) {
                    Image(systemName: "flame.fill")
                        .font(.system(size: 13))
                        .foregroundColor(Color(hex: "F59E0B"))
                    Text(candle.personName.isEmpty ? candle.intention.title(for: entry.language) : candle.personName)
                        .font(.system(size: 14, weight: .bold, design: .serif))
                        .foregroundColor(.white)
                        .lineLimit(1)
                    Spacer(minLength: 6)
                    HStack(spacing: 3) {
                        Text("⏳")
                            .font(.system(size: 9))
                        Text(candle.expirationDate, style: .timer)
                            .font(.system(size: 11, weight: .bold, design: .monospaced))
                    }
                    .foregroundColor(.white.opacity(0.9))
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 10)
                .frame(maxWidth: .infinity)
                .background(
                    LinearGradient(
                        colors: [Color.black.opacity(0), Color.black.opacity(0.82)],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                )
            }
        } else {
            // У свечи нет листа (она зажжена до этого обновления): обычная раскладка
            CandleSystemMediumView(entry: entry)
        }
    }
}

// MARK: - Детализированная восковая свеча для снимка виджета (WidgetWaxCandleView)
struct WidgetWaxCandleView: View {
    let tier: CandleTier
    let isLit: Bool
    var burnProgress: Double = 0.0
    
    var body: some View {
        let progress = max(0.0, min(1.0, burnProgress))
        let baseHeight: CGFloat = 36
        let minHeight: CGFloat = 10
        let currentHeight: CGFloat = max(minHeight, baseHeight - (CGFloat(progress) * (baseHeight - minHeight)))
        let totalContainerHeight: CGFloat = 66
        
        VStack(spacing: 0) {
            Spacer(minLength: 0)
            
            // Огонь и фитиль (опускаются по мере таяния воска)
            if isLit {
                let flameScale = progress > 0.95 ? max(0.4, (1.0 - progress) / 0.05) : 1.0
                ZStack(alignment: .bottom) {
                    Circle()
                        .fill(
                            RadialGradient(
                                colors: [Color(hex: "F59E0B").opacity(0.6 * flameScale), Color.clear],
                                center: .center,
                                startRadius: 1,
                                endRadius: 14 * flameScale
                            )
                        )
                        .frame(width: 26 * flameScale, height: 26 * flameScale)
                        .offset(y: -4)
                    
                    Capsule()
                        .fill(Color(hex: "1F2937"))
                        .frame(width: 1.5, height: 5)
                        .offset(y: 2)
                    
                    Capsule()
                        .fill(Color(hex: "60A5FA").opacity(0.85))
                        .frame(width: 4 * flameScale, height: 4 * flameScale)
                        .offset(y: -1)
                    
                    Image(systemName: "flame.fill")
                        .font(.system(size: 18 * flameScale, weight: .bold))
                        .foregroundStyle(
                            LinearGradient(
                                colors: [Color(hex: "FFFBEB"), Color(hex: "FEF08A"), Color(hex: "F59E0B"), Color(hex: "EA580C")],
                                startPoint: .top,
                                endPoint: .bottom
                            )
                        )
                        .shadow(color: Color(hex: "F59E0B").opacity(0.6 * flameScale), radius: 4)
                    
                    Image(systemName: "flame.fill")
                        .font(.system(size: 9 * flameScale, weight: .black))
                        .foregroundStyle(Color.white)
                        .offset(y: -1)
                }
                .frame(height: 20)
                .offset(y: 4)
                .zIndex(2)
            } else {
                Capsule()
                    .fill(Color(hex: "4B5563"))
                    .frame(width: 1.5, height: 6)
                    .offset(y: 3)
            }
            
            // Восковой столбик свечи с наплывами
            ZStack(alignment: .top) {
                // Восковой мениск
                Capsule()
                    .fill(Color(hex: "FEF9C3"))
                    .frame(width: 14, height: 3)
                    .zIndex(2)
                
                // Тело восковой свечи с динамической высотой таяния
                RoundedRectangle(cornerRadius: 2)
                    .fill(
                        LinearGradient(
                            colors: [
                                Color(hex: "FEF08A"),
                                Color(hex: "FDE047"),
                                Color(hex: "F59E0B"),
                                Color(hex: "D97706"),
                                Color(hex: "92400E")
                            ],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    )
                    .frame(width: 14, height: currentHeight)
                    .overlay(
                        HStack {
                            LinearGradient(
                                colors: [Color.clear, Color.white.opacity(0.35), Color.clear],
                                startPoint: .leading,
                                endPoint: .trailing
                            )
                            .frame(width: 4)
                            .offset(x: 2)
                            Spacer()
                        }
                    )
                
                // Капля воска слева
                if progress > 0.18 {
                    let dripLength = min(currentHeight * 0.7, 12.0 * CGFloat(progress))
                    Capsule()
                        .fill(Color(hex: "FEF08A"))
                        .frame(width: 2.2, height: dripLength)
                        .offset(x: -7, y: 3)
                }
                
                // Капля воска справа
                if progress > 0.42 {
                    let dripLength = min(currentHeight * 0.5, 9.0 * CGFloat(progress))
                    Capsule()
                        .fill(Color(hex: "FDE047"))
                        .frame(width: 2.0, height: dripLength)
                        .offset(x: 7, y: 5)
                }
            }
            .zIndex(1)
            
            // Основание подсвечника и расширяющаяся лужица расплавленного воска
            ZStack {
                if progress > 0.10 {
                    let poolWidth = 14 + (CGFloat(progress) * 16)
                    Capsule()
                        .fill(
                            LinearGradient(
                                colors: [Color(hex: "FEF08A").opacity(0.85), Color(hex: "F59E0B").opacity(0.9)],
                                startPoint: .top,
                                endPoint: .bottom
                            )
                        )
                        .frame(width: poolWidth, height: 3.5)
                        .offset(y: -1)
                        .zIndex(2)
                }
                
                VStack(spacing: 0) {
                    Capsule()
                        .fill(
                            LinearGradient(
                                colors: [Color(hex: "FDE68A"), Color(hex: "D97706"), Color(hex: "78350F")],
                                startPoint: .leading,
                                endPoint: .trailing
                            )
                        )
                        .frame(width: 22, height: 2.5)
                    
                    Capsule()
                        .fill(
                            LinearGradient(
                                colors: [Color(hex: "D97706"), Color(hex: "92400E"), Color(hex: "451A03")],
                                startPoint: .top,
                                endPoint: .bottom
                            )
                        )
                        .frame(width: 32, height: 3.5)
                }
            }
        }
        .frame(height: totalContainerHeight, alignment: .bottom)
    }
}

// MARK: - Вспомогательные функции
private func prayerSummary(for candle: PrayerCandle, language: AppLanguage) -> String {
    if let custom = candle.customPrayer, !custom.isEmpty {
        return custom
    }
    return candle.intention.defaultPrayer(for: language)
}

// MARK: - Конфигурация виджета (Widget Definition)
@available(iOS 17.0, *)
struct PrayerCandleWidget: Widget {
    let kind: String = "PrayerCandleWidget"
    
    var body: some WidgetConfiguration {
        AppIntentConfiguration(kind: kind, intent: SelectPrayerCandleIntent.self, provider: PrayerCandleAppIntentProvider()) { entry in
            PrayerCandleWidgetEntryView(entry: entry)
        }
        .configurationDisplayName("Տաճարային Մոմ • Храмовая Свеча")
        .description("Վառվող մոմի և աղոթքի վիջեթ • Виджет горящей свечи и молитвы")
        .supportedFamilies([
            .systemSmall,
            .systemMedium,
            .systemLarge,
            .accessoryCircular,
            .accessoryRectangular,
            .accessoryInline
        ])
        .disableContentMarginsIfNeeded()
    }
}
