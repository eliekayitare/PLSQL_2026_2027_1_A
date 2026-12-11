/* App shell: menu, user, season, notifications and the page router */
const App = {
  async start() {
    State.session = Auth.requireLogin();
    if (!State.session) return;
    const s = State.session;
    const roleName = { GENERAL_USER: "General User", DATA_OFFICER: "Data Officer", ADMINISTRATOR: "Administrator" }[s.role] || s.role;
    $("#userName").textContent = s.fullName;
    $("#userRole").textContent = roleName;
    $("#menuHead").textContent = `Signed in as ${s.username}`;
    $("#avatar").textContent = s.fullName.split(/\s+/).filter(Boolean).slice(0, 2).map(w => w[0].toUpperCase()).join("") || "?";
    this.buildMenu();

    // menu and user dropdown
    $("#navToggle").addEventListener("click", () => {
      const cls = window.innerWidth <= 900 ? "nav-open" : "nav-collapsed";
      document.body.classList.toggle(cls);
    });
    $("#nav").addEventListener("click", () => document.body.classList.remove("nav-open"));
    $("#userBtn").addEventListener("click", (e) => {
      e.stopPropagation();
      const m = $("#userMenu");
      m.hidden = !m.hidden;
      $("#userBtn").setAttribute("aria-expanded", String(!m.hidden));
    });
    document.addEventListener("click", (e) => { if (!$("#userMenu").contains(e.target)) $("#userMenu").hidden = true; });
    $("#logoutBtn").addEventListener("click", () => { Auth.clear(); location.replace("login.html?bye=1"); });

    // reference lists used by every page
    try {
      const [seasons, crops, districts, health] = await Promise.all([
        api("/ref/seasons"), api("/ref/crops"), api("/ref/districts"), api("/health", { auth: false }).catch(() => ({}))]);
      State.seasons = seasons; State.crops = crops; State.districts = districts;
      $("#demoPill").hidden = !health.demo;
    } catch (e) {
      $("#page").innerHTML = errorHTML(e);
      return;
    }
    const saved = (() => { try { return localStorage.getItem("agri.season"); } catch (e) { return null; } })();
    State.season = State.seasons.some(x => x.season_code === saved) ? saved : (State.seasons[0] || {}).season_code;
    const sel = $("#seasonSelect");
    sel.innerHTML = State.seasons.map(x => `<option value="${esc(x.season_code)}">${esc(x.season_code)}</option>`).join("");
    sel.value = State.season;
    sel.addEventListener("change", () => {
      State.season = sel.value;
      try { localStorage.setItem("agri.season", sel.value); } catch (e) { /* ignore */ }
      this.route();
    });

    this.bell();
    ChartBot.init();
    window.addEventListener("hashchange", () => this.route());
    this.route();
  },

  /* the sidebar comes from MENU in pages.js, so index.html never has to change */
  buildMenu() {
    $("#nav").innerHTML = MENU
      .filter(([key, , , minRole]) => Pages[key] && (!minRole || Auth.can(minRole)))
      .map(([key, icon, label]) => `<a href="#${key}" data-page="${key}"><i class="bx ${icon}"></i>${esc(label)}</a>`)
      .join("");
  },

  async bell() {
    if (!Auth.can("DATA_OFFICER")) return;
    $("#bellBtn").hidden = false;
    $("#bellBtn").addEventListener("click", () => { location.hash = "#manage"; });
    try {
      const rows = await api("/dq/summary");
      const errors = rows.filter(r => r.severity !== "INFO").length;
      $("#bellCount").textContent = errors;
      $("#bellCount").hidden = errors === 0;
      $("#bellBtn").title = rows.map(r => `${r.rule_code}: ${r.open_issues}`).join("\n") || "No open findings";
    } catch (e) { /* the bell is optional */ }
  },

  route() {
    const [name, query] = (location.hash.replace(/^#/, "") || "dashboard").split("?");
    let page = Pages[name] ? name : "dashboard";
    if (Pages[page].minRole && !Auth.can(Pages[page].minRole)) page = "dashboard";
    const P = Pages[page];
    $$("#nav a").forEach(a => a.classList.toggle("active", a.dataset.page === page));
    $("#heroTitle").textContent = P.title;
    $("#heroSub").textContent = P.sub;
    $("#hero").classList.toggle("hero-compact", P.hero !== "full");
    $("#seasonSelect").hidden = !P.season;
    document.title = `${P.title === "AgriInsight Rwanda" ? "Dashboard" : P.title} | AgriInsight Rwanda`;
    $("#mapTip") && ($("#mapTip").hidden = true);
    const el = $("#page");
    ChartRegistry.forEach((c, id) => { if (el.contains(c.canvas)) { c.destroy(); ChartRegistry.delete(id); } });
    window.scrollTo(0, 0);
    Promise.resolve(P.render(el, new URLSearchParams(query || ""))).catch(e => { el.innerHTML = errorHTML(e); });
  },

  /* small form dialog: onSubmit(values) may throw to show an error */
  dialog(title, fieldsHTML, onSubmit) {
    const dlg = $("#dlg"), form = $("#dlgForm");
    form.innerHTML = `<h3>${esc(title)}</h3>${fieldsHTML}<div class="form-error" id="dlgErr"></div>
      <div class="dlg-actions"><button class="btn" value="cancel" formnovalidate>Cancel</button>
      <button class="btn btn-primary" value="ok" id="dlgOk">Save</button></div>`;
    form.onsubmit = async (e) => {
      if (e.submitter && e.submitter.value === "cancel") return;
      e.preventDefault();
      if (!form.reportValidity()) return;
      $("#dlgOk").disabled = true;
      try {
        await onSubmit(Object.fromEntries(new FormData(form).entries()));
        dlg.close();
      } catch (ex) {
        $("#dlgErr").textContent = ex.message;
      } finally {
        const ok = $("#dlgOk");
        if (ok) ok.disabled = false;
      }
    };
    dlg.showModal();
    const first = form.querySelector("input, select");
    if (first) first.focus();
  },
};

App.start();
