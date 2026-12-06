// Проверка раздела «Основы веры» (Sources/FaithBasicsData.swift, FaithBasicsCreed.swift, FaithBasicsView.swift) по базе Библии, только чтение.
// Запуск из корня репозитория: node scripts/faith_basics_check.mjs [--dump файл.txt]
//   --dump: записать в файл все отрывки Писания на четырёх текстах (эчмиадзинский, Нор Арарат, русский, английский) для проверки глазами.
//
// Что проверяется:
//   1) каждая запись FaithText и каждый language.pick(hy:ru:en:) разобраны (число найденных равно числу в файле),
//      во всех трёх языках текст не пустой;
//   2) алфавиты не смешаны: армянский текст только из армянских букв, цифр и знаков (без латиницы и кириллицы),
//      русский без армянских и латинских букв, английский без армянских и кириллицы, и ни в одном слове нет букв двух алфавитов;
//   3) темы: номера (id) уникальны, короткие, годятся для события «faith_topic_<id>» (не длиннее 32 знаков), список All совпадает с объявленными темами;
//      у каждой церковной цитаты есть источник на трёх языках; у Символа веры четыре абзаца;
//   4) каждый отрывок Писания (.passage) есть в базе во всех четырёх текстах, и номера книг верны;
//      стихи не пустые, не заглушки и не на чужом языке; нумерация главы не сдвинута (длины стихов против английского,
//      сходство двух армянских текстов на одном номере); в главе нет строк на чужом языке или пустых;
//   5) переводы не обрезаны: длина русского и английского текста в разумных пределах от армянского (предупреждение).
// Служебные пометки в фигурных и квадратных скобках проверка не считает ошибкой: их убирает PrayerPassageText.clean.
import { DatabaseSync } from 'node:sqlite';
import { readFileSync, writeFileSync } from 'node:fs';

const root = new URL('../', import.meta.url);
const read = (file) => readFileSync(new URL('Sources/' + file, root), 'utf8').replace(/\r\n/g, '\n');
const dumpIndex = process.argv.indexOf('--dump');
const dumpFile = dumpIndex > 0 ? process.argv[dumpIndex + 1] : null;

let errors = 0, warnings = 0;
const fail = (message) => { errors++; console.log('ОШИБКА: ' + message); };
const warn = (message) => { warnings++; console.log('предупреждение: ' + message); };

// ---------- 1. Разбор файлов ----------
const STRING = '"((?:\\\\.|[^"\\\\])*)"';
const TRIPLE = new RegExp(`(FaithText|pick)\\(\\s*hy:\\s*${STRING}\\s*,\\s*ru:\\s*${STRING}\\s*,\\s*en:\\s*${STRING}\\s*\\)`, 'g');
// Начало записи со строкой в кавычках (вызов pick(hy: hy, …) с переменными записью не считается)
const OPENING = /(?:FaithText|pick)\(\s*hy:\s*"/g;
const unescape = (s) => s.replace(/\\\([^)]*\)/g, '0').replace(/\\(.)/g, '$1');
// Строки-комментарии стираются, номера строк остаются прежними
const withoutComments = (text) => text.split('\n').map((line) => (/^\s*\/\//.test(line) ? '' : line)).join('\n');

const FILES = ['FaithBasicsData.swift', 'FaithBasicsCreed.swift', 'FaithBasicsView.swift'];
const sources = Object.fromEntries(FILES.map((f) => [f, withoutComments(read(f))]));
const triples = [];
for (const file of FILES) {
  const text = sources[file];
  const found = [...text.matchAll(TRIPLE)];
  const opened = (text.match(OPENING) || []).length;
  if (found.length !== opened) fail(`${file}: найдено записей на трёх языках ${found.length}, а начал записи ${opened}: где-то внутри строки прямая двойная кавычка или не хватает языка`);
  for (const m of found) {
    const line = text.slice(0, m.index).split('\n').length;
    triples.push({ file, line, kind: m[1], hy: unescape(m[2]), ru: unescape(m[3]), en: unescape(m[4]) });
  }
}
// Подсказка на Главной (HomeHints.swift): строка со словом .faithBasics
for (const [i, line] of read('HomeHints.swift').split('\n').entries()) {
  if (!/\.faithBasics\)/.test(line) || !/pick\(/.test(line)) continue;
  const m = line.match(new RegExp(`pick\\(\\s*hy:\\s*${STRING}\\s*,\\s*ru:\\s*${STRING}\\s*,\\s*en:\\s*${STRING}\\s*\\)`));
  if (m) triples.push({ file: 'HomeHints.swift', line: i + 1, kind: 'pick', hy: unescape(m[1]), ru: unescape(m[2]), en: unescape(m[3]) });
  else fail(`HomeHints.swift:${i + 1}: строка подсказки «Основы веры» не разобрана`);
}

// ---------- 2. Алфавиты ----------
const ARMENIAN = /[Ա-Ֆա-և]/;
const CYRILLIC = /[Ѐ-ӿ]/;
const LATIN = /[A-Za-z]/;
const HY_ALLOWED = /^[Ա-Ֆա-և՚-՟։֊0-9\s.,:;!?()\-–—«»“”‘’'/%+№…· ]*$/;
// Слова, которые законно пишутся латиницей на любом языке: название приложения и адрес источника
const ALLOW = [/Luys/g, /aaccorp\.armeniancathedral\.org/g];
const withoutAllowed = (s) => ALLOW.reduce((t, re) => t.replace(re, ' '), s);
const hex = (ch) => 'U+' + ch.codePointAt(0).toString(16).toUpperCase().padStart(4, '0');
const where = (t) => `${t.file}:${t.line}`;
const scriptsOf = (word) => [ARMENIAN.test(word) && 'армянский', CYRILLIC.test(word) && 'кириллица', LATIN.test(word) && 'латиница'].filter(Boolean);

for (const t of triples) {
  for (const lang of ['hy', 'ru', 'en']) {
    if (!t[lang].trim()) fail(`${where(t)}: пустой текст на языке ${lang}`);
  }
  // В русском тексте римские цифры (V век, Трдат III) допустимы; в армянском их нет (там числа цифрами или армянскими буквами)
  const hy = withoutAllowed(t.hy), ru = withoutAllowed(t.ru).replace(/(^|[^\p{L}])[IVXLC]{1,6}(?![\p{L}])/gu, '$1 '), en = withoutAllowed(t.en);
  if (!ARMENIAN.test(hy)) fail(`${where(t)}: в армянском тексте нет армянских букв «${t.hy.slice(0, 40)}»`);
  if (!HY_ALLOWED.test(hy)) {
    const bad = [...hy].filter((ch) => !HY_ALLOWED.test(ch));
    fail(`${where(t)}: в армянском тексте чужие знаки ${[...new Set(bad)].map((c) => `«${c}» ${hex(c)}`).join(', ')}`);
  }
  if (ARMENIAN.test(ru)) fail(`${where(t)}: в русском тексте армянские буквы «${t.ru.slice(0, 40)}»`);
  if (LATIN.test(ru)) fail(`${where(t)}: в русском тексте латинские буквы «${(ru.match(/[A-Za-z]+/g) || []).join(' ')}»`);
  if (!CYRILLIC.test(ru)) fail(`${where(t)}: в русском тексте нет русских букв «${t.ru.slice(0, 40)}»`);
  if (ARMENIAN.test(en)) fail(`${where(t)}: в английском тексте армянские буквы «${t.en.slice(0, 40)}»`);
  if (CYRILLIC.test(en)) fail(`${where(t)}: в английском тексте русские буквы «${t.en.slice(0, 40)}»`);
  if (!LATIN.test(en)) fail(`${where(t)}: в английском тексте нет латинских букв «${t.en.slice(0, 40)}»`);
  // Ни в одном слове нет букв двух алфавитов (похожие буквы подменяют друг друга незаметно)
  for (const lang of ['hy', 'ru', 'en']) {
    for (const word of t[lang].match(/[\p{L}]+/gu) || []) {
      const kinds = scriptsOf(word);
      if (kinds.length > 1) fail(`${where(t)}: слово «${word}» (${lang}) смешивает алфавиты: ${kinds.join(' и ')}`);
    }
  }
  // Переводы не обрезаны (предупреждение: у армянского и русского другая длина слов, но порядок схож)
  if (t.hy.length >= 60) {
    for (const lang of ['ru', 'en']) {
      const ratio = t[lang].length / t.hy.length;
      if (ratio < 0.55 || ratio > 2.3) warn(`${where(t)}: длина текста ${lang} (${t[lang].length}) сильно отличается от армянского (${t.hy.length}), отношение ${ratio.toFixed(2)}`);
    }
  }
}

// ---------- 3. Темы ----------
const data = sources['FaithBasicsData.swift'];
const topicRe = /static let (\w+) = FaithBasicsTopic\(/g;
const heads = [...data.matchAll(topicRe)];
const declared = heads.map((m) => m[1]);
const order = (data.match(/static let all: \[FaithBasicsTopic\] = \[([\s\S]*?)\n    \]/)?.[1] || '').split(',').map((s) => s.trim()).filter(Boolean);
if (declared.join() !== order.join()) fail(`список All (${order.join(', ')}) не совпадает с объявленными темами (${declared.join(', ')})`);
if (declared.length < 12) fail(`тем ${declared.length}, а нужно не меньше 12`);

const ids = new Set();
const passages = [];
const blockLog = [];
heads.forEach((m, i) => {
  const body = data.slice(m.index, i + 1 < heads.length ? heads[i + 1].index : data.length);
  const id = body.match(/\bid:\s*"([^"]*)"/)?.[1] || '';
  if (!/^[a-z0-9]{1,20}$/.test(id)) fail(`тема ${m[1]}: номер «${id}» должен быть из латинских букв и цифр, не длиннее 20 знаков`);
  if (!/^[a-z0-9_.-]{1,32}$/.test('faith_topic_' + id)) fail(`тема ${m[1]}: событие faith_topic_${id} не пройдёт белый список статистики`);
  if (ids.has(id)) fail(`тема ${m[1]}: номер «${id}» уже есть`);
  ids.add(id);
  if (id !== m[1]) warn(`тема ${m[1]}: номер «${id}» не совпадает с именем`);
  const counts = { written: 0, church: 0, scripture: 0 };
  counts.written = (body.match(/\.(paragraph|bullets)\(/g) || []).length;
  counts.church = (body.match(/\.quote\(/g) || []).length;
  for (const p of body.matchAll(/\.passage\(book:\s*(\d+),\s*chapter:\s*(\d+),\s*from:\s*(\d+),\s*to:\s*(\d+)\)/g)) {
    counts.scripture++;
    passages.push({ topic: id, book: +p[1], chapter: +p[2], from: +p[3], to: +p[4] });
  }
  if ((body.match(/\.passage\(/g) || []).length !== counts.scripture) fail(`тема ${id}: отрывок Писания записан не по образцу .passage(book:, chapter:, from:, to:)`);
  // У каждой цитаты есть источник на трёх языках
  const quotes = (body.match(/\.quote\(/g) || []).length;
  const sources_ = [...body.matchAll(new RegExp(`source:\\s*FaithText\\(\\s*hy:\\s*${STRING}\\s*,\\s*ru:\\s*${STRING}\\s*,\\s*en:\\s*${STRING}`, 'g'))];
  if (quotes !== sources_.length) fail(`тема ${id}: цитат ${quotes}, а источников ${sources_.length}`);
  for (const s of sources_) {
    if (s.slice(1).some((x) => x.trim().length < 20)) fail(`тема ${id}: у цитаты слишком короткий источник`);
    if (!s.slice(1).every((x) => x.includes('aaccorp.armeniancathedral.org'))) warn(`тема ${id}: в источнике нет адреса издания (aaccorp.armeniancathedral.org)`);
  }
  if (!counts.written) warn(`тема ${id}: нет ни одного объяснения`);
  blockLog.push(`${id.padEnd(13)} объяснений ${counts.written}, церковных цитат ${counts.church}, отрывков Писания ${counts.scripture}`);
});
const creed = (sources['FaithBasicsCreed.swift'].match(/FaithText\(/g) || []).length;
if (creed !== 4) fail(`в Символе веры ${creed} абзацев, а должно быть 4`);

// ---------- 4. Писание в базе ----------
const db = new DatabaseSync(new URL('Sources/bible.db', root), { readOnly: true });
const names = Object.fromEntries(db.prepare('SELECT id, name_en FROM books').all().map((b) => [b.id, b.name_en]));
const chapterStmt = db.prepare("SELECT verse, text_hy AS hy, COALESCE(text_hy_ararat, '') AS hya, text_ru AS ru, text_en AS en FROM verses WHERE book_id = ? AND chapter = ? ORDER BY verse");
const cache = new Map();
const chapter = (b, c) => { const k = b + ':' + c; if (!cache.has(k)) cache.set(k, chapterStmt.all(b, c)); return cache.get(k); };
const strip = (s) => String(s || '').replace(/\{[^}]*\}/g, '').replace(/\[[^\]]*\]/g, '').trim();
const len = (s) => [...String(s || '')].length;
const COLUMNS = [['hy', 'эчмиадзинский'], ['hya', 'Нор Арарат'], ['ru', 'русский'], ['en', 'английский']];

const PLACEHOLDER = /^\s*\(?\s*(см\.|смотр|пропущ)/i;
function problemOf(col, text) {
  const t = String(text || '');
  const body = col === 'ru' || col === 'en' ? strip(t) : t.trim();
  if (!body) return { kind: 'empty', message: 'нет текста' };
  const letters = t.replace(/[^\p{L}]/gu, '').length;
  const count = (re) => (t.match(re) || []).length;
  const own = { armenian: count(/[Ա-֏]/g), russian: count(/[Ѐ-ӿ]/g), english: count(/[A-Za-z]/g) };
  const mine = col === 'hy' || col === 'hya' ? 'armenian' : col === 'ru' ? 'russian' : 'english';
  if (own[mine] < 0.5 * letters) {
    const [foreign] = Object.entries(own).filter(([k]) => k !== mine).sort((a, b) => b[1] - a[1])[0];
    return { kind: 'foreign', message: `текст на чужом языке (${foreign})` };
  }
  if (PLACEHOLDER.test(t) && len(t) < 40) return { kind: 'placeholder', message: 'вместо текста заглушка' };
  if (/^\(\d+:\d+\)/.test(t.trim())) return { kind: 'xref', message: 'в начале стиха ссылка в скобках' };
  return null;
}

const normHy = (s) => String(s || '').toLowerCase().replace(/\[[^\]]*\]/g, (m) => m.slice(1, -1))
  .replace(/եւ/g, 'և').replace(/օ/g, 'ո').replace(/յ/g, 'հ').replace(/[^ա-և ]/g, ' ').replace(/\s+/g, ' ').trim();
const grams = (s) => { const t = ' ' + normHy(s) + ' '; const m = new Map(); for (let i = 0; i + 3 <= t.length; i++) { const g = t.slice(i, i + 3); m.set(g, (m.get(g) || 0) + 1); } return m; };
const dice = (a, b) => {
  if (!a.size || !b.size) return 0;
  let inter = 0, ta = 0, tb = 0;
  for (const v of a.values()) ta += v;
  for (const v of b.values()) tb += v;
  for (const [g, v] of a) { const w = b.get(g); if (w) inter += Math.min(v, w); }
  return 2 * inter / (ta + tb);
};
const corr = (a, b) => {
  const n = Math.min(a.length, b.length); if (n < 6) return null;
  const x = a.slice(0, n), y = b.slice(0, n), mx = x.reduce((s, v) => s + v, 0) / n, my = y.reduce((s, v) => s + v, 0) / n;
  let sxy = 0, sxx = 0, syy = 0;
  for (let i = 0; i < n; i++) { sxy += (x[i] - mx) * (y[i] - my); sxx += (x[i] - mx) ** 2; syy += (y[i] - my) ** 2; }
  return sxx && syy ? sxy / Math.sqrt(sxx * syy) : null;
};
const shifted = (own, en) => {
  const c0 = corr(own, en); let best = { s: 0, c: c0 ?? -2 };
  for (let s = -2; s <= 2; s++) {
    const cc = corr(own.slice(Math.max(0, s)), en.slice(Math.max(0, -s)));
    if (cc !== null && cc > best.c) best = { s, c: cc };
  }
  return best.s !== 0 && best.c >= 0.75 && best.c - (c0 ?? -1) >= 0.3 ? best : null;
};
const chapterAnomalies = (b, c) => {
  const found = [];
  for (const r of chapter(b, c)) for (const [col, label] of COLUMNS) {
    const p = problemOf(col, r[col]);
    if (p && (p.kind === 'foreign' || p.kind === 'empty')) found.push(`${c}:${r.verse} ${label}: ${p.message}`);
  }
  return found;
};

const seenChapters = new Set(), seenPassages = new Set();
const dump = [];
let verses = 0;
for (const p of passages) {
  const key = `${p.book}:${p.chapter}:${p.from}-${p.to}`;
  const label = `${p.topic}: ${names[p.book] || 'книга ' + p.book} ${p.chapter}:${p.from}${p.to > p.from ? '-' + p.to : ''}`;
  if (seenPassages.has(key)) fail(`${label}: отрывок повторяется`);
  seenPassages.add(key);
  if (!names[p.book] || p.chapter < 1 || p.from < 1 || p.to < p.from) { fail(`${label}: неверные номера`); continue; }
  const rows = chapter(p.book, p.chapter);
  dump.push(`=== ${label} (книга ${p.book}) ===`);
  for (let v = p.from; v <= p.to; v++) {
    const r = rows.find((x) => x.verse === v);
    if (!r) { fail(`${label}:${v}: нет стиха`); continue; }
    verses++;
    for (const [col, name] of COLUMNS) {
      const problem = problemOf(col, r[col]);
      if (problem) fail(`${label}:${v}: ${name}: ${problem.message} «${String(r[col] || '').slice(0, 50)}»`);
    }
    if (len(r.hya) && len(r.hy)) {
      const own = grams(r.hy), same = dice(own, grams(r.hya));
      let best = { d: 0, s: -1 };
      for (const d of [-2, -1, 1, 2]) {
        const n = rows.find((x) => x.verse === v + d);
        if (n && len(n.hya)) { const s = dice(own, grams(n.hya)); if (s > best.s) best = { d, s }; }
      }
      if (same < 0.12 || best.s - same >= 0.12) {
        fail(`${label}:${v}: два армянских текста не совпадают по смыслу (сходство ${same.toFixed(2)}, у соседнего стиха ${best.d > 0 ? '+' : ''}${best.d} ${best.s.toFixed(2)}): нумерация сдвинута`);
      }
    }
    dump.push(`${v}`, `  hy : ${r.hy}`, `  hya: ${r.hya}`, `  ru : ${r.ru}`, `  en : ${r.en}`);
  }
  const anomalies = chapterAnomalies(p.book, p.chapter);
  if (anomalies.length) fail(`${label}: в главе есть строки на чужом языке или пустые (${anomalies.slice(0, 4).join('; ')}): отрывок мог попасть под сдвиг, замените его`);
  const ck = p.book + ':' + p.chapter;
  if (!seenChapters.has(ck)) {
    seenChapters.add(ck);
    const en = rows.map((r) => len(strip(r.en)));
    for (const [name, pick] of [['эчмиадзинский', (r) => len(r.hy)], ['Нор Арарат', (r) => len(r.hya)], ['русский', (r) => len(strip(r.ru))]]) {
      const bad = shifted(rows.map(pick), en);
      if (bad) fail(`${names[p.book]} ${p.chapter}: у текста «${name}» нумерация сдвинута на ${bad.s} стих (корреляция ${bad.c.toFixed(2)})`);
    }
  }
}

if (dumpFile) writeFileSync(dumpFile, dump.join('\n') + '\n');
console.log(blockLog.join('\n'));
console.log(`книги в отрывках: ${[...new Set(passages.map((p) => p.book))].sort((a, b) => a - b).map((b) => `${b} ${names[b]}`).join(', ')}`);
console.log(`тем: ${declared.length}; записей на трёх языках: ${triples.length}; отрывков Писания: ${passages.length} (стихов ${verses}, глав ${seenChapters.size}); ошибок: ${errors}; предупреждений: ${warnings}`);
process.exit(errors ? 1 : 0);
