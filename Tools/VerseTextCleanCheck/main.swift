import Foundation
import SQLite3

// Проверка очистки стихов: настоящий Sources/VerseTextCleaner.swift на всей базе Sources/bible.db.
// Запуск: verse-clean-check <путь к bible.db>
// Эталонные случаи ниже: сырой стих из базы и ожидаемый вид. Ожидания получены тем же алгоритмом на Python и просмотрены глазами.

var failures: [String] = []
func fail(_ message: String) {
    failures.append(message)
    print("✗ \(message)")
}

// 1. Строки из базы
let fromBase: [(String, String, String)] = [
    ("Gen 1:2 en", #"And the earth was without form, and void; and darkness {was} upon the face of the deep. And the Spirit of God moved upon the face of the waters."#, #"And the earth was without form, and void; and darkness was upon the face of the deep. And the Spirit of God moved upon the face of the waters."#),
    ("Gen 1:4 en", #"And God saw the light, that {it was} good: and God divided the light from the darkness. {the light from...: Heb. between the light and between the darkness}"#, #"And God saw the light, that it was good: and God divided the light from the darkness."#),
    ("Gen 38:25 en", #"When she {was} brought forth, she sent to her father in law, saying, By the man, whose these {are, am} I with child: and she said, Discern, I pray thee, whose {are} these, the signet, and bracelets, and staff."#, #"When she was brought forth, she sent to her father in law, saying, By the man, whose these are, am I with child: and she said, Discern, I pray thee, whose are these, the signet, and bracelets, and staff."#),
    ("Micah 7:12 en", #"{In} that day {also} he shall come even to thee from Assyria, and {from} the fortified cities, and from the fortress even to the river, and from sea to sea, and {from} mountain to mountain. {{and from} the fortified cities: or, even to the fortified cities}"#, #"In that day also he shall come even to thee from Assyria, and from the fortified cities, and from the fortress even to the river, and from sea to sea, and from mountain to mountain."#),
    ("Heb 10:34 en", #"For ye had compassion of me in my bonds, and took joyfully the spoiling of your goods, knowing in yourselves that ye have in heaven a better and an enduring substance. {in yourselves...: or, that ye have in or, for} yourselves}"#, #"For ye had compassion of me in my bonds, and took joyfully the spoiling of your goods, knowing in yourselves that ye have in heaven a better and an enduring substance."#),
    ("Rom 16:27 en", #"To God only wise, {be} glory through Jesus Christ for ever. Amen. «{Written to the Romans from Corinthus, and sent} by Phebe servant of the church at Cenchrea.}»"#, #"To God only wise, be glory through Jesus Christ for ever. Amen."#),
    ("1Cor 16:24 en", #"My love {be} with you all in Christ Jesus. Amen. «{The first epistle} to the Corinthians was written from Philippi by Stephanas and Fortunatus and Achaicus and Timotheus.}»"#, #"My love be with you all in Christ Jesus. Amen."#),
    ("Luke 17:36 en", #"Two {men} shall be in the field; the one shall be taken, and the other left. {this verse is not found in most of the Greek copies}"#, #"Two men shall be in the field; the one shall be taken, and the other left."#),
    ("Deut 3:17 en", #"The plain also, and Jordan, and the coast {thereof}, from Chinnereth even unto the sea of the plain, {even} the salt sea, under Ashdothpisgah eastward. {Ashdothpisgah; or, the springs of Pisgah, or, the hill}"#, #"The plain also, and Jordan, and the coast thereof, from Chinnereth even unto the sea of the plain, even the salt sea, under Ashdothpisgah eastward."#),
    ("Gen 36:8 hy", #"Եւ Եսաւը Սէիր սարումը բնակուեց. Եսաւը Եդովմն է։{nl}"#, #"Եւ Եսաւը Սէիր սարումը բնակուեց. Եսաւը Եդովմն է։"#),
    ("Exod 20:24 hy", #"Ինձ համար հողի սեղան շինիր, եւ նորա վերայ մատուցրու քո ողջակէզները եւ քո խաղաղութեան զոհերը՝ քո ոչխարները եւ քո արջառները. և ամեն {*} տեղ ուր որ իմ անունը յիշել կտամ, քեզ մօտ պիտի գամ, եւ քեզ պիտի օրհնեմ։"#, #"Ինձ համար հողի սեղան շինիր, եւ նորա վերայ մատուցրու քո ողջակէզները եւ քո խաղաղութեան զոհերը՝ քո ոչխարները եւ քո արջառները. և ամեն տեղ ուր որ իմ անունը յիշել կտամ, քեզ մօտ պիտի գամ, եւ քեզ պիտի օրհնեմ։"#),
    ("Lev 11:2 hy", #"Խօսեցէք Իսրայէլի որդիների հետ եւ ասացէք. {0} Այս են այն անասունները որ կարող էք ուտել՝ երկրի վերայ եղած բոլոր անասուններից."#, #"Խօսեցէք Իսրայէլի որդիների հետ եւ ասացէք. Այս են այն անասունները որ կարող էք ուտել՝ երկրի վերայ եղած բոլոր անասուններից."#),
    ("Lev 11:5 hy", #"Եւ ճագարը,{1} թէեւ որոճում է, բայց կճղակաբաշխ չէ, անմաքուր լինի ձեզ համար։"#, #"Եւ ճագարը, թէեւ որոճում է, բայց կճղակաբաշխ չէ, անմաքուր լինի ձեզ համար։"#),
    ("Ps 3:1 ru (квадратные скобки остаются)", #"[Псалом Давида, когда он бежал от Авессалома, сына своего.] Господи! как умножились враги мои! Многие восстают на меня;"#, #"[Псалом Давида, когда он бежал от Авессалома, сына своего.] Господи! как умножились враги мои! Многие восстают на меня;"#),
    ("Gen 1:1 ararat (без пометок)", #"Սկզբում Աստված ստեղծեց երկինքն ու երկիրը։"#, #"Սկզբում Աստված ստեղծեց երկինքն ու երկիրը։"#),
]
for (name, raw, expected) in fromBase {
    let got = VerseTextCleaner.clean(raw)
    if got != expected { fail("\(name): ожидалось «\(expected)», получилось «\(got)»") }
}

// 2. Короткие придуманные случаи на края
let synthetic: [(String, String, String)] = [
    ("слово переводчика", "a {b} c", "a b c"),
    ("примечание в конце", "x y. {note: z}", "x y."),
    ("примечание в середине", "x {note: y} z", "x z"),
    ("примечание перед знаком", "x {note: y}.", "x."),
    ("только пометка", "{nl}", ""),
    ("якорь вплотную к слову", "ab,{1} cd", "ab, cd"),
    ("якорь-звёздочка", "ab {*} cd", "ab cd"),
    ("варианты через or", "a {sickle; or, scythe} b", "a b"),
    ("одиночная открывающая", "ab {cd", "ab cd"),
    ("лишняя закрывающая", "ab}", "ab"),
    ("без пометок, пробелы не трогаются", "  a  b ", "  a  b "),
    ("квадратные скобки остаются", "[Псалом] a {b}", "[Псалом] a b"),
]
for (name, raw, expected) in synthetic {
    let got = VerseTextCleaner.clean(raw)
    if got != expected { fail("\(name): ожидалось «\(expected)», получилось «\(got)»") }
}

// 3. Вся база: после очистки не должно остаться скобок, пустых стихов, двойных и краевых пробелов, пробела перед знаком
let path = CommandLine.arguments.count > 1 ? CommandLine.arguments[1] : "Sources/bible.db"
var db: OpaquePointer?
guard sqlite3_open_v2(path, &db, SQLITE_OPEN_READONLY, nil) == SQLITE_OK else {
    print("не открылась база \(path)")
    exit(2)
}
var statement: OpaquePointer?
let sql = """
SELECT b.name_en, v.chapter, v.verse, v.text_hy, COALESCE(v.text_hy_ararat, ''), v.text_ru, v.text_en
FROM verses v JOIN books b ON b.id = v.book_id
"""
guard sqlite3_prepare_v2(db, sql, -1, &statement, nil) == SQLITE_OK else {
    print("не удалось выполнить запрос к базе")
    exit(2)
}
func column(_ index: Int32) -> String {
    guard let text = sqlite3_column_text(statement, index) else { return "" }
    return String(cString: text)
}
let columnNames = ["hy", "hy_ararat", "ru", "en"]
let spaceBeforePunctuation = [" ,", " .", " ;", " :", " !", " ?"]
var verses = 0
var changed = [0, 0, 0, 0]
while sqlite3_step(statement) == SQLITE_ROW {
    verses += 1
    let place = "\(column(0)) \(sqlite3_column_int(statement, 1)):\(sqlite3_column_int(statement, 2))"
    for k in 0..<4 {
        let raw = column(Int32(3 + k))
        let got = VerseTextCleaner.clean(raw)
        let label = "\(place) [\(columnNames[k])]"
        if got != raw { changed[k] += 1 }
        if got.contains("{") || got.contains("}") { fail("\(label): остались фигурные скобки: \(got)") }
        if !raw.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && got.isEmpty { fail("\(label): стих опустел") }
        if got != raw {
            if got.contains("  ") { fail("\(label): двойной пробел") }
            if got != got.trimmingCharacters(in: .whitespacesAndNewlines) { fail("\(label): пробел по краям") }
            for pattern in spaceBeforePunctuation where got.contains(pattern) && !raw.contains(pattern) {
                fail("\(label): пробел перед знаком «\(pattern)»")
            }
        }
    }
}
sqlite3_finalize(statement)
sqlite3_close(db)

print("стихов в базе: \(verses)")
for k in 0..<4 { print("изменено в колонке \(columnNames[k]): \(changed[k])") }
if verses < 30000 { fail("в базе слишком мало стихов: \(verses)") }

if failures.isEmpty {
    print("✓ очистка стихов: всё в порядке")
    exit(0)
} else {
    print("✗ ошибок: \(failures.count)")
    exit(1)
}
