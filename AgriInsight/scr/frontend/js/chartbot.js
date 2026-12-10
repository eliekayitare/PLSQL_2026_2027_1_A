/* ChartBot panel: sends questions to /chat and shows the answer, a chart and actions */
const ChartBot = {
  history: [],
  count: 0,
  busy: false,

  init() {
    $("#botForm").addEventListener("submit", (e) => { e.preventDefault(); this.ask($("#botText").value); });
    $("#botMin").addEventListener("click", () => this.toggle(false));
    $("#botFab").addEventListener("click", () => this.toggle(true));
    $("#botClear").addEventListener("click", () => { this.history = []; $("#botBody").innerHTML = ""; this.greet(); });
    try { if (localStorage.getItem("agri.botClosed") === "1" || window.innerWidth < 1180) document.body.classList.add("bot-closed"); } catch (e) { /* ignore */ }
    this.greet();
    api("/chat/status").then(s => {
      $("#botMode").textContent = s.enabled && s.reachable ? `AI mode (${s.model})` : "Quick mode";
      $("#botMode").title = s.enabled && s.reachable ? "Questions are understood by Ollama"
        : "Ollama is not reachable, so ChartBot uses keyword rules";
    }).catch(() => {});
  },

  toggle(open) {
    document.body.classList.toggle("bot-closed", !open);
    try { localStorage.setItem("agri.botClosed", open ? "0" : "1"); } catch (e) { /* ignore */ }
    if (open) setTimeout(() => $("#botText").focus(), 50);
  },

  greet() {
    this.add("bot", `<div class="bubble"><b>Hello! I'm ChartBot.</b><br>Ask me anything about Rwanda's agricultural data, or request a chart.
      <div class="bot-actions">${["Show me maize production by district", "Top crops in 2024A", "Does fertilizer improve beans yield?"]
        .map(s => `<button class="chip" type="button">${esc(s)}</button>`).join("")}</div></div>`);
  },

  add(who, html) {
    const row = document.createElement("div");
    row.className = "msg" + (who === "me" ? " me" : "");
    row.innerHTML = `<span class="who"><i class="bx ${who === "me" ? "bx-user" : "bx-robot"}"></i></span>${html}`;
    row.querySelectorAll(".chip").forEach(c => c.addEventListener("click", () => this.ask(c.textContent)));
    $("#botBody").appendChild(row);
    $("#botBody").scrollTop = $("#botBody").scrollHeight;
    return row;
  },

  async ask(text) {
    text = (text || "").trim();
    if (!text || this.busy) return;
    if (document.body.classList.contains("bot-closed")) this.toggle(true);
    $("#botText").value = "";
    this.add("me", `<div class="bubble">${esc(text)}</div>`);
    const wait = this.add("bot", '<div class="bubble"><span class="typing"><i></i><i></i><i></i></span></div>');
    this.busy = true;
    try {
      const res = await api("/chat", { method: "POST", body: { message: text, history: this.history.slice(-8) } });
      wait.remove();
      this.history.push({ role: "user", content: text }, { role: "assistant", content: res.reply || "" });
      this.show(res);
    } catch (e) {
      wait.remove();
      this.add("bot", `<div class="bubble">${esc(e.status === 403 ? "Your role cannot see that data." : e.message)}</div>`);
    } finally {
      this.busy = false;
    }
  },

  show(res) {
    const id = "botChart" + (++this.count);
    const hasChart = res.chart && res.chart.labels && res.chart.labels.length;
    const hasTable = res.table && res.table.rows && res.table.rows.length;
    let html = `<div class="bubble wide">${esc(res.reply)}`;
    if (hasChart) {
      html += `<div class="bot-chart"><h4><i class="bx bx-leaf"></i>${esc(res.chart.title || "")}</h4>
        <div class="chart-box" id="${id}Box"><canvas id="${id}"></canvas></div></div>
        <div class="bot-actions">
          ${hasTable ? '<button class="chip act-table" type="button"><i class="bx bx-table"></i> Show as table</button>' : ""}
          ${hasTable ? '<button class="chip act-csv" type="button"><i class="bx bx-arrow-to-bottom"></i> Download CSV</button>' : ""}
          <button class="chip act-png" type="button"><i class="bx bx-image"></i> Save image</button>
        </div>`;
    }
    if (res.suggestions && res.suggestions.length) {
      html += `<div class="bot-actions">${res.suggestions.map(s => `<button class="chip" type="button">${esc(s)}</button>`).join("")}</div>`;
    }
    if (res.note) html += `<div class="bot-note">${esc(res.note)}</div>`;
    html += "</div>";
    const row = this.add("bot", html);
    if (hasChart) {
      const many = res.chart.labels.length > 6 && res.chart.type !== "line" && res.chart.datasets.length === 1;
      if (many) $("#" + id + "Box").style.height = Math.min(420, 26 * res.chart.labels.length + 40) + "px";
      const chart = chartFromSpec(document.getElementById(id), res.chart, { horizontal: many });
      const tbl = row.querySelector(".act-table");
      if (tbl) tbl.addEventListener("click", () => {
        tbl.remove();
        const div = document.createElement("div");
        div.style.marginTop = "8px";
        div.innerHTML = tableHTML(res.table.columns, res.table.rows);
        row.querySelector(".bot-chart").after(div);
      });
      const csv = row.querySelector(".act-csv");
      if (csv) csv.addEventListener("click", () => downloadCSV("chartbot.csv", res.table.columns, res.table.rows));
      row.querySelector(".act-png").addEventListener("click", () => {
        if (!chart) return;
        const a = document.createElement("a");
        a.href = chart.toBase64Image("image/png", 1);
        a.download = (res.chart.title || "chart").replace(/[^a-z0-9]+/gi, "_") + ".png";
        a.click();
      });
    }
  },
};
