// Проба моделей Gemini на настоящих армянских запросах приложения (scripts/ai_model_trial_prompts.json):
// сколько секунд ждали, чем кончилось и что ответила модель. Запрос собирается так же, как на сервере
// (generationConfigFor из cloudflare/ai-proxy/src/gemini.js), ключи задач те же, что у Worker.
// Ничего не меняет: ни Worker, ни списки моделей. Запуск: сборка «Auto-Discover & Update AI Models» с trial=true
//   node scripts/ai_model_trial.mjs --models a,b --rounds 2 --variants server,level_low --out ai-model-trial.json
// Варианты размышления: server — как сейчас на сервере; level_<minimal|low|medium|high> — thinkingLevel;
// budget_<N> — thinkingBudget N токенов. У вариантов, кроме server, к лимиту ответа добавлен запас 1024 на размышление.
import { readFileSync, writeFileSync, appendFileSync } from 'node:fs';
import { fileURLToPath } from 'node:url';
import { dirname, join } from 'node:path';
import { generationConfigFor } from '../cloudflare/ai-proxy/src/gemini.js';

const here = dirname(fileURLToPath(import.meta.url));
const arg = (name, fallback) => { const i = process.argv.indexOf(`--${name}`); return i > 0 && process.argv[i + 1] ? process.argv[i + 1] : fallback; };
const models = arg('models', 'gemini-4-carbon,gemini-4-hydrogen,gemini-4-neon,gemini-3.5-flash-lite,gemini-3.6-flash,gemini-2.5-flash-lite')
  .split(',').map((s) => s.trim()).filter((s) => /^[A-Za-z0-9][A-Za-z0-9._-]{2,63}$/.test(s));
const rounds = Math.min(Math.max(parseInt(arg('rounds', '2'), 10) || 1, 1), 3);
const timeoutMs = Math.min(Math.max(parseInt(arg('timeout', '60000'), 10) || 60000, 5000), 120000);
const out = arg('out', 'ai-model-trial.json');
const variants = arg('variants', 'server').split(',').map((s) => s.trim()).filter((s) => /^(server|level_(minimal|low|medium|high)|budget_\d{1,5})$/.test(s));
const HEADROOM = 1024;
const sleep = (ms) => new Promise((r) => setTimeout(r, ms));
function configFor(model, task, variant) {
  const base = generationConfigFor(model, { json: task.json, maxTokens: task.maxTokens });
  if (variant === 'server') return base;
  const g = { ...base, maxOutputTokens: task.maxTokens + HEADROOM };
  delete g.thinkingConfig;
  if (variant.startsWith('level_')) g.thinkingConfig = { thinkingLevel: variant.slice(6) };
  else g.thinkingConfig = { thinkingBudget: Number(variant.slice(7)) };
  return g;
}
const SERVER_TIMEOUT_MS = 25_000;   // столько сервер ждёт одну модель (REQUEST_TIMEOUT_MS в gemini.js)
const { tasks } = JSON.parse(readFileSync(join(here, 'ai_model_trial_prompts.json'), 'utf8'));

async function ask(model, task, variant) {
  const key = process.env[task.key] || process.env.GEMINI_API_KEY_CHAT;
  if (!key) return { kind: 'no_key', ms: 0 };
  const body = { contents: [{ role: 'user', parts: [{ text: task.prompt }] }], generationConfig: configFor(model, task, variant) };
  if (task.system) body.systemInstruction = { parts: [{ text: task.system }] };
  const started = Date.now();
  try {
    const res = await fetch(`https://generativelanguage.googleapis.com/v1beta/models/${encodeURIComponent(model)}:generateContent`, {
      method: 'POST',
      headers: { 'content-type': 'application/json', 'x-goog-api-key': key },
      body: JSON.stringify(body),
      signal: AbortSignal.timeout(timeoutMs)
    });
    const ms = Date.now() - started;
    const data = await res.json().catch(() => ({}));
    if (!res.ok) return { kind: `http_${res.status}`, ms, error: String(data?.error?.message || '').slice(0, 200) };
    const parts = data.candidates?.[0]?.content?.parts ?? [];
    const text = parts.filter((p) => !p.thought).map((p) => p.text ?? '').join('').trim();
    const usage = data.usageMetadata || {};
    return {
      kind: text ? 'ok' : 'empty', ms, text,
      finish: data.candidates?.[0]?.finishReason || data.promptFeedback?.blockReason || '',
      thoughts: usage.thoughtsTokenCount || 0, answerTokens: usage.candidatesTokenCount || 0
    };
  } catch (error) {
    return { kind: error?.name === 'TimeoutError' || error?.name === 'AbortError' ? 'timeout' : 'net', ms: Date.now() - started };
  }
}

// Формат, который ждёт приложение: стих «текст | ссылка», в чате блок VERSE_START…VERSE_END
function formatOk(task, text) {
  if (!text) return false;
  if (task.task === 'verse') return text.includes('|') && !text.includes('...');
  if (task.task === 'chat') return /VERSE_START[\s\S]*\|[\s\S]*VERSE_END/.test(text);
  return text.length > 20;
}

async function runModel(model) {
  const results = [];
  for (let r = 1; r <= rounds; r++) {
    for (const variant of variants) {
      for (const task of tasks) {
        const res = await ask(model, task, variant);
        const row = variant === 'server' ? model : `${model} · ${variant}`;
        results.push({ model: row, base: model, variant, round: r, task: task.task, ...res, format: formatOk(task, res.text) });
        console.log(`${row} · ${task.task} · раунд ${r}: ${res.kind} за ${(res.ms / 1000).toFixed(1)} с · мысли ${res.thoughts ?? '-'}${res.error ? ' · ' + res.error : ''}`);
        await sleep(1500);   // не упираться в поминутный лимит модели
      }
    }
  }
  return results;
}

const all = (await Promise.all(models.map(runModel))).flat();
const rows = [...new Set(all.map((x) => x.model))];
writeFileSync(out, JSON.stringify({ when: new Date().toISOString(), rounds, timeoutMs, variants, results: all }, null, 1));

// Сводка на странице запуска
const cell = (r) => {
  if (!r) return '—';
  const s = (r.ms / 1000).toFixed(1) + ' с';
  if (r.kind !== 'ok') return `❌ ${r.kind} (${s})`;
  return `${r.ms > SERVER_TIMEOUT_MS ? '⏱' : r.format ? '✅' : '⚠️'} ${s}`;
};
const lines = ['## Проба моделей на армянских запросах приложения', '',
  `✅ ответ в срок и в нужном формате · ⚠️ ответ, но формат не тот · ⏱ дольше ${SERVER_TIMEOUT_MS / 1000} с (сервер бы не дождался) · ❌ ошибка`, '',
  `| Модель | ${tasks.map((t) => t.task).join(' | ')} |`, `|---|${tasks.map(() => '---').join('|')}|`];
for (const model of rows) {
  lines.push(`| ${model} | ${tasks.map((t) => all.filter((x) => x.model === model && x.task === t.task).map(cell).join(' · ')).join(' | ')} |`);
}
lines.push('', '### Ответы (первый удачный по каждой задаче)');
for (const model of rows) {
  for (const t of tasks) {
    const r = all.find((x) => x.model === model && x.task === t.task && x.kind === 'ok');
    lines.push('', `<details><summary>${model} · ${t.task}${r ? ` · ${(r.ms / 1000).toFixed(1)} с · размышление ${r.thoughts} ток., ответ ${r.answerTokens} ток.` : ' · ответа нет'}</summary>`, '', r ? r.text : '', '', '</details>');
  }
}
const md = lines.join('\n') + '\n';
if (process.env.GITHUB_STEP_SUMMARY) appendFileSync(process.env.GITHUB_STEP_SUMMARY, md);
else console.log(md);
