import SwiftUI

// MARK: - Мультфильм «Рождество Христово»
// Здесь сцены и подписи. Рисунок — NativityArt.swift и NativityScenes.swift, плеер — CartoonStory.swift.

enum NativityStory {
    static let luke = 42
    static let matthew = 40

    static let scenes: [CartoonScene] = [
        CartoonScene(duration: 12, captions: [
            CartoonCaption(from: 0.8, book: luke, chapter: 2, verses: 4...5)
        ]),
        CartoonScene(duration: 11, captions: [
            CartoonCaption(from: 0.8, book: luke, chapter: 2, verses: 6...6)
        ]),
        CartoonScene(duration: 14, captions: [
            CartoonCaption(from: 1.0, book: luke, chapter: 2, verses: 7...7)
        ]),
        CartoonScene(duration: 15, captions: [
            CartoonCaption(from: 0.6, book: luke, chapter: 2, verses: 8...8),
            CartoonCaption(from: 5.0, book: luke, chapter: 2, verses: 10...11),
            CartoonCaption(from: 10.5, book: luke, chapter: 2, verses: 14...14)
        ]),
        CartoonScene(duration: 12, captions: [
            CartoonCaption(from: 0.6, book: matthew, chapter: 2, verses: 2...2),
            CartoonCaption(from: 6.5, book: matthew, chapter: 2, verses: 9...10)
        ]),
        CartoonScene(duration: 13, captions: [
            CartoonCaption(from: 0.8, book: matthew, chapter: 2, verses: 11...11)
        ]),
        CartoonScene(duration: 7, captions: [
            CartoonCaption(from: 0.5, book: luke, chapter: 2, verses: 19...19)
        ])
    ]

    static let story = CartoonStory(
        id: "nativity",
        scenes: scenes,
        title: { $0.pick(hy: "Քրիստոսի ծնունդը", ru: "Рождество Христово", en: "The Nativity") },
        subtitle: { $0.pick(hy: "Ըստ Ղուկասի և Մատթեոսի Ավետարանների", ru: "По Евангелиям от Луки и Матфея", en: "From the Gospels of Luke and Matthew") },
        render: { scene, time, ambient, size, context in
            NativityArt.render(scene: scene, time: time, ambient: ambient, size: size, in: &context)
        }
    )

    // Этим пользуется съёмка рекламных кадров (PromoFrameExporter.swift)
    static var total: Double { story.total }
    static func start(of index: Int) -> Double { story.start(of: index) }
    static func locate(_ time: Double) -> (index: Int, time: Double) { story.locate(time) }
    static func text(for caption: CartoonCaption, language: AppLanguage) -> CartoonCaptionText {
        CartoonStory.text(for: caption, language: language)
    }
}

struct NativityStoryView: View {
    /// debugScene и debugSecond нужны для съёмки кадров в CI: история встаёт на паузу в заданной сцене и секунде
    var debugScene: Int? = nil
    var debugSecond: Double = 0

    var body: some View {
        CartoonStoryView(story: NativityStory.story, debugScene: debugScene, debugSecond: debugSecond)
    }
}

// MARK: - Карточка на главном экране

struct NativityBannerCardView: View {
    let language: AppLanguage
    let secondaryAccentColor: Color
    let primaryTextColor: Color
    let onOpen: () -> Void

    var body: some View {
        Button {
            onOpen()
        } label: {
            HStack(spacing: 14) {
                HomeArtTile(art: .nativity)

                VStack(alignment: .leading, spacing: 4) {
                    Text(language.pick(hy: "ՄՈՒԼՏՖԻԼՄ", ru: "МУЛЬТФИЛЬМ", en: "ANIMATION"))
                        .font(PaperFont.font(size: 10, weight: .semibold))
                        .foregroundColor(Paper.cinnabar)
                        .tracking(1.2)
                    Text(language.pick(hy: "Քրիստոսի ծնունդը", ru: "Рождество Христово", en: "The Nativity"))
                        .font(PaperFont.font(size: 17, weight: .semibold))
                        .foregroundColor(primaryTextColor)
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                    Text(language.pick(
                        hy: "Ավետարանական պատմություն շարժման մեջ՝ Ղուկասի և Մատթեոսի խոսքերով",
                        ru: "Евангельская история в движении, словами Луки и Матфея",
                        en: "The Gospel story in motion, in the words of Luke and Matthew"
                    ))
                    .font(PaperFont.font(size: 13))
                    .foregroundColor(secondaryAccentColor)
                    .lineLimit(2)
                }

                Spacer(minLength: 0)

                Image(systemName: "play.fill")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundColor(Paper.inkTertiary)
            }
            .padding(14)
            .paperSheet(cornerRadius: 18)
            .padding(.horizontal, 20)
        }
        .buttonStyle(FluidSpringButtonStyle(scaleDown: 0.96))
    }
}
