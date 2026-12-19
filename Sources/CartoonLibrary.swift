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

    @Environment(\.homeTileMode) private var tileMode

    var body: some View {
        if tileMode {
            tileBody
        } else {
            listBody
        }
    }

    private var tileBody: some View {
        let fresh = progress.newest(in: stories)
        let latest = stories.max(by: { $0.release < $1.release })
        let shown = fresh ?? latest
        return HomeTileButton(onOpen: onOpen) {
            HomeTileFace(
                icon: AnyView(HomeArtTile(art: shown?.tile ?? .nativity, side: 52)),
                eyebrow: kicker(isNew: fresh != nil),
                title: CartoonCatalog.title(language),
                subtitle: subtitle(fresh: fresh),
                primaryTextColor: primaryTextColor,
                secondaryTextColor: secondaryAccentColor
            )
        }
    }

    private var listBody: some View {
        let fresh = progress.newest(in: stories)
        let latest = stories.max(by: { $0.release < $1.release })
        let shown = fresh ?? latest
        return Button {
            onOpen()
        } label: {
            HStack(spacing: 14) {
                HomeArtTile(art: shown?.tile ?? .nativity)

                VStack(alignment: .leading, spacing: 4) {
                    Text(kicker(isNew: fresh != nil))
                        .font(PaperFont.font(size: 10, weight: .semibold))
                        .foregroundColor(Paper.cinnabar)
                        .tracking(1.2)
                    Text(CartoonCatalog.title(language))
                        .font(PaperFont.font(size: 17, weight: .semibold))
                        .foregroundColor(primaryTextColor)
                        .lineLimit(2)
                        .minimumScaleFactor(0.85)
                    Text(subtitle(fresh: fresh))
                        .font(PaperFont.font(size: 13))
                        .foregroundColor(secondaryAccentColor)
                        .lineLimit(2)
                }

                Spacer(minLength: 0)

                Image(systemName: "chevron.right")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundColor(Paper.inkTertiary)
            }
            .padding(14)
            .paperSheet(cornerRadius: 18)
            .padding(.horizontal, 20)
        }
        .buttonStyle(FluidSpringButtonStyle(scaleDown: 0.96))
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
                header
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

    // MARK: Верх экрана
    private var header: some View {
        HStack {
            Button {
                Haptics.impact(.light)
                dismiss()
            } label: {
                Image(systemName: "xmark.circle.fill")
                    .font(.system(size: 24, weight: .medium))
                    .foregroundColor(Paper.ink.opacity(0.6))
            }
            .buttonStyle(ScaleButtonStyle())
            .accessibilityLabel(Text(language.pick(hy: "Փակել", ru: "Закрыть", en: "Close")))

            Spacer()

            Text(CartoonCatalog.title(language))
                .font(PaperFont.font(size: 18, weight: .semibold))
                .foregroundColor(Paper.ink)
                .lineLimit(1)
                .minimumScaleFactor(0.7)

            Spacer()

            Color.clear.frame(width: 24, height: 24)
        }
        .padding(.horizontal, 20)
        .padding(.top, 16)
        .padding(.bottom, 12)
    }

    // MARK: Мультфильмы по Заветам
    private var list: some View {
        ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: 12) {
                Text(language.pick(
                    hy: "Աստվածաշնչյան պատմություններ շարժման մեջ։ Ենթագրերը Աստվածաշնչի համարներն են՝ հավելվածի լեզվով։",
                    ru: "Библейские истории в движении. Подписи — стихи Библии на языке приложения.",
                    en: "Bible stories in motion. The captions are verses from the Bible in the app's language."
                ))
                .font(PaperFont.font(size: 14))
                .foregroundColor(Paper.inkSecondary)
                .lineSpacing(4)
                .fixedSize(horizontal: false, vertical: true)

                ForEach(CartoonTestament.allCases, id: \.self) { testament in
                    let stories = CartoonCatalog.all.filter { $0.testament == testament }
                    if !stories.isEmpty {
                        Text(testament.title(language).uppercased())
                            .font(PaperFont.font(size: 11, weight: .semibold))
                            .foregroundColor(Paper.inkTertiary)
                            .tracking(1.2)
                            .padding(.top, 8)
                            .accessibilityAddTraits(.isHeader)

                        ForEach(stories) { story in
                            row(story)
                        }
                    }
                }

                HStack(spacing: 8) {
                    Image(systemName: "sparkles")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundColor(Paper.gold)
                    Text(language.pick(
                        hy: "Նոր մուլտֆիլմներ կավելանան հաջորդ թարմացումներով",
                        ru: "Новые мультфильмы появятся в следующих обновлениях",
                        en: "New cartoons will come in future updates"
                    ))
                    .font(PaperFont.font(size: 13))
                    .foregroundColor(Paper.inkTertiary)
                    .fixedSize(horizontal: false, vertical: true)
                }
                .padding(.top, 8)
            }
            .padding(.horizontal, 20)
            .padding(.top, 8)
            .padding(.bottom, 28)
        }
    }

    private func row(_ story: CartoonStory) -> some View {
        let isNew = !progress.isOpened(story)
        let isWatched = progress.isFinished(story)
        return Button {
            Haptics.impact(.light)
            playing = story
        } label: {
            HStack(spacing: 14) {
                HomeArtTile(art: story.tile, side: 64)

                VStack(alignment: .leading, spacing: 4) {
                    Text(story.title(language))
                        .font(PaperFont.font(size: 16, weight: .semibold))
                        .foregroundColor(Paper.ink)
                        .multilineTextAlignment(.leading)
                        .lineLimit(2)
                    Text(story.blurb(language))
                        .font(PaperFont.font(size: 13))
                        .foregroundColor(Paper.inkSecondary)
                        .multilineTextAlignment(.leading)
                        .lineLimit(2)

                    HStack(spacing: 10) {
                        HStack(spacing: 4) {
                            Image(systemName: "clock")
                            Text(story.durationText)
                        }
                        .font(PaperFont.font(size: 12))
                        .foregroundColor(Paper.inkTertiary)

                        if isNew {
                            Text(language.pick(hy: "Նոր", ru: "Новый", en: "New"))
                                .font(PaperFont.font(size: 11, weight: .semibold))
                                .foregroundColor(Paper.cinnabar)
                                .padding(.horizontal, 7)
                                .padding(.vertical, 2)
                                .overlay(Capsule().strokeBorder(Paper.cinnabar.opacity(0.6), lineWidth: 1))
                        } else if isWatched {
                            HStack(spacing: 4) {
                                Image(systemName: "checkmark.circle.fill")
                                Text(language.pick(hy: "Դիտված է", ru: "Просмотрен", en: "Watched"))
                            }
                            .font(PaperFont.font(size: 12, weight: .semibold))
                            .foregroundColor(Paper.moss)
                        }
                    }
                    .padding(.top, 2)
                }

                Spacer(minLength: 0)

                Image(systemName: "play.circle.fill")
                    .font(.system(size: 30))
                    .foregroundColor(Paper.gold)
            }
            .padding(12)
            .frame(maxWidth: .infinity)
            .paperSheet(cornerRadius: 16)
            .accessibilityElement(children: .combine)
        }
        .buttonStyle(ScaleButtonStyle())
    }
}
