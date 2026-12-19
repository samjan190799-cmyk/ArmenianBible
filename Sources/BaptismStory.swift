import SwiftUI

// MARK: - Мультфильм «Крещение Господне»
// Здесь сцены, подписи и карточка Главной. Рисунок — BaptismArt.swift и BaptismScenes.swift, плеер — CartoonStory.swift.
// Армянская Церковь празднует Рождество и Богоявление в один день, 6 января, поэтому этот мультфильм идёт рядом с «Рождеством».

enum BaptismStory {
    static let matthew = 40

    static let scenes: [CartoonScene] = [
        // пустыня у Иордана: Иоанн и идущий к нему народ
        CartoonScene(duration: 12, captions: [
            CartoonCaption(from: 0.8, book: matthew, chapter: 3, verses: 4...4),
            CartoonCaption(from: 7.0, book: matthew, chapter: 3, verses: 5...6)
        ]),
        // Иоанн проповедует
        CartoonScene(duration: 14, captions: [
            CartoonCaption(from: 0.8, book: matthew, chapter: 3, verses: 11...11)
        ]),
        // Иисус приходит к реке
        CartoonScene(duration: 11, captions: [
            CartoonCaption(from: 0.8, book: matthew, chapter: 3, verses: 13...13)
        ]),
        // входят в воду
        CartoonScene(duration: 13, captions: [
            CartoonCaption(from: 0.8, book: matthew, chapter: 3, verses: 15...15)
        ]),
        // небеса отверзаются, сходит голубь
        CartoonScene(duration: 14, captions: [
            CartoonCaption(from: 0.8, book: matthew, chapter: 3, verses: 16...16)
        ]),
        // глас с небес
        CartoonScene(duration: 12, captions: [
            CartoonCaption(from: 0.8, book: matthew, chapter: 3, verses: 17...17)
        ])
    ]

    static let story = CartoonStory(
        id: "baptism",
        scenes: scenes,
        title: { $0.pick(hy: "Տիրոջ մկրտությունը", ru: "Крещение Господне", en: "The Baptism of the Lord") },
        subtitle: { $0.pick(hy: "Ըստ Մատթեոսի Ավետարանի, գլուխ 3", ru: "По Евангелию от Матфея, глава 3", en: "From the Gospel of Matthew, chapter 3") },
        blurb: { BaptismStory.blurb($0) },
        tile: .baptism,
        testament: .new,
        release: 3,
        render: { scene, time, ambient, size, context in
            BaptismArt.render(scene: scene, time: time, ambient: ambient, size: size, in: &context)
        }
    )
}

struct BaptismStoryView: View {
    /// debugScene и debugSecond нужны для съёмки кадров в CI: история встаёт на паузу в заданной сцене и секунде
    var debugScene: Int? = nil
    var debugSecond: Double = 0

    var body: some View {
        CartoonStoryView(story: BaptismStory.story, debugScene: debugScene, debugSecond: debugSecond)
    }
}

// MARK: - Описание для списка мультфильмов

extension BaptismStory {
    static func blurb(_ language: AppLanguage) -> String {
        language.pick(
            hy: "Քրիստոսի մկրտությունը Հորդանան գետում՝ Ավետարանի խոսքերով",
            ru: "Крещение Иисуса в Иордане, словами Евангелия от Матфея",
            en: "The baptism of Jesus in the Jordan, in the words of Matthew"
        )
    }
}
