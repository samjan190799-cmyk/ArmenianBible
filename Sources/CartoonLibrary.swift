import SwiftUI

// MARK: - Мультфильмы по Библии: каталог, отметки, список и карточка на Главной
// На Главной одна карточка на все мультфильмы. Она открывает список, список открывает плеер (CartoonStory.swift).
// Новый мультфильм: описать историю (как NoahStory.swift), поставить её в CartoonCatalog.all на её место по Библии
// и дать release на единицу больше прежнего. Карточка, список и отметки «новый» и «просмотрен» подхватят его сами.
// Цвета только из PaperTheme (Paper.*), чтобы раздел одинаково смотрелся в обеих темах.

/// Часть Библии, к которой относится история: по ней список делится на два раздела
enum CartoonTestament: CaseIterable {
    case old
    case new

    func title(_ language: AppLanguage) -> String {
        switch self {
        case .old: return language.pick(hy: "Հին Կտակարան", ru: "Ветхий Завет", en: "Old Testament")
        case .new: return language.pick(hy: "Նոր Կտակարան", ru: "Новый Завет", en: "New Testament")
        }
    }
}

enum CartoonCatalog {
    /// Все мультфильмы в порядке Библии
    static var all: [CartoonStory] { [NoahStory.story, DavidStory.story, JonahStory.story, NativityStory.story, BaptismStory.story] }

    /// Название раздела
    static func title(_ language: AppLanguage) -> String {
        language.pick(hy: "Աստվածաշնչյան մուլտֆիլմներ", ru: "Мультфильмы по Библии", en: "Bible Cartoons")
    }
}

extension CartoonStory {
    /// Длительность для списка: «1:29»
    var durationText: String {
        let seconds = Int(total.rounded())
        let rest = seconds % 60
        return "\(seconds / 60):" + (rest < 10 ? "0" : "") + "\(rest)"
    }
}

// MARK: - Что человек открывал и досматривал (только на телефоне, никуда не отправляется)

final class CartoonProgress: ObservableObject {
    static let shared = CartoonProgress()

    private let openedKey = "cartoons_opened_v1"
    private let finishedKey = "cartoons_finished_v1"

    @Published private(set) var opened: Set<String> = []
    @Published private(set) var finished: Set<String> = []

    private init() {
        opened = Set(UserDefaults.standard.stringArray(forKey: openedKey) ?? [])
        finished = Set(UserDefaults.standard.stringArray(forKey: finishedKey) ?? [])
    }

    /// Открывал. Для просмотров до появления списка смотрим привычку в HabitLog: её пишет тот же вызов статистики при открытии
    func isOpened(_ story: CartoonStory) -> Bool {
        if opened.contains(story.id) || isFinished(story) { return true }
        guard let habit = HabitLog.Habit(rawValue: story.id) else { return false }
        return HabitLog.visited().contains(habit)
    }

    /// Досмотрел. Раньше это видно только по предложению Premium: его показывают в конце истории
    func isFinished(_ story: CartoonStory) -> Bool {
        finished.contains(story.id) || UserDefaults.standard.object(forKey: story.offerKey) != nil
    }

    func markOpened(_ id: String) {
        guard !opened.contains(id) else { return }
        opened.insert(id)
        UserDefaults.standard.set(opened.sorted(), forKey: openedKey)
    }

    func markFinished(_ id: String) {
        guard !finished.contains(id) else { return }
        finished.insert(id)
        UserDefaults.standard.set(finished.sorted(), forKey: finishedKey)
    }

    /// Самый новый мультфильм, который человек ещё не открывал
    func newest(in stories: [CartoonStory]) -> CartoonStory? {
        stories.filter { !isOpened($0) }.max(by: { $0.release < $1.release })
    }
}

// MARK: - Карточка на главном экране

struct CartoonsBannerCardView: View {
    let language: AppLanguage
    let secondaryAccentColor: Color
    let primaryTextColor: Color
    let onOpen: () -> Void

    @ObservedObject private var progress = CartoonProgress.shared

    private var stories: [CartoonStory] { CartoonCatalog.all }

    var body: some View {
        let fresh = progress.newest(in: stories)
        let latest = stories.max(by: { $0.release < $1.release })
        HomeSectionCard(
            art: .cartoon((fresh ?? latest)?.tile ?? .nativity),
            eyebrow: kicker(isNew: fresh != nil),
            title: CartoonCatalog.title(language),
            subtitle: subtitle(fresh: fresh),
            onOpen: onOpen
        )
    }

    /// Над названием: «Новый мультфильм», пока самый новый не открывали, иначе сколько их всего
    private func kicker(isNew: Bool) -> String {
        if isNew {
            return language.pick(hy: "ՆՈՐ ՄՈՒԼՏՖԻԼՄ", ru: "НОВЫЙ МУЛЬТФИЛЬМ", en: "NEW CARTOON")
        }
        let count = stories.count
        return language.pick(
            hy: "\(count) ՄՈՒԼՏՖԻԼՄ",
            ru: "\(count) \(Self.russianCartoons(count))",
            en: count == 1 ? "1 CARTOON" : "\(count) CARTOONS"
        )
    }

    /// Под названием: новый мультфильм или все по порядку
    private func subtitle(fresh: CartoonStory?) -> String {
        if let fresh {
            return fresh.title(language)
        }
        return stories.map { $0.title(language) }.joined(separator: " · ")
    }

    /// «1 мультфильм», «2 мультфильма», «5 мультфильмов»
    private static func russianCartoons(_ count: Int) -> String {
        let ones = count % 10
        let tens = count % 100
        if ones == 1 && tens != 11 { return "МУЛЬТФИЛЬМ" }
        if (2...4).contains(ones) && !(12...14).contains(tens) { return "МУЛЬТФИЛЬМА" }
        return "МУЛЬТФИЛЬМОВ"
    }
}

// MARK: - Список мультфильмов

struct CartoonLibraryView: View {
    @Environment(\.dismiss) private var dismiss
    @ObservedObject private var manager = BibleManager.shared
    @ObservedObject private var progress = CartoonProgress.shared

    /// Мультфильм, который идёт поверх списка; закрыли — человек снова в списке
    @State private var playing: CartoonStory?

    private var language: AppLanguage { manager.appLanguage }

    var body: some View {
        ZStack {
            PaperBackground()

            VStack(spacing: 0) {
                LuysSheetBar(title: "", language: language) {
                    dismiss()
                }
                list
            }
        }
        .onAppear {
            Funnel.track("feature_used", ["feature": "cartoons_opened"])
        }
        .fullScreenCover(item: $playing) { story in
            CartoonStoryView(story: story)
        }
    }

    // MARK: Мультфильмы по Заветам
    private var list: some View {
        ScrollView(showsIndicators: false) {
            VStack(spacing: 26) {
                LuysScreenHeader(
                    art: .cartoon(CartoonCatalog.all.max(by: { $0.release < $1.release })?.tile ?? .nativity),
                    title: CartoonCatalog.title(language),
                    subtitle: language.pick(
                        hy: "Աստվածաշնչյան պատմություններ շարժման մեջ։ Ենթագրերը Աստվածաշնչի համարներն են՝ հավելվածի լեզվով։",
                        ru: "Библейские истории в движении. Подписи — стихи Библии на языке приложения.",
                        en: "Bible stories in motion. The captions are verses from the Bible in the app's language."
                    ),
                    language: language
                )

                ForEach(CartoonTestament.allCases, id: \.self) { testament in
                    let stories = CartoonCatalog.all.filter { $0.testament == testament }
                    if !stories.isEmpty {
                        LuysGroup(title: testament.title(language), language: language) {
                            ForEach(stories) { story in
                                row(story)
                                if story.id != stories.last?.id {
                                    LuysDivider(inset: 92)
                                }
                            }
                        }
                    }
                }

                Text(language.pick(
                    hy: "Նոր մուլտֆիլմներ կավելանան հաջորդ թարմացումներով",
                    ru: "Новые мультфильмы появятся в следующих обновлениях",
                    en: "New cartoons will come in future updates"
                ))
                .font(PaperFont.font(size: 13.5))
                .foregroundColor(Paper.inkSecondary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
            }
            .padding(.horizontal, 20)
            .padding(.bottom, 28)
            .frame(maxWidth: 640)
            .frame(maxWidth: .infinity)
        }
    }

    private func row(_ story: CartoonStory) -> some View {
        Button {
            Haptics.impact(.light)
            playing = story
        } label: {
            HStack(spacing: 14) {
                HomeNiche(art: .cartoon(story.tile), width: 62)

                VStack(alignment: .leading, spacing: 3) {
                    Text(story.title(language))
                        .font(PaperFont.font(size: 17, weight: .medium))
                        .foregroundColor(Paper.ink)
                    Text(story.blurb(language))
                        .font(PaperFont.font(size: 13.5))
                        .foregroundColor(Paper.inkSecondary)
                    status(story)
                        .padding(.top, 2)
                }
                .multilineTextAlignment(.leading)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)

                Image(systemName: "play.fill")
                    .font(.system(size: 14))
                    .foregroundColor(Paper.gold)
                    .offset(x: 1)
                    .frame(width: 40, height: 40)
                    .overlay(Circle().strokeBorder(Paper.gold.opacity(0.55), lineWidth: 1))
                    .accessibilityHidden(true)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 13)
            .contentShape(Rectangle())
            .accessibilityElement(children: .combine)
        }
        .buttonStyle(PaperRowButtonStyle())
    }

    /// «1:29 · Новый»: длительность и отметка в одну строку
    private func status(_ story: CartoonStory) -> some View {
        var mark = ""
        var color = Paper.inkSecondary
        if !progress.isOpened(story) {
            mark = language.pick(hy: "Նոր", ru: "Новый", en: "New")
            color = Paper.gold
        } else if progress.isFinished(story) {
            mark = language.pick(hy: "Դիտված է", ru: "Просмотрен", en: "Watched")
        }
        return HStack(spacing: 7) {
            Text(story.durationText)
                .font(PaperFont.font(size: 13).monospacedDigit())
                .foregroundColor(Paper.inkSecondary)
            if !mark.isEmpty {
                Text("·")
                    .foregroundColor(Paper.inkTertiary)
                Text(mark)
                    .font(PaperFont.font(size: 13, weight: .semibold))
                    .foregroundColor(color)
            }
        }
    }
}
