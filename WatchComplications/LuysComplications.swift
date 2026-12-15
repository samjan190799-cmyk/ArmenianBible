import WidgetKit
import SwiftUI

// MARK: - Окошки для циферблата Apple Watch
// Два окошка: «Стих дня» (круглое, прямоугольное, строка и угловое) и «Молитва» (круглое, строка и угловое).
// Свой циферблат стороннее приложение нарисовать не может, поэтому приложение даёт только окошки,
// а время, дату и фон человек выбирает сам в приложении Watch на телефоне.
// Язык берётся из настроек часов: у окошек нет доступа к выбору языка внутри приложения для часов.

@main
struct LuysComplicationsBundle: WidgetBundle {
    var body: some Widget {
        LuysVerseComplication()
        LuysPrayerComplication()
    }
}

/// Подписи окошек в галерее циферблата: на языке часов
private enum ComplicationText {
    static var verseTitle: String { WatchTitles.verse(AppLanguage.fromSystemSettings) }
    static var prayerTitle: String { WatchTitles.prayer(AppLanguage.fromSystemSettings) }
}

// MARK: - Стих дня

struct VerseEntry: TimelineEntry {
    let date: Date
    let verse: BibleVerse
    let language: AppLanguage
}

/// Стих меняется в полночь по местному времени, как в приложении для часов (тот же `WatchDailyVerse`).
/// В расписание сразу кладётся следующий день и день после него: если система обновит окошко с опозданием, стих всё равно будет верным
struct VerseProvider: TimelineProvider {
    func placeholder(in context: Context) -> VerseEntry {
        entry(for: Date())
    }

    func getSnapshot(in context: Context, completion: @escaping (VerseEntry) -> Void) {
        completion(entry(for: Date()))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<VerseEntry>) -> Void) {
        let now = Date()
        let calendar = Calendar.current
        let midnight = calendar.startOfDay(for: now)
        var entries = [entry(for: now)]
        for offset in 1...2 {
            if let start = calendar.date(byAdding: .day, value: offset, to: midnight) {
                // Через минуту после полуночи: ровно в полночь отрезок суток ещё может считаться прошлым
                let verse = WatchDailyVerse.verse(on: start.addingTimeInterval(60))
                entries.append(VerseEntry(date: start, verse: verse, language: AppLanguage.fromSystemSettings))
            }
        }
        completion(Timeline(entries: entries, policy: .atEnd))
    }

    private func entry(for date: Date) -> VerseEntry {
        VerseEntry(date: date, verse: WatchDailyVerse.verse(on: date), language: AppLanguage.fromSystemSettings)
    }
}

struct VerseComplicationView: View {
    @Environment(\.widgetFamily) private var family
    let entry: VerseEntry

    private var reference: String { entry.verse.reference(for: entry.language) }
    private var text: String { entry.verse.text(for: entry.language) }

    /// «Иоанна 3:16» → «3:16»: название книги в круглое окошко не помещается
    private var chapterAndVerse: String {
        if let last = reference.split(separator: " ").last, last.contains(":") {
            return String(last)
        }
        return reference
    }

    var body: some View {
        Group {
            switch family {
            case .accessoryRectangular:
                rectangular
            case .accessoryInline:
                inline
            case .accessoryCorner:
                corner
            default:
                circular
            }
        }
        .widgetURL(URL(string: "luys://verse"))
    }

    private var circular: some View {
        ZStack {
            AccessoryWidgetBackground()
            VStack(spacing: 1) {
                Image(systemName: "book.fill")
                    .font(.system(size: 16, weight: .semibold))
                    .widgetAccentable()
                Text(chapterAndVerse)
                    .font(.system(size: 13, weight: .semibold, design: .rounded))
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
            }
            .padding(.horizontal, 4)
        }
    }

    private var rectangular: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(reference)
                .font(.system(size: 12, weight: .semibold))
                .lineLimit(1)
                .minimumScaleFactor(0.7)
                .widgetAccentable()
            Text(text)
                .font(.system(size: 14, design: .serif))
                .multilineTextAlignment(.leading)
                .lineLimit(3)
                .minimumScaleFactor(0.6)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var inline: some View {
        Text("\(reference) · \(text)")
            .lineLimit(1)
    }

    private var corner: some View {
        Image(systemName: "book.fill")
            .font(.system(size: 22, weight: .semibold))
            .widgetAccentable()
            .widgetLabel {
                Text(reference)
            }
    }
}

struct LuysVerseComplication: Widget {
    let kind = "LuysVerseComplication"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: VerseProvider()) { entry in
            VerseComplicationView(entry: entry)
                .containerBackground(for: .widget) { Color.clear }
        }
        .configurationDisplayName(ComplicationText.verseTitle)
        .supportedFamilies([.accessoryCircular, .accessoryRectangular, .accessoryInline, .accessoryCorner])
    }
}

// MARK: - Молитва

struct PrayerEntry: TimelineEntry {
    let date: Date
}

/// У окошка молитвы нет меняющегося текста: оно открывает в приложении для часов экран молитвы
struct PrayerProvider: TimelineProvider {
    func placeholder(in context: Context) -> PrayerEntry {
        PrayerEntry(date: Date())
    }

    func getSnapshot(in context: Context, completion: @escaping (PrayerEntry) -> Void) {
        completion(PrayerEntry(date: Date()))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<PrayerEntry>) -> Void) {
        completion(Timeline(entries: [PrayerEntry(date: Date())], policy: .never))
    }
}

struct PrayerComplicationView: View {
    @Environment(\.widgetFamily) private var family

    var body: some View {
        Group {
            switch family {
            case .accessoryInline:
                Label(ComplicationText.prayerTitle, systemImage: "hands.sparkles.fill")
            case .accessoryCorner:
                Image(systemName: "hands.sparkles.fill")
                    .font(.system(size: 22, weight: .semibold))
                    .widgetAccentable()
                    .widgetLabel {
                        Text(ComplicationText.prayerTitle)
                    }
            default:
                ZStack {
                    AccessoryWidgetBackground()
                    Image(systemName: "hands.sparkles.fill")
                        .font(.system(size: 22, weight: .semibold))
                        .widgetAccentable()
                }
            }
        }
        .widgetURL(URL(string: "luys://prayer"))
    }
}

struct LuysPrayerComplication: Widget {
    let kind = "LuysPrayerComplication"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: PrayerProvider()) { _ in
            PrayerComplicationView()
                .containerBackground(for: .widget) { Color.clear }
        }
        .configurationDisplayName(ComplicationText.prayerTitle)
        .supportedFamilies([.accessoryCircular, .accessoryInline, .accessoryCorner])
    }
}
