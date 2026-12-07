"""Builds notebook/analysis.ipynb (run once: python make_notebook.py)."""
import json
import os

cells = []


def md(text):
    cells.append({"cell_type": "markdown", "metadata": {}, "source": text.strip("\n")})


def code(text):
    cells.append({"cell_type": "code", "metadata": {}, "execution_count": None,
                  "outputs": [], "source": text.strip("\n")})


md("""
# Rwanda Remittance & FX Corridor Decision System — Answers, charts, findings, prediction and AI

**Student:** MUTAMU KEZA Belinda (28774) · INSY 8311

This notebook **only reads** from the database views created in `08_views.sql`
(it never changes data). It:

1. shows the data-load report (Question 5),
2. answers Questions 1–4 with charts,
3. gives 3 findings from the real data,
4. checks the PL/SQL forecast (LINEAR vs MOVING_AVG) with an independent Python calculation,
5. runs **"Ask your system"**: questions in normal words answered by a local AI model from the views only.

Data: *The World Bank, Remittance Prices Worldwide, available at http://remittanceprices.worldbank.org*

Before running: the database scripts 01–10 must have been run, and for part 5 Ollama must be running
(`ollama pull llama3.2`).
""")

code("""
import os, sys
import numpy as np
import pandas as pd
import matplotlib.pyplot as plt
import oracledb

sys.path.append(os.path.abspath("../app"))       # to reuse ai_helper.py

DSN = os.getenv("REMIT_DB_DSN", "localhost:1521/XEPDB1")
con = oracledb.connect(user="remit_app", password=os.getenv("REMIT_DB_PASSWORD", "Remit2026"), dsn=DSN)

def q(sql, **binds):
    cur = con.cursor()
    cur.execute(sql, binds)
    cols = [d[0].lower() for d in cur.description]
    return pd.DataFrame(cur.fetchall(), columns=cols)

os.makedirs("../docs/charts", exist_ok=True)
plt.rcParams.update({"figure.figsize": (10, 4.5), "axes.grid": True, "grid.alpha": .3,
                     "axes.spines.top": False, "axes.spines.right": False})
RW = ["RWAKEN", "GBRRWA", "CANRWA", "KENRWA", "TZARWA"]
print("Connected:", con.version)
""")

md("## Question 5 — How many raw records failed validation, and which providers have the most discrepancies?")
code("""
load = q("SELECT * FROM load_runs WHERE status = 'DONE' ORDER BY load_id DESC FETCH FIRST 1 ROWS ONLY")
reasons = q("SELECT * FROM v_q5_rejection_reasons ORDER BY rows_rejected DESC")
fixes = q("SELECT issue_code, rows_affected, action_taken FROM cleaning_log "
          "WHERE load_id = (SELECT MAX(load_id) FROM load_runs WHERE status='DONE') ORDER BY rows_affected DESC")
display(load[["rows_read", "rows_loaded", "rows_rejected"]])

fig, ax = plt.subplots(1, 2, figsize=(13, 4.5))
ax[0].barh(reasons.reason_code, reasons.rows_rejected, color="#c0504d"); ax[0].invert_yaxis()
ax[0].set_title("Rows REJECTED (kept with reason)")
ax[1].barh(fixes.issue_code, fixes.rows_affected, color="#4f81bd"); ax[1].invert_yaxis()
ax[1].set_xscale("symlog"); ax[1].set_title("Rows FIXED and kept (log scale)")
plt.tight_layout(); plt.savefig("../docs/charts/q5_data_quality.png", dpi=150); plt.show()

dq = q("SELECT * FROM v_q5_provider_data_quality WHERE rows_rejected > 0 "
       "ORDER BY rows_rejected DESC FETCH FIRST 10 ROWS ONLY")
display(dq)
""")

md("## Question 1 — Which providers and payment methods are cheapest on the Rwanda and East African corridors?")
code("""
ch = q("SELECT corridor_code, channel, avg_total_cost_pct, quotes FROM v_q1_channel_costs "
       "WHERE is_rwanda_corridor = 'Y'")
pivot = ch.pivot(index="corridor_code", columns="channel", values="avg_total_cost_pct").reindex(RW)
ax = pivot.plot(kind="bar", rot=0, color={"BANK": "#4f81bd", "CASH": "#9bbb59",
                                         "MOBILE_MONEY": "#f79646", "CARD": "#8064a2", "OTHER": "#999999"})
ax.axhline(3, ls="--", color="k", lw=1); ax.text(4.35, 3.4, "SDG target 3%", ha="right")
ax.set_ylabel("Average total cost (% of amount)"); ax.set_xlabel("Corridor"); ax.legend(title="Channel")
ax.set_title("Rwanda corridors, last 4 quarters: cost by channel")
plt.tight_layout(); plt.savefig("../docs/charts/q1_channels.png", dpi=150); plt.show()

ea = q("SELECT channel, ROUND(AVG(avg_total_cost_pct),2) AS avg_cost, SUM(quotes) AS quotes "
       "FROM v_q1_channel_costs GROUP BY channel ORDER BY avg_cost")
display(ea)

best = q("SELECT corridor_code, provider_name, channel, avg_total_cost_pct FROM v_q1_cheapest_providers "
         "WHERE is_rwanda_corridor = 'Y' AND cost_rank <= 3 ORDER BY corridor_code, cost_rank")
display(best)
""")

md("## Question 2 — How have fees and FX markups changed quarter over quarter into Africa?")
code("""
af = q("SELECT * FROM v_q2_africa_quarterly ORDER BY period_index")
fig, ax = plt.subplots()
ax.plot(af.period_code, af.avg_total_cost_pct, marker="o", label="Total cost %")
ax.plot(af.period_code, af.avg_fee_pct, marker=".", label="Fee %")
ax.plot(af.period_code, af.avg_fx_margin_pct, marker=".", label="FX margin %")
ax.set_xticks(range(0, len(af), 4)); ax.set_xticklabels(af.period_code[::4])
ax.set_ylabel("% of amount sent"); ax.legend(); ax.set_title("Sending money to Sub-Saharan Africa, average per quarter")
plt.tight_layout(); plt.savefig("../docs/charts/q2_africa_trend.png", dpi=150); plt.show()

rw = q("SELECT corridor_code, period_code, period_index, avg_total_cost_pct FROM v_q2_corridor_quarterly "
       "WHERE is_rwanda_corridor = 'Y' ORDER BY period_index")
p = rw.pivot(index="period_code", columns="corridor_code", values="avg_total_cost_pct")
ax = p.plot(marker=".")
ax.set_ylabel("Average total cost %"); ax.set_title("Rwanda corridors per quarter")
plt.tight_layout(); plt.savefig("../docs/charts/q2_rwanda_trend.png", dpi=150); plt.show()
display(af.tail(6))
""")

md("## Question 3 — Which corridors are most volatile and break the 8% FX-spread threshold most often?")
code("""
vol = q("SELECT * FROM v_q3_corridor_volatility ORDER BY volatility_rank FETCH FIRST 15 ROWS ONLY")
fig, ax = plt.subplots(figsize=(11, 5))
colors = ["#c0504d" if r == "Y" else ("#f79646" if e == "Y" else "#4f81bd")
          for r, e in zip(vol.is_rwanda_corridor, vol.is_east_africa)]
ax.barh(vol.corridor_code, vol.volatility_stddev, color=colors); ax.invert_yaxis()
for i, s in enumerate(vol.high_cost_share_pct):
    ax.text(vol.volatility_stddev.iloc[i] + .2, i, f"{s}% HIGH_COST", va="center", fontsize=8)
ax.set_xlabel("Std. deviation of quarterly average cost (points)")
ax.set_title("15 most volatile corridors (red = Rwanda, orange = East Africa)")
plt.tight_layout(); plt.savefig("../docs/charts/q3_volatility.png", dpi=150); plt.show()

region = q("SELECT dest_region, ROUND(SUM(high_cost_quotes)/SUM(quotes)*100,2) AS high_cost_share_pct "
           "FROM v_q3_corridor_volatility WHERE dest_region IS NOT NULL GROUP BY dest_region ORDER BY 2 DESC")
display(region)
display(q("SELECT corridor_code, volatility_stddev, high_cost_share_pct, volatility_rank "
          "FROM v_q3_corridor_volatility WHERE is_rwanda_corridor = 'Y' ORDER BY volatility_rank"))
""")

md("""
## Question 4 — Prediction: total cost for the next two quarters, and when to send

The prediction is made **inside the database** by `forecast_pkg` (06_forecast_pkg.sql):
two methods per corridor, compared by their error on the last 4 known quarters (backtest).
Below we (a) show the comparison, (b) re-calculate the backtest in Python with NumPy to
check the PL/SQL result, and (c) plot the Rwanda corridors with their forecast.
""")
code("""
display(q("SELECT * FROM v_q4_method_comparison"))

# (b) independent check of the backtest in Python
series = q("SELECT corridor_code, period_index, avg_total_cost_pct FROM v_q2_corridor_quarterly "
           "WHERE corridor_code IN ('RWAKEN','GBRRWA','CANRWA','KENRWA','TZARWA') ORDER BY period_index")
check = []
for c, s in series.groupby("corridor_code"):
    x = (s.period_index - s.period_index.min()).to_numpy(float); y = s.avg_total_cost_pct.to_numpy(float); n = len(y)
    b, a = np.polyfit(x[:n-4], y[:n-4], 1)
    mae_lin = np.mean(np.abs(a + b * x[n-4:] - y[n-4:]))
    mae_ma = np.mean([abs(y[k-4:k].mean() - y[k]) for k in range(n-4, n)])
    check.append((c, round(mae_lin, 3), round(mae_ma, 3)))
check = pd.DataFrame(check, columns=["corridor_code", "python_mae_linear", "python_mae_ma"])
plsql = q("SELECT c.corridor_code, f.method, MAX(f.backtest_mae) mae FROM forecasts f "
          "JOIN corridors c ON c.corridor_id = f.corridor_id WHERE c.is_rwanda_corridor='Y' "
          "GROUP BY c.corridor_code, f.method").pivot(index="corridor_code", columns="method", values="mae")
display(check.set_index("corridor_code").join(plsql))
""")
code("""
win = q("SELECT * FROM v_q4_forecast_window WHERE is_rwanda_corridor = 'Y'")
display(win)

fig, axes = plt.subplots(1, 5, figsize=(18, 4), sharey=False)
for ax, c in zip(axes, RW):
    s = series[series.corridor_code == c]
    ax.plot(s.period_index, s.avg_total_cost_pct, marker=".", label="actual")
    f = q("SELECT f.target_period, f.method, f.predicted_cost_pct FROM forecasts f JOIN corridors c "
          "ON c.corridor_id = f.corridor_id WHERE c.corridor_code = :c ORDER BY f.target_period", c=c)
    for m, mk in (("LINEAR", "s"), ("MOVING_AVG", "^")):
        ff = f[f.method == m]
        idx = [int(p[:4]) * 4 + int(p[5]) for p in ff.target_period]
        ax.plot(idx, ff.predicted_cost_pct, mk + "--", label=m)
    ax.set_title(c); ax.set_xticks([])
axes[0].legend(fontsize=8); axes[0].set_ylabel("Total cost %")
plt.suptitle("Rwanda corridors: actual quarterly cost (2016-2025) and forecast for the next 2 quarters")
plt.tight_layout(); plt.savefig("../docs/charts/q4_forecast.png", dpi=150); plt.show()
""")

md("## Three findings from the real data")
code("""
rwy = q("SELECT corridor_code, SUBSTR(period_code,1,4) yr, ROUND(AVG(avg_total_cost_pct),2) cost "
        "FROM v_q2_corridor_quarterly WHERE is_rwanda_corridor='Y' GROUP BY corridor_code, SUBSTR(period_code,1,4)")
t = rwy.pivot(index="yr", columns="corridor_code", values="cost")
print("FINDING 1 - Sending money OUT of Rwanda got much more expensive, while money coming IN got cheaper.")
for c in RW:
    print(f"   {c}: {t[c].iloc[0]}% in {t.index[0]}  ->  {t[c].iloc[-1]}% in {t.index[-1]}")

print()
print("FINDING 2 - The channel matters more than the provider brand on East African corridors (last 4 quarters):")
for r in ea.itertuples():
    print(f"   {r.channel:13s} average {r.avg_cost}%  ({r.quotes} quotes)")

print()
print("FINDING 3 - Sub-Saharan Africa has the largest share of HIGH_COST (FX margin > 8%) quotes:")
for r in region.itertuples():
    print(f"   {r.dest_region:30s} {r.high_cost_share_pct}%")
""")

md("""
## Ask your system (AI)

`ai_helper.ask()` connects as the **read-only user `remit_ai`**, which can only `SELECT` from the question
views. The local model writes one SQL query, Python checks it (SELECT only, allowed views only), Oracle runs it,
and the model answers **only** from the returned rows. Two safety nets stop invented information:
when no rows come back, the answer is "the data does not contain this" (the model is not asked); and every
number in the model's answer is checked against the rows - if one is not in the data, the system shows the
data rows themselves instead of the model's sentence.
""")
code("""
import ai_helper
schema = ai_helper.schema_text()       # columns of the allowed views, read from Oracle
print(schema[:800], "...")
""")
code("""
questions = [
    "Which provider is the cheapest from the United Kingdom to Rwanda right now?",
    "Is mobile money cheaper than cash when sending from Rwanda to Kenya?",
    "Which 3 corridors are the most volatile?",
    "What is the forecast cost for Tanzania to Rwanda next quarter and what is the advice?",
    "How many rows were rejected as duplicates?",
    "What is the exchange rate of Bitcoin today?",     # not in the data -> must say so
]
for question in questions:
    res = ai_helper.ask(question, schema)
    print("Q:", question)
    print("SQL:", res["sql"])
    print("A:", res["answer"])
    print("   (every number checked against the data)" if res["checked"]
          else "   (model answer replaced by the data rows: it contained a number not in the data)")
    print("-" * 100)
""")
code("""
# The AI user cannot change data - Oracle itself refuses:
try:
    with oracledb.connect(user="remit_ai", password="RemitAI2026", dsn=DSN) as c2:
        c2.cursor().execute("DELETE FROM remit_app.audit_log")
except oracledb.DatabaseError as e:
    print("Blocked by Oracle:", str(e).split(chr(10))[0])
""")

nb = {"cells": cells,
      "metadata": {"kernelspec": {"display_name": "Python 3", "language": "python", "name": "python3"},
                   "language_info": {"name": "python"}},
      "nbformat": 4, "nbformat_minor": 4}
out = os.path.join(os.path.dirname(__file__), "..", "notebook", "analysis.ipynb")
with open(out, "w", encoding="utf-8") as f:
    json.dump(nb, f, indent=1)
print("written", out)
