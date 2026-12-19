import SwiftUI

// MARK: - Мультфильм «Иона и кит»
// Здесь сцены, подписи и карточка Главной. Рисунок — JonahArt.swift и JonahScenes.swift, плеер — CartoonStory.swift.

enum JonahStory {
    static let jonah = 32

    static let scenes: [CartoonScene] = [
        // Иона слышит повеление идти в Ниневию и уходит к кораблю
        CartoonScene(duration: 13, captions: [
            CartoonCaption(from: 0.8, book: jonah, chapter: 1, verses: 2...2),
            CartoonCaption(from: 6.7, book: jonah, chapter: 1, verses: 3...3)
        ]),
        // буря
        CartoonScene(duration: 10, captions: [
            CartoonCaption(from: 0.6, book: jonah, chapter: 1, verses: 4...4)
        ]),
        // Иону бросают в море, и оно утихает
        CartoonScene(duration: 12, captions: [
            CartoonCaption(from: 0.8, book: jonah, chapter: 1, verses: 12...12),
            CartoonCaption(from: 6.5, book: jonah, chapter: 1, verses: 15...15)
        ]),
        // большая рыба
        CartoonScene(duration: 12, captions: [
            CartoonCaption(from: 0.8, book: jonah, chapter: 1, verses: 17...17)
        ]),
        // во чреве рыбы
        CartoonScene(duration: 14, captions: [
            CartoonCaption(from: 0.8, book: jonah, chapter: 2, verses: 1...1),
            CartoonCaption(from: 5.0, book: jonah, chapter: 2, verses: 2...2)
        ]),
        // на суше, и снова в путь
        CartoonScene(duration: 13, captions: [
            CartoonCaption(from: 0.8, book: jonah, chapter: 2, verses: 10...10),
            CartoonCaption(from: 6.5, book: jonah, chapter: 3, verses: 3...3)
        ])
    ]

    static let story = CartoonStory(
        id: "jonah",
        scenes: scenes,
        title: { $0.pick(hy: "Հովնան և կետը", ru: "Иона и кит", en: "Jonah and the Whale") },
        subtitle: { $0.pick(hy: "Ըստ Հովնանի մարգարեության, գլուխներ 1–3", ru: "По книге пророка Ионы, главы 1–3", en: "From the Book of Jonah, chapters 1–3") },
        blurb: { JonahStory.blurb($0) },
        tile: .jonah,
        testament: .old,
        release: 4,
        render: { scene, time, ambient, size, context in
            JonahArt.render(scene: scene, time: time, ambient: ambient, size: size, in: &context)
        }
    )
}

struct JonahStoryView: View {
    /// debugScene и debugSecond нужны для съёмки кадров в CI: история встаёт на паузу в заданной сцене и секунде
    var debugScene: Int? = nil
    var debugSecond: Double = 0

    var body: some View {
        CartoonStoryView(story: JonahStory.story, debugScene: debugScene, debugSecond: debugSecond)
    }
}

// MARK: - Описание для списка мультфильмов

extension JonahStory {
    static func blurb(_ language: AppLanguage) -> String {
        language.pick(
            hy: "Հովնանը փախչում է Աստծուց, փոթորիկ, կետ և նոր ճանապարհ՝ գրքի խոսքերով",
            ru: "Иона бежит от Господа: буря, большая рыба и новый путь, словами книги пророка",
            en: "Jonah runs from God: a storm, a great fish and a new road, in the words of the prophet"
        )
    }
}
