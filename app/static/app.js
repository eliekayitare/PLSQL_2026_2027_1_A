// app.js - the chat page: sends questions and draws answers, charts, tables, SQL and action cards.
const COLORS = ['#2a78d6', '#eb6834', '#1baf7a', '#eda100'];
const LOGO = '<svg viewBox="0 0 24 24"><rect x="4" y="12" width="4" height="8" rx="1"/><rect x="10" y="7" width="4" height="13" rx="1"/><rect x="16" y="3" width="4" height="17" rx="1"/></svg>';
const messages = document.getElementById('messages');
const form = document.getElementById('ask');
const input = document.getElementById('question');
const sendButton = form.querySelector('.send');

Chart.defaults.font.family = "'Inter', system-ui, sans-serif";
Chart.defaults.font.size = 12;
Chart.defaults.color = '#474c55';
Chart.defaults.borderColor = '#ececE8';

// ---------- small helpers ----------
function el(tag, cls, text) {
  const e = document.createElement(tag);
  if (cls) e.className = cls;
  if (text !== undefined) e.textContent = text;
  return e;
}
function scrollDown() { messages.scrollTop = messages.scrollHeight; }
function markdown(text) { return DOMPurify.sanitize(marked.parse(text || '')); }
function escapeHtml(s) { return s.replace(/[&<>"]/g, c => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;' }[c])); }
function prettyColumn(c) { return c.replace(/_usd$/, ' (US$)').replace(/_pct$/, ' %').replace(/_/g, ' '); }
function formatValue(col, v) {
  if (v === null || v === undefined) return '–';
  if (typeof v === 'number' && (col.endsWith('year') || col.endsWith('_id'))) return String(v);
  if (typeof v === 'number') return v.toLocaleString('en-US', { maximumFractionDigits: col.endsWith('_usd') ? 0 : 2 });
  return String(v);
}

// Colours SQL and PL/SQL: keywords, strings and numbers
const KEYWORDS = new Set(('select from where and or not in between group by order desc asc fetch first rows only ' +
  'join left on as with case when then else end sum count round nvl nullif distinct over partition ratio_to_report ' +
  'upper like is null begin end union all exists having limit').split(' '));
function highlight(code) {
  return code.replace(/'(?:[^']|'')*'|\b\d+(?:\.\d+)?\b|\b[a-z_]+\b/gi, tok => {
    if (tok.startsWith("'")) return `<span class="str">${escapeHtml(tok)}</span>`;
    if (/^\d/.test(tok)) return `<span class="num-lit">${tok}</span>`;
    return KEYWORDS.has(tok.toLowerCase()) ? `<span class="kw">${tok}</span>` : tok;
  }).replace(/&(?![a-z]+;)/g, '&amp;');
}

// Dark code block with a label and a Copy button ("SQL used" or "PL/SQL")
function codeBlock(label, code) {
  const block = el('div', 'code-block');
  const head = el('div', 'code-head');
  head.appendChild(el('span', 'code-label', label));
  const copy = el('button', 'copy', 'Copy');
  copy.type = 'button';
  copy.onclick = () => navigator.clipboard.writeText(code).then(() => {
    copy.textContent = 'Copied';
    setTimeout(() => (copy.textContent = 'Copy'), 1500);
  });
  head.appendChild(copy);
  const pre = el('pre', 'code');
  pre.innerHTML = highlight(escapeHtml(code).replace(/&#39;/g, "'"));
  block.append(head, pre);
  return block;
}

// ---------- charts and tables ----------
function drawChart(container, spec) {
  const box = el('div', 'chart-box');
  const canvas = el('canvas');
  box.appendChild(canvas);
  container.appendChild(box);
  const horizontal = spec.type === 'bar';
  const money = spec.unit === 'US$ millions';
  const fmt = v => (v < 0 ? '−' : '') + (money ? '$' + Math.abs(v).toLocaleString('en-US') + 'M' : Math.abs(v) + '%');
  new Chart(canvas, {
    type: spec.type,
    data: {
      labels: spec.labels,
      datasets: spec.datasets.map((d, i) => ({
        label: d.label, data: d.data, borderColor: COLORS[i % 4], backgroundColor: COLORS[i % 4],
        borderWidth: 2, pointRadius: 3, pointHoverRadius: 5, borderRadius: 4, maxBarThickness: 18,
      })),
    },
    options: {
      responsive: true, maintainAspectRatio: false, indexAxis: horizontal ? 'y' : 'x',
      interaction: { mode: 'index', intersect: false },
      plugins: {
        legend: { display: spec.datasets.length > 1, position: 'bottom',
                  labels: { usePointStyle: true, pointStyle: 'circle', boxWidth: 7, boxHeight: 7, padding: 16 } },
        tooltip: { callbacks: { label: c => ` ${c.dataset.label}: ${fmt(c.parsed[horizontal ? 'x' : 'y'])}` } },
      },
      scales: {
        [horizontal ? 'x' : 'y']: { beginAtZero: true, ticks: { callback: v => fmt(v) }, grid: { color: '#efefeb' } },
        [horizontal ? 'y' : 'x']: { grid: { display: false } },
      },
    },
  });
}

function drawTable(container, r) {
  const wrap = el('div', 'table-wrap');
  const table = el('table', 'data');
  const head = table.createTHead().insertRow();
  r.columns.forEach(c => head.appendChild(el('th', null, prettyColumn(c))));
  const body = table.createTBody();
  r.rows.forEach(row => {
    const tr = body.insertRow();
    r.columns.forEach(c => {
      const td = tr.insertCell();
      td.textContent = formatValue(c, row[c]);
      if (typeof row[c] === 'number' && !c.endsWith('year')) td.className = 'num';
    });
  });
  wrap.appendChild(table);
  container.appendChild(wrap);
}

function drawResult(container, r) {
  const card = el('div', 'card');
  const head = el('div', 'card-head');
  const titles = el('div');
  titles.appendChild(el('div', 'card-title', r.title));
  if (!r.error) titles.appendChild(el('div', 'card-sub', `${r.rows.length} row${r.rows.length === 1 ? '' : 's'} from Oracle`));
  head.appendChild(titles);
  card.appendChild(head);

  if (r.error) {
    const body = el('div', 'card-body');
    body.appendChild(el('div', 'error', r.error));
    card.appendChild(body);
  } else if (r.rows.length) {
    const chartBody = el('div', 'card-body');
    const tableBody = el('div', 'card-body');
    drawTable(tableBody, r);
    if (r.chart) {
      drawChart(chartBody, r.chart);
      tableBody.hidden = true;
      const tabs = el('div', 'tabs');
      const tChart = el('button', 'tab active', 'Chart');
      const tTable = el('button', 'tab', 'Table');
      tChart.type = tTable.type = 'button';
      tChart.onclick = () => { tChart.classList.add('active'); tTable.classList.remove('active'); chartBody.hidden = false; tableBody.hidden = true; };
      tTable.onclick = () => { tTable.classList.add('active'); tChart.classList.remove('active'); chartBody.hidden = true; tableBody.hidden = false; };
      tabs.append(tChart, tTable);
      head.appendChild(tabs);
      card.append(chartBody, tableBody);
    } else {
      card.appendChild(tableBody);
    }
  }
  card.appendChild(codeBlock('SQL used', r.sql));
  container.appendChild(card);
}

function drawAction(container, a) {
  const card = el('div', 'card card-action');
  const head = el('div', 'card-head');
  const titles = el('div');
  titles.appendChild(el('div', 'card-title', 'Confirm this change'));
  titles.appendChild(el('div', 'card-sub', a.summary));
  head.appendChild(titles);
  card.appendChild(head);
  card.appendChild(codeBlock('PL/SQL', a.plsql));
  const foot = el('div', 'action-foot');
  const ok = el('button', 'btn btn-primary btn-sm', 'Confirm and run');
  const no = el('button', 'btn btn-ghost btn-sm', 'Cancel');
  ok.type = no.type = 'button';
  foot.append(ok, no);
  card.appendChild(foot);
  ok.onclick = async () => {
    ok.disabled = no.disabled = true;
    const res = await fetch(`/api/confirm/${a.id}`, { method: 'POST' }).then(r => r.json());
    foot.replaceWith(el('div', 'outcome ' + (res.ok ? 'ok' : 'bad'),
      (res.ok ? '✓ ' : '✕ Refused by Oracle: ') + res.message));
    loadPanel();
    scrollDown();
  };
  no.onclick = async () => {
    ok.disabled = no.disabled = true;
    await fetch(`/api/cancel/${a.id}`, { method: 'POST' });
    foot.replaceWith(el('div', 'outcome bad', 'Cancelled. Nothing was changed.'));
  };
  container.appendChild(card);
}

// ---------- asking ----------
async function ask(question) {
  document.getElementById('welcome')?.remove();
  closeSide();
  const user = el('div', 'msg msg-user');
  user.appendChild(el('div', 'bubble', question));
  messages.appendChild(user);

  const bot = el('div', 'msg msg-bot');
  const logo = el('div', 'logo');
  logo.innerHTML = LOGO;
  const body = el('div', 'bot-body');
  body.innerHTML = '<div class="thinking"><span class="dots"><i></i><i></i><i></i></span>Querying Oracle…</div>';
  bot.append(logo, body);
  messages.appendChild(bot);
  scrollDown();
  sendButton.disabled = true;
  try {
    const res = await fetch('/api/chat', {
      method: 'POST', headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({ message: question }),
    });
    const data = await res.json();
    body.innerHTML = '';
    if (data.error) { body.appendChild(el('div', 'error', data.error)); return; }
    const answer = el('div', 'answer');
    answer.innerHTML = markdown(data.answer);
    body.appendChild(answer);
    (data.results || []).forEach(r => drawResult(body, r));
    (data.actions || []).forEach(a => drawAction(body, a));
    if (data.model) body.appendChild(el('div', 'meta', 'Answered by ' + data.model));
  } catch (e) {
    body.innerHTML = '';
    body.appendChild(el('div', 'error', 'Could not reach the server: ' + e));
  } finally {
    sendButton.disabled = false;
    input.focus();
    scrollDown();
  }
}

form.addEventListener('submit', e => {
  e.preventDefault();
  const q = input.value.trim();
  if (!q || sendButton.disabled) return;
  input.value = '';
  ask(q);
});
document.querySelectorAll('.suggestion').forEach(b =>
  b.addEventListener('click', () => { if (!sendButton.disabled) ask(b.textContent.trim()); }));

// ---------- side panel (a drawer on narrow screens) ----------
const side = document.getElementById('side');
const scrim = document.getElementById('scrim');
function closeSide() { side.classList.remove('open'); scrim.classList.remove('open'); }
document.getElementById('toggle-side').onclick = () => { side.classList.add('open'); scrim.classList.add('open'); };
scrim.onclick = closeSide;

function panelRow(main, sub, pillText, pillClass) {
  const row = el('div', 'panel-row');
  const left = el('div');
  left.appendChild(el('div', 'main', main));
  if (sub) left.appendChild(el('div', 'sub', sub));
  row.appendChild(left);
  if (pillText) row.appendChild(el('span', 'pill ' + (pillClass || ''), pillText));
  return row;
}

async function loadPanel() {
  const res = await fetch('/api/panel');
  if (!res.ok) return;
  const data = await res.json();
  document.getElementById('panel-title').textContent = data.title;
  document.getElementById('panel-sql').innerHTML = highlight(escapeHtml(data.sql));
  const panel = document.getElementById('panel');
  panel.innerHTML = '';
  if (!data.rows.length) { panel.appendChild(el('p', 'muted small', 'Nothing yet.')); return; }
  const list = el('div', 'panel-list');
  data.rows.forEach(r => {
    if (data.role === 'LOCAL_MANUFACTURER') {
      const change = r.change_pct === null ? 'no prediction' : `${r.change_pct > 0 ? '+' : ''}${r.change_pct}% in 2026`;
      list.appendChild(panelRow(`${r.hs_code} · ${String(r.product_name).slice(0, 30)}`, change,
        r.warning === 'Y' ? 'Warning' : 'OK', r.warning === 'Y' ? 'pill-warn' : 'pill-good'));
    } else if (data.role === 'POLICYMAKER') {
      list.appendChild(panelRow(`#${r.threshold_id} · over ${r.growth_pct}%`, `${r.start_year}–${r.end_year} · by ${r.set_by}`,
        `${r.alert_count} alerts`));
    } else {
      list.appendChild(panelRow(r.full_name, `${r.username} · ${r.role_name.replace('_', ' ').toLowerCase()}`,
        r.is_active === 'Y' ? 'Active' : 'Inactive', r.is_active === 'Y' ? 'pill-good' : 'pill-warn'));
    }
  });
  panel.appendChild(list);
}
loadPanel();
input.focus();
