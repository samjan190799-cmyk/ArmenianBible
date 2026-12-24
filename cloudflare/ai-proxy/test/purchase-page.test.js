// Страница /dashboard: кто нажимал «Купить» и чем это кончилось. Цифры сервер копил и раньше, страница их не показывала.
// Запуск: node --test test/

import test from 'node:test';
import assert from 'node:assert/strict';
import { DASHBOARD_SCRIPT } from '../src/dashboard.js';
import { EVENTS } from '../src/events.js';

/** Рисует страницу без браузера и возвращает все её надписи по порядку */
async function render(events) {
  const makeNode = () => ({
    children: [],
    className: '',
    textContent: '',
    appendChild(child) {
      this.children.push(child);
      return child;
    }
  });
  const app = makeNode();
  const document = { getElementById: () => app, createElement: () => makeNode() };
  const store = new Map([['luys_stats_token', 'secret']]);
  const localStorage = { getItem: (key) => store.get(key) ?? null, setItem: (key, value) => store.set(key, value), removeItem: (key) => store.delete(key) };
  const data = { days: ['2026-12-22'], daily: [{ day: '2026-12-22', active: 42, newInstalls: 0, paywallShown: 42, purchases: 0 }], events };
  const fetchFn = async () => ({ status: 200, ok: true, json: async () => data });
  const run = new Function('document', 'localStorage', 'fetch', 'prompt', 'alert', 'confirm', 'Intl', DASHBOARD_SCRIPT);
  run(document, localStorage, fetchFn, () => '', () => {}, () => true, Intl);
  await new Promise((resolve) => setTimeout(resolve, 20));
  const texts = [];
  (function walk(node) {
    if (node.textContent) texts.push(node.textContent);
    node.children.forEach(walk);
  })(app);
  return texts;
}

const ACTIVE = { _active: { '': { events: 42, people: 42 } } };

/** Три надписи подряд: строка таблицы «что, людей, раз» */
function hasRow(texts, label, people, times) {
  return texts.some((text, i) => text === label && texts[i + 1] === String(people) && texts[i + 2] === String(times));
}

test('видно, откуда пришли нажавшие «Купить», какой тариф выбрали и чем кончилось', async () => {
  const texts = await render({
    ...ACTIVE,
    paywall_shown: { '': { events: 53, people: 42 }, 'source=onboarding': { events: 39, people: 28 }, 'trial=yes': { events: 40, people: 30 } },
    paywall_closed: { 'secs=lt5': { events: 20, people: 18 }, 'source=onboarding': { events: 39, people: 28 } },
    purchase_started: {
      '': { events: 8, people: 7 }, 'source=onboarding': { events: 6, people: 5 }, 'source=settings': { events: 2, people: 2 },
      'plan=yearly': { events: 7, people: 6 }, 'plan=monthly': { events: 1, people: 1 }
    },
    purchase_result: { '': { events: 8, people: 7 }, 'result=cancelled': { events: 8, people: 7 }, 'plan=yearly': { events: 7, people: 6 } }
  });
  assert.ok(texts.includes('Кто нажал «Купить»: откуда пришёл'));
  assert.ok(hasRow(texts, 'Сам, сразу после знакомства', 5, 6), 'нажавшие «Купить» после знакомства');
  assert.ok(hasRow(texts, 'Настройки', 2, 2));
  assert.ok(hasRow(texts, 'Год', 6, 7) && hasRow(texts, 'Месяц', 1, 1), 'тарифы по-русски');
  assert.ok(hasRow(texts, 'Окно Apple закрыто без покупки', 7, 8));
  assert.ok(hasRow(texts, 'до 5 секунд', 18, 20), 'сколько смотрели');
  assert.ok(hasRow(texts, 'Да', 30, 40), 'бесплатная неделя предлагалась');
});

test('время окна Apple собирается из слов buy_*, остальные функции туда не попадают', async () => {
  const texts = await render({
    ...ACTIVE,
    feature_used: {
      'feature=buy_cancel_0_2s': { events: 3, people: 2 }, 'feature=buy_ok_5_15s': { events: 1, people: 1 },
      'feature=buy_cancel_unknown': { events: 1, people: 1 }, 'feature=tab_bible': { events: 9, people: 5 }
    }
  });
  const from = texts.indexOf('Окно оплаты Apple: чем кончилось и через сколько');
  const until = texts.indexOf('Чем пользуются');
  assert.ok(from > 0 && until > from);
  const blockTexts = texts.slice(from, until);
  assert.ok(hasRow(blockTexts, 'Закрыто без покупки, до 2 секунд', 2, 3));
  assert.ok(hasRow(blockTexts, 'Купили, 5–15 секунд', 1, 1));
  assert.ok(!blockTexts.some((text) => /tab_bible|buy_/.test(text)));
});

test('ответы «Что помешало?» собраны в одну таблицу с понятными подписями', async () => {
  const texts = await render({
    ...ACTIVE,
    feature_used: {
      'feature=buy_why_shown': { events: 5, people: 5 }, 'feature=buy_why_card': { events: 3, people: 3 },
      'feature=buy_help_card': { events: 2, people: 2 }, 'feature=buy_cancel_5_15s': { events: 5, people: 5 }
    }
  });
  const blockTexts = texts.slice(texts.indexOf('Что помешало купить'), texts.indexOf('Чем пользуются'));
  assert.ok(hasRow(blockTexts, 'Увидели вопрос', 5, 5));
  assert.ok(hasRow(blockTexts, 'Нет карты', 3, 3));
  assert.ok(hasRow(blockTexts, 'Нажали «Добавить карту»', 2, 2));
  assert.ok(!blockTexts.some((text) => text.includes('5–15 секунд')), 'окно оплаты стоит в своей таблице');
});

test('пока никто не нажимал «Купить», пустых таблиц нет', async () => {
  const texts = await render(ACTIVE);
  for (const title of ['Кто нажал «Купить»: откуда пришёл', 'Кто нажал «Купить»: какой тариф', 'Сколько смотрели экран подписки',
    'Предлагалась ли бесплатная неделя', 'Окно оплаты Apple: чем кончилось и через сколько', 'Что помешало купить']) {
    assert.ok(!texts.includes(title), title);
  }
});

test('страница берёт только то, что сервер на самом деле хранит', () => {
  assert.deepEqual(EVENTS.purchase_started, ['plan', 'source']);
  assert.ok(EVENTS.paywall_closed.includes('secs') && EVENTS.paywall_shown.includes('trial'));
});
