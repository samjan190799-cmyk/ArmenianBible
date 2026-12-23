import SwiftUI

// MARK: - Полоса «Сегодня»
// Стоит на Главной сразу под стихом: где человек остановился в Библии, молитва этого часа и что сегодня
// в церковном календаре. Поэтому подсказки в шапке (HomeHints.swift) об этих трёх местах не напоминают.

/// Ячейка полосы: маленькая ниша со значком, название и подпись
private struct HomeTodayItem: Identifiable {
    enum Icon {
        case symbol(String)
        /// Рыба: знак поста
        case fish
    }

    let id: String
    let icon: Icon
    /// Краска ниши вверху и внизу
    let pigment: (top: UInt32, bottom: UInt32)
    let title: String
    let caption: String
    let target: HomeHintTarget
}

struct HomeTodayStrip: View {
    let language: AppLanguage
    let onOpen: (HomeHintTarget) -> Void

    @ObservedObject private var manager = BibleManager.shared
    @ObservedObject private var prayers = PrayerHoursStore.shared
    @Environment(\.scenePhase) private var scenePhase
    /// По ширине ячейки подбирается кегль: длинное слово не должно рваться посередине
    @State private var width: CGFloat = min(UIScreen.main.bounds.width, 680) - 40

    private static let sideMargin: CGFloat = 4
    private static let cellMargin: CGFloat = 5

    private var textWidth: CGFloat {
        max(60, (width - Self.sideMargin * 2 - 2) / 3 - Self.cellMargin * 2)
    }

    var body: some View {
        // Молитва часа и праздник меняются сами, пока Главная открыта
        TimelineView(.everyMinute) { _ in
            strip(at: Date())
        }
        .paperSheet(cornerRadius: HomeSectionCard.cornerRadius)
        .background(
            GeometryReader { proxy in
                Color.clear
                    .onAppear { width = proxy.size.width }
                    .onChange(of: proxy.size.width) { width = $0 }
            }
        )
        .padding(.horizontal, 20)
        .onAppear { prayers.refresh() }
        .onChange(of: scenePhase) { phase in
            // Вернулись в приложение на следующий день: вчерашние отметки о молитве уже не в счёт
            if phase == .active { prayers.refresh() }
        }
    }

    private func strip(at now: Date) -> some View {
        HStack(spacing: 0) {
            cell(readingItem)
            divider
            cell(prayerItem(at: now))
            divider
            cell(calendarItem(at: now))
        }
        .padding(.horizontal, Self.sideMargin)
        // Все ячейки и черты между ними одной высоты, по самой высокой
        .fixedSize(horizontal: false, vertical: true)
    }

    private var divider: some View {
        Rectangle()
            .fill(Paper.hairline)
            .frame(width: 1)
            .padding(.vertical, 14)
    }

    private func cell(_ item: HomeTodayItem) -> some View {
        Button {
            Funnel.track("feature_used", ["feature": "today_\(item.id)"])
            onOpen(item.target)
        } label: {
            VStack(spacing: 0) {
                HomeTodayNiche(icon: item.icon, pigment: item.pigment)
                Text(item.title)
                    .font(PaperFont.font(size: HomeTodayText.size(for: item.title, width: textWidth), weight: .semibold))
                    .foregroundColor(Paper.ink)
                    .lineLimit(5)
                    .minimumScaleFactor(0.8)
                    .padding(.top, 8)
                Text(item.caption)
                    .font(PaperFont.font(size: 11))
                    .foregroundColor(Paper.inkSecondary)
                    .lineLimit(2)
                    .minimumScaleFactor(0.85)
                    .padding(.top, 2)
            }
            .multilineTextAlignment(.center)
            .padding(.horizontal, Self.cellMargin)
            .padding(.top, 14)
            .padding(.bottom, 13)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            .contentShape(Rectangle())
        }
        .buttonStyle(FluidSpringButtonStyle(scaleDown: 0.95))
    }

    // MARK: Что в ячейках

    /// Место, где остановились; пока Библию не открывали, просто Библия
    private var readingItem: HomeTodayItem {
        let blue: (top: UInt32, bottom: UInt32) = (0x24488A, 0x15294F)
        guard let last = manager.readingProgress.lastLocation, let book = ScriptureReferenceParser.book(id: last.bookId) else {
            return HomeTodayItem(
                id: "reading", icon: .symbol("book"), pigment: blue,
                title: "tab_bible".localized(for: language),
                caption: "button_read_bible".localized(for: language),
                target: .bible
            )
        }
        let name = language.pick(hy: book.nameHy, ru: book.nameRu, en: book.nameEn)
        return HomeTodayItem(
            id: "reading", icon: .symbol("book"), pigment: blue,
            title: "\(name) \(last.chapter)",
            caption: language.pick(hy: "Շարունակել ընթերցումը", ru: "Продолжить чтение", en: "Continue reading"),
            target: .reading(bookId: last.bookId, chapter: last.chapter, verse: last.verse)
        )
    }

    /// Молитва этого часа: пора молиться, уже помолились или с какого времени откроется
    private func prayerItem(at now: Date) -> HomeTodayItem {
        let hour = PrayerHour.current(at: now)
        let caption: String
        if !prayers.isOpen(hour, at: now) {
            caption = PrayerHour.opensFromText(prayers.openingMinutes(for: hour), language: language)
        } else if prayers.doneToday.contains(hour), let done = prayers.doneText(for: language) {
            caption = done
        } else {
            caption = language.pick(hy: "Աղոթքի ժամն է", ru: "Время молитвы", en: "Time to pray")
        }
        return HomeTodayItem(
            id: "prayer", icon: .symbol(hour.outlineSymbol), pigment: (0x8A3A2E, 0x4A1A16),
            title: hour.title(for: language),
            caption: caption,
            target: .prayerHours
        )
    }

    /// Праздник сегодня, иначе пост, иначе ближайший великий праздник
    private func calendarItem(at now: Date) -> HomeTodayItem {
        let day = HomeFeastDay.at(now)
        var icon = HomeTodayItem.Icon.symbol("calendar")
        var title = "church_calendar_title".localized(for: language)
        var caption = "ai_history_today".localized(for: language)
        if let feast = day.feast {
            title = feast.title(for: language)
        } else if let fast = day.fast {
            icon = .fish
            title = fast.kind.title(for: language)
        } else if let next = day.next {
            title = next.feast.title(for: language)
            caption = next.daysLeft == 1
                ? "days_left_tomorrow".localized(for: language)
                : String(format: "days_left_in".localized(for: language), next.daysLeft)
        }
        return HomeTodayItem(
            id: "calendar", icon: icon, pigment: (0x2C5646, 0x173027),
            title: HomeTodayText.short(title, width: textWidth),
            caption: caption,
            target: .calendar
        )
    }
}

// MARK: - День церковного календаря
/// Праздник, пост и ближайший великий праздник. Считается один раз в сутки: нужен и полосе, и карточке календаря
struct HomeFeastDay {
    let feast: ArmenianChurchFeast?
    /// Обычный или спорный день: nil, ничего не утверждаем
    let fast: ChurchFastDay?
    let next: (feast: ArmenianChurchFeast, daysLeft: Int)?

    /// Праздник сегодня, иначе пост; в обычный день nil
    func title(for language: AppLanguage) -> String? {
        feast?.title(for: language) ?? fast?.kind.title(for: language)
    }

    private static var counted: (day: Date, value: HomeFeastDay)?

    static func at(_ now: Date = Date()) -> HomeFeastDay {
        let day = ChurchCalendarService.gregorian.startOfDay(for: now)
        if let counted, counted.day == day { return counted.value }
        let calendar = ChurchCalendarService.shared
        let value = HomeFeastDay(
            feast: calendar.todayFeast(from: now),
            fast: calendar.fastDay(on: now),
            next: calendar.nextDaghavarFeast(from: now)
        )
        counted = (day, value)
        return value
    }
}

// MARK: - Короткие имена праздников
/// Полные имена длинные («Սուրբ Ծնունդ և Աստվածահայտնություն»), а на Главной места на них мало
enum HomeFeastName {
    /// Без пояснения в скобках и без «и Богоявление»
    static func brief(_ title: String) -> String {
        withoutTheophany(withoutNote(title))
    }

    /// «Պայծառակերպություն (Վարդավառ)» → «Պայծառակերպություն»
    static func withoutNote(_ title: String) -> String {
        guard let range = noteRange(in: title) else { return title }
        let before = title[..<range.lowerBound].trimmingCharacters(in: .whitespaces)
        let after = title[range.upperBound...].trimmingCharacters(in: .whitespaces)
        return after.isEmpty ? before : before + " " + after
    }

    /// Само пояснение: «Վարդավառ»
    static func note(in title: String) -> String? {
        noteRange(in: title).map { String(title[$0].dropFirst().dropLast()) }
    }

    static func withoutTheophany(_ title: String) -> String {
        theophany.reduce(title) { $0.replacingOccurrences(of: $1, with: "") }
    }

    /// Скобки вместе с тем, что в них
    private static func noteRange(in title: String) -> Range<String.Index>? {
        guard let open = title.firstIndex(of: "("), let close = title.lastIndex(of: ")"), open < close else { return nil }
        return open..<title.index(after: close)
    }

    private static let theophany = [
        " և Աստվածահայտնության", " և Աստվածահայտնություն",
        " и Богоявлением", " и Богоявление",
        " and Theophany"
    ]
}

// MARK: - Текст в узкой ячейке
private enum HomeTodayText {
    private static let base: CGFloat = 13.5
    /// Мельче этого название праздника не хочется: лучше взять его короткое имя
    private static let comfortable: CGFloat = 11.5

    /// Кегль, при котором самое длинное слово входит в строку целиком
    static func size(for text: String, width: CGFloat) -> CGFloat {
        let font = PaperFont.uiFont(size: base, weight: .semibold)
        let widest = text.split(separator: " ")
            .map { (String($0) as NSString).size(withAttributes: [.font: font]).width }
            .max() ?? 0
        guard widest > width else { return base }
        return max(9, base * width / widest)
    }

    /// Имя праздника без пояснения в скобках. Если слово в нём слишком длинное, берём само пояснение
    /// («Պայծառակերպություն (Վարդավառ)» → «Վարդավառ»), а у Рождества опускаем «и Богоявление»
    static func short(_ title: String, width: CGFloat) -> String {
        let names = [HomeFeastName.withoutNote(title), HomeFeastName.note(in: title) ?? HomeFeastName.withoutTheophany(title)]
        return names.first { size(for: $0, width: width) >= comfortable } ?? names[0]
    }
}

// MARK: - Маленькая ниша со значком
private struct HomeTodayNiche: View {
    let icon: HomeTodayItem.Icon
    let pigment: (top: UInt32, bottom: UInt32)

    private static let size = CGSize(width: 34, height: 40)
    private static let gilt = ManuscriptRenderer.c(0xF6E3B4)

    var body: some View {
        Canvas { context, size in
            let niche = HomeNichePainter.arch(in: CGRect(origin: .zero, size: size), inset: 1.4)
            let colors = [ManuscriptRenderer.c(pigment.top), ManuscriptRenderer.c(pigment.bottom)]
            context.fill(niche, with: .linearGradient(
                Gradient(colors: colors),
                startPoint: .zero,
                endPoint: CGPoint(x: 0, y: size.height)
            ))
            context.stroke(niche, with: HomeNichePainter.gold(size: size).shading, lineWidth: 1.4)
            if case .fish = icon {
                drawFish(in: context)
            }
        }
        .frame(width: Self.size.width, height: Self.size.height)
        .overlay {
            if case .symbol(let name) = icon {
                Image(systemName: name)
                    .font(.system(size: 14.5, weight: .regular))
                    .foregroundColor(Self.gilt)
                    .offset(y: 2)
            }
        }
        .accessibilityHidden(true)
    }

    /// Рыба описана на поле 24×24; в нише она шириной 15 pt, как соседние значки
    private func drawFish(in context: GraphicsContext) {
        var ctx = context
        ctx.translateBy(x: 7, y: 12)
        ctx.scaleBy(x: 20.0 / 24.0, y: 20.0 / 24.0)
        var body = Path()
        body.move(to: CGPoint(x: 3, y: 12))
        body.addCurve(to: CGPoint(x: 17, y: 10.6), control1: CGPoint(x: 6.5, y: 7.3), control2: CGPoint(x: 12.5, y: 6.8))
        body.addLine(to: CGPoint(x: 21, y: 7.3))
        body.addLine(to: CGPoint(x: 21, y: 16.7))
        body.addLine(to: CGPoint(x: 17, y: 13.4))
        body.addCurve(to: CGPoint(x: 3, y: 12), control1: CGPoint(x: 12.5, y: 17.2), control2: CGPoint(x: 6.5, y: 16.7))
        body.closeSubpath()
        ctx.stroke(body, with: .color(Self.gilt), style: StrokeStyle(lineWidth: 1.5, lineCap: .round, lineJoin: .round))
        ctx.fill(Path(ellipseIn: ManuscriptRenderer.circle(CGPoint(x: 7.6, y: 11.3), 0.9)), with: .color(Self.gilt))
    }
}
