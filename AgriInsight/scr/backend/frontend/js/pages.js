/* One function per page. Each gets the page element and the shared State.

   MENU is the only place where pages are listed for the sidebar. To add a page:
   1. add an entry to Pages below,  2. add one line to MENU.  index.html never changes. */
const MENU = [
  // page key     icon               label                 minimum role
  ["dashboard",  "bx-home",          "Dashboard"],
  ["crops",      "bx-leaf",          "Crop Analytics"],
  ["districts",  "bx-location",      "District Overview"],
  ["explorer",   "bx-search",        "Data Explorer"],
  ["reports",    "bx-file",          "Reports"],
  ["predict",    "bx-trending-up",   "Yield Prediction"],
  ["insights",   "bx-light-bulb",    "Insights"],
  ["manage",     "bx-database",      "Data Management",    "DATA_OFFICER"],
  ["settings",   "bx-cog",           "Settings"],
];
const State = { seasons: [], crops: [], districts: [], season: null, session: null };

const cropOptions = (sel, withAll = "All crops") =>
  (withAll ? `<option value="">${esc(withAll)}</option>` : "") +
  State.crops.map(c => `<option value="${c.crop_id}" ${String(sel) === String(c.crop_id) ? "selected" : ""}>${esc(c.crop_name)}</option>`).join("");
const districtOptions = (sel, withAll = "All districts") =>
  (withAll ? `<option value="">${esc(withAll)}</option>` : "") +
  State.districts.map(d => `<option value="${d.district_id}" ${String(sel) === String(d.district_id) ? "selected" : ""}>${esc(d.district_name)}</option>`).join("");
const seasonOptions = (sel, withAll) =>
  (withAll ? `<option value="">${esc(withAll)}</option>` : "") +
  State.seasons.map(s => `<option value="${s.season_code}" ${sel === s.season_code ? "selected" : ""}>${esc(s.season_code)}</option>`).join("");
const cropName = (id) => (State.crops.find(c => String(c.crop_id) === String(id)) || {}).crop_name || "All crops";
const defaultCrop = () => (State.crops.find(c => c.crop_name === "Maize") || State.crops[0] || {}).crop_id;

/* run a loader and put an error box in the target if it fails */
async function guard(target, fn) {
  try { await fn(); } catch (e) {
    if (e.status === 401) return;
    target.innerHTML = errorHTML(e.status === 403 ? "Your role cannot see this. Ask an administrator for more access." : e);
  }
}

function changeHTML(cur, prev, prevCode) {
  const c = Fmt.change(cur, prev);
  if (c === null) return `<span class="chg flat">${prevCode ? "No " + esc(prevCode) + " data" : "First season"}</span>`;
  const cls = c > 0.05 ? "up" : c < -0.05 ? "down" : "flat";
  const icon = c > 0.05 ? "bx-arrow-up" : c < -0.05 ? "bx-arrow-down" : "bx-minus";
  return `<span class="chg ${cls}" title="Compared with ${esc(prevCode)}"><i class="bx ${icon}"></i>${Fmt.num(Math.abs(c), 1)}% vs ${esc(prevCode)}</span>`;
}

const Pages = {
  /* ================================================================ DASHBOARD */
  dashboard: {
    title: "AgriInsight Rwanda", sub: "Data-driven decisions for a food secure nation", season: true, hero: "full",
    async render(el) {
      el.innerHTML = `
        <div class="kpis" id="kpis">${loadingHTML("Loading headline numbers")}</div>
        <div class="grid-2">
          <div class="card">
            <div class="card-head"><h3><i class="bx bx-bar-chart"></i>Crop Production Trend</h3><span class="grow"></span>
              <select class="select" id="trendTop"><option value="3">Top 3 crops</option><option value="5">Top 5 crops</option></select></div>
            <div class="card-sub">Estimated production per season, all districts</div>
            <div class="chart-box"><canvas id="trendChart"></canvas></div>
          </div>
          <div class="card">
            <div class="card-head"><h3><i class="bx bx-location"></i>Production by District</h3><span class="grow"></span>
              <select class="select" id="mapCrop">${cropOptions("")}</select></div>
            <div class="map-wrap">
              <div><div class="map" id="map">${loadingHTML()}</div>
                <div class="legend-bar">Low <i></i> High</div></div>
              <ol class="rank" id="mapRank"></ol>
            </div>
            <div class="map-note">Click a district to open its overview. Boundaries: geoBoundaries (CC BY 4.0).</div>
          </div>
        </div>
        <div class="grid-2">
          <div class="card">
            <div class="card-head"><h3><i class="bx bx-leaf"></i>Key Agricultural Indicators</h3></div>
            <div class="card-sub">Share of plots (seeds: share of crops), weighted to all farming households</div>
            <div class="rings" id="rings">${loadingHTML()}</div>
          </div>
          <div class="card">
            <div class="card-head"><h3><i class="bx bx-trophy"></i>Top Crops</h3></div>
            <div class="card-sub">Share of estimated production by weight</div>
            <div class="chart-box short"><canvas id="topCropsChart"></canvas></div>
          </div>
        </div>`;
      const season = State.season;

      guard($("#kpis"), async () => {
        const k = await api("/dashboard/kpis", { query: { season } });
        const cards = [
          { ico: "bx-leaf", lbl: "Total Production", val: Fmt.tonnes(k.est_production_kg), chg: changeHTML(k.est_production_kg, k.prev_est_production_kg, k.prev_season_code) },
          { ico: "bx-barn", lbl: "Cultivated Area", val: Fmt.num(k.est_area_ha) + " ha", chg: changeHTML(k.est_area_ha, k.prev_est_area_ha, k.prev_season_code) },
          { ico: "bx-group", lbl: "Farming Households", val: Fmt.num(k.est_households), chg: changeHTML(k.est_households, k.prev_est_households, k.prev_season_code) },
          { ico: "bx-location-pin", lbl: "Districts Covered", val: Fmt.num(k.districts_covered),
            chg: `<span class="chg flat">${Fmt.pct(100 * (k.districts_covered || 0) / (k.districts_total || 30), 0)} of ${k.districts_total || 30}</span>` },
        ];
        $("#kpis").innerHTML = cards.map(c => `<div class="kpi"><span class="ico"><i class="bx ${c.ico}"></i></span>
          <div style="min-width:0"><div class="lbl">${c.lbl}</div><div class="val">${c.val}</div>${c.chg}</div></div>`).join("");
      });

      const drawTrend = () => guard($("#trendChart").parentElement, async () => {
        const rows = await api("/dashboard/crop-trend", { query: { top_n: $("#trendTop").value } });
        const labels = [...new Set(rows.map(r => r.season_code))];
        const crops = [...new Set(rows.map(r => r.crop_name))];
        chartFromSpec($("#trendChart"), { type: "line", unit: "t", labels,
          datasets: crops.map(c => ({ label: c, data: labels.map(s => { const r = rows.find(x => x.crop_name === c && x.season_code === s); return r ? r.est_production_kg / 1000 : null; }) })) });
      });
      $("#trendTop").addEventListener("change", drawTrend);
      drawTrend();

      const drawMap = () => guard($("#map"), async () => {
        const rows = await api("/dashboard/district-map", { query: { season, crop_id: $("#mapCrop").value } });
        DistrictMap.render($("#map"), rows.map(r => ({ ...r, value: r.est_production_kg })), {
          valueLabel: (r) => r.value ? `${Fmt.tonnes(r.value)} (${Fmt.pct(r.share_pct)})` : "No data",
          onPick: (r) => { location.hash = "#districts?d=" + r.district_id + "&c=" + ($("#mapCrop").value || ""); },
        });
        const top = rows.filter(r => r.est_production_kg).slice(0, 5);
        $("#mapRank").innerHTML = top.length ? top.map((r, i) => `<li><span class="n">${i + 1}</span><span>${esc(r.district_name)}</span>
          <span class="v">${Fmt.pct(r.share_pct)}</span></li>`).join("") : '<li class="empty">No data</li>';
      });
      $("#mapCrop").addEventListener("change", drawMap);
      drawMap();

      guard($("#rings"), async () => {
        const rows = await api("/dashboard/indicators", { query: { season } });
        const colors = ["#1f7a3a", "#2e9348", "#4caf50", "#2f80ed", "#20a39e"];
        $("#rings").innerHTML = rows.map((r, i) => `<div class="ring">${ringSVG(r.pct, colors[i % colors.length])}
          <div class="lbl">${esc(r.indicator_name)}</div><div class="base">${Fmt.num(r.base_records)} records</div></div>`).join("")
          || '<div class="empty">No data</div>';
      });

      guard($("#topCropsChart").parentElement, async () => {
        const rows = await api("/dashboard/top-crops", { query: { season, top_n: 20 } });
        const top = rows.slice(0, 3);
        const other = rows.slice(3).reduce((a, r) => a + (r.share_pct || 0), 0);
        const labels = top.map(r => r.crop_name).concat(other > 0 ? ["Others"] : []);
        const data = top.map(r => r.share_pct).concat(other > 0 ? [Math.round(other * 10) / 10] : []);
        chartFromSpec($("#topCropsChart"), { type: "bar", unit: "%", labels, datasets: [{ label: "Share of production", data }] }, { multiColor: true });
      });
    },
  },

  /* ================================================================ CROP ANALYTICS */
  crops: {
    title: "Crop Analytics", sub: "Yields, practices and change over time for one crop", season: true,
    async render(el, params) {
      const crop = params.get("c") || defaultCrop();
      el.innerHTML = `
        <div class="card"><div class="filters">
          <div class="field"><label for="cCrop">Crop</label><select class="select" id="cCrop">${cropOptions(crop, null)}</select></div>
          <span class="hint">Season: ${esc(State.season)} (change it at the top right)</span></div></div>
        <div class="card"><div class="card-head"><h3><i class="bx bx-target"></i>Yield summary</h3></div>
          <div class="stat-row" id="cStats">${loadingHTML()}</div></div>
        <div class="grid-2">
          <div class="card"><div class="card-head"><h3><i class="bx bx-trophy"></i>Top districts by yield</h3></div>
            <div class="card-sub">Area-weighted yield; districts with fewer than 5 plots are left out</div>
            <div class="chart-box tall"><canvas id="cTop"></canvas></div></div>
          <div class="card"><div class="card-head"><h3><i class="bx bx-water"></i>Fertilizer and irrigation</h3></div>
            <div class="card-sub">Median yield for each combination (association, not cause)</div>
            <div class="chart-box tall"><canvas id="cPractice"></canvas></div></div>
        </div>
        <div class="grid-2">
          <div class="card"><div class="card-head"><h3><i class="bx bx-chart-line"></i>Production by season</h3></div>
            <div class="chart-box"><canvas id="cTrend"></canvas></div></div>
          <div class="card"><div class="card-head"><h3><i class="bx bx-git-compare"></i>Change between seasons</h3></div>
            <div class="filters" style="margin-bottom:14px">
              <div class="field"><label for="cFrom">From</label><select class="select" id="cFrom">${seasonOptions(State.seasons[0] && State.seasons[0].season_code)}</select></div>
              <div class="field"><label for="cTo">To</label><select class="select" id="cTo">${seasonOptions(State.seasons[1] && State.seasons[1].season_code)}</select></div></div>
            <div id="cChange">${loadingHTML()}</div></div>
        </div>`;
      $("#cCrop").addEventListener("change", () => { location.hash = "#crops?c=" + $("#cCrop").value; });
      const season = State.season;
      const name = cropName(crop);

      guard($("#cStats"), async () => {
        const r = (await api("/reports/average-yield", { query: { crop_id: crop, season } }))[0];
        if (!r) { $("#cStats").innerHTML = '<div class="empty">No yield data for this crop and season.</div>'; return; }
        $("#cStats").innerHTML = [["Median yield", Fmt.num(r.median_yield_kg_ha) + " kg/ha"], ["Mean yield", Fmt.num(r.mean_yield_kg_ha) + " kg/ha"],
          ["Area-weighted", Fmt.num(r.area_weighted_yield_kg_ha) + " kg/ha"], ["Middle half", `${Fmt.num(r.p25_yield_kg_ha)} to ${Fmt.num(r.p75_yield_kg_ha)}`],
          ["Plots with yield", Fmt.num(r.records_with_yield)]].map(([a, b]) => `<div class="stat"><small>${a}</small><b>${b}</b></div>`).join("");
      });
      guard($("#cTop").parentElement, async () => {
        const rows = await api("/reports/top-districts", { query: { crop_id: crop, season, top_n: 10 } });
        if (!rows.length) { $("#cTop").parentElement.innerHTML = '<div class="empty"><i class="bx bx-bar-chart"></i>Not enough plots to rank districts.</div>'; return; }
        chartFromSpec($("#cTop"), { type: "bar", unit: "kg/ha", labels: rows.map(r => r.district_name),
          datasets: [{ label: name + " yield", data: rows.map(r => r.area_weighted_yield_kg_ha) }] }, { horizontal: true });
      });
      guard($("#cPractice").parentElement, async () => {
        const rows = await api("/reports/practice-effect", { query: { crop_id: crop, season } });
        const yn = { Y: "with", N: "no", "?": "unknown" };
        chartFromSpec($("#cPractice"), { type: "bar", unit: "kg/ha",
          labels: rows.map(r => [`Fertilizer: ${yn[r.inorganic_fertilizer]}`, `Irrigation: ${yn[r.irrigated]}`]),
          datasets: [{ label: "Median yield", data: rows.map(r => r.median_yield_kg_ha) }] }, { multiColor: true });
      });
      guard($("#cTrend").parentElement, async () => {
        const rows = await api("/reports/trend", { query: { crop_id: crop } });
        chartFromSpec($("#cTrend"), { type: "line", unit: "t", labels: rows.map(r => r.season_code),
          datasets: [{ label: name, data: rows.map(r => (r.est_production_kg || 0) / 1000) }] });
      });
      const drawChange = () => guard($("#cChange"), async () => {
        const rows = await api("/reports/production-change", { query: { season_from: $("#cFrom").value, season_to: $("#cTo").value, crop_id: crop } });
        const r = rows[0];
        if (!r) { $("#cChange").innerHTML = '<div class="empty">No data.</div>'; return; }
        const cls = (r.est_change_pct || 0) >= 0 ? "up" : "down";
        $("#cChange").innerHTML = `<div class="stat-row">
          <div class="stat"><small>${esc($("#cFrom").value)}</small><b>${Fmt.tonnes(r.est_production_kg_from)}</b></div>
          <div class="stat"><small>${esc($("#cTo").value)}</small><b>${Fmt.tonnes(r.est_production_kg_to)}</b></div>
          <div class="stat"><small>Change</small><b class="${cls}">${r.est_change_pct === null ? "-" : (r.est_change_pct > 0 ? "+" : "") + Fmt.num(r.est_change_pct, 1) + "%"}</b></div></div>
          <p class="hint" style="margin:12px 0 0">Seasons differ in length and in which crops are planted, so compare like with like.</p>`;
      });
      $("#cFrom").addEventListener("change", drawChange);
      $("#cTo").addEventListener("change", drawChange);
      drawChange();
    },
  },

  /* ================================================================ DISTRICT OVERVIEW */
  districts: {
    title: "District Overview", sub: "How each district compares with its province and the country", season: true,
    async render(el, params) {
      const crop = params.get("c") || defaultCrop();
      const dist = params.get("d") || (State.districts.find(d => d.district_name === "Musanze") || State.districts[0] || {}).district_id;
      el.innerHTML = `
        <div class="card"><div class="filters">
          <div class="field"><label for="dCrop">Crop</label><select class="select" id="dCrop">${cropOptions(crop, null)}</select></div>
          <div class="field"><label for="dDist">District</label><select class="select" id="dDist">${districtOptions(dist, null)}</select></div>
        </div></div>
        <div class="grid-2">
          <div class="card"><div class="card-head"><h3><i class="bx bx-map"></i>Production map</h3></div>
            <div class="map" id="dMap">${loadingHTML()}</div><div class="legend-bar">Low <i></i> High</div>
            <div class="map-note">Click a district to select it.</div></div>
          <div class="card"><div class="card-head"><h3><i class="bx bx-location-pin"></i><span id="dName"></span></h3></div>
            <div class="stat-row" id="dStats">${loadingHTML()}</div>
            <div class="chart-box short" style="margin-top:14px"><canvas id="dCtx"></canvas></div></div>
        </div>
        <div class="card"><div class="card-head"><h3><i class="bx bx-table"></i>All districts</h3><span class="grow"></span>
            <button class="btn btn-sm" id="dCsv"><i class="bx bx-arrow-to-bottom"></i>Download CSV</button></div>
          <div id="dTable">${loadingHTML()}</div></div>`;
      const go = () => { location.hash = `#districts?d=${$("#dDist").value}&c=${$("#dCrop").value}`; };
      $("#dCrop").addEventListener("change", go);
      $("#dDist").addEventListener("change", go);
      const d = State.districts.find(x => String(x.district_id) === String(dist)) || {};
      $("#dName").textContent = `${d.district_name || ""}, ${d.province_name || ""}`;
      let tableRows = [];
      const cols = ["district_name", "province_name", "est_production_kg", "share_pct", "area_weighted_yield_kg_ha", "production_records"];

      guard($("#dMap"), async () => {
        tableRows = await api("/dashboard/district-map", { query: { season: State.season, crop_id: crop } });
        DistrictMap.render($("#dMap"), tableRows.map(r => ({ ...r, value: r.est_production_kg })), {
          selected: dist, valueLabel: (r) => r.value ? `${Fmt.tonnes(r.value)}, ${Fmt.num(r.area_weighted_yield_kg_ha)} kg/ha` : "No data",
          onPick: (r) => { location.hash = `#districts?d=${r.district_id}&c=${crop}`; } });
        $("#dTable").innerHTML = tableHTML(cols, tableRows);
        const me = tableRows.find(r => String(r.district_id) === String(dist));
        const rank = tableRows.filter(r => r.est_production_kg).findIndex(r => String(r.district_id) === String(dist)) + 1;
        $("#dStats").innerHTML = me ? [["Production", Fmt.tonnes(me.est_production_kg)], ["Share of Rwanda", Fmt.pct(me.share_pct)],
          ["Rank", rank ? `${rank} of 30` : "-"], ["Yield", Fmt.num(me.area_weighted_yield_kg_ha) + " kg/ha"]]
          .map(([a, b]) => `<div class="stat"><small>${a}</small><b>${b}</b></div>`).join("") : '<div class="empty">No data</div>';
      });
      $("#dCsv").addEventListener("click", () => downloadCSV(`districts_${State.season}_${cropName(crop)}.csv`, cols, tableRows));

      guard($("#dCtx").parentElement, async () => {
        const rows = await api("/reports/yield-context", { query: { crop_id: crop, district_id: dist } });
        const names = { DISTRICT: d.district_name, PROVINCE: d.province_name, NATIONAL: "Rwanda" };
        chartFromSpec($("#dCtx"), { type: "bar", unit: "kg/ha", labels: rows.map(r => names[r.level_name] || r.level_name),
          datasets: [{ label: cropName(crop) + " median yield", data: rows.map(r => r.median_yield_kg_ha) }] }, { multiColor: true });
      });
    },
  },

  /* ================================================================ DATA EXPLORER */
  explorer: {
    title: "Data Explorer", sub: "Search individual production records", season: false,
    async render(el) {
      el.innerHTML = `
        <div class="card"><form class="filters" id="xForm">
          <div class="field"><label for="xDist">District</label><select class="select" id="xDist">${districtOptions("")}</select></div>
          <div class="field"><label for="xCrop">Crop</label><select class="select" id="xCrop">${cropOptions("")}</select></div>
          <div class="field"><label for="xSeason">Season</label><select class="select" id="xSeason">${seasonOptions("", "All seasons")}</select></div>
          <div class="field"><label for="xLimit">Rows</label><select class="select" id="xLimit"><option>100</option><option>250</option><option>500</option><option>1000</option></select></div>
          <button class="btn btn-primary" type="submit"><i class="bx bx-search"></i>Search</button>
          <button class="btn" type="button" id="xCsv"><i class="bx bx-arrow-to-bottom"></i>Download CSV</button>
        </form></div>
        <div class="card"><div class="card-head"><h3><i class="bx bx-table"></i>Records</h3><span class="grow"></span><span class="hint" id="xCount"></span></div>
          <div id="xTable"><div class="empty"><i class="bx bx-search"></i>Choose filters and press Search.</div></div></div>`;
      let rows = [];
      const cols = ["season_code", "district_name", "farmer_code", "plot_code", "crop_name", "cultivated_area_ha", "total_harvest_kg",
        "yield_kg_ha", "harvest_status", "inorganic_fertilizer_used", "irrigated", "is_yield_outlier"];
      const run = () => guard($("#xTable"), async () => {
        $("#xTable").innerHTML = loadingHTML("Searching");
        rows = await api("/production", { query: { district_id: $("#xDist").value, crop_id: $("#xCrop").value, season: $("#xSeason").value, limit: $("#xLimit").value } });
        $("#xCount").textContent = `${Fmt.num(rows.length)} rows`;
        $("#xTable").innerHTML = tableHTML(cols.filter(c => !rows.length || c in rows[0]), rows);
      });
      $("#xForm").addEventListener("submit", (e) => { e.preventDefault(); run(); });
      $("#xCsv").addEventListener("click", () => rows.length ? downloadCSV("production_records.csv", Object.keys(rows[0]), rows) : toast("Search first, then download."));
    },
  },

  /* ================================================================ REPORTS */
  reports: {
    title: "Reports", sub: "The project's eight questions, ready to run and download", season: false,
    defs: [
      { id: "q1", icon: "bx-trophy", name: "Q1 Districts ranked by yield", path: "/reports/top-districts", params: ["crop", "season!", "top"] },
      { id: "q2", icon: "bx-git-compare", name: "Q2 Production change between seasons", path: "/reports/production-change", params: ["season_from", "season_to", "crop?"] },
      { id: "q3", icon: "bx-target", name: "Q3 Average yield of a crop", path: "/reports/average-yield", params: ["crop", "season?"] },
      { id: "q4", icon: "bx-area", name: "Q4 Area and harvest by district", path: "/reports/area-vs-harvest", params: ["crop?", "season?"] },
      { id: "q5", icon: "bx-water", name: "Q5 Yield with fertilizer and irrigation", path: "/reports/practice-effect", params: ["crop", "season?"] },
      { id: "q6", icon: "bx-chart-line", name: "Q6 Production by season", path: "/reports/trend", params: ["crop?"] },
      { id: "q7", icon: "bx-location", name: "Q7 District yield in context", path: "/reports/yield-context", params: ["crop", "district"] },
      { id: "q8", icon: "bx-shield-alt", name: "Q8 Who changed a record (audit)", path: "/audit", params: ["table", "record"], minRole: "DATA_OFFICER" },
    ],
    async render(el, params) {
      const defs = this.defs.filter(d => !d.minRole || Auth.can(d.minRole));
      const pick = defs.find(d => d.id === params.get("r")) || defs[0];
      const s0 = State.seasons.length ? State.seasons[0].season_code : "";
      const s1 = State.seasons.length > 1 ? State.seasons[1].season_code : s0;
      const field = {
        "crop": `<div class="field"><label>Crop</label><select class="select" name="crop_id">${cropOptions(defaultCrop(), null)}</select></div>`,
        "crop?": `<div class="field"><label>Crop</label><select class="select" name="crop_id">${cropOptions("")}</select></div>`,
        "season!": `<div class="field"><label>Season</label><select class="select" name="season">${seasonOptions(s0)}</select></div>`,
        "season?": `<div class="field"><label>Season</label><select class="select" name="season">${seasonOptions("", "All seasons")}</select></div>`,
        "season_from": `<div class="field"><label>From season</label><select class="select" name="season_from">${seasonOptions(s0)}</select></div>`,
        "season_to": `<div class="field"><label>To season</label><select class="select" name="season_to">${seasonOptions(s1)}</select></div>`,
        "top": `<div class="field"><label>How many</label><select class="select" name="top_n"><option>5</option><option selected>10</option><option>30</option></select></div>`,
        "district": `<div class="field"><label>District</label><select class="select" name="district_id">${districtOptions(State.districts[0] && State.districts[0].district_id, null)}</select></div>`,
        "table": `<div class="field"><label>Table</label><select class="select" name="table_name">${["FARMER", "FARM", "PLOT", "PLOT_SEASON", "PRODUCTION_RECORD", "AGRICULTURAL_PRACTICE", "APP_USER"].map(t => `<option>${t}</option>`).join("")}</select></div>`,
        "record": `<div class="field"><label>Record ID</label><input class="input" name="record_id" type="number" min="1" required value="1"></div>`,
      };
      el.innerHTML = `
        <div class="grid-2" style="grid-template-columns:minmax(0,320px) minmax(0,1fr)">
          <div class="card"><div class="card-head"><h3><i class="bx bx-file"></i>Choose a report</h3></div>
            <div class="nav" style="padding:0">${defs.map(d => `<a href="#reports?r=${d.id}" style="color:var(--text)" class="${d.id === pick.id ? "active" : ""}"><i class="bx ${d.icon}" style="color:var(--green-600)"></i>${esc(d.name)}</a>`).join("")}</div></div>
          <div class="page">
            <div class="card"><div class="card-head"><h3><i class="bx ${pick.icon}"></i>${esc(pick.name)}</h3></div>
              <form class="filters" id="rForm">${pick.params.map(p => field[p]).join("")}
                <button class="btn btn-primary" type="submit"><i class="bx bx-play"></i>Run report</button>
                <button class="btn" type="button" id="rCsv"><i class="bx bx-arrow-to-bottom"></i>Download CSV</button></form></div>
            <div class="card"><div id="rOut"><div class="empty"><i class="bx bx-file"></i>Set the options and press Run report.</div></div></div>
          </div></div>`;
      $$(".nav a", el).forEach(a => { if (a.classList.contains("active")) { a.style.background = "var(--green-50)"; a.style.boxShadow = "inset 3px 0 0 var(--green-600)"; } });
      let rows = [];
      $("#rForm").addEventListener("submit", (e) => {
        e.preventDefault();
        const q = Object.fromEntries(new FormData($("#rForm")).entries());
        guard($("#rOut"), async () => {
          $("#rOut").innerHTML = loadingHTML("Running");
          rows = pick.id === "q8" ? await api(`/audit/${encodeURIComponent(q.table_name)}/${encodeURIComponent(q.record_id)}`)
                                  : await api(pick.path, { query: q });
          $("#rOut").innerHTML = rows.length ? `<p class="hint" style="margin-top:0">${Fmt.num(rows.length)} rows</p>` + tableHTML(Object.keys(rows[0]), rows)
            : '<div class="empty"><i class="bx bx-table"></i>No rows for these choices.</div>';
        });
      });
      $("#rCsv").addEventListener("click", () => rows.length ? downloadCSV(`${pick.id}_report.csv`, Object.keys(rows[0]), rows) : toast("Run the report first."));
    },
  },

  /* ================================================================ INSIGHTS */
  insights: {
    title: "Insights", sub: "Plain-language findings from the data for the selected season", season: true,
    async render(el, params) {
      const crop = params.get("c") || defaultCrop();
      el.innerHTML = `
        <div class="card"><div class="filters">
          <div class="field"><label for="iCrop">Crop</label><select class="select" id="iCrop">${cropOptions(crop, null)}</select></div>
          <span class="hint">Findings describe associations in survey data. They do not prove cause and effect.</span></div></div>
        <div class="grid-2">
          <div class="card"><div class="card-head"><h3><i class="bx bx-light-bulb"></i>Findings for ${esc(cropName(crop))}, ${esc(State.season)}</h3></div>
            <div id="iList">${loadingHTML("Working out findings")}</div></div>
          <div class="card"><div class="card-head"><h3><i class="bx bx-sparkle"></i>National picture</h3></div>
            <div id="iNational">${loadingHTML()}</div></div>
        </div>`;
      $("#iCrop").addEventListener("change", () => { location.hash = "#insights?c=" + $("#iCrop").value; });
      const name = cropName(crop), season = State.season;
      const item = (icon, title, text) => `<div class="insight"><span class="ico"><i class="bx ${icon}"></i></span><div><b>${title}</b><p>${text}</p></div></div>`;

      guard($("#iList"), async () => {
        const [top, practice, avg, map] = await Promise.all([
          api("/reports/top-districts", { query: { crop_id: crop, season, top_n: 30 } }),
          api("/reports/practice-effect", { query: { crop_id: crop, season } }),
          api("/reports/average-yield", { query: { crop_id: crop, season } }),
          api("/dashboard/district-map", { query: { season, crop_id: crop } })]);
        const out = [];
        const prod = map.filter(r => r.est_production_kg);
        if (prod.length) {
          const top3 = prod.slice(0, 3).reduce((a, r) => a + (r.share_pct || 0), 0);
          out.push(item("bx-location-pin", `${esc(prod[0].district_name)} grows the most ${esc(name)}`,
            `It produced ${Fmt.tonnes(prod[0].est_production_kg)}, ${Fmt.pct(prod[0].share_pct)} of the national total. The top three districts together account for ${Fmt.pct(top3)}.`));
        }
        if (top.length >= 2) {
          const best = top[0], worst = top[top.length - 1];
          out.push(item("bx-trophy", `Yields vary ${Fmt.num(best.area_weighted_yield_kg_ha / worst.area_weighted_yield_kg_ha, 1)} times between districts`,
            `${esc(best.district_name)} reaches ${Fmt.num(best.area_weighted_yield_kg_ha)} kg/ha while ${esc(worst.district_name)} gets ${Fmt.num(worst.area_weighted_yield_kg_ha)} kg/ha. Learning from the best districts could raise output.`));
        }
        const f = practice.find(r => r.inorganic_fertilizer === "Y" && r.irrigated === "N");
        const n = practice.find(r => r.inorganic_fertilizer === "N" && r.irrigated === "N");
        if (f && n && n.median_yield_kg_ha) {
          const up = 100 * (f.median_yield_kg_ha - n.median_yield_kg_ha) / n.median_yield_kg_ha;
          out.push(item("bx-leaf", `Plots with fertilizer yield ${Fmt.num(Math.abs(up), 0)}% ${up >= 0 ? "more" : "less"}`,
            `Median ${Fmt.num(f.median_yield_kg_ha)} kg/ha with inorganic fertilizer against ${Fmt.num(n.median_yield_kg_ha)} kg/ha without (plots that are not irrigated, ${Fmt.num(f.records_with_yield + n.records_with_yield)} plots).`));
        }
        const iy = practice.find(r => r.irrigated === "Y" && r.inorganic_fertilizer === "N");
        if (iy && n && n.median_yield_kg_ha && iy.records_with_yield >= 20) {
          const up = 100 * (iy.median_yield_kg_ha - n.median_yield_kg_ha) / n.median_yield_kg_ha;
          out.push(item("bx-water", `Irrigated plots yield ${Fmt.num(Math.abs(up), 0)}% ${up >= 0 ? "more" : "less"}`,
            `Based on ${Fmt.num(iy.records_with_yield)} irrigated plots without fertilizer. Few plots are irrigated, so treat this with care.`));
        }
        if (avg[0]) {
          const a = avg[0];
          out.push(item("bx-target", `Half of plots yield between ${Fmt.num(a.p25_yield_kg_ha)} and ${Fmt.num(a.p75_yield_kg_ha)} kg/ha`,
            `The typical (median) ${esc(name)} plot yields ${Fmt.num(a.median_yield_kg_ha)} kg/ha. Extreme values flagged as outliers are left out.`));
        }
        $("#iList").innerHTML = out.join("") || '<div class="empty">Not enough data for findings.</div>';
      });

      guard($("#iNational"), async () => {
        const [ind, crops] = await Promise.all([api("/dashboard/indicators", { query: { season } }), api("/dashboard/top-crops", { query: { season, top_n: 5 } })]);
        const low = ind.slice().sort((a, b) => (a.pct || 0) - (b.pct || 0))[0];
        const high = ind.slice().sort((a, b) => (b.pct || 0) - (a.pct || 0))[0];
        $("#iNational").innerHTML = [
          crops[0] ? item("bx-bar-chart", `${esc(crops[0].crop_name)} leads production by weight`, `${Fmt.pct(crops[0].share_pct)} of all crop output in ${esc(season)}, followed by ${crops.slice(1, 3).map(c => esc(c.crop_name)).join(" and ")}.`) : "",
          high ? item("bx-check-circle", `${esc(high.indicator_name)}: the most common practice`, `Used on ${Fmt.pct(high.pct)} of plots.`) : "",
          low ? item("bx-alert-circle", `${esc(low.indicator_name)}: the least common`, `Only ${Fmt.pct(low.pct)} of plots. This is where support programmes have the most room to grow.`) : "",
        ].join("");
      });
    },
  },

  /* ================================================================ DATA MANAGEMENT */
  manage: {
    title: "Data Management", sub: "Data quality, dataset loads, farmers, model versions and user accounts", season: false, minRole: "DATA_OFFICER",
    async render(el) {
      const admin = Auth.can("ADMINISTRATOR");
      el.innerHTML = `
        <div class="grid-2">
          <div class="card"><div class="card-head"><h3><i class="bx bx-alert-shield"></i>Open data quality findings</h3></div>
            <div id="mDq">${loadingHTML()}</div></div>
          <div class="card"><div class="card-head"><h3><i class="bx bx-refresh-cw"></i>Dataset loads</h3></div>
            <div id="mLoads">${loadingHTML()}</div></div>
        </div>
        <div class="card"><div class="card-head"><h3><i class="bx bx-user-plus"></i>Register a farmer</h3></div>
          <form class="filters" id="fForm">
            <div class="field" style="min-width:220px"><label>Full name</label><input class="input" name="full_name" required minlength="2"></div>
            <div class="field"><label>Sex</label><select class="select" name="sex"><option value="F">Female</option><option value="M">Male</option></select></div>
            <div class="field"><label>District</label><select class="select" name="district_id">${districtOptions(State.districts[0] && State.districts[0].district_id, null)}</select></div>
            <div class="field"><label>Phone</label><input class="input" name="phone" placeholder="078..." pattern="[0-9+ ]{9,15}"></div>
            <div class="field" style="min-width:100px"><label>Age</label><input class="input" name="age" type="number" min="10" max="120"></div>
            <button class="btn btn-primary" type="submit"><i class="bx bx-plus"></i>Register</button>
          </form><div class="form-error" id="fErr"></div></div>
        ${admin ? `<div class="card"><div class="card-head"><h3><i class="bx bx-brain"></i>Yield model versions</h3></div>
          <div class="card-sub">Registered by notebook 6. Only one version is active: the one used for new predictions.</div>
          <div id="mModels">${loadingHTML()}</div></div>` : ""}
        ${admin ? `<div class="card"><div class="card-head"><h3><i class="bx bx-group"></i>User accounts</h3><span class="grow"></span>
            <button class="btn btn-primary btn-sm" id="uNew"><i class="bx bx-user-plus"></i>New user</button></div>
          <div id="mUsers">${loadingHTML()}</div></div>` : ""}`;

      guard($("#mDq"), async () => {
        const rows = await api("/dq/summary");
        $("#mDq").innerHTML = rows.length ? `<div class="table-wrap"><table class="data"><thead><tr><th>Rule</th><th>Severity</th><th>Table</th><th>Open</th></tr></thead><tbody>
          ${rows.map(r => `<tr><td>${esc(r.rule_code)}</td><td><span class="pill ${r.severity === "ERROR" ? "err" : r.severity === "WARNING" ? "warn" : ""}">${esc(r.severity)}</span></td>
          <td>${esc(r.table_name)}</td><td class="num">${Fmt.num(r.open_issues)}</td></tr>`).join("")}</tbody></table></div>`
          : '<div class="empty"><i class="bx bx-check-circle"></i>No open findings.</div>';
      });
      guard($("#mLoads"), async () => {
        const rows = await api("/loads");
        $("#mLoads").innerHTML = rows.length ? `<div class="table-wrap"><table class="data"><thead><tr><th>Run</th><th>Status</th><th>Started</th><th>By</th><th>Rows</th></tr></thead><tbody>
          ${rows.map(r => `<tr><td>${esc(r.run_id)}</td><td><span class="pill ${r.status === "SUCCESS" ? "" : r.status === "FAILED" ? "err" : "warn"}" title="${esc(r.message || "")}">${esc(r.status)}</span></td>
          <td>${esc(Fmt.date(r.started_at))}</td><td>${esc(r.started_by)}</td><td class="num">${Fmt.num(r.rows_merged)}</td></tr>`).join("")}</tbody></table></div>`
          : '<div class="empty">No loads yet.</div>';
      });
      $("#fForm").addEventListener("submit", async (e) => {
        e.preventDefault();
        const f = Object.fromEntries(new FormData(e.target).entries());
        const body = { full_name: f.full_name.trim(), sex: f.sex, district_id: Number(f.district_id), phone: f.phone || null, age: f.age ? Number(f.age) : null };
        $("#fErr").textContent = "";
        try {
          const r = await api("/farmers", { method: "POST", body });
          toast(`Farmer registered with code ${r.farmer_code}`);
          e.target.reset();
        } catch (ex) { $("#fErr").textContent = ex.message; }
      });
      if (admin) {
        this.loadModels();
        this.loadUsers();
        $("#uNew").addEventListener("click", () => this.newUser());
      }
    },

    async loadModels() {
      guard($("#mModels"), async () => {
        const rows = await api("/models");
        if (!rows.length) { $("#mModels").innerHTML = '<div class="empty"><i class="bx bx-brain"></i>No model registered yet. Run the notebooks, ending with notebook 6.</div>'; return; }
        $("#mModels").innerHTML = `<div class="table-wrap"><table class="data"><thead><tr><th>Version</th><th>Status</th><th>Trained</th>
          <th>Rows</th><th>MAE (kg/ha)</th><th>R2 (log)</th><th>Inputs</th><th>Predictions</th><th></th></tr></thead><tbody>
          ${rows.map(m => `<tr><td><b>${esc(m.version_label)}</b></td>
            <td><span class="pill ${m.is_active === "Y" ? "" : "off"}">${m.is_active === "Y" ? "Active" : "Inactive"}</span></td>
            <td>${esc(Fmt.date(m.trained_at))}</td><td class="num">${Fmt.num(m.training_rows)}</td>
            <td class="num">${Fmt.num(m.mae)}</td><td class="num">${Fmt.num(m.r2, 3)}</td>
            <td class="num">${Fmt.num(m.feature_count)}</td><td class="num">${Fmt.num(m.predictions)}</td>
            <td style="text-align:right">${m.is_active === "Y" ? "" : m.file_on_server
              ? `<button class="btn btn-sm m-act" data-id="${m.model_id}"><i class="bx bx-check"></i>Activate</button>`
              : '<span class="hint" title="The model file is not in notebooks/models on this server">File missing</span>'}</td></tr>`).join("")}
          </tbody></table></div>`;
        $$("#mModels .m-act").forEach(b => b.addEventListener("click", async () => {
          try { const r = await api(`/admin/models/${b.dataset.id}/activate`, { method: "PUT" }); toast(`Active model: ${r.version}`); this.loadModels(); }
          catch (e) { toast(e.message, true); }
        }));
      });
    },

    async loadUsers() {
      guard($("#mUsers"), async () => {
        const users = await api("/admin/users");
        const me = State.session.username;
        const roles = [["GENERAL_USER", "General User"], ["DATA_OFFICER", "Data Officer"], ["ADMINISTRATOR", "Administrator"]];
        $("#mUsers").innerHTML = `<div class="table-wrap"><table class="data"><thead><tr><th>User</th><th>Name</th><th>Email</th><th>Role</th><th>Status</th><th>Last login</th><th></th></tr></thead><tbody>
          ${users.map(u => `<tr data-u="${esc(u.username)}"><td><b>${esc(u.username)}</b></td><td>${esc(u.full_name)}</td><td>${esc(u.email || "")}</td>
            <td><select class="select u-role" style="height:32px" ${u.username === me ? "disabled title=\"You cannot change your own role\"" : ""}>
              ${roles.map(([c, n]) => `<option value="${c}" ${u.role_code === c ? "selected" : ""}>${n}</option>`).join("")}</select></td>
            <td><span class="pill ${u.is_active === "Y" ? "" : "off"}">${u.is_active === "Y" ? "Active" : "Inactive"}</span></td>
            <td>${esc(Fmt.date(u.last_login_at))}</td>
            <td style="text-align:right;white-space:nowrap">${u.username === me ? "" : `<button class="btn btn-sm u-active" title="${u.is_active === "Y" ? "Deactivate" : "Activate"} this account"
                aria-label="${u.is_active === "Y" ? "Deactivate" : "Activate"} ${esc(u.username)}"><i class="bx ${u.is_active === "Y" ? "bx-user-x" : "bx-user-check"}"></i></button>`}
              <button class="btn btn-sm u-pw" title="Reset password" aria-label="Reset password for ${esc(u.username)}"><i class="bx bx-key"></i></button></td></tr>`).join("")}</tbody></table></div>`;
        $$("#mUsers tr[data-u]").forEach(tr => {
          const name = tr.dataset.u;
          const u = users.find(x => x.username === name);
          const sel = tr.querySelector(".u-role");
          sel.addEventListener("change", async () => {
            try { await api(`/admin/users/${encodeURIComponent(name)}/role`, { method: "PUT", body: { role: sel.value } }); toast(`${name} is now ${sel.selectedOptions[0].text}`); }
            catch (ex) { toast(ex.message, true); this.loadUsers(); }
          });
          const act = tr.querySelector(".u-active");
          if (act) act.addEventListener("click", async () => {
            try { await api(`/admin/users/${encodeURIComponent(name)}/active`, { method: "PUT", body: { active: u.is_active !== "Y" } }); this.loadUsers(); }
            catch (ex) { toast(ex.message, true); }
          });
          tr.querySelector(".u-pw").addEventListener("click", () => App.dialog(`Reset password for ${name}`,
            `<div class="field"><label>New password</label><input class="input" name="password" type="password" minlength="8" required></div>`,
            async (f) => { await api(`/admin/users/${encodeURIComponent(name)}/password`, { method: "PUT", body: { password: f.password } }); toast("Password changed"); }));
        });
      });
    },

    newUser() {
      App.dialog("New user", `
        <div class="field"><label>Full name</label><input class="input" name="full_name" required minlength="2"></div>
        <div class="row-2"><div class="field"><label>Username</label><input class="input" name="username" required pattern="[a-z0-9._\\-]{3,60}"></div>
          <div class="field"><label>Role</label><select class="select" name="role"><option value="GENERAL_USER">General User</option>
            <option value="DATA_OFFICER">Data Officer</option><option value="ADMINISTRATOR">Administrator</option></select></div></div>
        <div class="field"><label>Email (optional)</label><input class="input" name="email" type="email"></div>
        <div class="field"><label>Password</label><input class="input" name="password" type="password" minlength="8" required></div>`,
      async (f) => {
        await api("/admin/users", { method: "POST", body: { full_name: f.full_name.trim(), username: f.username.trim().toLowerCase(), role: f.role, email: f.email || null, password: f.password } });
        toast(`User ${f.username} created`);
        this.loadUsers();
      });
    },
  },

  /* ================================================================ YIELD PREDICTION */
  predict: {
    title: "Yield Prediction", sub: "Estimate the yield of a plot before harvest, with a likely range", season: false,
    model: null,

    async render(el) {
      el.innerHTML = `<div class="card">${loadingHTML("Loading the model")}</div>`;
      let model;
      try { model = await api("/predictions/model"); } catch (e) { el.innerHTML = errorHTML(e); return; }
      this.model = model;
      if (!model.ready && !model.crops) {
        el.innerHTML = `<div class="notice warn"><i class="bx bx-alert-circle"></i><span>${esc(model.message)}
          ${Auth.can("ADMINISTRATOR") ? " Run the notebooks in backend/notebooks, ending with notebook 6." : " Ask an administrator."}</span></div>`;
        return;
      }
      const crops = model.crops;
      const maize = (crops.find(c => c.crop_name === "Maize") || crops[0]).crop_id;
      const t = model.test_scores || {};
      el.innerHTML = `
        ${model.ready ? "" : `<div class="notice warn"><i class="bx bx-alert-circle"></i><span>${esc(model.message)} Estimates work, but saving is disabled.</span></div>`}
        <div class="grid-2" style="grid-template-columns:minmax(0,1fr) minmax(0,1fr)">
          <div class="card">
            <div class="card-head"><h3><i class="bx bx-plant-pot"></i>Describe the plot</h3></div>
            <form id="pForm" style="display:grid;gap:14px">
              <div class="row-2">
                <div class="field"><label for="pCrop">Crop</label><select class="select" id="pCrop" name="crop_id">
                  ${crops.map(c => `<option value="${c.crop_id}" ${c.crop_id === maize ? "selected" : ""}>${esc(c.crop_name)}</option>`).join("")}</select></div>
                <div class="field"><label for="pDist">District</label><select class="select" id="pDist" name="district_id">${districtOptions(43, null)}</select></div>
              </div>
              <div class="row-2">
                <div class="field"><label for="pSeason">Season</label><select class="select" id="pSeason" name="season_letter">
                  <option value="A">Season A (Sep to Feb)</option><option value="B">Season B (Mar to Jun)</option><option value="C">Season C (Jul to Aug)</option></select></div>
                <div class="field"><label for="pArea">Area of the crop (ha)</label>
                  <input class="input" id="pArea" name="area_ha" type="number" min="0.001" max="100" step="0.001" value="0.25" required></div>
              </div>
              <div class="field"><label for="pSeed">Seed</label><select class="select" id="pSeed" name="seed_type_code">
                <option value="">Not sure</option><option value="1">Traditional</option><option value="2" selected>Improved</option><option value="3">Both</option></select></div>
              <div class="field"><label>Practices on this plot</label>
                <div class="toggles">
                  <label class="toggle"><input type="checkbox" name="inorganic_fertilizer" checked>Inorganic fertilizer</label>
                  <label class="toggle"><input type="checkbox" name="organic_fertilizer">Organic fertilizer</label>
                  <label class="toggle"><input type="checkbox" name="pesticide">Pesticide</label>
                  <label class="toggle"><input type="checkbox" name="irrigated">Irrigation</label>
                </div></div>
              <details class="advanced"><summary>More details (optional)</summary>
                <div style="display:grid;gap:12px;margin-top:10px">
                  <div class="field"><label for="pShare">Share of the plot under this crop (%)</label>
                    <input class="input" id="pShare" name="area_share_pct" type="number" min="1" max="100" step="1" placeholder="100"></div>
                  <div class="toggles">
                    <label class="toggle"><input type="checkbox" name="anti_erosion">Anti-erosion measures</label>
                    <label class="toggle"><input type="checkbox" name="mechanisation">Mechanisation</label>
                  </div></div></details>
              <div class="form-error" id="pErr"></div>
              <div style="display:flex;gap:8px;flex-wrap:wrap">
                <button class="btn btn-primary" type="submit" ${model.ready ? "" : "disabled"}><i class="bx bx-check"></i>Estimate and save</button>
                <button class="btn" type="button" id="pTry"><i class="bx bx-calculator"></i>Estimate only</button>
              </div>
              <p class="hint" style="margin:0">Only facts known before harvest are used. Saved predictions are kept apart from real production records.</p>
            </form>
          </div>
          <div class="card" id="pResult"><div class="empty"><i class="bx bx-trending-up"></i>Fill in the plot and press Estimate.</div></div>
        </div>
        <div class="grid-2">
          <div class="card"><div class="card-head"><h3><i class="bx bx-git-compare"></i>What if?</h3></div>
            <div class="card-sub">The same plot with one practice changed</div><div id="pWhatIf"><div class="empty">Shown after an estimate.</div></div></div>
          <div class="card"><div class="card-head"><h3><i class="bx bx-shield-alt"></i>About this model</h3></div>
            <div class="stat-row">
              <div class="stat"><small>Version</small><b style="font-size:15px">${esc(model.version_label)}</b></div>
              <div class="stat"><small>Typical miss (test)</small><b>${Fmt.num(t.median_error_pct, 0)}%</b></div>
              <div class="stat"><small>Real yields inside the range</small><b>${Fmt.pct(100 * (model.test_coverage || 0), 0)}</b></div>
              <div class="stat"><small>R2 on log yield (test)</small><b>${Fmt.num(t.R2_log, 2)}</b></div></div>
            <p class="hint" style="margin-bottom:0">Gradient boosting trained on ${Fmt.num(model.training_rows)} crop records from the AHS 2024 survey, tested on
              farmers it never saw. It has no rainfall, soil or price data, so treat the result as an estimate, not a forecast.
              Effects of practices are associations in survey data, not proof of cause.${model.demo ? " <b>Demo mode: made-up formula.</b>" : ""}</p></div>
        </div>
        <div class="card"><div class="card-head"><h3><i class="bx bx-history"></i>Your saved predictions</h3><span class="grow"></span>
          <button class="btn btn-sm" id="pCsv"><i class="bx bx-arrow-to-bottom"></i>Download CSV</button></div>
          <div id="pHistory">${loadingHTML()}</div></div>`;

      const form = $("#pForm");
      const read = () => {
        const f = new FormData(form);
        return {
          crop_id: Number(f.get("crop_id")), district_id: Number(f.get("district_id")), season_letter: f.get("season_letter"),
          area_ha: Number(f.get("area_ha")), seed_type_code: f.get("seed_type_code") ? Number(f.get("seed_type_code")) : null,
          inorganic_fertilizer: f.has("inorganic_fertilizer"), organic_fertilizer: f.has("organic_fertilizer"),
          pesticide: f.has("pesticide"), irrigated: f.has("irrigated"),
          area_share_pct: f.get("area_share_pct") ? Number(f.get("area_share_pct")) : null,
          anti_erosion: f.has("anti_erosion") || null, mechanisation: f.has("mechanisation") || null,
        };
      };
      const run = async (save) => {
        $("#pErr").textContent = "";
        const body = read();
        if (!(body.area_ha > 0 && body.area_ha <= 100)) { $("#pErr").textContent = "Enter an area between 0.001 and 100 ha."; return; }
        $("#pResult").innerHTML = loadingHTML(save ? "Estimating and saving" : "Estimating");
        try {
          const res = await api(save ? "/predictions" : "/predictions/estimate", { method: "POST", body });
          this.showResult(res, body, save);
          this.whatIf(body, res);
          if (save) { toast("Prediction saved"); this.history(); }
        } catch (e) {
          $("#pResult").innerHTML = errorHTML(e);
        }
      };
      form.addEventListener("submit", (e) => { e.preventDefault(); run(true); });
      $("#pTry").addEventListener("click", () => run(false));
      this.history();
    },

    async showResult(res, body, saved) {
      const lo = res.low_kg_ha, hi = res.high_kg_ha, mid = res.predicted_yield_kg_ha;
      const dname = (State.districts.find(d => d.district_id === body.district_id) || {}).district_name || "";
      $("#pResult").innerHTML = `
        <div class="card-head"><h3><i class="bx bx-trending-up"></i>Estimated yield</h3><span class="grow"></span>
          ${saved ? `<span class="pill">Saved as #${esc(res.prediction_id)}</span>` : '<span class="pill off">Not saved</span>'}</div>
        <div class="card-sub">${esc(res.crop_name)}, ${esc(dname)}, season ${esc(body.season_letter)}, ${Fmt.num(body.area_ha, 3)} ha</div>
        <div class="result-big">${Fmt.num(mid)} <small>kg/ha</small></div>
        <div style="color:var(--muted);margin-top:4px">About <b>${Fmt.num(res.predicted_production_kg)} kg</b> on this plot
          (likely ${Fmt.num(res.production_range_kg[0])} to ${Fmt.num(res.production_range_kg[1])} kg)</div>
        <div class="range" id="pRange"><div class="track"></div></div>
        <div class="range-labels"><span>Low ${Fmt.num(lo)}</span><span>8 in 10 real yields fall in the green band</span><span>High ${Fmt.num(hi)}</span></div>
        <div id="pContext" class="hint" style="margin-top:12px"></div>`;
      let ctx = [];
      try { ctx = await api("/reports/yield-context", { query: { crop_id: body.crop_id, district_id: body.district_id } }); } catch (e) { /* optional */ }
      const district = ctx.find(r => r.level_name === "DISTRICT"), national = ctx.find(r => r.level_name === "NATIONAL");
      const refs = [district && district.median_yield_kg_ha ? { v: district.median_yield_kg_ha, t: `${dname} median` } : null,
                    national && national.median_yield_kg_ha ? { v: national.median_yield_kg_ha, t: "Rwanda median" } : null].filter(Boolean);
      const top = Math.max(hi, ...refs.map(r => r.v)) * 1.08;
      const x = (v) => `${Math.max(0, Math.min(100, 100 * v / top))}%`;
      $("#pRange").innerHTML = `<div class="track"></div>
        <div class="band" style="left:${x(lo)};width:calc(${x(hi)} - ${x(lo)})"></div>
        <div class="mark" style="left:${x(mid)}" title="Estimate"></div>
        ${refs.map((r, i) => `<div class="ref" style="left:${x(r.v)}" title="${esc(r.t)}: ${Fmt.num(r.v)} kg/ha">${i + 1}</div>`).join("")}`;
      if (refs.length) {
        $("#pContext").innerHTML = "Real survey medians for this crop (orange marks): " +
          refs.map((r, i) => `${i + 1} ${esc(r.t)} <b>${Fmt.num(r.v)} kg/ha</b>`).join(", ") + ".";
      }
    },

    async whatIf(body, base) {
      const box = $("#pWhatIf");
      const cases = [
        ["As described", body],
        [body.inorganic_fertilizer ? "Without inorganic fertilizer" : "With inorganic fertilizer", { ...body, inorganic_fertilizer: !body.inorganic_fertilizer }],
        [body.organic_fertilizer ? "Without organic fertilizer" : "With organic fertilizer", { ...body, organic_fertilizer: !body.organic_fertilizer }],
        [body.irrigated ? "Without irrigation" : "With irrigation", { ...body, irrigated: !body.irrigated }],
        [body.seed_type_code === 2 ? "With traditional seed" : "With improved seed", { ...body, seed_type_code: body.seed_type_code === 2 ? 1 : 2 }],
      ];
      box.innerHTML = loadingHTML("Comparing");
      try {
        const results = await Promise.all(cases.map(([, b], i) => i === 0 ? base : api("/predictions/estimate", { method: "POST", body: b })));
        const max = Math.max(...results.map(r => r.predicted_yield_kg_ha), 1);
        box.innerHTML = `<div class="whatif">${results.map((r, i) => {
          const diff = i === 0 ? "" : ` (${r.predicted_yield_kg_ha >= base.predicted_yield_kg_ha ? "+" : ""}${Fmt.num(100 * (r.predicted_yield_kg_ha / Math.max(base.predicted_yield_kg_ha, 1) - 1), 0)}%)`;
          return `<div class="whatif-row"><span>${esc(cases[i][0])}<span class="hint">${diff}</span></span>
            <div class="bar" style="width:${100 * r.predicted_yield_kg_ha / max}%;${i === 0 ? "background:var(--green-800)" : ""}"></div>
            <span class="v">${Fmt.num(r.predicted_yield_kg_ha)}</span></div>`;
        }).join("")}</div><p class="hint">kg/ha. Associations learned from survey data, not guaranteed effects.</p>`;
      } catch (e) { box.innerHTML = errorHTML(e); }
    },

    async history() {
      const cols = ["prediction_date", "crop_name", "district_name", "season_letter", "area_ha",
                    "predicted_yield_kg_ha", "low_kg_ha", "high_kg_ha", "predicted_production_kg", "model_version"];
      let rows = [];
      guard($("#pHistory"), async () => {
        rows = await api("/predictions/mine", { query: { limit: 100 } });
        $("#pHistory").innerHTML = rows.length ? tableHTML(cols.filter(c => c in rows[0]), rows)
          : '<div class="empty"><i class="bx bx-history"></i>No saved predictions yet.</div>';
      });
      const btn = $("#pCsv");
      if (btn) btn.onclick = () => rows.length ? downloadCSV("my_predictions.csv", cols.filter(c => c in rows[0]), rows) : toast("No saved predictions yet.");
    },
  },

  /* ================================================================ SETTINGS */
  settings: {
    title: "Settings", sub: "Your account, password and ChartBot", season: false,
    async render(el) {
      const s = State.session;
      const roleName = { GENERAL_USER: "General User", DATA_OFFICER: "Data Officer", ADMINISTRATOR: "Administrator" }[s.role] || s.role;
      const can = { GENERAL_USER: "view and search records, reports and charts", DATA_OFFICER: "also register farmers and data, run validation and see your own audit entries",
        ADMINISTRATOR: "also manage users and roles and see the full audit log" }[s.role];
      el.innerHTML = `
        <div class="grid-2">
          <div class="card"><div class="card-head"><h3><i class="bx bx-user"></i>Your account</h3></div>
            <div class="stat-row"><div class="stat"><small>Name</small><b>${esc(s.fullName)}</b></div>
              <div class="stat"><small>Username</small><b>${esc(s.username)}</b></div>
              <div class="stat"><small>Role</small><b>${esc(roleName)}</b></div></div>
            <p class="hint">With this role you can ${esc(can)}.</p></div>
          <div class="card"><div class="card-head"><h3><i class="bx bx-lock"></i>Change password</h3></div>
            <form id="pwForm" style="display:grid;gap:12px">
              <div class="field"><label>New password</label><input class="input" id="pw1" type="password" minlength="8" required autocomplete="new-password"></div>
              <div class="field"><label>Confirm new password</label><input class="input" id="pw2" type="password" required autocomplete="new-password"></div>
              <div class="form-error" id="pwErr"></div>
              <div><button class="btn btn-primary" type="submit"><i class="bx bx-check"></i>Save password</button></div></form></div>
        </div>
        <div class="grid-2">
          <div class="card"><div class="card-head"><h3><i class="bx bx-robot"></i>ChartBot</h3></div><div id="sBot">${loadingHTML()}</div></div>
          <div class="card"><div class="card-head"><h3><i class="bx bx-info-circle"></i>About the data</h3></div>
            <p style="margin-top:0">Survey data: National Institute of Statistics of Rwanda (NISR), Agricultural Household Survey 2024.
            Estimates use the survey weights. Yield outliers flagged by validation are left out of charts.</p>
            <p class="hint">District boundaries: geoBoundaries (CC BY 4.0). Icons: Boxicons (free basic set). Charts: Chart.js.</p></div>
        </div>`;
      $("#pwForm").addEventListener("submit", async (e) => {
        e.preventDefault();
        $("#pwErr").textContent = "";
        if ($("#pw1").value.length < 8) { $("#pwErr").textContent = "At least 8 characters."; return; }
        if ($("#pw1").value !== $("#pw2").value) { $("#pwErr").textContent = "The two passwords are different."; return; }
        try { await api("/me/password", { method: "PUT", body: { password: $("#pw1").value } }); toast("Password changed"); e.target.reset(); }
        catch (ex) { $("#pwErr").textContent = ex.message; }
      });
      guard($("#sBot"), async () => {
        const b = await api("/chat/status");
        const state = !b.enabled ? ["warn", "ChartBot AI is switched off (CHATBOT_ENABLED=0). Keyword rules are used."]
          : !b.reachable ? ["warn", `Ollama is not reachable at the configured address, so ChartBot uses keyword rules. ${b.error ? "Error: " + b.error : ""}`]
          : b.model_found === false ? ["warn", `Ollama is running but the model "${b.model}" was not found. Run: ollama pull ${b.model}`]
          : ["", `Connected to Ollama, model ${b.model}.`];
        $("#sBot").innerHTML = `<div class="notice ${state[0]}"><i class="bx ${state[0] ? "bx-alert-circle" : "bx-check-circle"}"></i><span>${esc(state[1])}</span></div>
          <p class="hint">Ollama settings live in the server's .env file: OLLAMA_HOST, OLLAMA_API_KEY and OLLAMA_MODEL.</p>`;
      });
    },
  },
};
