import SwiftUI
import UIKit

// MARK: - Режим сортировки праздников
enum CalendarSortMode: String, CaseIterable, Identifiable, Sendable {
    case approaching = "approaching"
    case chronological = "chronological"
    
    var id: String { rawValue }
    
    func localizedTitle(for lang: AppLanguage) -> String {
        switch self {
        case .approaching:
            return "sort_approaching".localized(for: lang)
        case .chronological:
            return "sort_chronological".localized(for: lang)
        }
    }
}

private extension FeastType {
    /// Краска ниши в списке: великие праздники, Господские, посты, святые
    var pigment: LuysPigment {
        switch self {
        case .daghavar: return .garnet
        case .dominical: return .lapis
        case .fasting: return .plum
        case .saints: return .moss
        }
    }
}

// MARK: - Экран Церковного календаря (Armenian Church Calendar View)
struct ChurchCalendarView: View {
    @ObservedObject var manager = BibleManager.shared
    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var colorScheme
    
    @State private var selectedYear: Int = ChurchCalendarService.gregorian.component(.year, from: Date())
    @State private var selectedCategory: FeastType? = nil
    @State private var sortMode: CalendarSortMode = .approaching
    @State private var selectedFeastForMeaning: ArmenianChurchFeast? = nil
    
    // Экспорт календаря
    @State private var shareURL: ShareURLItem? = nil
    @State private var shareImageItem: ShareItem? = nil
    @State private var toastMessage: String? = nil

    private var language: AppLanguage { manager.appLanguage }
    
    private var feasts: [ArmenianChurchFeast] {
        let all: [ArmenianChurchFeast]
        switch sortMode {
        case .approaching:
            all = ChurchCalendarService.shared.feastsSortedByApproaching(for: selectedYear)
        case .chronological:
            all = ChurchCalendarService.shared.feasts(for: selectedYear)
        }
        
        if let cat = selectedCategory {
            return all.filter { $0.type == cat }
        }
        return all
    }

    /// Праздники под одним заголовком: «Впереди» и «Уже прошли» или месяц
    private struct FeastGroup: Identifiable {
        let title: String
        var feasts: [ArmenianChurchFeast]
        var id: String { title }
    }

    private var groups: [FeastGroup] {
        var result: [FeastGroup] = []
        for feast in feasts {
            let title = groupTitle(of: feast)
            if let last = result.indices.last, result[last].title == title {
                result[last].feasts.append(feast)
            } else {
                result.append(FeastGroup(title: title, feasts: [feast]))
            }
        }
        return result
    }

    private func groupTitle(of feast: ArmenianChurchFeast) -> String {
        switch sortMode {
        case .approaching:
            return feast.daysRemaining() >= 0
                ? language.pick(hy: "Առաջիկա տոներ", ru: "Впереди", en: "Coming up")
                : language.pick(hy: "Անցած տոներ", ru: "Уже прошли", en: "Already passed")
        case .chronological:
            let formatter = DateFormatter()
            formatter.locale = Locale(identifier: language.localeCode)
            formatter.dateFormat = "LLLL"
            return formatter.string(from: feast.date)
        }
    }
    
    var body: some View {
        NavigationStack {
            ZStack {
                PaperBackground()
                
                ScrollView(showsIndicators: false) {
                    LazyVStack(spacing: 22) {
                        LuysScreenHeader(art: .calendar, title: "church_calendar_title".localized(for: language), language: language)

                        // Сегодня: постный день и чтения праздника
                        ChurchTodayPanelView(language: language, onOpenReading: openReading)

                        filters

                        ForEach(groups) { group in
                            VStack(spacing: 12) {
                                LuysSectionTitle(text: group.title, language: language)
                                    .padding(.horizontal, 6)
                                feastList(group.feasts)
                            }
                        }
                    }
                    .padding(.horizontal, 20)
                    .padding(.top, 4)
                    .padding(.bottom, 28)
                    .frame(maxWidth: 680)
                    .frame(maxWidth: .infinity)
                }
            }
            .luysToast(toastMessage)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                LuysCloseItem(language: language) { dismiss() }
                // Все праздники года в календарь телефона
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button {
                        triggerHaptic(.soft)
                        exportFullCalendar()
                    } label: {
                        LuysBarIcon(symbol: "calendar.badge.plus", color: Paper.gold)
                    }
                    .accessibilityLabel(Text("export_calendar_btn".localized(for: language)))
                }
            }
            .sheet(item: $selectedFeastForMeaning) { feast in
                FeastMeaningSheetView(feast: feast, year: selectedYear, language: language, onOpenReading: openReading)
                .presentationDetents([.medium, .large])
                .presentationDragIndicator(.visible)
            }
            .sheet(item: $shareURL) { item in
                ActivityView(activityItems: [item.url])
            }
            .sheet(item: $shareImageItem) { item in
                ActivityView(activityItems: [item.image])
            }
        }
    }

    // MARK: Порядок, год и вид праздника
    private var filters: some View {
        VStack(spacing: 10) {
            HStack(spacing: 14) {
                LuysTabs<CalendarSortMode>(
                    items: CalendarSortMode.allCases.map { mode in
                        LuysTabs<CalendarSortMode>.Item(value: mode, title: mode.localizedTitle(for: language))
                    },
                    selection: $sortMode
                )
                Menu {
                    ForEach(2025...2030, id: \.self) { year in
                        Button {
                            triggerHaptic(.light)
                            selectedYear = year
                        } label: {
                            if year == selectedYear {
                                Label(String(year), systemImage: "checkmark")
                            } else {
                                Text(String(year))
                            }
                        }
                    }
                } label: {
                    HStack(spacing: 5) {
                        Text(String(selectedYear))
                            .font(PaperFont.font(size: 16, weight: .semibold).monospacedDigit())
                        Image(systemName: "chevron.down")
                            .font(.system(size: 11, weight: .semibold))
                    }
                    .foregroundColor(Paper.gold)
                    .frame(minHeight: 44)
                    .contentShape(Rectangle())
                }
                .accessibilityLabel(Text(language.pick(hy: "Տարի", ru: "Год", en: "Year")))
                .accessibilityValue(Text(String(selectedYear)))
            }

            LuysChipStrip {
                LuysChip(title: language.pick(hy: "Բոլորը", ru: "Все", en: "All"), isSelected: selectedCategory == nil) {
                    selectedCategory = nil
                }
                ForEach(FeastType.allCases) { category in
                    LuysChip(
                        title: category.localizedTitle(for: language),
                        symbol: category.icon,
                        isSelected: selectedCategory == category
                    ) {
                        selectedCategory = selectedCategory == category ? nil : category
                    }
                }
            }
            .padding(.horizontal, -20)
        }
    }

    // MARK: Список
    private func feastList(_ feasts: [ArmenianChurchFeast]) -> some View {
        VStack(spacing: 0) {
            ForEach(feasts) { feast in
                Button {
                    triggerHaptic(.soft)
                    selectedFeastForMeaning = feast
                } label: {
                    LuysRow(title: feast.title(for: language), caption: feast.formattedDate(for: language)) {
                        LuysIconNiche(symbol: feast.type.icon, pigment: feast.type.pigment)
                    } trailing: {
                        FeastCountdownText(feast: feast, language: language)
                    }
                }
                .buttonStyle(PaperRowButtonStyle())
                .contextMenu {
                    Button {
                        copyFeastInfo(feast)
                    } label: {
                        Label("context_menu_copy".localized(for: language), systemImage: "doc.on.doc")
                    }
                    Button {
                        shareFeastCard(feast)
                    } label: {
                        Label("context_menu_share".localized(for: language), systemImage: "square.and.arrow.up")
                    }
                }
                if feast.id != feasts.last?.id {
                    LuysDivider(inset: 67)
                }
            }
        }
        .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
        .paperSheet(cornerRadius: 20)
    }
    
    /// Закрывает календарь (и шит смысла праздника) и открывает место Писания в читалке
    private func openReading(_ reference: ScriptureReference) {
        triggerHaptic(.soft)
        selectedFeastForMeaning = nil
        dismiss()
        ScriptureReferenceParser.open(reference)
    }
    
    private func triggerHaptic(_ style: UIImpactFeedbackGenerator.FeedbackStyle) {
        Haptics.impact(style)
    }
    
    private func showToast(_ message: String) {
        toastMessage = message
        DispatchQueue.main.asyncAfter(deadline: .now() + 2.0) {
            toastMessage = nil
        }
    }
    
    private func exportFullCalendar() {
        shareURL = FeastSharing.calendarFile(year: selectedYear, language: language)
    }
    
    private func copyFeastInfo(_ feast: ArmenianChurchFeast) {
        triggerHaptic(.light)
        FeastSharing.copy(feast, language: language)
        showToast("copied_to_clipboard".localized(for: language))
    }

    @MainActor
    private func shareFeastCard(_ feast: ArmenianChurchFeast) {
        triggerHaptic(.soft)
        shareImageItem = FeastSharing.card(of: feast, colorScheme: colorScheme)
    }
}

// MARK: - Скопировать, отправить карточкой, забрать календарь года
/// Общее для списка и листа праздника: лист показывает своё окно «Поделиться» сам,
/// потому что второе окно поверх открытого листа список показать не может
private enum FeastSharing {
    static func calendarFile(year: Int, language: AppLanguage) -> ShareURLItem? {
        ChurchCalendarService.shared.generateICSFile(for: year, language: language).map { ShareURLItem(url: $0) }
    }

    static func copy(_ feast: ArmenianChurchFeast, language: AppLanguage) {
        var text = "\(feast.title(for: language))\n\(feast.formattedDate(for: language))\n\n\(feast.description(for: language))"
        if !feast.meaning(for: language).isEmpty {
            text += "\n\n\("feast_meaning_section_spiritual".localized(for: language)):\n\(feast.meaning(for: language))"
        }
        if !feast.traditions(for: language).isEmpty {
            text += "\n\n\("feast_meaning_section_traditions".localized(for: language)):\n\(feast.traditions(for: language))"
        }
        if !feast.prayer(for: language).isEmpty {
            text += "\n\n\(feast.prayer(for: language))"
        }
        UIPasteboard.general.string = text
    }
    
    @MainActor
    static func card(of feast: ArmenianChurchFeast, colorScheme: ColorScheme) -> ShareItem {
        let verse = BibleVerse(
            id: UUID(),
            textHy: feast.titleHy + "\n\n" + feast.descriptionHy,
            textRu: feast.titleRu + "\n\n" + feast.descriptionRu,
            textEn: feast.titleEn + "\n\n" + feast.descriptionEn,
            refHy: feast.formattedDate(for: .armenian),
            refRu: feast.formattedDate(for: .russian),
            refEn: feast.formattedDate(for: .english)
        )
        
        let exportView = VerseCardExportView(
            verse: verse,
            theme: BibleManager.shared.accentTheme,
            colorScheme: colorScheme
        )
        
        let hostingController = UIHostingController(rootView: exportView)
        hostingController.view.frame = CGRect(x: 0, y: 0, width: 1080, height: 1080)
        hostingController.view.backgroundColor = UIColor.clear
        hostingController.view.setNeedsLayout()
        hostingController.view.layoutIfNeeded()
        
        let renderer = UIGraphicsImageRenderer(size: CGSize(width: 1080, height: 1080))
        let image = renderer.image { context in
            hostingController.view.drawHierarchy(in: hostingController.view.bounds, afterScreenUpdates: true)
        }
        
        return ShareItem(image: image)
    }
}

// MARK: - Сколько дней до праздника
/// «Сегодня» на золотой подложке, «Через 12 дн.» золотом; о прошедших ничего не пишем
private struct FeastCountdownText: View {
    let feast: ArmenianChurchFeast
    let language: AppLanguage

    var body: some View {
        let countdown = feast.countdownBadge(for: language)
        if countdown.isToday {
            Text(countdown.text)
                .font(PaperFont.font(size: 11.5, weight: .semibold))
                .foregroundColor(Paper.onGold)
                .padding(.horizontal, 10)
                .frame(height: 26)
                .background(Capsule().fill(Paper.goldFill))
                .fixedSize()
        } else if countdown.isUpcoming {
            Text(countdown.text)
                .font(PaperFont.font(size: 13, weight: .medium))
                .foregroundColor(Paper.gold)
                .fixedSize()
        }
    }
}

// MARK: - Лист праздника: событие, смысл, обычаи, чтения и молитва
struct FeastMeaningSheetView: View {
    let feast: ArmenianChurchFeast
    /// Год, календарь которого можно забрать в телефон
    let year: Int
    let language: AppLanguage
    let onOpenReading: (ScriptureReference) -> Void
    
    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var colorScheme
    
    @State private var shareURL: ShareURLItem? = nil
    @State private var shareImageItem: ShareItem? = nil
    @State private var toastMessage: String? = nil
    
    var body: some View {
        NavigationStack {
            ZStack {
                PaperBackground()

                ScrollView(showsIndicators: false) {
                    VStack(spacing: 26) {
                        header
                        
                        article(title: "feast_meaning_section_event", text: feast.description(for: language))
                        article(title: "feast_meaning_section_spiritual", text: feast.meaning(for: language))
                        article(title: "feast_meaning_section_traditions", text: feast.traditions(for: language))
                        
                        if !feast.scriptureReading.isEmpty {
                            VStack(spacing: 8) {
                                LuysSectionTitle(text: "scripture_readings_title".localized(for: language), language: language)
                                ScriptureReadingsListView(
                                    readingText: feast.scriptureReading,
                                    language: language,
                                    onOpen: onOpenReading
                                )
                            }
                        }
                        
                        if !feast.prayer(for: language).isEmpty {
                            VStack(spacing: 10) {
                                LuysSectionTitle(text: "prayer_title".localized(for: language), language: language)
                                Text(feast.prayer(for: language))
                                    .font(PaperFont.font(size: 18))
                                    .foregroundColor(Paper.ink)
                                    .lineSpacing(AIChatText.spacing(18, line: 1.5, language: language))
                                    .fixedSize(horizontal: false, vertical: true)
                                    .frame(maxWidth: .infinity, alignment: .leading)
                                    .padding(.leading, 16)
                                    .overlay(alignment: .leading) {
                                        Capsule()
                                            .fill(Paper.goldFill)
                                            .frame(width: 3)
                                    }
                            }
                        }
                        
                        actions
                    }
                    .padding(.horizontal, 24)
                    .padding(.top, 4)
                    .padding(.bottom, 30)
                    .frame(maxWidth: 640)
                    .frame(maxWidth: .infinity)
                }
            }
            .luysToast(toastMessage)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                LuysCloseItem(language: language) { dismiss() }
            }
            .sheet(item: $shareURL) { item in
                ActivityView(activityItems: [item.url])
            }
            .sheet(item: $shareImageItem) { item in
                ActivityView(activityItems: [item.image])
            }
        }
    }

    private var header: some View {
        VStack(spacing: 14) {
            LuysIconNiche(symbol: feast.type.icon, pigment: feast.type.pigment, width: 78)
            LuysScreenTitle(
                title: feast.title(for: language),
                subtitle: "\(feast.type.localizedTitle(for: language))\n\(feast.formattedDate(for: language))",
                language: language
            )
            FeastCountdownText(feast: feast, language: language)
        }
    }

    /// Заголовок и текст под ним: лист читается как статья, без рамок вокруг каждой части
    @ViewBuilder
    private func article(title: String, text: String) -> some View {
        if !text.isEmpty {
            VStack(spacing: 8) {
                LuysSectionTitle(text: title.localized(for: language), language: language)
                Text(text)
                    .font(PaperFont.font(size: 16.5))
                    .foregroundColor(Paper.ink)
                    .lineSpacing(AIChatText.spacing(16.5, line: 1.5, language: language))
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
    }

    private var actions: some View {
        VStack(spacing: 10) {
            HStack(spacing: 10) {
                Button {
                    Haptics.impact(.light)
                    FeastSharing.copy(feast, language: language)
                    toastMessage = "copied_to_clipboard".localized(for: language)
                    DispatchQueue.main.asyncAfter(deadline: .now() + 2.0) { toastMessage = nil }
                } label: {
                    LuysButtonLabel(title: "context_menu_copy".localized(for: language), symbol: "doc.on.doc")
                }
                Button {
                    Haptics.impact(.soft)
                    shareImageItem = FeastSharing.card(of: feast, colorScheme: colorScheme)
                } label: {
                    LuysButtonLabel(title: "context_menu_share".localized(for: language), symbol: "square.and.arrow.up")
                }
            }
            .buttonStyle(LuysButtonStyle(kind: .secondary))

            // Файл с праздниками всего года: открывается в календаре телефона
            Button {
                Haptics.impact(.soft)
                shareURL = FeastSharing.calendarFile(year: year, language: language)
            } label: {
                LuysButtonLabel(title: "export_calendar_btn".localized(for: language), symbol: "calendar.badge.plus")
            }
            .buttonStyle(LuysButtonStyle(kind: .secondary))
        }
        .padding(.top, 4)
    }
}

// Wrapper for URL sharing in UIActivityViewController
struct ShareURLItem: Identifiable {
    let id = UUID()
    let url: URL
}
