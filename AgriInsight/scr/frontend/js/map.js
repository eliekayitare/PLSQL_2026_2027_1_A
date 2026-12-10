/* Choropleth map of Rwanda's 30 districts (SVG, no internet needed) */
const DistrictMap = {
  // light to dark green
  color(t) {
    if (t === null || isNaN(t)) return "#eef1ec";
    const a = [227, 243, 221], b = [15, 90, 42];
    const k = Math.pow(Math.max(0, Math.min(1, t)), 0.8);
    return `rgb(${a.map((x, i) => Math.round(x + (b[i] - x) * k)).join(",")})`;
  },

  /* rows: [{district_id, district_name, value, label}] ; onPick(row) when a district is clicked */
  render(container, rows, { valueLabel = (r) => Fmt.num(r.value), onPick, selected } = {}) {
    const M = window.RW_MAP;
    if (!M) { container.innerHTML = '<div class="empty">Map file missing.</div>'; return; }
    const byId = new Map(rows.map(r => [Number(r.district_id), r]));
    const vals = rows.map(r => r.value).filter(v => v !== null && v !== undefined);
    const max = Math.max(...vals, 1), min = Math.min(...vals, 0);
    const paths = Object.entries(M.districts).map(([id, d]) => {
      const r = byId.get(Number(id));
      const t = r && r.value !== null && r.value !== undefined ? (r.value - min) / ((max - min) || 1) : null;
      return `<path d="${d.d}" fill="${this.color(t)}" data-id="${id}" class="${Number(id) === Number(selected) ? "sel" : ""}"></path>`;
    }).join("");
    container.innerHTML = `<svg viewBox="0 0 ${M.width} ${M.height}" role="img" aria-label="Map of Rwanda districts">${paths}</svg>`;

    let tip = document.getElementById("mapTip");
    if (!tip) { tip = document.createElement("div"); tip.id = "mapTip"; tip.className = "map-tip"; tip.hidden = true; document.body.appendChild(tip); }
    container.querySelectorAll("path").forEach(p => {
      const id = Number(p.dataset.id);
      const r = byId.get(id);
      const name = M.districts[id].name;
      p.addEventListener("mousemove", (e) => {
        tip.hidden = false;
        tip.innerHTML = `<b>${esc(name)}</b><br>${r ? esc(valueLabel(r)) : "No data"}`;
        tip.style.left = (e.clientX + 14) + "px";
        tip.style.top = (e.clientY + 10) + "px";
      });
      p.addEventListener("mouseleave", () => { tip.hidden = true; });
      if (onPick) p.addEventListener("click", () => { tip.hidden = true; onPick(r || { district_id: id, district_name: name }); });
    });
  },
};
