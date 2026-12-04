import { DIAGNOSTIC_PLAYBOOKS, TOOL_CHEAT_SHEETS } from '../data/diagnosticPlaybooks';

function escapeHtml(value: string): string {
  return value
    .replace(/&/g, '&amp;')
    .replace(/</g, '&lt;')
    .replace(/>/g, '&gt;')
    .replace(/"/g, '&quot;');
}

export function generateStandaloneHandbookHtml(): string {
  const playbooksJson = JSON.stringify(DIAGNOSTIC_PLAYBOOKS).replace(/</g, '\\u003c');
  const cheatsJson = JSON.stringify(TOOL_CHEAT_SHEETS).replace(/</g, '\\u003c');

  return `<!DOCTYPE html>
<html lang="ru">
<head>
<meta charset="UTF-8" />
<meta name="viewport" content="width=device-width, initial-scale=1.0" />
<title>Справочник сервисника — Диагностика и ремонт ПК (Офлайн)</title>
<style>
  :root {
    --bg: #070d1d;
    --surface: rgba(16, 27, 51, 0.72);
    --surface-2: rgba(24, 41, 74, 0.65);
    --border: rgba(148, 163, 184, 0.2);
    --text: #f1f5f9;
    --muted: #94a3b8;
    --accent: #38bdf8;
    --accent-deep: #2563eb;
    --ok: #10b981;
    --warn: #f59e0b;
  }
  * { box-sizing: border-box; }
  body {
    margin: 0;
    font-family: "Segoe UI", -apple-system, BlinkMacSystemFont, sans-serif;
    background:
      radial-gradient(circle at 14% 8%, rgba(37, 99, 235, 0.34), transparent 44%),
      radial-gradient(circle at 86% 18%, rgba(14, 116, 144, 0.28), transparent 46%),
      radial-gradient(circle at 50% 95%, rgba(23, 37, 84, 0.45), transparent 55%),
      linear-gradient(155deg, #070d1d 0%, #0b1834 50%, #082238 100%);
    background-attachment: fixed;
    color: var(--text);
    line-height: 1.5;
    min-height: 100vh;
  }
  .container { max-width: 1120px; margin: 0 auto; padding: 24px 20px 48px; }
  header {
    display: flex; flex-wrap: wrap; gap: 16px; justify-content: space-between; align-items: center;
    background: var(--surface); border: 1px solid var(--border); border-radius: 16px; padding: 20px 24px;
    margin-bottom: 20px; backdrop-filter: blur(20px); -webkit-backdrop-filter: blur(20px);
    box-shadow: 0 18px 40px -18px rgba(0, 0, 0, 0.7), inset 0 1px 0 rgba(255, 255, 255, 0.08);
  }
  h1 { margin: 0; font-size: 22px; font-weight: 700; letter-spacing: -0.01em; }
  .subtitle { margin: 4px 0 0; color: var(--muted); font-size: 13px; }
  .controls {
    display: flex; flex-wrap: wrap; gap: 10px; align-items: center; margin-bottom: 18px;
  }
  .search {
    flex: 1 1 280px; padding: 10px 16px; border-radius: 999px; border: 1px solid var(--border);
    background: rgba(10, 18, 36, 0.72); color: var(--text); font-size: 14px; outline: none;
    backdrop-filter: blur(12px);
  }
  .search:focus { border-color: var(--accent); box-shadow: 0 0 0 3px rgba(56, 189, 248, 0.16); }
  .tabs { display: flex; flex-wrap: wrap; gap: 6px; }
  .tab {
    padding: 8px 15px; border-radius: 999px; border: 1px solid var(--border);
    background: var(--surface); color: var(--muted); font-size: 13px; font-weight: 600; cursor: pointer;
    transition: all 0.15s ease; backdrop-filter: blur(12px);
  }
  .tab:hover { color: var(--text); background: var(--surface-2); border-color: rgba(148, 163, 184, 0.35); }
  .tab.active {
    background: linear-gradient(135deg, var(--accent), var(--accent-deep));
    border-color: rgba(147, 197, 253, 0.55); color: #fff;
    box-shadow: 0 6px 20px -4px rgba(37, 99, 235, 0.6);
  }
  .grid { display: grid; gap: 16px; }
  .card {
    background: var(--surface); border: 1px solid var(--border); border-radius: 16px; padding: 20px;
    backdrop-filter: blur(20px); -webkit-backdrop-filter: blur(20px);
    box-shadow: 0 18px 40px -20px rgba(0, 0, 0, 0.75), inset 0 1px 0 rgba(255, 255, 255, 0.08);
  }
  .card-head { display: flex; flex-wrap: wrap; justify-content: space-between; gap: 8px; align-items: baseline; }
  .cat { font-size: 12px; font-weight: 600; color: #7dd3fc; }
  .card h2 { margin: 4px 0 6px; font-size: 18px; }
  .summary { margin: 0 0 12px; color: var(--muted); font-size: 13px; }
  .symptoms { font-size: 12px; color: #cbd5e1; margin-bottom: 14px; }
  .steps { display: grid; gap: 10px; }
  .step {
    display: flex; gap: 12px; align-items: flex-start;
    background: var(--surface-2); border: 1px solid var(--border); border-radius: 12px; padding: 12px 14px;
    cursor: pointer; transition: border-color 0.15s ease;
  }
  .step:hover { border-color: #38bdf8; }
  .step.done { opacity: 0.72; border-color: rgba(16, 185, 129, 0.45); }
  .step input { margin-top: 4px; width: 16px; height: 16px; accent-color: var(--ok); cursor: pointer; }
  .step-title { font-weight: 600; font-size: 14px; color: var(--text); }
  .step-meta { font-family: Consolas, monospace; font-size: 12px; color: #93c5fd; margin: 2px 0 4px; }
  .step-desc { font-size: 13px; color: #cbd5e1; }
  .tip {
    margin-top: 12px; padding: 10px 14px; border-radius: 12px;
    background: rgba(245, 158, 11, 0.12); border: 1px solid rgba(245, 158, 11, 0.35);
    color: #fde68a; font-size: 13px;
  }
  table { width: 100%; border-collapse: collapse; font-size: 13px; }
  th, td { text-align: left; padding: 10px 12px; border-bottom: 1px solid var(--border); vertical-align: top; }
  th { color: var(--muted); font-weight: 600; background: var(--surface-2); }
  code { font-family: Consolas, monospace; font-size: 12px; color: #93c5fd; }
  .btn-reset {
    padding: 9px 16px; border-radius: 999px; border: 1px solid var(--border);
    background: var(--surface-2); color: var(--text); font-size: 13px; font-weight: 600; cursor: pointer;
    transition: all 0.15s ease;
  }
  .btn-reset:hover { border-color: var(--accent); background: rgba(37, 99, 235, 0.25); }
  .empty { text-align: center; padding: 40px 20px; color: var(--muted); }
</style>
</head>
<body>
<div class="container">
  <header>
    <div>
      <h1>Справочник сервисника · Диагностика и ремонт ПК</h1>
      <p class="subtitle">Полностью автономное руководство: работает без интернета прямо с флешки (все пути соответствуют папкам на носителе)</p>
    </div>
    <button class="btn-reset" type="button" onclick="resetChecks()">Сбросить отметки шагов</button>
  </header>

  <div class="controls">
    <input id="q" class="search" type="search" placeholder="Поиск по симптому, коду ошибки или программе (BSOD, SSD, Wi-Fi, Office, DDU...)" oninput="render()" />
    <div class="tabs" id="tabs"></div>
  </div>

  <div id="content" class="grid"></div>
</div>

<script>
const PLAYBOOKS = ${playbooksJson};
const CHEATS = ${cheatsJson};
const CATEGORIES = [
  { id: 'all', label: 'Все сценарии' },
  { id: 'bsod', label: 'BSOD и сбои' },
  { id: 'storage', label: 'Диски и память' },
  { id: 'thermals', label: 'Перегрев и GPU' },
  { id: 'malware', label: 'Вирусы' },
  { id: 'recovery', label: 'Восстановление ОС' },
  { id: 'setup', label: 'Установка ОС и Office' },
  { id: 'cheats', label: 'Шпаргалка по софту' }
];
let activeCat = 'all';
const STORE_KEY = 'serviceusb_handbook_checks_v1';

function getChecks() {
  try { return JSON.parse(localStorage.getItem(STORE_KEY) || '{}'); } catch { return {}; }
}
function saveChecks(obj) {
  try { localStorage.setItem(STORE_KEY, JSON.stringify(obj)); } catch {}
}
function toggleStep(key) {
  const c = getChecks();
  c[key] = !c[key];
  saveChecks(c);
  render();
}
function resetChecks() {
  saveChecks({});
  render();
}
function esc(s) {
  return String(s).replace(/&/g,'&amp;').replace(/</g,'&lt;').replace(/>/g,'&gt;').replace(/"/g,'&quot;');
}
function setCat(id) {
  activeCat = id;
  render();
}

function render() {
  const q = (document.getElementById('q').value || '').trim().toLowerCase();
  const tabsEl = document.getElementById('tabs');
  tabsEl.innerHTML = CATEGORIES.map(c =>
    '<button type="button" class="tab ' + (activeCat === c.id ? 'active' : '') + '" onclick="setCat(\\'' + c.id + '\\')">' + esc(c.label) + '</button>'
  ).join('');

  const contentEl = document.getElementById('content');
  const checks = getChecks();

  if (activeCat === 'cheats') {
    const rows = CHEATS.filter(item =>
      !q || (item.tool + ' ' + item.folder + ' ' + item.purpose + ' ' + item.howToUse).toLowerCase().includes(q)
    );
    if (!rows.length) {
      contentEl.innerHTML = '<div class="card empty">По запросу ничего не найдено.</div>';
      return;
    }
    contentEl.innerHTML = '<div class="card"><h2>Шпаргалка по утилитам на флешке</h2><table><thead><tr><th>Программа</th><th>Папка</th><th>Назначение</th><th>Как работать</th></tr></thead><tbody>' +
      rows.map(r => '<tr><td><strong>' + esc(r.tool) + '</strong></td><td><code>' + esc(r.folder) + '</code></td><td>' + esc(r.purpose) + '</td><td>' + esc(r.howToUse) + '</td></tr>').join('') +
      '</tbody></table></div>';
    return;
  }

  const list = PLAYBOOKS.filter(p => {
    if (activeCat !== 'all' && p.category !== activeCat) return false;
    if (!q) return true;
    const hay = [p.title, p.summary, p.tip, ...p.symptoms, ...p.steps.map(s => s.title + ' ' + s.toolName + ' ' + s.instruction)].join(' ').toLowerCase();
    return hay.includes(q);
  });

  if (!list.length) {
    contentEl.innerHTML = '<div class="card empty">Сценарии по запросу «' + esc(q) + '» не найдены.</div>';
    return;
  }

  contentEl.innerHTML = list.map(p => {
    const stepsHtml = p.steps.map((st, idx) => {
      const key = p.id + ':' + idx;
      const done = !!checks[key];
      return '<label class="step ' + (done ? 'done' : '') + '">' +
        '<input type="checkbox" ' + (done ? 'checked' : '') + ' onchange="toggleStep(\\'' + key + '\\')" />' +
        '<div><div class="step-title">' + esc(st.title) + '</div>' +
        '<div class="step-meta">' + esc(st.toolName) + ' · ' + esc(st.folder) + '</div>' +
        '<div class="step-desc">' + esc(st.instruction) + '</div></div></label>';
    }).join('');

    return '<section class="card">' +
      '<div class="card-head"><span class="cat">' + esc(p.categoryLabel) + '</span></div>' +
      '<h2>' + esc(p.title) + '</h2>' +
      '<p class="summary">' + esc(p.summary) + '</p>' +
      '<div class="symptoms">Симптомы: ' + p.symptoms.map(esc).join(' · ') + '</div>' +
      '<div class="steps">' + stepsHtml + '</div>' +
      '<div class="tip">Совет мастера: ' + esc(p.tip) + '</div>' +
      '</section>';
  }).join('');
}

render();
</script>
<!-- Built offline for ${escapeHtml('ServiceUSB Builder PRO')} -->
</body>
</html>`;
}
