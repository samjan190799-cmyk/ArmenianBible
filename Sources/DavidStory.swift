import SwiftUI

// MARK: - Мультфильм «Давид и Голиаф»
// Здесь сцены, подписи и карточка Главной. Рисунок — DavidArt.swift и DavidScenes.swift, плеер — CartoonStory.swift.
// Стих об отсечённой голове великана (17:51) не взят: в мультфильме он падает и войско бежит, без жестокости.

enum DavidStory {
    /// Первая книга Царств (в базе армянской Библии — «Ա Թագավորներ»)
    static let firstSamuel = 9

    static let scenes: [CartoonScene] = [
        // два войска стоят друг против друга, из стана выходит великан
        CartoonScene(duration: 13, captions: [
            CartoonCaption(from: 0.8, book: firstSamuel, chapter: 17, verses: 3...3),
            CartoonCaption(from: 6.7, book: firstSamuel, chapter: 17, verses: 4...4)
        ]),
        // Голиаф вызывает на бой
        CartoonScene(duration: 12, captions: [
            CartoonCaption(from: 0.8, book: firstSamuel, chapter: 17, verses: 10...10),
            CartoonCaption(from: 6.7, book: firstSamuel, chapter: 17, verses: 11...11)
        ]),
        // Давид у царя Саула
        CartoonScene(duration: 13, captions: [
            CartoonCaption(from: 0.8, book: firstSamuel, chapter: 17, verses: 32...32),
            CartoonCaption(from: 7.0, book: firstSamuel, chapter: 17, verses: 37...37)
        ]),
        // пять гладких камней из ручья
        CartoonScene(duration: 12, captions: [
            CartoonCaption(from: 0.8, book: firstSamuel, chapter: 17, verses: 40...40)
        ]),
        // Давид и Голиаф лицом к лицу
        CartoonScene(duration: 14, captions: [
            CartoonCaption(from: 0.8, book: firstSamuel, chapter: 17, verses: 45...45),
            CartoonCaption(from: 7.0, book: firstSamuel, chapter: 17, verses: 47...47)
        ]),
        // камень, великан падает, войско Израиля торжествует
        CartoonScene(duration: 14, captions: [
            CartoonCaption(from: 0.8, book: firstSamuel, chapter: 17, verses: 49...49),
            CartoonCaption(from: 7.0, book: firstSamuel, chapter: 17, verses: 50...50)
        ])
    ]

    static let story = CartoonStory(
        id: "david",
        scenes: scenes,
        title: { $0.pick(hy: "Դավիթ և Գողիաթ", ru: "Давид и Голиаф", en: "David and Goliath") },
        subtitle: { $0.pick(hy: "Ըստ Ա Թագավորների գրքի, գլուխ 17", ru: "По Первой книге Царств, глава 17", en: "From 1 Samuel, chapter 17") },
        blurb: { DavidStory.blurb($0) },
        tile: .david,
        testament: .old,
        release: 5,
        render: { scene, time, ambient, size, context in
            DavidArt.render(scene: scene, time: time, ambient: ambient, size: size, in: &context)
        }
    )
}

struct DavidStoryView: View {
    /// debugScene и debugSecond нужны для съёмки кадров в CI: история встаёт на паузу в заданной сцене и секунде
    var debugScene: Int? = nil
    var debugSecond: Double = 0

    var body: some View {
        CartoonStoryView(story: DavidStory.story, debugScene: debugScene, debugSecond: debugSecond)
    }
}

// MARK: - Описание для списка мультфильмов

extension DavidStory {
    static func blurb(_ language: AppLanguage) -> String {
        language.pick(
            hy: "Հովիվ Դավիթը կանգնում է հսկայի առաջ. հինգ քար, պարսատիկ և հավատ՝ գրքի խոսքերով",
            ru: "Пастух Давид выходит против великана: пять камней, праща и вера, словами Первой книги Царств",
            en: "The shepherd David faces the giant: five stones, a sling and faith, in the words of 1 Samuel"
        )
    }
}
