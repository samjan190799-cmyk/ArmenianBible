// Собирает Sources/FaithBasicsCreed.swift: Символ веры Армянской Церкви.
// Запуск из корня репозитория: node scripts/faith_basics_creed.mjs
//
// Армянский текст берётся из онлайн-издания церковных книг (только чтение, страницы лежат в памяти, на диск не пишутся):
//   https://aaccorp.armeniancathedral.org/t02_6.htm   Божественная литургия, «Профессия веры» (стихи 6:2-6:10)
// и сверяется по словам со вторым местом того же Символа веры в этом издании:
//   https://aaccorp.armeniancathedral.org/t08_10.htm  обряд венчания
// Допустимые расхождения: только предлоги «յ-» перед словами «ընդհանրական», «առաքելական» и окончание «յարութիւն/յարութիւնն».
// Если расхождений больше, скрипт останавливается и ничего не пишет.
//
// Знаки препинания в издании особые: «`» это короткая пауза, « : » конец фразы. Приводим к армянским: «՝» и «։».
// Русский и английский переводы сделаны для приложения с армянского и лежат ниже (RU, EN): их проверяет владелец.
import { writeFileSync } from 'node:fs';

const BASE = 'https://aaccorp.armeniancathedral.org/';
const get = async path => {
  const response = await fetch(BASE + path);
  if (!response.ok) throw new Error(`${path}: HTTP ${response.status}`);
  return Buffer.from(await response.arrayBuffer()).toString('utf8');
};
const strip = html => html.replace(/<[^>]+>/g, ' ').replace(/&nbsp;/g, ' ').replace(/\s+/g, ' ');
const isArmenian = text => /[Ա-֏]/.test(text.slice(0, 3));

// 1. Литургия: стихи 6:2-6:10 по-армянски
const liturgy = strip(await get('t02_6.htm'));
const verses = [...liturgy.slice(liturgy.indexOf('6:0 ')).matchAll(/(\d+):(\d+) (.*?)(?= \d+:\d+ |$)/g)]
  .map(m => ({ chapter: Number(m[1]), verse: Number(m[2]), text: m[3].trim() }))
  .filter(v => v.chapter === 6 && v.verse >= 2 && v.verse <= 10 && isArmenian(v.text));
if (verses.length !== 9) throw new Error(`ожидалось 9 стихов 6:2-6:10, найдено ${verses.length}`);

// 2. Сверка со вторым изданием: слова без знаков препинания
const words = text => text.replace(/[`,։:՝;.]/g, ' ').split(/\s+/).filter(Boolean).map(w => w.toLowerCase());
const wedding = strip(await get('t08_10.htm'));
const start = wedding.indexOf('ՆԻԿԻԱԿԱՆ ՀԱՆԳԱՆԱԿ') + 'ՆԻԿԻԱԿԱՆ ՀԱՆԳԱՆԱԿ'.length;
const end = wedding.indexOf('յաւիտենականս', start) + 'յաւիտենականս'.length;
const a = words(verses.map(v => v.text).join(' '));
const b = words(wedding.slice(start, end));
const dp = Array.from({ length: a.length + 1 }, () => new Array(b.length + 1).fill(0));
for (let i = a.length - 1; i >= 0; i--) for (let j = b.length - 1; j >= 0; j--) dp[i][j] = a[i] === b[j] ? dp[i + 1][j + 1] + 1 : Math.max(dp[i + 1][j], dp[i][j + 1]);
const differences = [];
{
  let i = 0, j = 0;
  while (i < a.length && j < b.length) {
    if (a[i] === b[j]) { i++; j++; } else if (dp[i + 1][j] >= dp[i][j + 1]) differences.push(`литургия: ${a[i++]}`); else differences.push(`венчание: ${b[j++]}`);
  }
  while (i < a.length) differences.push(`литургия: ${a[i++]}`);
  while (j < b.length) differences.push(`венчание: ${b[j++]}`);
}
const allowed = new Set(['литургия: ընդհանրական', 'венчание: յընդհանրական', 'литургия: առաքելական', 'венчание: յառաքելական', 'литургия: յարութիւն', 'венчание: յարութիւնն']);
const unexpected = differences.filter(d => !allowed.has(d));
if (unexpected.length) throw new Error('неожиданные расхождения изданий: ' + unexpected.join('; '));
console.log(`сверка с обрядом венчания: слов ${a.length} и ${b.length}, допустимых расхождений ${differences.length}`);

// 3. Знаки препинания и абзацы
const punctuate = text => text
  .replace(/\s*`\s*/g, '՝ ')
  .replace(/\s*,\s*/g, ', ')
  .replace(/\s*:\s*$/, '։')
  .replace(/\s*:\s*/g, '։ ')
  .replace(/\s+/g, ' ')
  .trim();
const verse = n => punctuate(verses.find(v => v.verse === n).text);
const hy = [
  verse(2),
  [3, 4, 5, 6, 7, 8].map(verse).join(' '),
  verse(9),
  verse(10)
];
for (const paragraph of hy) {
  if (/[^Ա-֏\s,.։՝։]/.test(paragraph)) throw new Error('в армянском тексте не армянский символ: ' + paragraph);
  if (/\s[,։՝]|[,։՝]{2}/.test(paragraph)) throw new Error('странная пунктуация: ' + paragraph);
}

// 4. Переводы для приложения (с армянского)
const RU = [
  'Веруем во единого Бога, Отца Вседержителя, Творца неба и земли, всего видимого и невидимого.',
  'И во единого Господа Иисуса Христа, Сына Божия, рождённого от Бога Отца, Единородного, то есть из существа Отца: Бога от Бога, Света от Света, Бога истинного от Бога истинного, рождённого, а не сотворённого, того же естества, что и Отец. Им всё сотворено на небе и на земле, видимое и невидимое. Ради нас, людей, и ради нашего спасения Он сошёл с небес, воплотился, стал человеком, родился совершенно от святой Девы Марии Духом Святым. Так Он принял тело, душу и ум и всё, что есть в человеке, истинно, а не мнимо. Пострадал, был распят, погребён, воскрес в третий день, вознёсся на небо тем же телом и воссел одесную Отца. Придёт тем же телом и во славе Отца судить живых и мёртвых, и Царству Его не будет конца.',
  'Веруем и в Духа Святого, несотворённого и совершенного, Который говорил в Законе, в пророках и в Евангелиях; сошёл на Иордан, проповедовал в апостолах и обитал в святых.',
  'Веруем и в единую, вселенскую и апостольскую святую Церковь; в одно крещение, в покаяние, в очищение и прощение грехов; в воскресение мёртвых, в вечный суд над душами и телами, в Царство Небесное и в жизнь вечную.'
];
const EN = [
  'We believe in one God, the Father Almighty, Maker of heaven and earth, of all things visible and invisible.',
  'And in one Lord Jesus Christ, the Son of God, begotten of God the Father, the only-begotten, that is, of the substance of the Father: God from God, light from light, true God from true God, begotten, not made, of the same nature as the Father. Through Him all things came to be in heaven and on earth, visible and invisible. For us human beings and for our salvation He came down from heaven, took flesh, became man, and was born perfectly of the holy Virgin Mary by the Holy Spirit. So He took body, soul and mind, and everything that is in man, truly and not in appearance. He suffered, was crucified, was buried, rose again on the third day, ascended into heaven in the same body and sat at the right hand of the Father. He will come again in the same body and in the glory of the Father to judge the living and the dead, and of His kingdom there is no end.',
  'We believe also in the Holy Spirit, uncreated and perfect, who spoke in the Law, in the Prophets and in the Gospels; who came down upon the Jordan, preached in the apostles and dwelt in the saints.',
  'We believe also in one, universal and apostolic holy Church; in one baptism, in repentance, in the cleansing and forgiveness of sins; in the resurrection of the dead, in the everlasting judgment of souls and bodies, in the kingdom of heaven and in eternal life.'
];

// 5. Swift
const quote = s => '"' + s.replace(/\\/g, '\\\\').replace(/"/g, '\\"') + '"';
const items = hy.map((paragraph, i) => `        FaithText(\n            hy: ${quote(paragraph)},\n            ru: ${quote(RU[i])},\n            en: ${quote(EN[i])}\n        )`);
const swift = `import Foundation

// MARK: - Символ веры Армянской Церкви
// Файл создан скриптом scripts/faith_basics_creed.mjs (не править руками: армянский текст берётся из издания, а не набирается).
// Армянский текст: Божественная литургия Армянской Церкви, «Профессия веры», онлайн-издание церковных книг
// (aaccorp.armeniancathedral.org, кн. 02, гл. 6, стихи 2-10), сверено по словам со вторым местом Символа веры в том же издании
// (обряд венчания, кн. 08, гл. 10). Орфография издания (классическая) сохранена.
// Русский и английский переводы сделаны для приложения с армянского.
// Четыре абзаца: Отец; Сын; Святой Дух; Церковь, крещение, воскресение, вечная жизнь.
enum FaithBasicsCreed {
    static let paragraphs: [FaithText] = [
${items.join(',\n')}
    ]
}
`;
writeFileSync(new URL('../Sources/FaithBasicsCreed.swift', import.meta.url), swift);
console.log('записано Sources/FaithBasicsCreed.swift,', hy.length, 'абзаца(ев)');
