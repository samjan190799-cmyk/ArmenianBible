import SwiftUI

// MARK: - Мультфильм «Ноев ковчег»
// Здесь сцены, подписи и карточка Главной. Рисунок — NoahArt.swift и NoahScenes.swift, плеер — CartoonStory.swift.

enum NoahStory {
    static let genesis = 1

    static let scenes: [CartoonScene] = [
        // постройка
        CartoonScene(duration: 12, captions: [
            CartoonCaption(from: 0.8, book: genesis, chapter: 6, verses: 14...14),
            CartoonCaption(from: 7.0, book: genesis, chapter: 6, verses: 22...22)
        ]),
        // звери входят по паре
        CartoonScene(duration: 14, captions: [
            CartoonCaption(from: 0.8, book: genesis, chapter: 7, verses: 8...9)
        ]),
        // потоп
        CartoonScene(duration: 13, captions: [
            CartoonCaption(from: 0.6, book: genesis, chapter: 7, verses: 12...12),
            CartoonCaption(from: 6.0, book: genesis, chapter: 7, verses: 17...17)
        ]),
        // ковчег на водах
        CartoonScene(duration: 13, captions: [
            CartoonCaption(from: 0.6, book: genesis, chapter: 7, verses: 18...18),
            CartoonCaption(from: 6.0, book: genesis, chapter: 8, verses: 1...1)
        ]),
        // горы Араратские
        CartoonScene(duration: 11, captions: [
            CartoonCaption(from: 0.8, book: genesis, chapter: 8, verses: 4...4)
        ]),
        // голубь
        CartoonScene(duration: 14, captions: [
            CartoonCaption(from: 0.6, book: genesis, chapter: 8, verses: 8...8),
            CartoonCaption(from: 7.0, book: genesis, chapter: 8, verses: 11...11)
        ]),
        // радуга
        CartoonScene(duration: 12, captions: [
            CartoonCaption(from: 0.6, book: genesis, chapter: 9, verses: 13...13)
        ])
    ]

    static let story = CartoonStory(
        id: "noah",
        scenes: scenes,
        title: { $0.pick(hy: "Նոյյան տապանը", ru: "Ноев ковчег", en: "Noah's Ark") },
        subtitle: { $0.pick(hy: "Ըստ Ծննդոց գրքի, գլուխներ 6–9", ru: "По книге Бытие, главы 6–9", en: "From the Book of Genesis, chapters 6–9") },
        render: { scene, time, ambient, size, context in
            NoahArt.render(scene: scene, time: time, ambient: ambient, size: size, in: &context)
        }
    )
}

struct NoahStoryView: View {
    /// debugScene и debugSecond нужны для съёмки кадров в CI: история встаёт на паузу в заданной сцене и секунде
    var debugScene: Int? = nil
    var debugSecond: Double = 0

    var body: some View {
        CartoonStoryView(story: NoahStory.story, debugScene: debugScene, debugSecond: debugSecond)
    }
}

// MARK: - Карточка на главном экране

struct NoahBannerCardView: View {
    let language: AppLanguage
    let secondaryAccentColor: Color
    let primaryTextColor: Color
    let onOpen: () -> Void

    var body: some View {
        Button {
            onOpen()
        } label: {
            HStack(spacing: 14) {
                HomeArtTile(art: .noah)

                VStack(alignment: .leading, spacing: 4) {
                    Text(language.pick(hy: "ՄՈՒԼՏՖԻԼՄ", ru: "МУЛЬТФИЛЬМ", en: "ANIMATION"))
                        .font(PaperFont.font(size: 10, weight: .semibold))
                        .foregroundColor(Paper.cinnabar)
                        .tracking(1.2)
                    Text(NoahStory.story.title(language))
                        .font(PaperFont.font(size: 17, weight: .semibold))
                        .foregroundColor(primaryTextColor)
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                    Text(language.pick(
                        hy: "Ջրհեղեղի պատմությունը շարժման մեջ՝ Ծննդոց գրքի խոսքերով",
                        ru: "История потопа в движении, словами книги Бытие",
                        en: "The story of the flood in motion, in the words of Genesis"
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
