import Foundation

// MARK: - Основы веры: данные
// Раздел «Основы веры» (карточка на Главной, FaithBasicsView.swift): 12 коротких тем на трёх языках.
// Происхождение каждого блока видно по его виду, и его проверяет scripts/faith_basics_check.mjs:
//   .paragraph и .bullets: объяснение, написанное для приложения (не церковный и не библейский текст). Показывается владельцу
//                          и перед выпуском в App Store проходит проверку священника;
//   .quote:                церковный текст со ссылкой на источник (Символ веры, Sources/FaithBasicsCreed.swift);
//   .passage:              Писание дословно из базы Библии приложения (Sources/bible.db): [книга, глава, с какого стиха, по какой].
// Номера книг стандартные: Исход 2, Матфея 40, Луки 42, Иоанна 43, Деяния 44, 1 Коринфянам 46, Ефесянам 49,
// 1 Фессалоникийцам 52, 2 Тимофею 55, Евреям 58, Иакова 59, 1 Иоанна 62.
// Каждая запись FaithText записывается так: FaithText(hy: "…", ru: "…", en: "…"), строки без прямых двойных кавычек внутри
// (скрипт проверки читает файл по этому образцу). Темы идут в том порядке, в котором они показаны в разделе.

// MARK: Модель

/// Один текст на трёх языках
struct FaithText {
    let hy: String
    let ru: String
    let en: String

    func text(for language: AppLanguage) -> String {
        language.pick(hy: hy, ru: ru, en: en)
    }
}

/// Куда ведёт кнопка «Куда дальше» в конце темы
enum FaithBasicsLink: String, Identifiable {
    case calendar
    case prayerHours
    case readingPlans
    case quiz
    case narek

    var id: String { rawValue }

    var symbol: String {
        switch self {
        case .calendar: return "calendar"
        case .prayerHours: return "sunrise.fill"
        case .readingPlans: return "calendar.badge.clock"
        case .quiz: return "questionmark.circle.fill"
        case .narek: return "headphones"
        }
    }

    func title(for language: AppLanguage) -> String {
        switch self {
        case .calendar:
            return language.pick(hy: "Եկեղեցական տոնացույց", ru: "Церковный календарь", en: "Church calendar")
        case .prayerHours:
            return language.pick(hy: "Աղոթք ժամերով", ru: "Молитвы по часам", en: "Prayers by the hour")
        case .readingPlans:
            return language.pick(hy: "Աստվածաշնչի ընթերցանության պլաններ", ru: "Планы чтения Библии", en: "Bible reading plans")
        case .quiz:
            return language.pick(hy: "Աստվածաշնչյան վիկտորինա", ru: "Библейская викторина", en: "Bible quiz")
        case .narek:
            return language.pick(hy: "Մատյան Ողբերգության", ru: "Книга скорбных песнопений", en: "Book of Lamentations")
        }
    }
}

/// Блок темы
enum FaithBasicsBlock {
    /// Объяснение (написано для приложения)
    case paragraph(FaithText)
    /// Список из нескольких пунктов (написан для приложения)
    case bullets([FaithText])
    /// Церковный текст по абзацам и строка с источником
    case quote([FaithText], source: FaithText)
    /// Писание из базы Библии: книга, глава, с какого стиха, по какой
    case passage(book: Int, chapter: Int, from: Int, to: Int)
}

/// Откуда взят блок: для проверки и для показа владельцу
enum FaithBasicsOrigin: String {
    case written
    case church
    case scripture
}

extension FaithBasicsBlock {
    var origin: FaithBasicsOrigin {
        switch self {
        case .paragraph, .bullets: return .written
        case .quote: return .church
        case .passage: return .scripture
        }
    }
}

struct FaithBasicsTopic: Identifiable {
    let id: String
    let symbol: String
    let title: FaithText
    let summary: FaithText
    let blocks: [FaithBasicsBlock]
    let links: [FaithBasicsLink]
}

// MARK: Темы

enum FaithBasicsTopics {
    static let all: [FaithBasicsTopic] = [
        trinity, christ, church, scripture, creed, prayer,
        commandments, love, repentance, sacraments, year, armenian
    ]

    // MARK: 1. Троица
    static let trinity = FaithBasicsTopic(
        id: "trinity",
        symbol: "triangle",
        title: FaithText(hy: "Սուրբ Երրորդություն", ru: "Один Бог в трёх Лицах", en: "One God in Three Persons"),
        summary: FaithText(
            hy: "Հայր, Որդի և Սուրբ Հոգի. Աստված մեկ է",
            ru: "Отец, Сын и Святой Дух: Бог един",
            en: "Father, Son and Holy Spirit: God is one"
        ),
        blocks: [
            .paragraph(FaithText(
                hy: "Քրիստոնյաները հավատում են մեկ Աստծու։ Նա ստեղծել է աշխարհը և մարդուն, սիրում է մեզ և հոգ է տանում յուրաքանչյուրի մասին։ Աստված հեռավոր ուժ չէ. Նա անձ է, և Նրան կարելի է դիմել աղոթքով։",
                ru: "Христиане верят в одного Бога. Он сотворил мир и человека, любит нас и заботится о каждом. Бог не далёкая сила: Он Личность, и к Нему можно обратиться в молитве.",
                en: "Christians believe in one God. He created the world and every person, loves us and cares for each of us. God is not a distant force: He is a Person, and we can speak to Him in prayer."
            )),
            .paragraph(FaithText(
                hy: "Աստված Իր մասին ավելին է հայտնել. Նա մեկ է, բայց միայնակ չէ։ Հայրը, Որդին և Սուրբ Հոգին երեք Անձ են և մեկ Աստվածություն։ Սա երեք աստվածներ չեն և նույն մեկի երեք անուններ չեն. Անձերը տարբեր են, իսկ Աստված մեկ է։",
                ru: "О Себе Бог открыл больше: Он един, но не одинок. Отец, Сын и Святой Дух — три Лица и одно Божество. Это не три бога и не три имени одного и того же: Лица различны, а Бог один.",
                en: "God has told us more about Himself: He is one, yet not alone. Father, Son and Holy Spirit are three Persons and one Godhead. These are not three gods, nor three names for the same one: the Persons are distinct, and God is one."
            )),
            .passage(book: 40, chapter: 3, from: 16, to: 17),
            .paragraph(FaithText(
                hy: "Երրորդության խորհուրդը չի կարելի մինչև վերջ ըմբռնել, և դա մեզանից չեն պահանջում։ Այն ընդունվում է հավատքով և ճանաչվում Աստծու գործերով. Հայրը ստեղծում է, Որդին փրկում է, Սուրբ Հոգին սրբագործում է և բնակվում հավատացյալների մեջ։ Եկեղեցին սա դավանում է Հավատո հանգանակում և փառաբանության մեջ՝ «Փառք Հորը, Որդուն և Սուրբ Հոգուն»։",
                ru: "Тайну Троицы нельзя понять до конца, и от нас этого не требуют. Её принимают верой и узнают по делам: Отец творит, Сын спасает, Святой Дух освящает и живёт в верующих. Церковь исповедует это в Символе веры и в славословии «Слава Отцу и Сыну и Святому Духу».",
                en: "The mystery of the Trinity cannot be fully understood, and nobody asks that of us. It is received by faith and recognized by what God does: the Father creates, the Son saves, the Holy Spirit sanctifies and dwells in believers. The Church confesses this in the Creed and in the doxology “Glory to the Father and to the Son and to the Holy Spirit.”"
            )),
            .passage(book: 40, chapter: 28, from: 19, to: 20)
        ],
        links: []
    )

    // MARK: 2. Иисус Христос
    static let christ = FaithBasicsTopic(
        id: "christ",
        symbol: "cross.fill",
        title: FaithText(hy: "Հիսուս Քրիստոս", ru: "Иисус Христос", en: "Jesus Christ"),
        summary: FaithText(
            hy: "Աստվածը մարդ դարձավ, մեռավ մեզ համար և հարություն առավ",
            ru: "Бог стал человеком, умер за нас и воскрес",
            en: "God became man, died for us and rose again"
        ),
        blocks: [
            .paragraph(FaithText(
                hy: "Հիսուս Քրիստոսը Աստծու Որդին է։ Մեզ համար Նա մարդ դարձավ. ծնվեց Մարիամ Կույսից Սուրբ Հոգու զորությամբ։ Նա կատարյալ Աստված է և կատարյալ մարդ, և Նրա մեջ մեղք չկա։",
                ru: "Иисус Христос — Сын Божий. Ради нас Он стал человеком: родился от Девы Марии силой Святого Духа. Он совершенный Бог и совершенный человек, и в Нём нет греха.",
                en: "Jesus Christ is the Son of God. For our sake He became man: He was born of the Virgin Mary by the power of the Holy Spirit. He is perfect God and perfect man, and in Him there is no sin."
            )),
            .passage(book: 43, chapter: 1, from: 14, to: 14),
            .paragraph(FaithText(
                hy: "Նա ուսուցանեց մարդկանց, բժշկեց հիվանդներին, թողություն տվեց մեղքերին։ Հետո Նրան դատապարտեցին և խաչեցին։ Նա մահը կրեց ամբողջ աշխարհի մեղքերի համար, որպեսզի մեզ ազատի մեղքի և մահվան իշխանությունից։",
                ru: "Он учил людей, исцелял больных, прощал грехи. Потом Его осудили и распяли. Он принял смерть за грехи всего мира, чтобы освободить нас от власти греха и смерти.",
                en: "He taught the people, healed the sick and forgave sins. Then He was condemned and crucified. He accepted death for the sins of the whole world, to set us free from the power of sin and death."
            )),
            .passage(book: 43, chapter: 3, from: 16, to: 17),
            .paragraph(FaithText(
                hy: "Երրորդ օրը Նա հարություն առավ մեռելներից, համբարձվեց երկինք և նստեց Հոր աջ կողմում։ Նա նորից կգա՝ դատելու կենդանիներին և մեռելներին։ Հարությունը քրիստոնեական հավատքի սիրտն է. նրա վրա է հիմնված հավիտենական կյանքի մեր հույսը։",
                ru: "На третий день Он воскрес из мёртвых, вознёсся на небо и сидит одесную Отца. Он придёт снова судить живых и мёртвых. Воскресение — сердце христианской веры: на нём держится наша надежда на вечную жизнь.",
                en: "On the third day He rose from the dead, ascended into heaven and sits at the right hand of the Father. He will come again to judge the living and the dead. The Resurrection is the heart of the Christian faith: our hope of eternal life rests on it."
            )),
            .passage(book: 46, chapter: 15, from: 3, to: 4),
            .paragraph(FaithText(
                hy: "Քրիստոսին կոչում են Փրկիչ։ Նրան հավատալը նշանակում է Նրան վստահել քո կյանքը, հետևել Նրան և փորձել ապրել այնպես, ինչպես Նա է սովորեցրել։",
                ru: "Христа называют Спасителем. Верить в Него значит доверить Ему свою жизнь, идти за Ним и стараться жить так, как Он учил.",
                en: "Christ is called the Savior. To believe in Him means to entrust your life to Him, to follow Him and to try to live as He taught."
            ))
        ],
        links: []
    )

    // MARK: 3. Святой Дух и Церковь
    static let church = FaithBasicsTopic(
        id: "church",
        symbol: "building.columns.fill",
        title: FaithText(hy: "Սուրբ Հոգին և Եկեղեցին", ru: "Святой Дух и Церковь", en: "The Holy Spirit and the Church"),
        summary: FaithText(
            hy: "Սուրբ Հոգին բնակվում է հավատացյալների մեջ. Եկեղեցին Քրիստոսի ընտանիքն է",
            ru: "Дух Святой живёт в верующих; Церковь — семья Христа",
            en: "The Holy Spirit lives in believers; the Church is Christ’s family"
        ),
        blocks: [
            .paragraph(FaithText(
                hy: "Սուրբ Հոգին Երրորդության երրորդ Անձն է. Նա Աստված է, ոչ թե անդեմ ուժ։ Նա խոսեց մարգարեների և առաքյալների միջոցով, Քրիստոսի մկրտության ժամանակ իջավ Հորդանանի վրա, իսկ Հոգեգալստյան օրը իջավ առաքյալների վրա։",
                ru: "Святой Дух — третье Лицо Троицы, Бог, а не безличная сила. Он говорил через пророков и апостолов, сошёл на Иордан при крещении Христа, а в день Пятидесятницы сошёл на апостолов.",
                en: "The Holy Spirit is the third Person of the Trinity: God, not an impersonal force. He spoke through the prophets and apostles, came down at the Jordan when Christ was baptized, and on the day of Pentecost came upon the apostles."
            )),
            .passage(book: 44, chapter: 2, from: 1, to: 4),
            .paragraph(FaithText(
                hy: "Սուրբ Հոգին մխիթարում է, ուսուցանում և սրբագործում։ Նա բնակվում է մկրտվածների մեջ և օգնում է նրանց հասկանալ Սուրբ Գիրքը, աղոթել, բարիք գործել և պայքարել մեղքի դեմ։",
                ru: "Дух Святой утешает, наставляет и освящает. Он живёт в крещёных, помогает понимать Писание, молиться, делать добро и бороться с грехом.",
                en: "The Holy Spirit comforts, teaches and sanctifies. He lives in the baptized and helps them to understand the Scriptures, to pray, to do good and to struggle against sin."
            )),
            .passage(book: 43, chapter: 14, from: 26, to: 26),
            .paragraph(FaithText(
                hy: "Եկեղեցին միայն շենք չէ, այլ այն մարդիկ, որոնց Քրիստոսը հավաքել է Իր շուրջը. Նրա Մարմինը և Նրա ընտանիքը։ Հավատո հանգանակը նրան անվանում է մեկ, ընդհանրական և առաքելական. նա սկիզբ է առնում առաքյալներից և պահպանում է նրանց հավատքը։",
                ru: "Церковь — это не только здание, а люди, которых Христос собрал вокруг Себя: Его Тело и Его семья. Символ веры называет её единой, вселенской и апостольской: она идёт от апостолов и хранит их веру.",
                en: "The Church is not only a building but the people whom Christ has gathered around Himself: His Body and His family. The Creed calls her one, universal and apostolic: she comes from the apostles and keeps their faith."
            )),
            .passage(book: 49, chapter: 4, from: 4, to: 6),
            .paragraph(FaithText(
                hy: "Եկեղեցում մարդը միայնակ չէ. նա աղոթում է ուրիշների հետ, ստանում է խորհուրդներ, սովորում է և ծառայում։ Յուրաքանչյուր քրիստոնյա այս ընտանիքի անդամ է։",
                ru: "В Церкви человек не один: он молится вместе с другими, получает таинства, учится и служит. Каждый христианин — часть этой семьи.",
                en: "In the Church a person is not alone: he prays together with others, receives the sacraments, learns and serves. Every Christian is part of this family."
            ))
        ],
        links: []
    )

    // MARK: 4. Священное Писание
    static let scripture = FaithBasicsTopic(
        id: "scripture",
        symbol: "book.closed.fill",
        title: FaithText(hy: "Սուրբ Գիրքը", ru: "Священное Писание", en: "Holy Scripture"),
        summary: FaithText(
            hy: "Աստծու խոսքը. ինչպես կարդալ Աստվածաշունչը և ինչից սկսել",
            ru: "Слово Божие: как читать Библию и с чего начать",
            en: "The Word of God: how to read the Bible and where to begin"
        ),
        blocks: [
            .paragraph(FaithText(
                hy: "Աստվածաշունչը սուրբ գրքերի ժողովածու է, որոնցում Աստված խոսում է մարդկանց հետ։ Հին Կտակարանը պատմում է, թե ինչպես Աստված աշխարհը պատրաստեց Փրկչի գալստյանը։ Նոր Կտակարանը պատմում է Քրիստոսի, Նրա աշակերտների և առաջին քրիստոնեական համայնքների մասին։",
                ru: "Библия — собрание священных книг, в которых Бог говорит с людьми. Ветхий Завет рассказывает, как Бог готовил мир к приходу Спасителя. Новый Завет — о Христе, Его учениках и первых христианских общинах.",
                en: "The Bible is a collection of sacred books in which God speaks to people. The Old Testament tells how God prepared the world for the coming of the Savior. The New Testament tells of Christ, His disciples and the first Christian communities."
            )),
            .paragraph(FaithText(
                hy: "Եկեղեցին հավատում է, որ Սուրբ Գիրքը գրվել է մարդկանց կողմից՝ Սուրբ Հոգու ներշնչմամբ։ Այն կարդում են ոչ միայն որպես պատմություն կամ իմաստություն, այլ որպես քեզ անձամբ ուղղված խոսք։",
                ru: "Церковь верит, что Писание написано людьми под действием Святого Духа. Его читают не только как историю или мудрость, а как слово, обращённое лично к тебе.",
                en: "The Church believes that the Scriptures were written by people inspired by the Holy Spirit. They are read not only as history or wisdom, but as a word addressed to you personally."
            )),
            .passage(book: 55, chapter: 3, from: 16, to: 17),
            .paragraph(FaithText(
                hy: "Հայ ժողովուրդը Աստվածաշունչը ստացավ մայրենի լեզվով շատ վաղ։ Հինգերորդ դարի սկզբին Սուրբ Մեսրոպ Մաշտոցը ստեղծեց հայոց այբուբենը, և շուտով Սուրբ Գիրքը թարգմանվեց հայերեն։ Այդ թարգմանությունը վաղուց կոչվում է «Թարգմանությունների թագուհի»։",
                ru: "Армянский народ получил Библию на родном языке очень рано. В начале V века святой Месроп Маштоц создал армянский алфавит, и вскоре Писание было переведено на армянский. Этот перевод издавна называют «Царицей переводов».",
                en: "The Armenian people received the Bible in their own language very early. In the early fifth century Saint Mesrop Mashtots created the Armenian alphabet, and soon the Scriptures were translated into Armenian. This translation has long been called the “Queen of Translations.”"
            )),
            .paragraph(FaithText(
                hy: "Ինչից սկսել. կարդացեք Հովհաննեսի Ավետարանը, հետո Ղուկասի Ավետարանը և Գործք առաքելոցը, ապա՝ Սաղմոսները և Հռոմեացիներին ուղղված թուղթը։ Կարդացեք քիչ-քիչ, ամեն օր և առանց շտապելու։ Հավելվածում դրա համար կան ընթերցանության պլաններ։",
                ru: "С чего начать: прочтите Евангелие от Иоанна, затем Евангелие от Луки и Деяния апостолов, потом Псалмы и Послание к Римлянам. Читайте понемногу, каждый день и не торопясь. В приложении для этого есть планы чтения.",
                en: "Where to begin: read the Gospel of John, then the Gospel of Luke and the Acts of the Apostles, then the Psalms and the Letter to the Romans. Read a little every day, without hurrying. The app has reading plans for this."
            )),
            .passage(book: 58, chapter: 4, from: 12, to: 12)
        ],
        links: [.readingPlans]
    )

    // MARK: 5. Символ веры
    static let creed = FaithBasicsTopic(
        id: "creed",
        symbol: "scroll.fill",
        title: FaithText(hy: "Հավատո հանգանակ", ru: "Символ веры", en: "The Creed"),
        summary: FaithText(
            hy: "Ինչին է հավատում Եկեղեցին. ամբողջական տեքստը",
            ru: "Во что верит Церковь: полный текст",
            en: "What the Church believes: the full text"
        ),
        blocks: [
            .paragraph(FaithText(
                hy: "Հավատո հանգանակը համառոտ դավանություն է այն բանի, ինչին հավատում է Եկեղեցին։ Այն ասվում է յուրաքանչյուր Սուրբ պատարագի ժամանակ։ Այն սկիզբ է առնում 325 թվականին Նիկիայի առաջին տիեզերական ժողովում ընդունված հանգանակից։ Ստորև բերված է տեքստը այնպես, ինչպես ասվում է Հայաստանեայց Եկեղեցում։",
                ru: "Символ веры — краткое исповедание того, во что верит Церковь. Его произносят на каждой Божественной литургии. Он восходит к Символу веры, принятому на Первом Вселенском соборе в Никее в 325 году. Ниже текст, как он читается в Армянской Церкви.",
                en: "The Creed is a short confession of what the Church believes. It is said at every Divine Liturgy. It goes back to the Creed adopted at the First Ecumenical Council at Nicaea in 325. Below is the text as it is said in the Armenian Church."
            )),
            .quote(FaithBasicsCreed.paragraphs, source: FaithText(
                hy: "Հայերեն տեքստը՝ Հայաստանեայց Եկեղեցու Սուրբ պատարագի կարգից, եկեղեցական գրքերի առցանց հրատարակությունից (aaccorp.armeniancathedral.org, գիրք 02, գլուխ 6), համեմատված նույն հրատարակության մեջ Հանգանակի երկրորդ տեղի (պսակի կարգ) հետ։ Ռուսերեն և անգլերեն թարգմանությունները արվել են հավելվածի համար։",
                ru: "Армянский текст: из чина Божественной литургии Армянской Церкви, онлайн-издание церковных книг aaccorp.armeniancathedral.org (кн. 02, гл. 6), сверено со вторым местом Символа веры в том же издании (обряд венчания). Русский перевод сделан для приложения.",
                en: "Armenian text: from the order of the Divine Liturgy of the Armenian Church, in the online edition of the church books at aaccorp.armeniancathedral.org (book 02, ch. 6), checked against the second occurrence of the Creed in the same edition (the marriage rite). The English translation was made for this app."
            )),
            .paragraph(FaithText(
                hy: "Պատարագի ժամանակ Հանգանակից հետո ասվում են նաև Որդու և Սուրբ Հոգու աստվածությունը ժխտող ուսմունքները մերժող խոսքեր և Սուրբ Երրորդության փառաբանություն։ Այստեղ բերված է միայն հանգանակը։",
                ru: "На литургии после Символа веры произносятся ещё слова об отвержении учений, которые отрицают божественность Сына и Духа Святого, и славословие Святой Троице. Здесь приведён только сам Символ веры.",
                en: "At the Liturgy, after the Creed, further words are said rejecting the teachings that deny the divinity of the Son and of the Holy Spirit, together with a doxology to the Holy Trinity. Only the Creed itself is given here."
            ))
        ],
        links: []
    )

    // MARK: 6. «Отче наш» и молитва
    static let prayer = FaithBasicsTopic(
        id: "prayer",
        symbol: "hands.sparkles.fill",
        title: FaithText(hy: "«Հայր մեր» և ինչպես աղոթել", ru: "«Отче наш» и как молиться", en: "The Lord’s Prayer and how to pray"),
        summary: FaithText(
            hy: "Ինչպես է աղոթել սովորեցրել Ինքը՝ Քրիստոսը",
            ru: "Как учил молиться сам Христос",
            en: "How Christ Himself taught us to pray"
        ),
        blocks: [
            .paragraph(FaithText(
                hy: "Աշակերտները խնդրեցին Հիսուսին. «Սովորեցրու մեզ աղոթել»։ Եվ Նա նրանց տվեց «Հայր մեր» աղոթքը։ Այն ասվում է Եկեղեցու ժամերգություններին, և քրիստոնյաները կրկնում են այն ամեն օր։",
                ru: "Ученики попросили Иисуса: «Научи нас молиться». И Он дал им молитву «Отче наш». Её читают на богослужении Церкви, и христиане повторяют её каждый день.",
                en: "The disciples asked Jesus, “Teach us to pray.” And He gave them the Lord’s Prayer. It is said at the services of the Church, and Christians repeat it every day."
            )),
            .passage(book: 40, chapter: 6, from: 9, to: 13),
            .paragraph(FaithText(
                hy: "Աղոթքը զրույց է Աստծու հետ։ Գեղեցիկ խոսքեր պետք չեն. կարելի է խոսել քո սեփական խոսքերով՝ ինչպես հոր հետ։ Շնորհակալություն հայտնիր, խնդրիր, ներողություն խնդրիր և աղոթիր ուրիշների համար։",
                ru: "Молитва — это разговор с Богом. Красивые слова не нужны: можно говорить своими словами, как с отцом. Благодарите, просите, просите прощения и молитесь о других.",
                en: "Prayer is a conversation with God. Fine words are not needed: you can speak in your own words, as to a father. Give thanks, ask, ask forgiveness, and pray for others."
            )),
            .paragraph(FaithText(
                hy: "Աղոթքի պարզ կարգ. շնորհակալություն հայտնել Աստծուն, ներողություն խնդրել, օգնություն խնդրել քեզ և սիրելիներիդ համար և վերջացնել «Ամեն» խոսքով, որ նշանակում է «թող այդպես լինի»։ Լավ է աղոթել միշտ նույն ժամին՝ հանգիստ տեղում։",
                ru: "Простой порядок молитвы: сказать Богу спасибо; попросить прощения; попросить помощи для себя и для близких; закончить словом «Аминь», что значит «да будет так». Хорошо молиться в одно и то же время, в тихом месте.",
                en: "A simple order for prayer: say thank you to God; ask forgiveness; ask for help for yourself and your loved ones; end with “Amen,” which means “so be it.” It is good to pray at the same time each day, in a quiet place."
            )),
            .passage(book: 52, chapter: 5, from: 16, to: 18),
            .paragraph(FaithText(
                hy: "Օգնում են նաև պատրաստի աղոթքները. դրանք խոսքեր են տալիս, երբ սեփականները չկան։ Հավելվածում կա «Աղոթք ժամերով» բաժինը (առավոտ, կեսօր, երեկո, գիշեր)։",
                ru: "Помогают и готовые молитвы: они подсказывают слова, когда своих нет. В приложении есть раздел «Молитвы по часам» (утро, день, вечер, ночь).",
                en: "Ready-made prayers help too: they give you words when you have none of your own. The app has a section called “Prayers by the hour” (morning, midday, evening, night)."
            ))
        ],
        links: [.prayerHours]
    )

    // MARK: 7. Десять заповедей
    static let commandments = FaithBasicsTopic(
        id: "commandments",
        symbol: "list.number",
        title: FaithText(hy: "Տասը պատվիրան", ru: "Десять заповедей", en: "The Ten Commandments"),
        summary: FaithText(
            hy: "Օրենքը, որ Աստված տվեց Մովսեսին Սինա լեռան վրա",
            ru: "Закон, который Бог дал Моисею на Синае",
            en: "The law God gave to Moses on Sinai"
        ),
        blocks: [
            .paragraph(FaithText(
                hy: "Աստված տասը պատվիրանները տվեց Իսրայելի ժողովրդին Մովսեսի միջոցով՝ Սինա լեռան վրա։ Դրանք չեն չեղարկվել. Քրիստոսն ասաց, որ եկել է ոչ թե լուծելու օրենքը, այլ կատարելու։ Առաջին պատվիրանները ասում են, թե ինչպես վերաբերվել Աստծուն, մնացածը՝ թե ինչպես վերաբերվել մարդկանց։",
                ru: "Десять заповедей Бог дал народу Израиля через Моисея на горе Синай. Они не отменены: Христос сказал, что пришёл не нарушить закон, а исполнить его. Первые заповеди говорят, как относиться к Богу, остальные — как относиться к людям.",
                en: "God gave the Ten Commandments to the people of Israel through Moses on Mount Sinai. They have not been abolished: Christ said that He came not to abolish the law but to fulfill it. The first commandments tell how to relate to God, the rest how to relate to people."
            )),
            .passage(book: 40, chapter: 5, from: 17, to: 17),
            .passage(book: 2, chapter: 20, from: 2, to: 17),
            .paragraph(FaithText(
                hy: "Պատվիրանները արգելքների պարզ ցանկ չեն, այլ ցանկապատ, որ պահպանում է կյանքը՝ մարդուն, ընտանիքը, հասարակությունը և հավատքը։ Դրանք սովորեցնում են սեր Աստծու և մերձավորի հանդեպ և օգնում են տեսնել, որտեղ ենք մեղանչել։",
                ru: "Заповеди — не просто список запретов, а ограда, которая бережёт жизнь: человека, семью, общество и веру. Они учат любви к Богу и ближнему и помогают увидеть, в чём мы согрешили.",
                en: "The commandments are not merely a list of prohibitions but a fence that protects life: the person, the family, society and faith. They teach love for God and neighbor and help us see where we have sinned."
            ))
        ],
        links: []
    )

    // MARK: 8. Заповедь любви и Блаженства
    static let love = FaithBasicsTopic(
        id: "love",
        symbol: "heart.fill",
        title: FaithText(hy: "Սիրո պատվիրանը և Երանությունները", ru: "Заповедь любви и Блаженства", en: "The Commandment of Love and the Beatitudes"),
        summary: FaithText(
            hy: "Գլխավորը՝ սիրել Աստծուն և մերձավորին",
            ru: "Главное: любить Бога и ближнего",
            en: "The heart of it: love God and your neighbor"
        ),
        blocks: [
            .paragraph(FaithText(
                hy: "Երբ Քրիստոսին հարցրին, թե որ պատվիրանն է մեծագույնը, Նա պատասխանեց. սիրել քո Տեր Աստծուն ամբողջ սրտով, ամբողջ հոգով և ամբողջ մտքով, իսկ մերձավորին՝ ինչպես քեզ։ Այս երկու պատվիրանների վրա է հիմնված ամբողջ օրենքը։",
                ru: "Когда Христа спросили, какая заповедь главная, Он ответил: любить Господа Бога всем сердцем, всей душой и всем разумением, а ближнего — как самого себя. На этих двух заповедях держится весь закон.",
                en: "When Christ was asked which commandment is the greatest, He answered: to love the Lord your God with all your heart, soul and mind, and your neighbor as yourself. The whole law rests on these two commandments."
            )),
            .passage(book: 40, chapter: 22, from: 37, to: 40),
            .passage(book: 43, chapter: 13, from: 34, to: 35),
            .paragraph(FaithText(
                hy: "Երանությունները Լեռան քարոզի սկիզբն են։ Քրիստոսը երանի է տալիս ոչ թե նրանց, ովքեր ամեն ինչ ունեն, այլ խոնարհներին, ողորմածներին, մաքուր սրտով մարդկանց, խաղաղարարներին և նրանց, ովքեր չարչարվում են արդարության համար։ Սա քրիստոնյայի դիմանկարն է։",
                ru: "Блаженства — начало Нагорной проповеди. Христос называет счастливыми не тех, у кого всё есть, а смиренных, милосердных, чистых сердцем, миротворцев и тех, кто терпит за правду. Это портрет христианина.",
                en: "The Beatitudes open the Sermon on the Mount. Christ calls happy not those who have everything, but the humble, the merciful, the pure in heart, the peacemakers and those who suffer for righteousness’ sake. It is a portrait of a Christian."
            )),
            .passage(book: 40, chapter: 5, from: 3, to: 12),
            .paragraph(FaithText(
                hy: "Սուրբ Գրքում սերը միայն զգացմունք չէ, այլ գործեր. ներել, օգնել, ճշմարտությունն ասել, աղոթել վիրավորողների համար։ Ինքը՝ Քրիստոսը, մեզ տվել է պարզ կանոն ամեն օրվա համար։",
                ru: "Любовь в Писании — не только чувство, но и дела: прощать, помогать, говорить правду, молиться за обидевших. Сам Христос дал простое правило на каждый день.",
                en: "In Scripture love is not only a feeling but deeds: to forgive, to help, to speak the truth, to pray for those who have wronged us. Christ Himself gave a simple rule for every day."
            )),
            .passage(book: 40, chapter: 7, from: 12, to: 12)
        ],
        links: [.quiz]
    )

    // MARK: 9. Грех, покаяние и прощение
    static let repentance = FaithBasicsTopic(
        id: "repentance",
        symbol: "arrow.uturn.backward.circle.fill",
        title: FaithText(hy: "Մեղք, ապաշխարություն և թողություն", ru: "Грех, покаяние и прощение", en: "Sin, Repentance and Forgiveness"),
        summary: FaithText(
            hy: "Ինչպես վերադառնալ Աստծուն, երբ մեղանչել ես",
            ru: "Как вернуться к Богу, когда согрешил",
            en: "How to return to God after you have sinned"
        ),
        blocks: [
            .paragraph(FaithText(
                hy: "Մեղքը այն ամենն է, ինչ մեզ հեռացնում է Աստծուց և մարդկանցից՝ չար գործ, խոսք կամ միտք, ինչպես նաև բարին, որ կարող էինք անել և չարեցինք։ Բոլորն էլ մեղանչում են, և ոչ ոք չի կարող ինքն իրեն մաքրել։",
                ru: "Грех — это всё, что отдаляет нас от Бога и от людей: злое дело, слово или мысль, а также добро, которое мы могли сделать и не сделали. Согрешают все, и никто не может очиститься сам.",
                en: "Sin is whatever separates us from God and from other people: an evil deed, word or thought, and also the good that we could have done and did not. Everyone sins, and nobody can make himself clean."
            )),
            .passage(book: 62, chapter: 1, from: 8, to: 9),
            .paragraph(FaithText(
                hy: "Ապաշխարությունը պարզապես զղջում չէ։ Դա Աստծուն վերադառնալու որոշում է. մեղքը իր անունով կոչել, ներողություն խնդրել, ուղղել այն չարը, որ կարելի է ուղղել, և այլևս չկրկնել։ Աստված ողորմած է և ընդունում է յուրաքանչյուր վերադարձողին, ինչպես հայրն ընդունեց անառակ որդուն։",
                ru: "Покаяние — не просто сожаление. Это решение вернуться к Богу: назвать грех своим именем, попросить прощения, исправить зло, которое можно исправить, и не повторять его. Бог милосерден и принимает каждого, кто возвращается, как отец принял блудного сына.",
                en: "Repentance is more than regret. It is a decision to return to God: to call the sin by its name, to ask forgiveness, to put right the wrong that can be put right, and not to repeat it. God is merciful and receives everyone who returns, as the father received the prodigal son."
            )),
            .passage(book: 42, chapter: 15, from: 20, to: 24),
            .paragraph(FaithText(
                hy: "Հայ Եկեղեցում կա ապաշխարության խորհուրդ. մարդը քահանայի ներկայությամբ խոստովանում է իր մեղքերը Աստծու առաջ և լսում թողության խոսքը։ Հաղորդության պատրաստվում են ապաշխարությամբ։ Պատարագի սկզբում ամբողջ համայնքը միասին խոստովանում է իր մեղքերը։",
                ru: "В Армянской Церкви есть таинство покаяния: человек исповедует грехи перед Богом в присутствии священника и слышит слова прощения. К причастию принято готовиться покаянием. В начале литургии вся община вместе исповедует свои грехи.",
                en: "The Armenian Church has the sacrament of repentance: a person confesses sins before God in the presence of a priest and hears the words of absolution. Preparing for Communion with repentance is the custom. At the beginning of the Liturgy the whole congregation confesses its sins together."
            )),
            .paragraph(FaithText(
                hy: "Թողությունը պարգև է, ոչ թե վաստակ։ Բայց Քրիստոսը խնդրում է, որ մենք էլ ներենք ուրիշներին, և մենք դա խնդրում ենք «Հայր մեր» աղոթքում։ Դա դժվար է, ուստի ներելու համար նույնպես աղոթում են։",
                ru: "Прощение — дар, а не заслуга. Но Христос просит и нас прощать других, и мы просим об этом в «Отче наш». Это трудно, поэтому о прощении тоже молятся.",
                en: "Forgiveness is a gift, not something we earn. But Christ asks us also to forgive others, and we ask for this in the Lord’s Prayer. This is hard, so we pray about forgiving as well."
            ))
        ],
        links: []
    )

    // MARK: 10. Семь таинств
    static let sacraments = FaithBasicsTopic(
        id: "sacraments",
        symbol: "drop.fill",
        title: FaithText(hy: "Յոթ խորհուրդները", ru: "Семь таинств", en: "The Seven Sacraments"),
        summary: FaithText(
            hy: "Տեսանելի նշաններ, որոնցով Աստված շնորհ է տալիս",
            ru: "Видимые знаки, через которые Бог даёт благодать",
            en: "Visible signs through which God gives grace"
        ),
        blocks: [
            .paragraph(FaithText(
                hy: "Խորհուրդը սուրբ գործողություն է, որով Աստված անտեսանելիորեն շնորհ է տալիս մարդուն։ Հայ Եկեղեցին, ինչպես մյուս հին Եկեղեցիները, դավանում է յոթ խորհուրդ։",
                ru: "Таинство — священное действие, через которое Бог невидимо даёт человеку Свою благодать. Армянская Церковь, как и другие древние Церкви, исповедует семь таинств.",
                en: "A sacrament is a sacred act through which God invisibly gives a person His grace. The Armenian Church, like the other ancient Churches, confesses seven sacraments."
            )),
            .bullets([
                FaithText(
                    hy: "Մկրտություն. լվացում ջրով Երրորդության անունով։ Մարդը ծնվում է նոր կյանքի և մտնում է Եկեղեցի։",
                    ru: "Крещение: омовение водой во имя Троицы. Человек рождается к новой жизни и входит в Церковь.",
                    en: "Baptism: washing with water in the name of the Trinity. A person is born to new life and enters the Church."
                ),
                FaithText(
                    hy: "Դրոշմ. օծում սուրբ մյուռոնով, որ օծվում է Ամենայն հայոց Կաթողիկոսի կողմից։ Մարդն ստանում է Սուրբ Հոգու պարգևը։",
                    ru: "Миропомазание: помазание святым миром (мюроном), освящённым Католикосом. Человек получает дар Святого Духа.",
                    en: "Chrismation: anointing with holy chrism (muron), consecrated by the Catholicos. A person receives the gift of the Holy Spirit."
                ),
                FaithText(
                    hy: "Հաղորդություն. Պատարագի ժամանակ հաց և գինի, որոնք դառնում են Քրիստոսի Մարմինն ու Արյունը։ Մարդը միանում է Քրիստոսին և Եկեղեցուն։",
                    ru: "Причастие: на литургии хлеб и вино становятся Телом и Кровью Христа. Человек соединяется с Христом и с Церковью.",
                    en: "Communion: at the Liturgy the bread and wine become the Body and Blood of Christ. A person is united with Christ and with the Church."
                ),
                FaithText(
                    hy: "Ապաշխարություն (խոստովանություն). մեղքերի թողություն քահանայի միջոցով։",
                    ru: "Покаяние (исповедь): прощение грехов через священника.",
                    en: "Repentance (confession): forgiveness of sins through a priest."
                ),
                FaithText(
                    hy: "Քահանայություն (ձեռնադրություն). եպիսկոպոսների, քահանաների և սարկավագների ծառայություն, որ գալիս է առաքյալներից։",
                    ru: "Священство (рукоположение): служение епископов, священников и диаконов, идущее от апостолов.",
                    en: "Holy Orders (ordination): the ministry of bishops, priests and deacons, handed down from the apostles."
                ),
                FaithText(
                    hy: "Պսակ (ամուսնություն). տղամարդու և կնոջ միություն, օրհնված Եկեղեցու կողմից։",
                    ru: "Брак (венчание): союз мужчины и женщины, благословлённый Церковью.",
                    en: "Marriage: the union of a man and a woman, blessed by the Church."
                ),
                FaithText(
                    hy: "Հիվանդների օծում. աղոթք հիվանդի վրա և օծում յուղով, որի մասին խոսում է Հակոբոս առաքյալը։",
                    ru: "Елеосвящение (соборование): молитва над больным и помазание маслом, о которых говорит апостол Иаков.",
                    en: "Anointing of the sick: prayer over the sick person and anointing with oil, of which the apostle James writes."
                )
            ]),
            .passage(book: 43, chapter: 3, from: 5, to: 5),
            .passage(book: 40, chapter: 26, from: 26, to: 28),
            .passage(book: 59, chapter: 5, from: 14, to: 15),
            .paragraph(FaithText(
                hy: "Հայ Եկեղեցում մանկանը սովորաբար մկրտում են, դրոշմում և հաղորդում են մեկ արարողությամբ՝ ըստ հին սովորության։ Մեծահասակին մկրտությունից առաջ ուսուցանում են հավատքի մեջ։",
                ru: "В Армянской Церкви младенца обычно крестят, миропомазывают и причащают за одной службой, по древнему обычаю. Взрослого человека перед крещением наставляют в вере.",
                en: "In the Armenian Church an infant is usually baptized, chrismated and given Communion in a single service, in keeping with the ancient custom. An adult is taught the faith before baptism."
            )),
            .paragraph(FaithText(
                hy: "Խորհուրդները կատարում է քահանան, որ ձեռնադրվել է առաքյալներից եկող հաջորդությամբ։ Մանրամասները և պատրաստվելու կարգը ավելի լավ է հարցնել քո քահանային։",
                ru: "Таинства совершает священник, рукоположённый в преемстве от апостолов. Подробности и порядок подготовки лучше спросить у своего священника.",
                en: "The sacraments are performed by a priest ordained in succession from the apostles. For details and for how to prepare, it is best to ask your own priest."
            ))
        ],
        links: []
    )

    // MARK: 11. Церковный год, праздники и посты
    static let year = FaithBasicsTopic(
        id: "year",
        symbol: "calendar",
        title: FaithText(hy: "Եկեղեցական տարին, տոներ և պահք", ru: "Церковный год, праздники и посты", en: "The Church Year, Feasts and Fasts"),
        summary: FaithText(
            hy: "Ինչպես է Եկեղեցին ապրում տարին Քրիստոսի հետ",
            ru: "Как Церковь проживает год вместе со Христом",
            en: "How the Church lives the year with Christ"
        ),
        blocks: [
            .paragraph(FaithText(
                hy: "Եկեղեցական տարին Քրիստոսի հետ ապրած տարի է։ Մենք հիշում ենք Նրա ծնունդը, կյանքը, մահը և հարությունը, ինչպես նաև սրբերին, և հիշում ենք ոչ թե որպես հեռավոր պատմություն, այլ որպես կենդանի հանդիպում։",
                ru: "Церковный год — это год, прожитый вместе со Христом. Мы вспоминаем Его рождение, жизнь, смерть и воскресение, а также святых, и вспоминаем не как далёкую историю, а как живую встречу.",
                en: "The Church year is a year lived together with Christ. We remember His birth, life, death and resurrection, and also the saints, not as distant history but as a living encounter."
            )),
            .paragraph(FaithText(
                hy: "Ամենամեծ տոնը Զատիկն է՝ Քրիստոսի Հարությունը։ Հայ Եկեղեցին Ծնունդը և Աստվածահայտնությունը տոնում է միասին, ինչպես կանոն՝ հունվարի 6-ին։ Մյուս մեծ տոների շարքում են Համբարձումը, Վարդավառը (Պայծառակերպություն), Աստվածածնի վերափոխումը և Խաչվերացը։",
                ru: "Самый великий праздник — Пасха, Воскресение Христово. Рождество и Богоявление Армянская Церковь празднует вместе, как правило 6 января. Среди других больших праздников — Вознесение, Преображение (Вардавар), Успение Богородицы и Воздвижение Креста.",
                en: "The greatest feast is Easter, the Resurrection of Christ. The Armenian Church celebrates the Nativity and the Theophany together, as a rule on 6 January. Among the other great feasts are the Ascension, the Transfiguration (Vardavar), the Assumption of the Mother of God and the Exaltation of the Holy Cross."
            )),
            .passage(book: 40, chapter: 28, from: 5, to: 7),
            .paragraph(FaithText(
                hy: "Պահքը ժամանակ է, երբ մենք զսպում ենք մեզ աղոթքի և ողորմության համար։ Գլխավոր պահքը Մեծ պահքն է՝ Զատիկից առաջ։ Հայ Եկեղեցում պահքի օրեր են համարվում նաև չորեքշաբթին և ուրբաթը։ Կանոնների մանրամասները ծխերում տարբերվում են. հարցրեք ձեր քահանային։",
                ru: "Пост — время, когда мы сдерживаем себя ради молитвы и милосердия. Главный пост — Великий пост перед Пасхой. В Армянской Церкви постными днями считаются также среда и пятница. Точные правила различаются в приходах: уточните у своего священника.",
                en: "Fasting is a time when we hold ourselves back for the sake of prayer and mercy. The main fast is Great Lent before Easter. In the Armenian Church Wednesdays and Fridays are also fast days. The exact rules differ between parishes, so ask your priest."
            )),
            .passage(book: 40, chapter: 6, from: 16, to: 18),
            .paragraph(FaithText(
                hy: "Տոների, պահքերի և սրբերի հիշատակի օրերը՝ ամեն օրվա ընթերցվածներով և աղոթքներով, կգտնեք հավելվածի եկեղեցական տոնացույցում։",
                ru: "Дни праздников, постов и памяти святых, с чтениями и молитвами каждого дня, вы найдёте в церковном календаре приложения.",
                en: "You can find the days of feasts, fasts and saints, with the readings and prayers of each day, in the church calendar in the app."
            ))
        ],
        links: [.calendar]
    )

    // MARK: 12. Армянская Апостольская Церковь
    static let armenian = FaithBasicsTopic(
        id: "armenian",
        symbol: "mountain.2.fill",
        title: FaithText(hy: "Հայաստանեայց Առաքելական Եկեղեցի", ru: "Армянская Апостольская Церковь", en: "The Armenian Apostolic Church"),
        summary: FaithText(
            hy: "Առաջին քրիստոնյա երկիրը. պատմություն, սրբեր, եկեղեցի",
            ru: "Первая христианская страна: история, святые, храм",
            en: "The first Christian nation: history, saints, the church building"
        ),
        blocks: [
            .paragraph(FaithText(
                hy: "Հայաստանն աշխարհում առաջինն էր, որ քրիստոնեությունը ընդունեց որպես պետական կրոն՝ 301 թվականին, Սուրբ Գրիգոր Լուսավորչի և Տրդատ Գ թագավորի օրոք։ Ավանդության համաձայն՝ Ավետարանը Հայաստան էին բերել դեռ Թադեոս և Բարդուղիմեոս առաքյալները, ուստի Եկեղեցին կոչվում է Առաքելական։",
                ru: "Армения первой в мире приняла христианство как государственную религию: в 301 году, при святом Григории Просветителе и царе Трдате III. По преданию, Евангелие принесли в Армению ещё апостолы Фаддей и Варфоломей, поэтому Церковь называется Апостольской.",
                en: "Armenia was the first nation in the world to adopt Christianity as its state religion, in 301, under Saint Gregory the Illuminator and King Tiridates III. According to tradition, the apostles Thaddeus and Bartholomew had already brought the Gospel to Armenia, which is why the Church is called Apostolic."
            )),
            .paragraph(FaithText(
                hy: "Եկեղեցու կենտրոնը Սուրբ Էջմիածինն է՝ Ամենայն հայոց Կաթողիկոսի աթոռը։ Հայ Եկեղեցին ընդունում է առաջին երեք տիեզերական ժողովների որոշումները՝ Նիկիայի (325), Կոստանդնուպոլսի (381) և Եփեսոսի (431)։",
                ru: "Центр Церкви — Святой Эчмиадзин, престол Католикоса всех армян. Армянская Церковь принимает решения первых трёх Вселенских соборов: Никейского (325), Константинопольского (381) и Эфесского (431).",
                en: "The centre of the Church is Holy Etchmiadzin, the seat of the Catholicos of All Armenians. The Armenian Church accepts the decisions of the first three Ecumenical Councils: Nicaea (325), Constantinople (381) and Ephesus (431)."
            )),
            .paragraph(FaithText(
                hy: "Սուրբ Մեսրոպ Մաշտոցը ստեղծեց հայոց այբուբենը 405 թվականին, և Աստվածաշունչն ու Եկեղեցու արարողությունները հնչեցին մայրենի լեզվով։ Գրիգոր Նարեկացին (10-րդ դար) մեծ բանաստեղծ է և աղոթող. նրա «Մատյան Ողբերգության» գիրքը կարելի է կարդալ և լսել այս հավելվածում։ Հավատքի հուշարձաններն են եկեղեցիները, վանքերը և խաչքարերը։",
                ru: "Святой Месроп Маштоц создал армянский алфавит в 405 году, и Библия и богослужение зазвучали на родном языке. Григор Нарекаци (X век) — великий поэт и молитвенник; его «Книгу скорбных песнопений» можно читать и слушать в этом приложении. Памятники веры — храмы, монастыри и хачкары (каменные кресты).",
                en: "Saint Mesrop Mashtots created the Armenian alphabet in 405, and the Bible and the worship of the Church began to sound in the native tongue. Gregory of Narek (tenth century) was a great poet and man of prayer; his Book of Lamentations can be read and heard in this app. The monuments of the faith are churches, monasteries and khachkars (carved stone crosses)."
            )),
            .paragraph(FaithText(
                hy: "Եկեղեցի գալիս են հանգիստ և համեստ հագնված։ Մուտքի մոտ մոմ են վառում. դա աղոթք է առանց խոսքերի՝ կենդանիների և ննջեցյալների համար։ Գլխավոր արարողությունը Սուրբ պատարագն է, որ մատուցվում է կիրակի օրերին և տոներին։",
                ru: "В храм приходят тихо и скромно одетыми. У входа ставят свечу: это молитва без слов, о живых и об усопших. Главное богослужение — Божественная литургия (по-армянски Патараг), её служат по воскресеньям и в праздники.",
                en: "People come into church quietly and modestly dressed. At the entrance one lights a candle, a prayer without words, for the living and for the departed. The main service is the Divine Liturgy (Badarak), celebrated on Sundays and feast days."
            ))
        ],
        links: [.calendar, .narek]
    )
}
