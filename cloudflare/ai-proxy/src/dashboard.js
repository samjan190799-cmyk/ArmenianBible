// Страница с цифрами воронки: открывается с телефона по адресу /dashboard. Токен вводится один раз и хранится только в браузере
// (в самой странице секретов нет), данные берутся запросом GET /v1/stats с этим токеном.

export const DASHBOARD_SCRIPT = String.raw`
const FUNNEL = [
  ['Открыли приложение', 'app_open', ''],
  ['Увидели экран подписки', 'paywall_shown', ''],
  ['Выбрали тариф', 'paywall_plan', ''],
  ['Нажали «Купить»', 'purchase_started', ''],
  ['Купили', 'purchase_result', 'result=success']
];
// Откуда открыт экран подписки: слова из PaywallView(source:) в приложении
const LABELS = {
  onboarding: 'Сам, сразу после знакомства', path_day1: 'Сам, после первого дня пути', home_header: 'Подсказка в шапке Главной',
  ai: 'ИИ-помощник', ai_limit: 'Лимит вопросов', ai_memory: 'Память ИИ', ai_explanation: 'Толкование', narek_audio: 'Аудио Нарека',
  consolation: 'Нарек утешает', candle: 'Свеча', map: 'Карта святынь', quiz: 'Викторина', quiz_result: 'Итог викторины',
  puzzle: 'Собери стих', puzzle_ai: 'Собери стих, ИИ-уровни', path: 'Личный путь', wallpaper: 'Обои', wallpaper_auto: 'Автообои',
  settings: 'Настройки', home: 'Главный экран', manuscript_pen: 'Перо рукописи', manuscript_surface: 'Основа рукописи',
  manuscript_video: 'Видео рукописи', codex_pdf: 'Кодекс в PDF', nativity_end: 'Конец мультфильма «Рождество»',
  noah_end: 'Конец мультфильма «Ноев ковчег»', baptism_end: 'Конец мультфильма «Крещение»', jonah_end: 'Конец мультфильма «Иона»',
  david_end: 'Конец мультфильма «Давид»', widget: 'Виджеты', unknown: 'Не указано'
};
const PLANS = { yearly: 'Год', monthly: 'Месяц', lifetime: 'Навсегда' };
const BUY_RESULTS = {
  success: 'Купили', cancelled: 'Окно Apple закрыто без покупки', failed: 'Ошибка или ждёт одобрения', unavailable: 'Тариф не загрузился'
};
const LOOKED = { lt5: 'до 5 секунд', s5_15: '5–15 секунд', s15_60: '15–60 секунд', s60p: 'дольше минуты' };
const TRIAL = { yes: 'Да', no: 'Нет', unknown: 'Цены ещё не пришли' };
// Окно оплаты Apple (слова «buy_cancel_0_2s» и подобные шлёт приложение с версии 4.3.24, см. SubscriptionManager.swift)
const BUY_WINDOW = { ok: 'Купили', cancel: 'Закрыто без покупки', pending: 'Ждёт одобрения', error: 'Ошибка', other: 'Другое' };
const BUY_WAIT = { '0_2s': 'до 2 секунд', '2_5s': '2–5 секунд', '5_15s': '5–15 секунд', '15s_plus': 'дольше 15 секунд' };
// Вопрос «Что помешало?» после отменённой покупки и помощь под ним (тоже с версии 4.3.24, см. PurchaseHelpView.swift)
const BUY_WHY = {
  why_shown: 'Увидели вопрос', why_card: 'Нет карты', why_price: 'Дорого', why_look: 'Просто смотрели', why_broke: 'Не сработало',
  why_closed: 'Закрыли без ответа', help_card: 'Нажали «Добавить карту»', help_month: 'Выбрали месяц', help_retry: 'Попробовали ещё раз',
  help_author: 'Решили написать автору'
};
// Исходы запросов к ИИ, которые считает сам сервер (см. index.js, ai_server и ai_attempt)
const AI_RESULTS = {
  ok: 'ответ дан', ai_failed: 'Google не ответил (502)', quota: 'лимит вопросов (429)', busy: 'общий потолок (503)',
  no_subscription: 'нет подписки (403)', unauthorized: 'подпись не принята (401)', bad_request: 'плохой запрос (400)',
  bad_json: 'не JSON (400)', too_large: 'слишком большой запрос (413)', not_configured: 'ключ ИИ не задан (503)'
};
const AI_SPEED = { lt5: 'до 5 секунд', s5_15: '5–15 секунд', s15_30: '15–30 секунд', s30p: 'дольше 30 секунд' };
const AI_TASKS = { chat: 'чат', quiz: 'викторина', consolation: 'Нарек утешает', explain: 'толкование', verse: 'подбор стиха', puzzle: 'ИИ-уровни игры', general: 'прочее' };
const REGIONS = (() => { try { return new Intl.DisplayNames(['ru'], { type: 'region' }); } catch (e) { return null; } })();
const app = document.getElementById('app');
let days = Number(localStorage.getItem('luys_stats_days')) || 14;

function h(tag, text, cls) {
  const node = document.createElement(tag);
  if (text !== undefined && text !== null) node.textContent = String(text);
  if (cls) node.className = cls;
  return node;
}
function cell(events, name, dim) {
  return (events[name] && events[name][dim]) || { events: 0, people: 0 };
}
function percent(part, whole) {
  return whole > 0 ? Math.round((part / whole) * 1000) / 10 + '%' : '—';
}
function table(headers, rows) {
  const t = h('table');
  const head = h('tr');
  headers.forEach((x) => head.appendChild(h('th', x)));
  t.appendChild(head);
  rows.forEach((row) => {
    const tr = h('tr');
    row.forEach((x) => tr.appendChild(h('td', x)));
    t.appendChild(tr);
  });
  return t;
}
function dimRows(events, name, key, labels) {
  const prefix = key + '=';
  return Object.entries(events[name] || {})
    .filter(([dim]) => dim.startsWith(prefix))
    .map(([dim, v]) => [labels && labels[dim.slice(prefix.length)] || dim.slice(prefix.length), v.people, v.events])
    .sort((a, b) => b[1] - a[1]);
}
// Строки для счётчиков без людей: только сколько раз и какая доля от всех таких событий
function countRows(events, name, key, labels) {
  const prefix = key + '=';
  const total = cell(events, name, '').events;
  return Object.entries(events[name] || {})
    .filter(([dim]) => dim.startsWith(prefix))
    .map(([dim, v]) => [labels && labels[dim.slice(prefix.length)] || dim.slice(prefix.length), v.events, percent(v.events, total)])
    .sort((a, b) => b[1] - a[1]);
}
// Код страны в понятный вид: флаг, название по-русски и сам код (для xx и t1 пояснение)
function countryLabel(code) {
  const up = String(code).toUpperCase();
  if (up === 'XX') return 'не определена';
  if (up === 'T1') return 'сеть Tor (страна скрыта)';
  let name = '';
  try { name = REGIONS ? (REGIONS.of(up) || '') : ''; } catch (e) { name = ''; }
  const flag = /^[A-Z]{2}$/.test(up) ? String.fromCodePoint(127397 + up.charCodeAt(0), 127397 + up.charCodeAt(1)) : '';
  return (flag ? flag + ' ' : '') + (name && name !== up ? name + ' (' + up + ')' : up);
}
function section(title) {
  app.appendChild(h('h2', title));
}
// Блок «заголовок и таблица»; без данных не рисуется
function block(title, first, rows) {
  if (!rows.length) return;
  section(title);
  app.appendChild(table([first, 'Людей', 'Раз'], rows));
}
// Строки только из тех слов feature_used, что подходят под образец. Подпись собирает label
function wordRows(events, pattern, label) {
  return dimRows(events, 'feature_used', 'feature').flatMap(([word, people, times]) => {
    const parts = pattern.exec(word);
    return parts ? [[label(parts), people, times]] : [];
  });
}

function render(data) {
  app.textContent = '';
  const ev = data.events;
  const active = cell(ev, '_active', '');
  const total = data.daily.reduce((s, d) => s + d.newInstalls, 0);
  const premiumYes = cell(ev, '_active', 'premium=yes').events;

  const picker = h('div', null, 'picker');
  [7, 14, 30].forEach((n) => {
    const b = h('button', n + ' дн.', n === days ? 'on' : '');
    b.onclick = () => { days = n; localStorage.setItem('luys_stats_days', n); load(); };
    picker.appendChild(b);
  });
  app.appendChild(picker);

  section('Сводка за ' + days + ' дн.');
  app.appendChild(table(['', ''], [
    ['Разных людей открывали приложение', active.people],
    ['Новых установок', total],
    ['Дней с подпиской (активных людей-дней)', premiumYes]
  ]));

  section('Воронка (люди)');
  const first = cell(ev, FUNNEL[0][1], FUNNEL[0][2]).people;
  let prev = first;
  const rows = FUNNEL.map(([label, name, dim]) => {
    const people = cell(ev, name, dim).people;
    const row = [label, people, percent(people, prev), percent(people, first)];
    prev = people;
    return row;
  });
  app.appendChild(table(['Шаг', 'Людей', 'От прошлого', 'От открывших'], rows));

  section('Откуда открывали подписку');
  app.appendChild(table(['Откуда', 'Людей', 'Раз'], dimRows(ev, 'paywall_shown', 'source', LABELS)));
  block('Сколько смотрели экран подписки', 'Время', dimRows(ev, 'paywall_closed', 'secs', LOOKED));
  block('Предлагалась ли бесплатная неделя', 'Ответ', dimRows(ev, 'paywall_shown', 'trial', TRIAL));

  block('Кто нажал «Купить»: откуда пришёл', 'Откуда', dimRows(ev, 'purchase_started', 'source', LABELS));
  block('Кто нажал «Купить»: какой тариф', 'Тариф', dimRows(ev, 'purchase_started', 'plan', PLANS));

  section('Итог покупок');
  app.appendChild(table(['Итог', 'Людей', 'Раз'], dimRows(ev, 'purchase_result', 'result', BUY_RESULTS)));
  // Закрылось быстрее двух секунд: человек не успел бы прочитать цену, окно закрылось само
  block('Окно оплаты Apple: чем кончилось и через сколько', 'Итог', wordRows(ev,
    /^buy_(ok|cancel|pending|error|other)_(0_2s|2_5s|5_15s|15s_plus)$/, (word) => BUY_WINDOW[word[1]] + ', ' + BUY_WAIT[word[2]]));
  block('Что помешало купить', 'Ответ', wordRows(ev, /^buy_((?:why|help)_[a-z]+)$/, (word) => BUY_WHY[word[1]] || word[0]));
  const restore = dimRows(ev, 'restore_result', 'result');
  if (restore.length) {
    section('Восстановление покупок');
    app.appendChild(table(['Итог', 'Людей', 'Раз'], restore));
  }
  const products = dimRows(ev, 'products_loaded', 'result');
  if (products.length) {
    section('Загрузка тарифов из App Store');
    app.appendChild(table(['Итог', 'Людей', 'Раз'], products));
  }

  section('Чем пользуются');
  app.appendChild(table(['Функция', 'Людей', 'Раз'], dimRows(ev, 'feature_used', 'feature')));

  section('ИИ');
  const aiRows = Object.entries(ev.ai_result || {})
    .filter(([dim]) => dim !== '')
    .map(([dim, v]) => [dim.replace('result=', 'итог: ').replace('via=', 'через: '), v.people, v.events])
    .sort((a, b) => b[1] - a[1]);
  app.appendChild(table(['Что', 'Людей', 'Раз'], aiRows));

  // Что видит сам сервер: чем кончился каждый запрос к ИИ и почему Google не ответил (без текста вопросов и людей)
  const aiTotal = cell(ev, 'ai_server', '').events;
  if (aiTotal > 0) {
    section('ИИ на сервере: исходы запросов (' + aiTotal + ')');
    app.appendChild(table(['Исход', 'Раз', 'Доля'], countRows(ev, 'ai_server', 'result', AI_RESULTS)));
    section('ИИ на сервере: по задачам');
    app.appendChild(table(['Задача', 'Раз', 'Доля'], countRows(ev, 'ai_server', 'task', AI_TASKS)));
    section('ИИ на сервере: сколько ждали Google');
    app.appendChild(table(['Время', 'Раз', 'Доля'], countRows(ev, 'ai_server', 'speed', AI_SPEED)));
    const why = countRows(ev, 'ai_server', 'taskwhy');
    if (why.length) {
      section('ИИ на сервере: почему Google не ответил (задача.причина)');
      app.appendChild(table(['Причина', 'Раз', 'Доля'], why));
    }
    const attempts = cell(ev, 'ai_attempt', '').events;
    if (attempts > 0) {
      section('ИИ на сервере: попытки по моделям (' + attempts + ')');
      app.appendChild(table(['Модель.итог', 'Раз', 'Доля'], countRows(ev, 'ai_attempt', 'modelkind')));
    }
  }

  section('Языки активных людей');
  app.appendChild(table(['Язык', 'Людей-дней'], Object.entries(ev._active || {}).filter(([d]) => d.startsWith('lang=')).map(([d, v]) => [d.slice(5), v.events])));

  // Страна определяется по соединению при каждом запуске; сетевой адрес сервер не хранит
  const countries = Object.entries(ev._active || {})
    .filter(([d]) => d.startsWith('country='))
    .map(([d, v]) => [countryLabel(d.slice(8)), v.people, v.events])
    .sort((a, b) => b[1] - a[1] || b[2] - a[2]);
  if (countries.length) {
    section('Страны активных людей');
    app.appendChild(table(['Страна', 'Людей', 'Людей-дней'], countries));
  }

  section('По дням');
  app.appendChild(table(['День', 'Активных', 'Новых', 'Видели подписку', 'Покупок'],
    data.daily.slice().reverse().map((d) => [d.day, d.active, d.newInstalls, d.paywallShown, d.purchases])));

  section('Служебное');
  const reset = h('button', 'Сбросить все цифры', 'danger');
  reset.onclick = async () => {
    if (!confirm('Стереть все накопленные цифры воронки? Это нельзя отменить.')) return;
    try {
      const res = await fetch('/v1/stats/reset', { method: 'POST', headers: { authorization: 'Bearer ' + localStorage.getItem('luys_stats_token') } });
      if (!res.ok) { alert('Не удалось сбросить: ' + res.status); return; }
      load();
    } catch (e) {
      alert('Нет связи с сервером.');
    }
  };
  app.appendChild(reset);
}

async function load() {
  let token = localStorage.getItem('luys_stats_token');
  if (!token) {
    token = prompt('Токен статистики (его вы задавали командой wrangler secret put STATS_TOKEN)') || '';
    if (!token) { app.textContent = 'Без токена цифры не показать. Обновите страницу.'; return; }
  }
  app.textContent = 'Загрузка…';
  try {
    const res = await fetch('/v1/stats?days=' + days, { headers: { authorization: 'Bearer ' + token } });
    if (res.status === 401) { localStorage.removeItem('luys_stats_token'); app.textContent = 'Токен не подошёл. Обновите страницу и введите заново.'; return; }
    if (res.status === 503) { app.textContent = 'Токен статистики на сервере не задан (STATS_TOKEN).'; return; }
    if (!res.ok) { app.textContent = 'Ошибка сервера: ' + res.status; return; }
    localStorage.setItem('luys_stats_token', token);
    render(await res.json());
  } catch (e) {
    app.textContent = 'Нет связи с сервером.';
  }
}
load();
`;

export function dashboardHtml() {
  return `<!doctype html>
<html lang="ru">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<meta name="robots" content="noindex">
<title>Luys: воронка</title>
<style>
:root { color-scheme: light dark; --bg: #f6f1e7; --ink: #2b241d; --muted: #6e6152; --line: rgba(43,36,29,.14); --accent: #9e3226; }
@media (prefers-color-scheme: dark) { :root { --bg: #17130f; --ink: #ece3d2; --muted: #a99c89; --line: rgba(236,227,210,.16); --accent: #db7b6d; } }
body { margin: 0; padding: 16px; background: var(--bg); color: var(--ink); font: 15px/1.4 -apple-system, system-ui, "Segoe UI", sans-serif; }
h1 { font-size: 22px; margin: 4px 0 12px; }
h2 { font-size: 15px; margin: 22px 0 6px; color: var(--accent); text-transform: uppercase; letter-spacing: .04em; }
table { width: 100%; border-collapse: collapse; }
th, td { padding: 6px 4px; text-align: left; border-bottom: 1px solid var(--line); vertical-align: top; }
th { color: var(--muted); font-weight: 600; font-size: 13px; }
td:not(:first-child), th:not(:first-child) { text-align: right; white-space: nowrap; }
.picker button { margin-right: 8px; padding: 6px 12px; border: 1px solid var(--line); border-radius: 14px; background: transparent; color: var(--ink); font: inherit; }
.picker button.on { background: var(--accent); border-color: var(--accent); color: var(--bg); }
button.danger { margin: 22px 0 8px; padding: 8px 14px; border: 1px solid var(--accent); border-radius: 14px; background: transparent; color: var(--accent); font: inherit; }
</style>
</head>
<body>
<h1>Воронка Luys</h1>
<div id="app">Загрузка…</div>
<script>${DASHBOARD_SCRIPT}</script>
</body>
</html>`;
}
