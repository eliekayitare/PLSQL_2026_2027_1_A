/* Number formatting, charts, rings and tables shared by all pages */
const PALETTE = ["#1f7a3a", "#2f80ed", "#f2a93b", "#8b6cf0", "#e0607e", "#20a39e", "#9c6b3c", "#7a8a2e"];

if (window.Chart) {
  Chart.defaults.font.family = getComputedStyle(document.documentElement).fontFamily;
  Chart.defaults.font.size = 12;
  Chart.defaults.color = "#5f6f66";
  Chart.defaults.plugins.legend.labels.usePointStyle = true;
  Chart.defaults.plugins.legend.labels.boxWidth = 8;
  Chart.defaults.maintainAspectRatio = false;
}

const Fmt = {
  num(v, d = 0) {
    if (v === null || v === undefined || v === "" || isNaN(v)) return "-";
    return Number(v).toLocaleString("en-US", { maximumFractionDigits: d, minimumFractionDigits: 0 });
  },
  // kilograms to a short tonnes string: 842,000 t, 1.2 M t
  tonnes(kg) {
    if (kg === null || kg === undefined) return "-";
    const t = kg / 1000;
    if (t >= 1e6) return Fmt.num(t / 1e6, 2) + " M t";
    if (t >= 1e4) return Fmt.num(t, 0) + " t";
    return Fmt.num(t, 1) + " t";
  },
  short(n) {
    if (n === null || n === undefined) return "-";
    const a = Math.abs(n);
    if (a >= 1e6) return Fmt.num(n / 1e6, 2) + " M";
    if (a >= 1e4) return Fmt.num(n / 1e3, 0) + " k";
    return Fmt.num(n, a < 10 ? 1 : 0);
  },
  pct(v, d = 1) { return v === null || v === undefined ? "-" : Fmt.num(v, d) + "%"; },
  change(cur, prev) {
    if (!cur || !prev) return null;
    return 100 * (cur - prev) / prev;
  },
  date(v) {
    if (!v) return "-";
    const d = new Date(v);
    return isNaN(d) ? String(v) : d.toLocaleString("en-GB", { day: "2-digit", month: "short", year: "numeric", hour: "2-digit", minute: "2-digit" });
  },
  // readable column titles: est_production_kg -> Est production (kg)
  label(col) {
    const special = { est_production_kg: "Est. production (t)", est_production_kg_from: "From (t)", est_production_kg_to: "To (t)",
      est_change_pct: "Change %", share_pct: "Share %", area_weighted_yield_kg_ha: "Yield (kg/ha)", median_yield_kg_ha: "Median yield (kg/ha)",
      mean_yield_kg_ha: "Mean yield (kg/ha)", records_with_yield: "Plots", production_records: "Records", yield_rank: "Rank",
      district_name: "District", province_name: "Province", crop_name: "Crop", season_code: "Season", level_name: "Level",
      pct_with_fertilizer: "With fertilizer %", pct_irrigated: "Irrigated %", inorganic_fertilizer: "Fertilizer", irrigated: "Irrigated",
      p25_yield_kg_ha: "25th pct (kg/ha)", p75_yield_kg_ha: "75th pct (kg/ha)", est_area_ha: "Est. area (ha)",
      total_harvest_kg: "Harvest (kg)", yield_kg_ha: "Yield (kg/ha)", cultivated_area_ha: "Area (ha)", plot_area_ha: "Plot area (ha)",
      inorganic_fertilizer_used: "Fertilizer", is_yield_outlier: "Outlier", farmer_code: "Farmer", plot_code: "Plot",
      predicted_yield_kg_ha: "Estimate (kg/ha)", predicted_production_kg: "Production (kg)", low_kg_ha: "Low (kg/ha)",
      high_kg_ha: "High (kg/ha)", estimate_kg_ha: "Estimate (kg/ha)", prediction_date: "Date", area_ha: "Area (ha)",
      season_letter: "Season", model_version: "Model", case: "Case" };
    if (special[col]) return special[col];
    const s = col.replace(/_/g, " ");
    return s.charAt(0).toUpperCase() + s.slice(1);
  },
};

/* charts are kept per canvas so they can be destroyed when a page is redrawn */
const ChartRegistry = new Map();
function drawChart(canvas, config) {
  if (!window.Chart) { canvas.parentElement.innerHTML = '<div class="empty">Charts could not load.</div>'; return null; }
  const old = ChartRegistry.get(canvas.id);
  if (old) old.destroy();
  const ch = new Chart(canvas, config);
  if (canvas.id) ChartRegistry.set(canvas.id, ch);
  return ch;
}

function unitTick(unit) {
  return (v) => unit === "%" ? v + "%" : Fmt.short(v);
}

/* a chart from a simple spec {type, labels, datasets:[{label,data}], unit} (ChartBot and pages) */
function chartFromSpec(canvas, spec, opts = {}) {
  const isLine = spec.type === "line";
  const datasets = spec.datasets.map((d, i) => {
    const color = d.color || (spec.datasets.length === 1 && !isLine && !opts.multiColor ? PALETTE[0] : PALETTE[i % PALETTE.length]);
    return {
      label: d.label, data: d.data,
      backgroundColor: isLine ? color : (opts.multiColor ? spec.labels.map((_, j) => PALETTE[j % PALETTE.length]) : color),
      borderColor: color, borderWidth: isLine ? 2.5 : 0, borderRadius: isLine ? 0 : 6,
      pointRadius: isLine ? 4 : 0, pointBackgroundColor: color, cubicInterpolationMode: "monotone", maxBarThickness: 46, spanGaps: true,
    };
  });
  return drawChart(canvas, {
    type: isLine ? "line" : "bar",
    data: { labels: spec.labels, datasets },
    options: {
      indexAxis: opts.horizontal ? "y" : "x",
      plugins: {
        legend: { display: spec.datasets.length > 1, position: "top" },
        tooltip: { callbacks: { label: (c) => `${c.dataset.label}: ${Fmt.num(c.parsed[opts.horizontal ? "x" : "y"], 1)} ${spec.unit || ""}` } },
      },
      scales: {
        x: { grid: { display: opts.horizontal }, ticks: opts.horizontal ? { callback: unitTick(spec.unit) } : { autoSkip: false, maxRotation: spec.labels.length > 5 ? 50 : 0 } },
        y: { beginAtZero: true, grid: { color: "#eef2ed" }, ticks: opts.horizontal ? {} : { callback: unitTick(spec.unit) },
             title: { display: !!spec.unit && !opts.horizontal, text: spec.unit === "t" ? "Tonnes" : spec.unit } },
      },
    },
  });
}

/* progress ring (SVG) for the indicator cards */
function ringSVG(pct, color = "#1f7a3a") {
  const r = 40, c = 2 * Math.PI * r, v = Math.max(0, Math.min(100, Number(pct) || 0));
  return `<svg viewBox="0 0 100 100" role="img" aria-label="${Fmt.pct(pct, 0)}">
    <circle cx="50" cy="50" r="${r}" fill="none" stroke="#e6f0e4" stroke-width="10"/>
    <circle cx="50" cy="50" r="${r}" fill="none" stroke="${color}" stroke-width="10" stroke-linecap="round"
      stroke-dasharray="${(c * v / 100).toFixed(1)} ${c.toFixed(1)}" transform="rotate(-90 50 50)"/>
    <text x="50" y="56" text-anchor="middle" font-size="20" font-weight="700" fill="#1d2a22">${Fmt.num(pct, 0)}%</text></svg>`;
}

/* tables */
const KG_TO_T = new Set(["est_production_kg", "est_production_kg_from", "est_production_kg_to"]);
function cellValue(col, v) {
  if (v === null || v === undefined) return "";
  if (KG_TO_T.has(col)) return Fmt.num(v / 1000, 0);
  if (/_at$|_date$|^last_detected$/.test(col)) return Fmt.date(v);
  if (typeof v === "number") {
    if (/kg_ha$|_kg$/.test(col)) return Fmt.num(v, 0);
    if (/_pct$|_ha$/.test(col) && !/yield/.test(col)) return v.toLocaleString("en-US", { minimumFractionDigits: 1, maximumFractionDigits: col.endsWith("_ha") ? 3 : 1 });
    if (/yield|_kg$/.test(col)) return Fmt.num(v, 0);
    return Fmt.num(v, Number.isInteger(v) ? 0 : 1);
  }
  return v;
}
function tableHTML(columns, rows) {
  if (!rows.length) return '<div class="empty"><i class="bx bx-table"></i>No rows for these choices.</div>';
  const head = columns.map(c => `<th>${esc(Fmt.label(c))}</th>`).join("");
  const body = rows.map(r => "<tr>" + columns.map((c, i) => {
    const v = Array.isArray(r) ? r[i] : r[c];
    return `<td class="${typeof v === "number" ? "num" : ""}">${esc(cellValue(c, v))}</td>`;
  }).join("") + "</tr>").join("");
  return `<div class="table-wrap"><table class="data"><thead><tr>${head}</tr></thead><tbody>${body}</tbody></table></div>`;
}
function downloadCSV(filename, columns, rows) {
  const q = (v) => {
    const s = v === null || v === undefined ? "" : String(v);
    return /[",\n]/.test(s) ? '"' + s.replace(/"/g, '""') + '"' : s;
  };
  const lines = [columns.map(q).join(",")].concat(rows.map(r => columns.map((c, i) => q(Array.isArray(r) ? r[i] : r[c])).join(",")));
  const blob = new Blob(["﻿" + lines.join("\r\n")], { type: "text/csv;charset=utf-8" });
  const a = document.createElement("a");
  a.href = URL.createObjectURL(blob);
  a.download = filename;
  a.click();
  setTimeout(() => URL.revokeObjectURL(a.href), 2000);
}

function loadingHTML(text = "Loading") { return `<div class="loading"><span class="spin"></span>${esc(text)}</div>`; }
function errorHTML(e) {
  return `<div class="notice err"><i class="bx bx-alert-circle"></i><span>${esc(e && e.message ? e.message : e)}</span></div>`;
}
