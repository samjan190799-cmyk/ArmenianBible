import Foundation

// MARK: - Символ веры Армянской Церкви
// Файл создан скриптом scripts/faith_basics_creed.mjs (не править руками: армянский текст берётся из издания, а не набирается).
// Армянский текст: Божественная литургия Армянской Церкви, «Профессия веры», онлайн-издание церковных книг
// (aaccorp.armeniancathedral.org, кн. 02, гл. 6, стихи 2-10), сверено по словам со вторым местом Символа веры в том же издании
// (обряд венчания, кн. 08, гл. 10). Орфография издания (классическая) сохранена.
// Русский и английский переводы сделаны для приложения с армянского.
// Четыре абзаца: Отец; Сын; Святой Дух; Церковь, крещение, воскресение, вечная жизнь.
enum FaithBasicsCreed {
    static let paragraphs: [FaithText] = [
        FaithText(
            hy: "Հաւատամք ի մի Աստուած՝ ի Հայրն ամենակալ, յարարիչն երկնի եւ երկրի, երեւելեաց եւ աներեւութից։",
            ru: "Веруем во единого Бога, Отца Вседержителя, Творца неба и земли, всего видимого и невидимого.",
            en: "We believe in one God, the Father Almighty, Maker of heaven and earth, of all things visible and invisible."
        ),
        FaithText(
            hy: "Եւ ի մի Տէր՝ Յիսուս Քրիստոս, յՈրդին Աստուծոյ, ծնեալն յԱստուծոյ Հօրէ՝ միածին, այսինքն յէութենէ Հօր։ Աստուած յԱստուծոյ, լոյս ի լուսոյ, Աստուած ճշմարիտ՝ յԱստուծոյ ճշմարտէ, ծնունդ եւ ոչ արարած։ Նոյն ինքն ի բնութենէ Հօր, որով ամենայն ինչ եղեւ յերկինս եւ ի վերայ երկրի, երեւելիք եւ աներեւոյթք։ Որ յաղագս մեր՝ մարդկան, եւ վասն մերոյ փրկութեան իջեալ ի յերկնից՝ մարմնացաւ, մարդացաւ, ծնաւ կատարելապէս ի Մարիամայ սրբոյ կուսէն՝ Հոգւովն Սրբով։ Որով էառ մարմին, հոգի եւ միտ եւ զամենայն որ ինչ է ի մարդ՝ ճշմարտապէս եւ ոչ կարծեօք։ Չարչարեալ, խաչեալ, թաղեալ, յերրորդ աւուր յարուցեալ ելեալ ի յերկինս նովին մարմնովն, նստաւ ընդ աջմէ Հօր։ Գալոց է նովին մարմնովն եւ փառօք Հօր ի դատել զկենդանիս եւ զմեռեալս, որոյ թագաւորութեանն ոչ գոյ վախճան։",
            ru: "И во единого Господа Иисуса Христа, Сына Божия, рождённого от Бога Отца, Единородного, то есть из существа Отца: Бога от Бога, Света от Света, Бога истинного от Бога истинного, рождённого, а не сотворённого, того же естества, что и Отец. Им всё сотворено на небе и на земле, видимое и невидимое. Ради нас, людей, и ради нашего спасения Он сошёл с небес, воплотился, стал человеком, родился совершенно от святой Девы Марии Духом Святым. Так Он принял тело, душу и ум и всё, что есть в человеке, истинно, а не мнимо. Пострадал, был распят, погребён, воскрес в третий день, вознёсся на небо тем же телом и воссел одесную Отца. Придёт тем же телом и во славе Отца судить живых и мёртвых, и Царству Его не будет конца.",
            en: "And in one Lord Jesus Christ, the Son of God, begotten of God the Father, the only-begotten, that is, of the substance of the Father: God from God, light from light, true God from true God, begotten, not made, of the same nature as the Father. Through Him all things came to be in heaven and on earth, visible and invisible. For us human beings and for our salvation He came down from heaven, took flesh, became man, and was born perfectly of the holy Virgin Mary by the Holy Spirit. So He took body, soul and mind, and everything that is in man, truly and not in appearance. He suffered, was crucified, was buried, rose again on the third day, ascended into heaven in the same body and sat at the right hand of the Father. He will come again in the same body and in the glory of the Father to judge the living and the dead, and of His kingdom there is no end."
        ),
        FaithText(
            hy: "Հաւատամք եւ ի Սուրբ Հոգին, յանեղն եւ ի կատարեալն, որ խօսեցաւ յօրէնս եւ ի Մարգարէս եւ յԱւետարանս։ Որ էջն ի Յորդանան, քարոզեաց յառաքեալսն եւ բնակեցաւ ի սուրբսն։",
            ru: "Веруем и в Духа Святого, несотворённого и совершенного, Который говорил в Законе, в пророках и в Евангелиях; сошёл на Иордан, проповедовал в апостолах и обитал в святых.",
            en: "We believe also in the Holy Spirit, uncreated and perfect, who spoke in the Law, in the Prophets and in the Gospels; who came down upon the Jordan, preached in the apostles and dwelt in the saints."
        ),
        FaithText(
            hy: "Հաւատամք եւ ի մի միայն ընդհանրական եւ առաքելական սուրբ Եկեղեցի։ Ի մի մկրտութիւն, յապաշխարութիւն, ի քաւութիւն եւ ի թողութիւն մեղաց։ Ի յարութիւն մեռելոց, ի դատաստանն յաւիտենից հոգւոց եւ մարմնոց յարքայութիւնն երկնից եւ ի կեանսն յաւիտենականս։",
            ru: "Веруем и в единую, вселенскую и апостольскую святую Церковь; в одно крещение, в покаяние, в очищение и прощение грехов; в воскресение мёртвых, в вечный суд над душами и телами, в Царство Небесное и в жизнь вечную.",
            en: "We believe also in one, universal and apostolic holy Church; in one baptism, in repentance, in the cleansing and forgiveness of sins; in the resurrection of the dead, in the everlasting judgment of souls and bodies, in the kingdom of heaven and in eternal life."
        )
    ]
}
