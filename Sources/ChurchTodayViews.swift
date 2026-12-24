import SwiftUI

// MARK: - Чтения дня: каждая ссылка открывает место в читалке
struct ScriptureReadingsListView: View {
    let readingText: String
    let language: AppLanguage
    let onOpen: (ScriptureReference) -> Void

    private var references: [ScriptureReference] {
        ScriptureReferenceParser.parse(readingText)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            ForEach(Array(references.enumerated()), id: \.offset) { _, reference in
                if reference.canOpen {
                    Button {
                        onOpen(reference)
                    } label: {
                        referenceRow(reference, opensInReader: true)
                    }
                    .buttonStyle(PaperRowButtonStyle())
                } else {
                    referenceRow(reference, opensInReader: false)
                }
            }
        }
    }

    private func referenceRow(_ reference: ScriptureReference, opensInReader: Bool) -> some View {
        HStack(spacing: 11) {
            Image(systemName: "book")
                .font(.system(size: 14))
                .foregroundColor(Paper.gold)
                .frame(width: 20)
                .accessibilityHidden(true)
            Text(reference.displayText(for: language))
                .font(PaperFont.font(size: 16, weight: .medium))
                .foregroundColor(Paper.ink)
                .multilineTextAlignment(.leading)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 8)
            if opensInReader {
                LuysChevron()
            }
        }
        .padding(.vertical, 6)
        .frame(minHeight: opensInReader ? 44 : 34)
        .contentShape(Rectangle())
    }
}

// MARK: - Панель «Сегодня в Церкви»: постный день и чтения праздника
/// Показывается над списком праздников, только если на сегодня есть что сказать:
/// постный день, праздник или и то и другое. Для спорных дней и обычных дней панели нет.
struct ChurchTodayPanelView: View {
    let language: AppLanguage
    let onOpenReading: (ScriptureReference) -> Void

    private var dateText: String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: language.localeCode)
        formatter.dateFormat = "EEEE, d MMMM"
        return formatter.string(from: Date())
    }

    var body: some View {
        let fast = ChurchCalendarService.shared.fastDay(on: Date())
        let feast = ChurchCalendarService.shared.todayFeast()
        let readingText = feast?.scriptureReading ?? ""

        if fast != nil || feast != nil {
            VStack(alignment: .leading, spacing: 14) {
                VStack(alignment: .leading, spacing: 3) {
                    LuysSectionTitle(text: "church_today_panel_title".localized(for: language), language: language)
                    Text(dateText)
                        .font(PaperFont.font(size: 14))
                        .foregroundColor(Paper.inkSecondary)
                }

                if let feast {
                    headline(feast.title(for: language), symbol: feast.type.icon, pigment: .garnet)
                }
                if let fast {
                    headline(fast.kind.title(for: language), symbol: "flame.fill", pigment: .plum)
                }

                if !readingText.isEmpty {
                    LuysDivider()
                    VStack(alignment: .leading, spacing: 4) {
                        Text("scripture_readings_title".localized(for: language))
                            .font(PaperFont.font(size: 14, weight: .medium))
                            .foregroundColor(Paper.inkSecondary)
                        ScriptureReadingsListView(readingText: readingText, language: language, onOpen: onOpenReading)
                    }
                }

                if fast != nil {
                    note("church_fast_disclaimer")
                }
                if !readingText.isEmpty {
                    note("church_readings_disclaimer")
                }
            }
            .padding(18)
            .frame(maxWidth: .infinity, alignment: .leading)
            .paperSheet(cornerRadius: 20)
        }
    }

    private func headline(_ title: String, symbol: String, pigment: LuysPigment) -> some View {
        HStack(spacing: 13) {
            LuysIconNiche(symbol: symbol, pigment: pigment)
            Text(title)
                .font(PaperFont.font(size: 18, weight: .semibold))
                .foregroundColor(Paper.ink)
                .multilineTextAlignment(.leading)
                .fixedSize(horizontal: false, vertical: true)
        }
        .accessibilityElement(children: .combine)
    }

    private func note(_ key: String) -> some View {
        Text(key.localized(for: language))
            .font(PaperFont.font(size: 12.5))
            .foregroundColor(Paper.inkSecondary)
            .lineSpacing(AIChatText.spacing(12.5, line: 1.4, language: language))
            .fixedSize(horizontal: false, vertical: true)
    }
}
