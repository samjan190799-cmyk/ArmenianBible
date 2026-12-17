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

// MARK: Плитка с символом (своя, чтобы не зависеть от плитки главного экрана)
private struct FaithBasicsTile: View {
    let symbol: String
    var side: CGFloat = 48

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(Paper.gold.opacity(0.12))
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .strokeBorder(Paper.gold.opacity(0.35), lineWidth: 1)
            Image(appSymbol: symbol, size: side * 0.42)
                .font(.system(size: side * 0.42, weight: .semibold))
                .foregroundColor(Paper.gold)
        }
        .frame(width: side, height: side)
        .accessibilityHidden(true)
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
        let total = FaithBasicsTopics.all.count
        let done = store.readCount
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

    var body: some View {
        HomeFeatureCard(
            symbol: "text.book.closed.fill",
            label: language.pick(hy: "ՀԱՎԱՏՔԻ ՀԻՄՈՒՆՔՆԵՐ", ru: "ОСНОВЫ ВЕРЫ", en: "BASICS OF FAITH"),
            labelColor: Paper.moss,
            title: language.pick(
                hy: "Այն, ինչ պետք է իմանա յուրաքանչյուր քրիստոնյա",
                ru: "Главное, что должен знать христианин",
                en: "What every Christian should know"
            ),
            subtitle: subtitle,
            primaryTextColor: primaryTextColor,
            secondaryTextColor: secondaryAccentColor,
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
                header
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

    // MARK: Верх экрана
    private var header: some View {
        HStack {
            Button {
                Haptics.impact(.light)
                if openTopicId != nil {
                    withAnimation(.easeInOut(duration: 0.25)) { openTopicId = nil }
                } else {
                    dismiss()
                }
            } label: {
                Image(systemName: openTopicId != nil ? "chevron.left.circle.fill" : "xmark.circle.fill")
                    .font(.system(size: 24, weight: .medium))
                    .foregroundColor(Paper.ink.opacity(0.6))
            }
            .buttonStyle(ScaleButtonStyle())
            .accessibilityLabel(Text(openTopicId != nil
                ? language.pick(hy: "Հետ", ru: "Назад", en: "Back")
                : language.pick(hy: "Փակել", ru: "Закрыть", en: "Close")))

            Spacer()

            Text(language.pick(hy: "Հավատքի հիմունքներ", ru: "Основы веры", en: "Basics of Faith"))
                .font(PaperFont.font(size: 18, weight: .semibold))
                .foregroundColor(Paper.ink)

            Spacer()

            Color.clear.frame(width: 24, height: 24)
        }
        .padding(.horizontal, 20)
        .padding(.top, 16)
        .padding(.bottom, 12)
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
            VStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 6) {
                    Text(language.pick(
                        hy: "Համառոտ՝ քրիստոնեական հավատքի գլխավորի մասին. ինչին ենք հավատում, ինչպես ենք աղոթում, ինչ է Եկեղեցին և նրա խորհուրդները։ Տեքստերը կարճ են. մանրամասների համար դիմեք ձեր ծխի քահանային։",
                        ru: "Коротко о главном в христианской вере: во что верим, как молимся, что такое Церковь и её таинства. Тексты кратки; за подробностями обращайтесь к священнику своего прихода.",
                        en: "A short guide to the heart of the Christian faith: what we believe, how we pray, what the Church and her sacraments are. The texts are brief; for more, turn to the priest of your parish."
                    ))
                    .font(PaperFont.font(size: 14))
                    .foregroundColor(Paper.inkSecondary)
                    .lineSpacing(4)
                    .fixedSize(horizontal: false, vertical: true)

                    Text(language.pick(
                        hy: "Կարդացել եք՝ \(store.readCount) / \(FaithBasicsTopics.all.count)",
                        ru: "Прочитано: \(store.readCount) из \(FaithBasicsTopics.all.count)",
                        en: "Read: \(store.readCount) of \(FaithBasicsTopics.all.count)"
                    ))
                    .font(PaperFont.font(size: 13, weight: .semibold))
                    .foregroundColor(Paper.gold)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.bottom, 4)

                ForEach(FaithBasicsTopics.all) { topic in
                    topicRow(topic)
                }

                assistantRow
            }
            .padding(.horizontal, 20)
            .padding(.top, 8)
            .padding(.bottom, 28)
        }
    }

    private func topicRow(_ topic: FaithBasicsTopic) -> some View {
        let isRead = store.isRead(topic.id)
        return Button {
            Haptics.impact(.light)
            Funnel.track("feature_used", ["feature": "faith_topic_\(topic.id)"])
            withAnimation(.easeInOut(duration: 0.25)) { openTopicId = topic.id }
        } label: {
            HStack(spacing: 14) {
                FaithBasicsTile(symbol: topic.symbol)

                VStack(alignment: .leading, spacing: 3) {
                    Text(topic.title.text(for: language))
                        .font(PaperFont.font(size: 16, weight: .semibold))
                        .foregroundColor(Paper.ink)
                        .multilineTextAlignment(.leading)
                        .lineLimit(2)
                    Text(topic.summary.text(for: language))
                        .font(PaperFont.font(size: 13))
                        .foregroundColor(Paper.inkSecondary)
                        .multilineTextAlignment(.leading)
                        .lineLimit(2)
                }

                Spacer(minLength: 0)

                if isRead {
                    Image(systemName: "checkmark.circle.fill")
                        .font(.system(size: 16))
                        .foregroundColor(Paper.moss)
                }

                Image(systemName: "chevron.right")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundColor(Paper.inkTertiary)
            }
            .padding(12)
            .frame(maxWidth: .infinity)
            .paperSheet(cornerRadius: 16)
        }
        .buttonStyle(ScaleButtonStyle())
    }

    /// Остались вопросы: вкладка помощника
    private var assistantRow: some View {
        Button {
            Haptics.impact(.light)
            dismiss()
            manager.activeTabSelection = 2
        } label: {
            HStack(spacing: 10) {
                Image(systemName: "sparkles")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundColor(Paper.gold)
                Text(language.pick(hy: "Հարցրեք օգնականին", ru: "Спросить помощника", en: "Ask the assistant"))
                    .font(PaperFont.font(size: 15, weight: .semibold))
                    .foregroundColor(Paper.ink)
                Spacer(minLength: 0)
                Image(systemName: "chevron.right")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundColor(Paper.inkTertiary)
            }
            .padding(14)
            .frame(maxWidth: .infinity)
            .paperSheet(cornerRadius: 16)
        }
        .buttonStyle(ScaleButtonStyle())
        .padding(.top, 4)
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
            VStack(alignment: .leading, spacing: 16) {
                titleBlock

                ForEach(Array(topic.blocks.enumerated()), id: \.offset) { _, block in
                    blockView(block)
                }

                if !topic.links.isEmpty {
                    linksBlock
                }

                readButton

                Text(language.pick(
                    hy: "Բացատրությունները գրվել են հավելվածի համար համառոտ և չեն փոխարինում քահանայի հետ զրույցին։ Սուրբ Գրքի հատվածները բերված են բառ առ բառ հավելվածի Աստվածաշնչից։",
                    ru: "Объяснения написаны для приложения кратко и не заменяют беседы со священником. Места из Писания приведены дословно из Библии приложения.",
                    en: "The explanations were written for this app in brief and do not replace a conversation with a priest. The passages from Scripture are quoted verbatim from the Bible in the app."
                ))
                .font(PaperFont.font(size: 11))
                .foregroundColor(Paper.inkSecondary)
                .lineSpacing(3)
                .fixedSize(horizontal: false, vertical: true)
            }
            .padding(.horizontal, 20)
            .padding(.top, 8)
            .padding(.bottom, 28)
        }
    }

    private var titleBlock: some View {
        HStack(alignment: .center, spacing: 14) {
            FaithBasicsTile(symbol: topic.symbol, side: 56)

            VStack(alignment: .leading, spacing: 4) {
                Text(topic.title.text(for: language))
                    .font(PaperFont.font(size: 22, weight: .semibold))
                    .foregroundColor(Paper.ink)
                    .fixedSize(horizontal: false, vertical: true)
                Text(topic.summary.text(for: language))
                    .font(PaperFont.font(size: 13))
                    .foregroundColor(Paper.inkSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }

            Spacer(minLength: 0)
        }
        .padding(.bottom, 4)
    }

    @ViewBuilder
    private func blockView(_ block: FaithBasicsBlock) -> some View {
        switch block {
        case .paragraph(let text):
            Text(text.text(for: language))
                .font(PaperFont.font(size: 16))
                .foregroundColor(Paper.ink)
                .lineSpacing(5)
                .fixedSize(horizontal: false, vertical: true)
        case .bullets(let items):
            VStack(alignment: .leading, spacing: 10) {
                ForEach(Array(items.enumerated()), id: \.offset) { _, item in
                    HStack(alignment: .top, spacing: 10) {
                        Image(systemName: "circle.fill")
                            .font(.system(size: 6))
                            .foregroundColor(Paper.gold)
                            .padding(.top, 8)
                        Text(item.text(for: language))
                            .font(PaperFont.font(size: 15))
                            .foregroundColor(Paper.ink)
                            .lineSpacing(4)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
            }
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
        VStack(alignment: .leading, spacing: 12) {
            ForEach(Array(paragraphs.enumerated()), id: \.offset) { _, paragraph in
                Text(paragraph.text(for: language))
                    .font(PaperFont.font(size: 17))
                    .foregroundColor(Paper.ink)
                    .lineSpacing(6)
                    .fixedSize(horizontal: false, vertical: true)
            }

            Rectangle()
                .fill(Paper.gold.opacity(0.3))
                .frame(height: 1)

            Text(source.text(for: language))
                .font(PaperFont.font(size: 12))
                .foregroundColor(Paper.inkSecondary)
                .lineSpacing(3)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .paperSheet(cornerRadius: 18)
    }

    private var linksBlock: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(language.pick(hy: "Ուր գնալ հետո", ru: "Куда дальше", en: "Where to go next"))
                .font(PaperFont.font(size: 13, weight: .semibold))
                .foregroundColor(Paper.gold)

            ForEach(topic.links) { link in
                Button {
                    onLink(link)
                } label: {
                    HStack(spacing: 10) {
                        Image(systemName: link.symbol)
                            .font(.system(size: 15, weight: .semibold))
                            .foregroundColor(Paper.gold)
                            .frame(width: 22)
                        Text(link.title(for: language))
                            .font(PaperFont.font(size: 15, weight: .semibold))
                            .foregroundColor(Paper.ink)
                        Spacer(minLength: 0)
                        Image(systemName: "chevron.right")
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundColor(Paper.inkTertiary)
                    }
                    .padding(14)
                    .frame(maxWidth: .infinity)
                    .paperSheet(cornerRadius: 14)
                }
                .buttonStyle(ScaleButtonStyle())
            }
        }
        .padding(.top, 4)
    }

    private var readButton: some View {
        let isRead = store.isRead(topic.id)
        return Button {
            Haptics.impact(.light)
            store.toggle(topic.id)
        } label: {
            HStack(spacing: 8) {
                Image(systemName: isRead ? "checkmark.circle.fill" : "circle")
                Text(isRead
                    ? language.pick(hy: "Կարդացված է", ru: "Прочитано", en: "Read")
                    : language.pick(hy: "Նշել որպես կարդացված", ru: "Отметить прочитанным", en: "Mark as read"))
            }
            .font(PaperFont.font(size: 15, weight: .semibold))
            .foregroundColor(isRead ? Paper.moss : Paper.onAccent)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 13)
            .background(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .fill(isRead ? Paper.moss.opacity(0.12) : Paper.accentFill)
            )
        }
        .buttonStyle(ScaleButtonStyle())
        .padding(.top, 4)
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
        VStack(alignment: .leading, spacing: 8) {
            Button {
                onOpen(book, chapter, from)
            } label: {
                HStack(spacing: 6) {
                    Image(systemName: "book.pages.fill")
                        .font(.system(size: 12))
                    Text(reference)
                        .font(PaperFont.font(size: 13, weight: .semibold))
                    Spacer(minLength: 0)
                    Image(systemName: "chevron.right")
                        .font(.system(size: 11, weight: .semibold))
                }
                .foregroundColor(Paper.gold)
            }
            .buttonStyle(ScaleButtonStyle())

            ForEach(lines) { line in
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    Text("\(line.number)")
                        .font(PaperFont.font(size: 11, weight: .semibold))
                        .foregroundColor(Paper.gold)
                        .frame(minWidth: 16, alignment: .trailing)
                    Text(line.text)
                        .font(PaperFont.font(size: 15))
                        .foregroundColor(Paper.ink)
                        .lineSpacing(4)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .paperSheet(cornerRadius: 16)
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
