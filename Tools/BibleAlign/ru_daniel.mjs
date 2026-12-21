#!/usr/bin/env node
// Русский Даниил в Sources/bible.db: пересборка колонки text_ru из синодального текста (1876) по английской нумерации.
//   node Tools/BibleAlign/ru_daniel.mjs apply  <исходная.db> <новая.db> [--force]
//   node Tools/BibleAlign/ru_daniel.mjs report <исходная.db>          (что изменится, без записи)
// Источник: daniel_ru_synodal.json рядом (синодальная нумерация глав и стихов). Исходная база не меняется, результат пишется в новый файл.
// Нужен Node 22.13 или новее (встроенный node:sqlite).
//
// Почему так: в прежнем русском Данииле не хватало части синодальных стихов (на их месте когда-то стояли армянские заглушки), а лишние
// «(см. предыдущий стих)» сдвигали остальные тексты на соседние номера (главы 2, 4, 7, 8, 9, 10, 12). Синодальный Даниил и английский
// делятся на стихи одинаково, отличаются только номера в главах 3 и 4, поэтому достаточно перенумеровать, а не выравнивать по длине.
import { createHash } from 'node:crypto';
import { copyFileSync, readFileSync } from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';
import { DatabaseSync } from 'node:sqlite';

const HERE = path.dirname(fileURLToPath(import.meta.url));
const DANIEL = 27;
// база, к которой это применяется: результат align.mjs apply (после правок нумерации, 2026-12-20 вместе с HY-Josh19 и HY-Rev20)
export const EXPECTED_SHA256 = '8c1b1165f209b9fc62537e589f17fd33acfb4c5c80d8c62466e4ac7f76b1b2ea';
// сколько стихов в каждой главе английского Даниила
const EN_COUNTS = { 1: 21, 2: 49, 3: 30, 4: 37, 5: 31, 6: 28, 7: 28, 8: 27, 9: 27, 10: 21, 11: 45, 12: 13 };

/** Английская глава и стих → синодальные. В синодальном Данииле глава 3 длиннее на вставку из греческого текста (3:24–90),
 *  а английские 4:1–3 это синодальные 3:98–100, поэтому английская глава 4 на три стиха длиннее синодальной. */
export function synodalRef(c, v) {
  if (c === 3 && v >= 24) return [3, v + 67];
  if (c === 4 && v <= 3) return [3, v + 97];
  if (c === 4) return [4, v - 3];
  return [c, v];
}

const sha256 = (file) => createHash('sha256').update(readFileSync(file)).digest('hex');

/** Приведение источника к виду остальной русской колонки (как в Tools/RussianBible/ru_rebuild.py) */
export function cleanVerse(t) {
  // слова в квадратных скобках — вставки из греческого текста, в принятой у нас редакции их нет: вырезаем вместе со скобками
  t = t.replace(/,\s*\[[^\[\]]*,\]/g, ''); // «царь, [услышав, что они поют,] изумился» → «царь изумился»
  let prev = null;
  while (prev !== t) { prev = t; t = t.replace(/\[[^\[\]]*\]/g, ''); }
  t = t.replace(/́/g, '').replace(/ -(?=\s|$)/g, ' —'); // ударения; тире как в остальной колонке (в конце стиха тоже: Дан 4:20 в синодальной нумерации)
  t = t.replace(/\s+([,.;:!?»)])/g, '$1').replace(/([«(])\s+/g, '$1').replace(/\s+/g, ' ').trim();
  return t;
}

/** Прямые кавычки источника → «ёлочки». Речь может начаться в одном стихе и закончиться в другом (речь ангела в Дан 10:20 закрывается
 *  только в 12:4), поэтому открыта или закрыта кавычка, считается подряд по всем стихам книги в синодальном порядке. */
function quoteBook(src) {
  const keys = Object.keys(src).sort((a, b) => { const [ac, av] = a.split(':').map(Number), [bc, bv] = b.split(':').map(Number); return ac - bc || av - bv; });
  let open = false; const out = {};
  for (const k of keys) out[k] = src[k].replace(/"/g, () => { open = !open; return open ? '«' : '»'; });
  if (open) throw new Error('в источнике осталась незакрытая кавычка');
  return out;
}

function buildTexts() {
  const src = JSON.parse(readFileSync(path.join(HERE, 'daniel_ru_synodal.json'), 'utf8')).verses;
  const out = new Map(); // «глава:стих» английские → текст
  const quoted = quoteBook(src);
  for (const [c, n] of Object.entries(EN_COUNTS)) for (let v = 1; v <= n; v++) {
    const [sc, sv] = synodalRef(Number(c), v), raw = quoted[`${sc}:${sv}`];
    if (raw === undefined) throw new Error(`нет синодального стиха ${sc}:${sv} для ${c}:${v}`);
    const t = cleanVerse(raw);
    if (!t) throw new Error(`пустой текст ${c}:${v}`);
    out.set(`${c}:${v}`, t);
  }
  // все стихи источника должны быть использованы, кроме 3:24–90, которых в источнике нет
  const used = new Set([...out.keys()].map((k) => synodalRef(...k.split(':').map(Number)).join(':')));
  for (const key of Object.keys(src)) if (!used.has(key)) throw new Error(`стих источника ${key} никуда не попал`);
  return out;
}

function run(srcDb, outDb, { force = false, write = true } = {}) {
  const hash = sha256(srcDb);
  if (hash !== EXPECTED_SHA256 && !force) throw new Error(`исходная база не та, что ждёт эта правка (sha256 ${hash}); возможно, она уже применена. Для другой базы добавьте --force`);
  const texts = buildTexts();
  if (write) copyFileSync(srcDb, outDb);
  const db = new DatabaseSync(write ? outDb : srcDb, { readOnly: !write });
  const rows = db.prepare('SELECT id, chapter, verse, text_ru FROM verses WHERE book_id = ? ORDER BY chapter, verse').all(DANIEL);
  if (rows.length !== texts.size) throw new Error(`в базе ${rows.length} стихов Даниила, а должно быть ${texts.size}`);
  const upd = write ? db.prepare('UPDATE verses SET text_ru = ? WHERE id = ?') : null;
  let changed = 0, placeholdersBefore = 0; const diff = [];
  if (write) db.exec('BEGIN');
  for (const r of rows) {
    const t = texts.get(`${r.chapter}:${r.verse}`);
    if (t === undefined) throw new Error(`в базе лишний стих Даниила ${r.chapter}:${r.verse}`);
    if (r.text_ru.startsWith('(см. предыдущий')) placeholdersBefore++;
    if (r.text_ru !== t) { changed++; diff.push({ ref: `${r.chapter}:${r.verse}`, before: r.text_ru, after: t }); upd?.run(t, r.id); }
  }
  if (write) {
    db.exec('COMMIT');
    db.exec("INSERT INTO verses_fts(verses_fts) VALUES('rebuild')");
    db.exec("INSERT INTO verses_fts(verses_fts) VALUES('integrity-check')");
    db.exec('VACUUM');
    console.log('integrity_check:', JSON.stringify(db.prepare('PRAGMA integrity_check').get()));
    console.log('строк в базе:', db.prepare('SELECT COUNT(*) n FROM verses').get().n);
  }
  db.close();
  console.log(`стихов Даниила: ${rows.length}, изменено: ${changed}, заглушек «(см. предыдущий стих)» было: ${placeholdersBefore}, стало: 0`);
  return diff;
}

const [cmd, a1, a2, ...rest] = process.argv.slice(2);
try {
  if (cmd === 'apply' && a1 && a2) {
    if (path.resolve(a1) === path.resolve(a2)) throw new Error('новая база не может совпадать с исходной');
    run(a1, a2, { force: rest.includes('--force') });
  } else if (cmd === 'report' && a1) {
    for (const d of run(a1, null, { force: rest.includes('--force'), write: false })) console.log(`${d.ref}\n  было:  ${d.before}\n  стало: ${d.after}`);
  } else {
    console.error('Использование:\n  node Tools/BibleAlign/ru_daniel.mjs apply <исходная.db> <новая.db> [--force]\n  node Tools/BibleAlign/ru_daniel.mjs report <исходная.db>');
    process.exit(2);
  }
} catch (e) { console.error('ОШИБКА:', e.message); process.exit(1); }
