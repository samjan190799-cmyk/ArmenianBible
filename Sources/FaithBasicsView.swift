import SwiftUI

// MARK: - Основы веры: экран и карточка на Главной
// Данные тем: FaithBasicsData.swift (двенадцать тем на трёх языках), Символ веры: FaithBasicsCreed.swift.
// Экран один: сверху список тем, нажатие открывает тему на том же экране (кнопка «назад» в шапке).
// Писание берётся из базы Библии приложения по номерам стихов, поэтому на армянском следует выбору перевода в настройках.
// Уведомлений у раздела нет. Цвета только из PaperTheme (Paper.*), чтобы раздел одинаково смотрелся в обеих темах.

// MARK: Хранилище: какие темы отмечены прочитанными
final class FaithBasicsStore: ObservableObject {
    static let shared = FaithBasicsStore()

    private let storageKey = "faith_basics_read_v1"

    @Published private(set) var readIds: Set<String> = []

    private init() {
        readIds = Set(UserDefaults.standard.stringArray(forKey: storageKey) ?? [])
    }

    func isRead(_ id: String) -> Bool {
        readIds.contains(id)
    }

    /// Сколько тем из списка отмечено прочитанными (отметки удалённых тем не считаются)
    var readCount: Int {
        FaithBasicsTopics.all.filter { readIds.contains($0.id) }.count
    }

    func toggle(_ id: String) {
        if readIds.contains(id) {
            readIds.remove(id)
        } else {
            readIds.insert(id)
        }
        UserDefaults.standard.set(readIds.sorted(), forKey: storageKey)
    }
}

extension FaithBasicsStore {
    /// «Прочитано: 3 из 12», а пока ничего не прочитано, «12 коротких тем простым языком»
    func progressText(for language: AppLanguage) -> String {
        let total = FaithBasicsTopics.all.count
        let done = readCount
        if done > 0 {
            return language.pick(
                hy: "Կարդացել եք՝ \(done) / \(total)",
                ru: "Прочитано: \(done) из \(total)",
                en: "Read: \(done) of \(total)"
            )
        }
        return language.pick(
            hy: "\(total) կարճ թեմա՝ պարզ լեզվով",
            ru: "\(total) коротких тем простым языком",
            en: "\(total) short topics in plain language"
        )
    }
}

// MARK: Вид темы и ссылки
private extension FaithBasicsTopic {
    var pigment: LuysPigment {
        switch id {
        case "christ", "love": return .garnet
        case "church", "armenian": return .amber
        case "creed", "repentance": return .plum
        case "prayer", "year": return .moss
        case "commandments": return .clay
        default: return .lapis
        }
    }

    var nicheSymbol: String { symbol.forNiche }
}

private extension FaithBasicsLink {
    var pigment: LuysPigment {
        switch self {
        case .calendar: return .garnet
        case .prayerHours: return .amber
        case .readingPlans: return .lapis
        case .quiz: return .moss
        case .narek: return .plum
        }
    }

    var nicheSymbol: String { symbol.forNiche }
}

private extension String {
    /// Контурный знак: залитые в маленькой нише выглядят пятном
    var forNiche: String {
        replacingOccurrences(of: ".circle.fill", with: "").replacingOccurrences(of: ".fill", with: "")
    }
}

// MARK: Карточка на главном экране
struct FaithBasicsBannerCardView: View {
    let language: AppLanguage
    let primaryTextColor: Color
    let secondaryAccentColor: Color
    let onOpen: () -> Void

    @ObservedObject private var store = FaithBasicsStore.shared

    private var subtitle: String {
        store.progressText(for: language)
    }

    var body: some View {
        HomeSectionCard(
            art: .faithBasics,
            title: language.pick(hy: "Հավատքի հիմունքներ", ru: "Основы веры", en: "Basics of Faith"),
            subtitle: subtitle,
            status: subtitle,
            onOpen: onOpen
        )
    }
}

// MARK: Окно раздела (подключается к главному экрану одной строкой)
struct FaithBasicsSheet: ViewModifier {
    @Binding var isPresented: Bool
    let colorScheme: ColorScheme?

    func body(content: Content) -> some View {
        content
            .sheet(isPresented: $isPresented) {
                FaithBasicsView()
                    .preferredColorScheme(colorScheme)
            }
    }
}

// MARK: Куда ведут кнопки «Куда дальше»
struct FaithBasicsLinkDestination: View {
    let link: FaithBasicsLink

    var body: some View {
        switch link {
        case .calendar:
            ChurchCalendarView()
        case .prayerHours:
            PrayerHoursView()
        case .readingPlans:
            ReadingPlansCatalogView()
        case .quiz:
            BibleQuizView()
        case .narek:
            EmptyView()
        }
    }
}

// MARK: Экран раздела
struct FaithBasicsView: View {
    @Environment(\.dismiss) private var dismiss
    @ObservedObject private var manager = BibleManager.shared
    @ObservedObject private var store = FaithBasicsStore.shared

    /// Открытая тема; nil — виден список тем
    @State private var openTopicId: String? = nil
    /// Окно другого раздела, открытое кнопкой «Куда дальше»
    @State private var activeLink: FaithBasicsLink? = nil

    private var language: AppLanguage { manager.appLanguage }

    var body: some View {
        ZStack {
            PaperBackground()

            VStack(spacing: 0) {
                LuysSheetBar(title: "", isBack: openTopicId != nil, language: language) {
                    if openTopicId != nil {
                        withAnimation(PaperMotion.animation(PaperMotion.swap)) { openTopicId = nil }
                    } else {
                        dismiss()
                    }
                }
                content
            }
        }
        .onAppear {
            Funnel.track("feature_used", ["feature": "faith_basics_opened"])
        }
        .sheet(item: $activeLink) { link in
            FaithBasicsLinkDestination(link: link)
                .preferredColorScheme(manager.appearanceMode.colorScheme)
        }
    }

    // MARK: Список тем или открытая тема
    @ViewBuilder
    private var content: some View {
        if let topicId = openTopicId, let topic = FaithBasicsTopics.all.first(where: { $0.id == topicId }) {
            FaithBasicsTopicView(
                topic: topic,
                language: language,
                onLink: { link in openLink(link) },
                onOpenReading: { book, chapter, verse in openReading(book: book, chapter: chapter, verse: verse) }
            )
            .id(topic.id)
            .transition(.opacity)
        } else {
            topicList
                .transition(.opacity)
        }
    }

    private var topicList: some View {
        ScrollView(showsIndicators: false) {
            VStack(spacing: 26) {
                LuysScreenHeader(
                    art: .faithBasics,
                    title: language.pick(hy: "Հավատքի հիմունքներ", ru: "Основы веры", en: "Basics of Faith"),
                    subtitle: language.pick(
                        hy: "Համառոտ՝ քրիստոնեական հավատքի գլխավորի մասին. ինչին ենք հավատում, ինչպես ենք աղոթում, ինչ է Եկեղեցին և նրա խորհուրդները։ Տեքստերը կարճ են. մանրամասների համար դիմեք ձեր ծխի քահանային։",
                        ru: "Коротко о главном в христианской вере: во что верим, как молимся, что такое Церковь и её таинства. Тексты кратки; за подробностями обращайтесь к священнику своего прихода.",
                        en: "A short guide to the heart of the Christian faith: what we believe, how we pray, what the Church and her sacraments are. The texts are brief; for more, turn to the priest of your parish."
                    ),
                    language: language
                )

                LuysGroup(title: store.progressText(for: language), language: language) {
                    ForEach(FaithBasicsTopics.all) { topic in
                        topicRow(topic)
                        if topic.id != FaithBasicsTopics.all.last?.id {
                            LuysDivider(inset: 67)
                        }
                    }
                }

                LuysGroup(language: language) {
                    assistantRow
                }
            }
            .padding(.horizontal, 20)
            .padding(.bottom, 28)
            .frame(maxWidth: 640)
            .frame(maxWidth: .infinity)
        }
    }

    private func topicRow(_ topic: FaithBasicsTopic) -> some View {
        let isRead = store.isRead(topic.id)
        return Button {
            Haptics.impact(.light)
            Funnel.track("feature_used", ["feature": "faith_topic_\(topic.id)"])
            withAnimation(PaperMotion.animation(PaperMotion.swap)) { openTopicId = topic.id }
        } label: {
            LuysRow(title: topic.title.text(for: language), caption: topic.summary.text(for: language)) {
                LuysIconNiche(symbol: topic.nicheSymbol, pigment: topic.pigment)
            } trailing: {
                if isRead {
                    Image(systemName: "checkmark")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundColor(Paper.gold)
                } else {
                    LuysChevron()
                }
            }
        }
        .buttonStyle(PaperRowButtonStyle())
        .accessibilityAddTraits(isRead ? .isSelected : [])
    }

    /// Остались вопросы: вкладка помощника
    private var assistantRow: some View {
        Button {
            Haptics.impact(.light)
            dismiss()
            manager.activeTabSelection = 2
        } label: {
            LuysRow(title: language.pick(hy: "Հարցրեք օգնականին", ru: "Спросить помощника", en: "Ask the assistant")) {
                LuysIconNiche(symbol: "sparkles", pigment: .plum)
            }
        }
        .buttonStyle(PaperRowButtonStyle())
    }

    // MARK: Переходы
    private func openLink(_ link: FaithBasicsLink) {
        Haptics.impact(.light)
        if link == .narek {
            dismiss()
            manager.openNarekatsi()
        } else {
            activeLink = link
        }
    }

    /// Закрывает раздел и открывает место Писания в читалке (как в церковном календаре)
    private func openReading(book: Int, chapter: Int, verse: Int?) {
        Haptics.impact(.light)
        dismiss()
        manager.openBibleReader(bookId: book, chapter: chapter, verse: verse)
    }
}

// MARK: Тема
struct FaithBasicsTopicView: View {
    let topic: FaithBasicsTopic
    let language: AppLanguage
    let onLink: (FaithBasicsLink) -> Void
    let onOpenReading: (Int, Int, Int?) -> Void

    @ObservedObject private var store = FaithBasicsStore.shared

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: 20) {
                VStack(spacing: 14) {
                    LuysIconNiche(symbol: topic.nicheSymbol, pigment: topic.pigment, width: 92)
                    LuysScreenTitle(
                        title: topic.title.text(for: language),
                        subtitle: topic.summary.text(for: language),
                        language: language
                    )
                }
                .padding(.bottom, 4)

                ForEach(Array(topic.blocks.enumerated()), id: \.offset) { _, block in
                    blockView(block)
                }

                readButton
                    .padding(.top, 6)

                if !topic.links.isEmpty {
                    linksBlock
                        .padding(.top, 8)
                }

                Text(language.pick(
                    hy: "Բացատրությունները գրվել են հավելվածի համար համառոտ և չեն փոխարինում քահանայի հետ զրույցին։ Սուրբ Գրքի հատվածները բերված են բառ առ բառ հավելվածի Աստվածաշնչից։",
                    ru: "Объяснения написаны для приложения кратко и не заменяют беседы со священником. Места из Писания приведены дословно из Библии приложения.",
                    en: "The explanations were written for this app in brief and do not replace a conversation with a priest. The passages from Scripture are quoted verbatim from the Bible in the app."
                ))
                .font(PaperFont.font(size: 13))
                .foregroundColor(Paper.inkSecondary)
                .lineSpacing(AIChatText.spacing(13, line: 1.42, language: language))
                .fixedSize(horizontal: false, vertical: true)
                .padding(.horizontal, 6)
            }
            .padding(.horizontal, 20)
            .padding(.bottom, 28)
            .frame(maxWidth: 640)
            .frame(maxWidth: .infinity)
        }
    }

    @ViewBuilder
    private func blockView(_ block: FaithBasicsBlock) -> some View {
        switch block {
        case .paragraph(let text):
            Text(text.text(for: language))
                .font(PaperFont.font(size: 17))
                .foregroundColor(Paper.ink)
                .lineSpacing(AIChatText.spacing(17, line: 1.5, language: language))
                .fixedSize(horizontal: false, vertical: true)
                .padding(.horizontal, 2)
        case .bullets(let items):
            VStack(alignment: .leading, spacing: 12) {
                ForEach(Array(items.enumerated()), id: \.offset) { _, item in
                    HStack(alignment: .firstTextBaseline, spacing: 13) {
                        Rectangle()
                            .fill(Paper.goldFill)
                            .frame(width: 7, height: 7)
                            .rotationEffect(.degrees(45))
                            .offset(y: -2)
                        Text(item.text(for: language))
                            .font(PaperFont.font(size: 16.5))
                            .foregroundColor(Paper.ink)
                            .lineSpacing(AIChatText.spacing(16.5, line: 1.46, language: language))
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
            }
            .padding(.horizontal, 4)
        case .quote(let paragraphs, let source):
            quoteCard(paragraphs, source: source)
        case .passage(let book, let chapter, let from, let to):
            FaithBasicsPassageView(
                book: book,
                chapter: chapter,
                from: from,
                to: to,
                language: language,
                onOpen: onOpenReading
            )
        }
    }

    /// Церковный текст по абзацам и источник под чертой
    private func quoteCard(_ paragraphs: [FaithText], source: FaithText) -> some View {
        VStack(alignment: .leading, spacing: 13) {
            ForEach(Array(paragraphs.enumerated()), id: \.offset) { _, paragraph in
                Text(paragraph.text(for: language))
                    .font(PaperFont.font(size: 18))
                    .foregroundColor(Paper.ink)
                    .lineSpacing(AIChatText.spacing(18, line: 1.5, language: language))
                    .fixedSize(horizontal: false, vertical: true)
            }

            LuysDivider()

            Text(source.text(for: language))
                .font(PaperFont.font(size: 13))
                .foregroundColor(Paper.inkSecondary)
                .lineSpacing(AIChatText.spacing(13, line: 1.4, language: language))
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .paperSheet(cornerRadius: 20)
    }

    private var linksBlock: some View {
        LuysGroup(
            title: language.pick(hy: "Ուր գնալ հետո", ru: "Куда дальше", en: "Where to go next"),
            language: language
        ) {
            ForEach(topic.links) { link in
                Button {
                    onLink(link)
                } label: {
                    LuysRow(title: link.title(for: language)) {
                        LuysIconNiche(symbol: link.nicheSymbol, pigment: link.pigment)
                    }
                }
                .buttonStyle(PaperRowButtonStyle())
                if link.id != topic.links.last?.id {
                    LuysDivider(inset: 67)
                }
            }
        }
    }

    private var readButton: some View {
        let isRead = store.isRead(topic.id)
        return Button {
            Haptics.impact(.light)
            store.toggle(topic.id)
        } label: {
            LuysButtonLabel(
                title: isRead
                    ? language.pick(hy: "Կարդացված է", ru: "Прочитано", en: "Read")
                    : language.pick(hy: "Նշել որպես կարդացված", ru: "Отметить прочитанным", en: "Mark as read"),
                symbol: isRead ? "checkmark" : nil
            )
        }
        .buttonStyle(LuysButtonStyle(kind: isRead ? .secondary : .primary))
    }
}

// MARK: Отрывок Писания из базы Библии
struct FaithVerseLine: Identifiable {
    let number: Int
    let text: String
    var id: Int { number }
}

struct FaithBasicsPassageView: View {
    let book: Int
    let chapter: Int
    let from: Int
    let to: Int
    let language: AppLanguage
    /// Книга, глава, стих: открыть место в читалке
    let onOpen: (Int, Int, Int?) -> Void

    @State private var lines: [FaithVerseLine] = []

    /// «Мф 6:9–13» на языке приложения
    private var reference: String {
        var name = ""
        if let found = ScriptureReferenceParser.book(id: book) {
            name = language.pick(hy: found.nameHy, ru: found.nameRu, en: found.nameEn)
        }
        let verses = from == to ? "\(from)" : "\(from)–\(to)"
        return name.isEmpty ? "\(chapter):\(verses)" : "\(name) \(chapter):\(verses)"
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            ForEach(lines) { line in
                HStack(alignment: .firstTextBaseline, spacing: 10) {
                    Text("\(line.number)")
                        .font(PaperFont.font(size: 12.5, weight: .semibold).monospacedDigit())
                        .foregroundColor(Paper.gold)
                        .frame(minWidth: 18, alignment: .trailing)
                    Text(line.text)
                        .font(PaperFont.font(size: 17))
                        .foregroundColor(Paper.ink)
                        .lineSpacing(AIChatText.spacing(17, line: 1.48, language: language))
                        .fixedSize(horizontal: false, vertical: true)
                }
            }

            Button {
                onOpen(book, chapter, from)
            } label: {
                AIChatLink(title: reference, size: 15, color: Paper.gold)
                    .padding(.leading, 28)
                    .frame(maxWidth: .infinity, minHeight: 40, alignment: .leading)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
        }
        .padding(.horizontal, 16)
        .padding(.top, 16)
        .padding(.bottom, 6)
        .frame(maxWidth: .infinity, alignment: .leading)
        .paperSheet(cornerRadius: 20)
        .onAppear { load() }
        .onChange(of: language) { _ in load() }
    }

    private func load() {
        var result: [FaithVerseLine] = []
        for number in from...to {
            if let found = BibleDatabase.shared.getVerseText(bookId: book, chapter: chapter, verse: number) {
                let text = PrayerPassageText.clean(found.text(for: language))
                if !text.isEmpty {
                    result.append(FaithVerseLine(number: number, text: text))
                }
            }
        }
        lines = result
    }
}
