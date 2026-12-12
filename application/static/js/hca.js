/* HumanCare Africa - shared front-end behaviour (no data logic: everything shown comes from the server) */
(function () {
  "use strict";
  const HCA = (window.HCA = window.HCA || {});
  const $ = (s, r = document) => r.querySelector(s), $$ = (s, r = document) => [...r.querySelectorAll(s)];
  HCA.$ = $; HCA.$$ = $$;
  HCA.palette = ["#11706f", "#e3a22f", "#3a8fb7", "#e0674b", "#7a6aa8", "#2f9e6b", "#b5854f", "#5fb7ad", "#c4563d"];
  HCA.fmt = (n, d = 0) => (n == null || isNaN(n) ? "–" : Number(n).toLocaleString("en", { maximumFractionDigits: d }));
  HCA.short = n => { n = +n; const a = Math.abs(n);
    return a >= 1e6 ? (n / 1e6).toFixed(a >= 1e7 ? 1 : 2).replace(/\.?0+$/, "") + " M" : a >= 1e3 ? Math.round(n / 1e3) + " k" : HCA.fmt(n); };
  HCA.esc = s => String(s ?? "").replace(/[&<>"']/g, c => ({ "&": "&amp;", "<": "&lt;", ">": "&gt;", '"': "&quot;", "'": "&#39;" }[c]));
  const store = { get(k) { try { return localStorage.getItem(k); } catch (e) { return null; } }, set(k, v) { try { localStorage.setItem(k, v); } catch (e) {} } };
  HCA.store = store;

  /* ---------- theme ---------- */
  const isDark = () => document.documentElement.dataset.theme === "dark";
  HCA.chartTheme = function () {
    if (!window.Chart) return;
    const dark = isDark(), ink = dark ? "#bfd0cf" : "#34494f", grid = dark ? "rgba(255,255,255,.07)" : "rgba(13,31,36,.07)";
    Chart.defaults.font.family = getComputedStyle(document.body).fontFamily;
    Chart.defaults.font.size = 12; Chart.defaults.color = ink; Chart.defaults.borderColor = grid;
    Chart.defaults.animation.duration = 700;
    Chart.defaults.plugins.legend.labels.usePointStyle = true; Chart.defaults.plugins.legend.labels.boxWidth = 8; Chart.defaults.plugins.legend.labels.padding = 14;
    Object.assign(Chart.defaults.plugins.tooltip, { backgroundColor: dark ? "#e6f0ef" : "#073239", titleColor: dark ? "#073239" : "#fff", bodyColor: dark ? "#073239" : "#d9efec",
      padding: 12, cornerRadius: 10, boxPadding: 5, titleFont: { weight: "700" } });
    Chart.defaults.plugins.tooltip.callbacks.label = function (c) {
      const v = c.parsed && typeof c.parsed === "object" ? (c.chart.options.indexAxis === "y" ? c.parsed.x : c.parsed.y) : c.parsed;
      const lab = c.dataset.label && c.dataset.label !== "Value" ? c.dataset.label + ": " : (c.label && c.chart.config.type.match(/pie|doughnut/) ? c.label + ": " : "");
      return " " + lab + HCA.fmt(v ?? c.raw, 1);
    };
  };
  HCA.charts = [];
  function setTheme(t) {
    document.documentElement.dataset.theme = t; store.set("hca-theme", t);
    HCA.chartTheme(); HCA.charts.forEach(c => { try { c.update("none"); } catch (e) {} });
    document.dispatchEvent(new CustomEvent("hca:theme"));
  }

  /* ---------- generic chart from a server spec (dashboard.py) ---------- */
  HCA.renderSpec = function (canvas, c) {
    const pie = c.type === "pie" || c.type === "doughnut";
    const data = JSON.parse(JSON.stringify(c.data));
    data.datasets.forEach((d, i) => {
      if (c.type === "line") Object.assign(d, { tension: .35, borderWidth: 2.5, pointRadius: 0, pointHoverRadius: 5, fill: false });
      if (c.type === "bar") Object.assign(d, { borderRadius: 6, borderSkipped: false, maxBarThickness: 34 });
      if (pie) Object.assign(d, { borderWidth: 3, borderColor: getComputedStyle(document.body).getPropertyValue("--surface").trim() || "#fff", hoverOffset: 8 });
    });
    const scales = pie ? {} : {
      x: { stacked: c.stacked, grid: { display: c.axis === "y" }, ticks: { callback: function (v) { const l = this.getLabelForValue(v); return c.axis === "y" ? HCA.short(v) : (String(l).length > 18 ? String(l).slice(0, 17) + "…" : l); } } },
      y: { stacked: c.stacked, grid: { display: c.axis !== "y" }, ticks: { callback: function (v) { const l = this.getLabelForValue(v); return c.axis === "y" ? (String(l).length > 26 ? String(l).slice(0, 25) + "…" : l) : HCA.short(v); } } } };
    const ch = new Chart(canvas, { type: c.type === "pie" ? "doughnut" : c.type, data,
      options: { maintainAspectRatio: false, indexAxis: c.axis, cutout: pie ? "58%" : undefined, interaction: { mode: pie ? "nearest" : "index", intersect: pie },
        plugins: { legend: { display: pie || data.datasets.length > 1, position: "bottom" } }, scales } });
    HCA.charts.push(ch); return ch;
  };

  /* ---------- count-up numbers ---------- */
  HCA.countUp = function (el) {
    const raw = el.dataset.count ?? el.textContent.trim(); el.dataset.count = raw;
    const m = raw.match(/^([^\d-]*)(-?[\d,]+(?:\.\d+)?)(.*)$/);
    if (!m) { el.textContent = raw; return; }
    const target = parseFloat(m[2].replace(/,/g, "")), dec = (m[2].split(".")[1] || "").length, t0 = performance.now(), dur = 1100;
    if (!isFinite(target)) return;
    const step = t => { const p = Math.min(1, (t - t0) / dur), e = 1 - Math.pow(1 - p, 3);
      el.textContent = m[1] + (target * e).toLocaleString("en", { minimumFractionDigits: dec, maximumFractionDigits: dec }) + m[3];
      if (p < 1) requestAnimationFrame(step); };
    requestAnimationFrame(step);
  };

  /* ---------- toasts ---------- */
  HCA.toast = function (msg, kind = "err") {
    let box = $(".toasts"); if (!box) { box = document.createElement("div"); box.className = "toasts"; document.body.appendChild(box); }
    const t = document.createElement("div"); t.className = "toast " + kind; t.setAttribute("role", "status");
    t.innerHTML = `<div>${HCA.esc(msg)}</div><button aria-label="Close">&times;</button>`;
    t.querySelector("button").onclick = () => t.remove(); box.appendChild(t); setTimeout(() => t.remove(), 9000);
  };

  /* ---------- modal (chart zoom / image) ---------- */
  HCA.modal = function (html, after) {
    let m = $("#hca-modal");
    if (!m) { m = document.createElement("div"); m.id = "hca-modal"; m.className = "modal"; m.innerHTML = '<div class="modal-box"></div>'; document.body.appendChild(m);
      m.addEventListener("click", e => { if (e.target === m || e.target.closest("[data-close]")) close(); });
      document.addEventListener("keydown", e => { if (e.key === "Escape") close(); }); }
    function close() { m.classList.remove("on"); if (m._chart) { m._chart.destroy(); m._chart = null; } }
    m.firstChild.innerHTML = html; m.classList.add("on"); if (after) m._chart = after(m.firstChild);
  };
  HCA.zoomChart = function (chart, title) {
    HCA.modal(`<div class="card-h"><h3>${HCA.esc(title)}</h3><div class="card-tools"><button class="tool" data-close aria-label="Close">✕</button></div></div><div class="plot"><canvas></canvas></div>`,
      box => new Chart(box.querySelector("canvas"), { type: chart.config.type, data: JSON.parse(JSON.stringify(chart.config.data)), options: chart.config.options }));
  };
  HCA.downloadChart = function (chart, name) {
    const a = document.createElement("a"), c = chart.canvas, tmp = document.createElement("canvas");
    tmp.width = c.width; tmp.height = c.height; const x = tmp.getContext("2d");
    x.fillStyle = getComputedStyle(document.body).getPropertyValue("--surface").trim() || "#fff"; x.fillRect(0, 0, tmp.width, tmp.height); x.drawImage(c, 0, 0);
    a.href = tmp.toDataURL("image/png"); a.download = (name || "chart").replace(/[^\w-]+/g, "_") + ".png"; a.click();
  };
  HCA.wireTools = function (root = document) {
    $$("[data-zoom]", root).forEach(b => b.onclick = () => { const ch = Chart.getChart($("#" + b.dataset.zoom)); ch && HCA.zoomChart(ch, b.dataset.title || ""); });
    $$("[data-dl]", root).forEach(b => b.onclick = () => { const ch = Chart.getChart($("#" + b.dataset.dl)); ch && HCA.downloadChart(ch, b.dataset.title); });
  };

  /* ---------- smart table: search, sort, pages, CSV ---------- */
  HCA.table = function (wrap) {
    const table = $("table", wrap), body = table.tBodies[0]; if (!body) return;
    const rows = [...body.rows], heads = [...table.tHead.rows[0].cells], per = +(wrap.dataset.per || 25);
    let shown = rows, page = 0, sortCol = -1, dir = 1;
    rows.forEach(r => [...r.cells].forEach(td => {
      const t = td.textContent.trim();
      if (/^-?[\d,]+(\.\d+)?$/.test(t) && t.length < 20) { td.classList.add("num"); td.dataset.v = t.replace(/,/g, ""); }
      else if (/^[A-Z_]{1,14}$/.test(t) && td.children.length === 0) td.innerHTML = `<span class="pill s-${t}">${t.replace(/_/g, " ")}</span>`;
    }));
    const q = $("[data-q]", wrap), meta = $("[data-meta]", wrap), pager = $("[data-pager]", wrap);
    function render() {
      const pages = Math.max(1, Math.ceil(shown.length / per)); page = Math.min(page, pages - 1);
      body.replaceChildren(...shown.slice(page * per, page * per + per));
      if (meta) meta.textContent = `${HCA.fmt(shown.length)} of ${HCA.fmt(rows.length)} rows`;
      if (pager) pager.innerHTML = pages < 2 ? "" : `<button data-p="-1" ${page ? "" : "disabled"} aria-label="Previous">‹</button><span>Page ${page + 1} / ${pages}</span><button data-p="1" ${page < pages - 1 ? "" : "disabled"} aria-label="Next">›</button>`;
    }
    pager && pager.addEventListener("click", e => { const b = e.target.closest("button"); if (b) { page += +b.dataset.p; render(); } });
    q && q.addEventListener("input", () => { const s = q.value.toLowerCase().trim(); shown = rows.filter(r => !s || r.textContent.toLowerCase().includes(s)); page = 0; render(); });
    heads.forEach((th, i) => { th.insertAdjacentHTML("beforeend", '<span class="arr">↕</span>'); th.onclick = () => {
      dir = sortCol === i ? -dir : 1; sortCol = i; heads.forEach(h => h.classList.remove("asc", "desc")); th.classList.add(dir > 0 ? "asc" : "desc");
      th.querySelector(".arr").textContent = dir > 0 ? "↑" : "↓";
      const key = r => { const c = r.cells[i]; return c && c.dataset.v !== undefined ? +c.dataset.v : (c ? c.textContent.trim().toLowerCase() : ""); };
      shown = [...shown].sort((a, b) => { const x = key(a), y = key(b); return (x > y ? 1 : x < y ? -1 : 0) * dir; }); render(); }; });
    const csvBtn = $("[data-csv]", wrap);
    csvBtn && (csvBtn.onclick = () => {
      const cell = s => `"${String(s).replace(/"/g, '""')}"`;
      const lines = [heads.map(h => cell(h.firstChild.textContent.trim())).join(",")].concat(shown.map(r => [...r.cells].map(c => cell(c.textContent.trim())).join(",")));
      const a = document.createElement("a"); a.href = URL.createObjectURL(new Blob(["﻿" + lines.join("\r\n")], { type: "text/csv" }));
      a.download = (csvBtn.dataset.csv || "export") + ".csv"; a.click(); });
    render();
  };

  /* ---------- boot ---------- */
  document.addEventListener("DOMContentLoaded", () => {
    HCA.chartTheme();
    $$("[data-theme-toggle]").forEach(b => b.onclick = () => setTheme(isDark() ? "light" : "dark"));
    $$("[data-menu]").forEach(b => b.onclick = () => document.body.classList.toggle("nav-open"));
    $(".scrim") && ($(".scrim").onclick = () => document.body.classList.remove("nav-open"));
    const clk = $("#clock"); if (clk) { const tick = () => clk.textContent = new Date().toLocaleString("en-GB", { weekday: "short", day: "2-digit", month: "short", hour: "2-digit", minute: "2-digit" }); tick(); setInterval(tick, 20000); }
    $$("[data-flash]").forEach(f => HCA.toast(f.dataset.flash, f.dataset.kind || "err"));
    $$("[data-smart-table]").forEach(HCA.table);
    const io = "IntersectionObserver" in window ? new IntersectionObserver(es => es.forEach(e => { if (e.isIntersecting) { e.target.classList.add("in");
      e.target.querySelectorAll("[data-count]").forEach(HCA.countUp); io.unobserve(e.target); } }), { threshold: .12 }) : null;
    $$(".reveal").forEach((el, i) => { el.style.transitionDelay = Math.min(i % 6, 5) * 60 + "ms"; io ? io.observe(el) : el.classList.add("in"); });
    if (!io) $$("[data-count]").forEach(HCA.countUp);
    const showAll = () => $$(".reveal:not(.in)").forEach(el => { el.classList.add("in"); el.querySelectorAll("[data-count]").forEach(HCA.countUp); });
    setTimeout(showAll, 3500); window.addEventListener("beforeprint", showAll);
    HCA.wireTools();
  });
})();
