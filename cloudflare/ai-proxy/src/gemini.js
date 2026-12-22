// Запрос к Gemini с ключом сервера. Текст запросов и ответов нигде не пишем.

// Модели по умолчанию, если GEMINI_MODELS не задана. gemini-2.0-flash закрыта Google (июнь 2026),
// gemini-2.5-flash с 1 декабря 2026 перенаправляется на gemini-3.5-flash-lite
export const DEFAULT_MODELS = 'gemini-3.5-flash-lite,gemini-3.6-flash,gemini-2.5-flash-lite';

// Сколько ждать ответа одной модели, чтобы зависшая не съела всё время и не помешала запасной
const REQUEST_TIMEOUT_MS = 25_000;

// Общий срок на все модели одного вопроса. Приложение ждёт ответ 60 секунд, поэтому сервер должен уложиться раньше
// и ответить понятным 502, а не молчать до таймаута приложения (три модели по 25 секунд могли занять 75)
export const TOTAL_BUDGET_MS = 45_000;

// Меньше этого запаса на следующую модель не оставляем: она всё равно не успеет ответить
const MIN_ATTEMPT_MS = 4_000;

// Запас токенов на «размышление»: оно входит в maxOutputTokens, и без запаса короткий лимит
// съедается целиком, а ответ приходит пустым (проба 22.12: у gemini-4-hydrogen пустых 3 ответа из 6)
const THINKING_HEADROOM = 1024;

// Насколько глубоко думать полным моделям Gemini 3 и новее, по порядку. Без настройки они думают по 1000–2300
// токенов и не укладываются в REQUEST_TIMEOUT_MS (проба 22.12: gemini-3.6-flash 40 с и таймауты). С «low» стих
// всё ещё думал 1256 токенов и шёл 45 с, поэтому сначала «minimal». Его есть не у всех (gemini-4-hydrogen
// отвечает 400), тогда «low»
const THINKING_LEVELS = ['minimal', 'low'];

/** Поколение модели по имени: gemini-3.6-flash → 3; у псевдонимов вроде gemini-flash-latest и чужих имён 0 */
function generationOf(model) {
  const match = /^gemini-(\d+)(?:[.-]|$)/.exec(model);
  return match ? Number(match[1]) : 0;
}

export class GenerateError extends Error {
  constructor(status, trail = []) {
    super(`gemini_${status}`);
    this.status = status;
    /** Что вышло у каждой модели по порядку: [{ model, kind }], kind вроде «http_503», «timeout», «empty_safety». Без текста запросов и ответов */
    this.trail = trail;
  }
}

export function generationConfigFor(model, { json, maxTokens }) {
  const generationConfig = { temperature: 0.85, maxOutputTokens: maxTokens };
  if (json) generationConfig.responseMimeType = 'application/json';
  if (model.startsWith('gemini-2.5-flash')) {
    // У 2.5 Flash «размышление» съедает лимит токенов и ответ выходит пустым: для короткой справки оно не нужно
    generationConfig.thinkingConfig = { thinkingBudget: 0 };
    return generationConfig;
  }
  // Остальным запас на размышление: у Gemini 3, 4 и у новых моделей, о которых сервер ещё не знает. Лимит
  // только потолок, лишнего модель не напишет
  generationConfig.maxOutputTokens = maxTokens + THINKING_HEADROOM;
  // Лёгкие (lite) не думают и так; полным поколения 3 и новее размышление сокращаем, иначе ответ не успевает
  if (generationOf(model) >= 3 && !model.includes('lite')) {
    generationConfig.thinkingConfig = { thinkingLevel: THINKING_LEVELS[0] };
  }
  return generationConfig;
}

/** Следующий уровень размышления, если модель не приняла этот; после последнего — без настройки размышления */
function nextThinking(generationConfig) {
  const { thinkingConfig, ...rest } = generationConfig;
  const next = THINKING_LEVELS[THINKING_LEVELS.indexOf(thinkingConfig?.thinkingLevel) + 1];
  return thinkingConfig?.thinkingLevel && next ? { ...rest, thinkingConfig: { thinkingLevel: next } } : rest;
}

/** 400 из-за настройки размышления (Google так и пишет: «Thinking level … is not supported»), а не из-за запроса */
async function rejectsThinking(res, generationConfig) {
  if (res.status !== 400 || !generationConfig.thinkingConfig) return false;
  const text = await res.clone().text().catch(() => '');
  return /thinking/i.test(text);
}

/** Одно слово для счётчиков: строчные латиница, цифры и знаки «_ . -» */
function slug(value) {
  return String(value ?? '')
    .toLowerCase()
    .replace(/[^a-z0-9_.-]+/g, '_')
    .replace(/^_+|_+$/g, '')
    .slice(0, 24);
}

/** Почему ответ пришёл пустым: Google заблокировал запрос или оборвал ответ (по причине, которую он сам назвал) */
function emptyKind(data) {
  const blocked = data?.promptFeedback?.blockReason;
  if (blocked) return `blocked_${slug(blocked)}`;
  const finish = data?.candidates?.[0]?.finishReason;
  return finish ? `empty_${slug(finish)}` : 'empty';
}

function isTimeout(error) {
  return error?.name === 'TimeoutError' || error?.name === 'AbortError';
}

/**
 * Идёт по моделям по очереди, пока одна не ответит. Возвращает { text, model, trail }, где trail это неудачи моделей,
 * которые были до ответившей (пусто, если первая ответила сразу). Если не ответила ни одна, бросает GenerateError с trail.
 * `nowFn` подменяется в тестах, чтобы проверять общий срок без настоящего ожидания.
 */
export async function generate(env, { prompt, system, json, maxTokens }, fetchFn = fetch, nowFn = Date.now) {
  const models = (env.GEMINI_MODELS || DEFAULT_MODELS).split(',').map((s) => s.trim()).filter(Boolean);
  const started = nowFn();
  const trail = [];
  let lastStatus = 502;

  for (const model of models) {
    // Первая модель пробуется всегда; следующим нужен запас времени, иначе приложение уже не дождётся ответа
    const left = TOTAL_BUDGET_MS - (nowFn() - started);
    if (trail.length > 0 && left < MIN_ATTEMPT_MS) break;
    const timeoutMs = Math.min(REQUEST_TIMEOUT_MS, Math.max(MIN_ATTEMPT_MS, left));

    const ask = (generationConfig) => {
      const body = { contents: [{ role: 'user', parts: [{ text: prompt }] }], generationConfig };
      if (system) body.systemInstruction = { parts: [{ text: system }] };
      return fetchFn(`https://generativelanguage.googleapis.com/v1beta/models/${encodeURIComponent(model)}:generateContent`, {
        method: 'POST',
        headers: { 'content-type': 'application/json', 'x-goog-api-key': env.GEMINI_API_KEY },
        body: JSON.stringify(body),
        signal: AbortSignal.timeout(timeoutMs)
      });
    };
    let generationConfig = generationConfigFor(model, { json, maxTokens });

    let res;
    try {
      res = await ask(generationConfig);
      // Модель не знает такого уровня размышления (у каждой свой набор). Отказ приходит за доли секунды, поэтому
      // спрашиваем ту же модель с уровнем повыше, а если и его нет, без настройки, а не теряем модель
      while (await rejectsThinking(res, generationConfig)) {
        trail.push({ model, kind: 'http_400_thinking' });
        generationConfig = nextThinking(generationConfig);
        res = await ask(generationConfig);
      }
    } catch (error) {
      // Сеть или таймаут: пробуем следующую модель, а не бросаем весь запрос
      trail.push({ model, kind: isTimeout(error) ? 'timeout' : 'net' });
      lastStatus = 504;
      continue;
    }

    if (res.ok) {
      let data;
      try {
        data = await res.json();
      } catch (error) {
        trail.push({ model, kind: isTimeout(error) ? 'timeout' : 'bad_json' });
        lastStatus = 502;
        continue;
      }
      const parts = data.candidates?.[0]?.content?.parts ?? [];
      // Куски с мыслями модели (thought) в ответ человеку не берём
      const text = parts.filter((p) => !p.thought).map((p) => p.text ?? '').join('').trim();
      if (text) return { text, model, trail };
      trail.push({ model, kind: emptyKind(data) });
      lastStatus = 502;
      continue;
    }
    trail.push({ model, kind: `http_${res.status}` });
    lastStatus = res.status;
    // Ключ не принят: другая модель не поможет. А 429 (лимит) у Google считается отдельно по каждой модели,
    // поэтому на нём пробуем следующую: у запасной лимит может быть свободен (на панели 429 был у половины запросов)
    if (res.status === 401 || res.status === 403) break;
  }
  throw new GenerateError(lastStatus, trail);
}
