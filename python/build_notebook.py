"""Builds python/analysis.ipynb (answers, charts, findings, forecast comparison).

    python python/build_notebook.py
    python -m jupyter nbconvert --to notebook --execute --inplace python/analysis.ipynb
"""
import nbformat as nbf
from pathlib import Path

nb = nbf.v4.new_notebook()
md = lambda s: nbf.v4.new_markdown_cell(s.strip())
code = lambda s: nbf.v4.new_code_cell(s.strip())

nb.cells = [
md("""
# Consumer Complaint Resolution System - answers, charts and prediction
**26591 Rutaro Ngabonziza Didace - INSY 8311 Final Project**

This notebook reads **only from the CCRS views** in Oracle (`v_q1_*` ... `v_q5_*`,
`v_forecast_latest`, `load_*`). All business rules, cleaning and the forecast itself run in
PL/SQL; Python only draws the charts and double-checks the forecast.

Data: CFPB Consumer Complaint Database (Kaggle *Consumer Complaints*), a reproducible
`ORA_HASH` sample of about 1 in 39 rows, Dec 2011 - 2017.
"""),
code("""
import os
import oracledb, pandas as pd, numpy as np
import matplotlib.pyplot as plt
from pathlib import Path

DSN  = os.getenv("CCRS_DSN",  "localhost:1521/XEPDB1")
USER = os.getenv("CCRS_USER", "ccrs")
PWD  = os.getenv("CCRS_PWD",  "Ccrs2026")
con = oracledb.connect(user=USER, password=PWD, dsn=DSN)

def q(sql, **binds):
    df = pd.read_sql(sql, con, params=binds or None)
    df.columns = [c.lower() for c in df.columns]
    return df

CHARTS = Path("../docs/charts"); CHARTS.mkdir(parents=True, exist_ok=True)
# validated categorical palette (slots 1-3) + text inks
BLUE, ORANGE, AQUA = "#257de0", "#f47230", "#00b894"
INK, INK2, GRID = "#191919", "#666666", "#e6e6e6"
plt.rcParams.update({"figure.dpi": 110, "axes.edgecolor": INK2, "axes.labelcolor": INK2,
                     "xtick.color": INK2, "ytick.color": INK2, "axes.spines.top": False,
                     "axes.spines.right": False, "font.size": 10, "axes.titlesize": 12,
                     "axes.titlecolor": INK, "axes.grid": True, "grid.color": GRID,
                     "grid.linewidth": 0.8, "axes.axisbelow": True})

def hbar(df, label, value, title, fname, xlabel="Complaints", fmt="{:,.0f}"):
    df = df.iloc[::-1]
    fig, ax = plt.subplots(figsize=(9, 0.42 * len(df) + 1))
    ax.barh(df[label], df[value], color=BLUE, height=0.7)
    ax.grid(axis="y", visible=False)
    for y, v in enumerate(df[value]):
        ax.text(v, y, " " + fmt.format(v), va="center", color=INK, fontsize=9)
    ax.set_title(title, loc="left"); ax.set_xlabel(xlabel)
    fig.tight_layout(); fig.savefig(CHARTS / fname, bbox_inches="tight"); plt.show()

overview = q("select count(*) total, min(date_received) first_day, max(date_received) last_day "
             "from complaints where source = 'HISTORICAL'")
overview
"""),
md("## Data cleaning: what was loaded and what was rejected"),
code("""
run = q("select * from load_runs where status = 'DONE' order by run_id desc fetch first 1 rows only")
issues = q("select issue_code, action_taken, rows_affected, decision from load_issue_log "
           "where run_id = :r order by action_taken, rows_affected desc", r=int(run.run_id[0]))
display(run[["run_id", "rows_in_file", "rows_staged", "rows_loaded", "rows_rejected"]])
pd.set_option("display.max_colwidth", 120)
issues
"""),
md("## Q1 - Which products and issues receive the most complaints?"),
code("""
prod = q("select product, complaints, pct_of_all from v_q1_products order by complaints desc")
hbar(prod, "product", "complaints", "Complaints by product", "q1_products.png")
top_issues = q("select issue, product, complaints from v_q1_product_issues "
               "order by complaints desc fetch first 10 rows only")
top_issues["label"] = top_issues.issue.str.slice(0, 45) + "  (" + top_issues["product"].str.slice(0, 18) + ")"
hbar(top_issues, "label", "complaints", "Top 10 issues", "q1_issues.png")
"""),
md("## Q2 - Which companies receive the most complaints, and which answer late most often?"),
code("""
comp = q("select company, complaints, late_responses, late_pct from v_q2_companies "
         "order by complaints desc fetch first 10 rows only")
hbar(comp, "company", "complaints", "Top 10 companies by complaints", "q2_companies.png")
late = q("select company, complaints, late_responses, late_pct from v_q2_companies "
         "where complaints >= 50 order by late_pct desc nulls last fetch first 10 rows only")
hbar(late, "company", "late_pct", "Highest share of late answers (companies with 50+ complaints)",
     "q2_late.png", xlabel="% of answers that were late", fmt="{:.1f}%")
late
"""),
md("## Q3 - Which states have the most complaints?"),
code("""
st = q("select state_code || ' ' || state_name state, complaints, pct_of_all from v_q3_states "
       "where state_code <> '??' order by complaints desc fetch first 15 rows only")
hbar(st, "state", "complaints", "Top 15 states by complaints", "q3_states.png")
"""),
md("""
## Q4 - How many complaints arrive each month, and how many are expected next month?

The prediction is made **in PL/SQL** (`ccrs_forecast.run_forecast`): method A is a 3-month
moving average, method B a least-squares linear trend over 24 months. Both are backtested on
the last 6 real months; the one with the smaller mean absolute error (MAE) is used, and
trigger `trg_forecasts_alert` warns the admins if it is above the officers' capacity.
Below, Python recomputes both methods independently to check the PL/SQL numbers.
"""),
code("""
monthly = q("select month_start, complaints from v_q4_monthly where month_start < date '2018-01-01' order by 1")
fc = q("select target_month, method, predicted, actual, is_backtest, is_chosen from forecasts "
       "where run_id = (select max(run_id) from forecast_runs) order by target_month, method")
runinfo = q("select * from forecast_runs order by run_id desc fetch first 1 rows only")
last_actual = runinfo.last_actual_month[0]
series = monthly[monthly.month_start <= last_actual].reset_index(drop=True)

# independent Python check of both methods
y = series.complaints.to_numpy(float)
def ma(end, k=3):  return y[end-k+1:end+1].mean()
def lt(end, n=24):
    n = min(n, end + 1); x = np.arange(end - n + 1, end + 1)
    b, a = np.polyfit(x, y[x], 1); return max(a + b * (end + 1), 0)
B = 6; idx = range(len(y) - B, len(y))
py_ma = [ma(t - 1) for t in idx]; py_lt = [lt(t - 1) for t in idx]
mae = lambda p: np.mean(np.abs(np.array(p) - y[list(idx)]))
check = pd.DataFrame({"method": ["MOVING_AVG", "LINEAR_TREND"],
                      "python_mae": [round(mae(py_ma), 2), round(mae(py_lt), 2)],
                      "plsql_mae": [runinfo.ma_mae[0], runinfo.lt_mae[0]],
                      "python_next": [round(ma(len(y) - 1), 1), round(lt(len(y) - 1), 1)],
                      "plsql_next": [fc[(fc.is_backtest == 'N') & (fc.method == m)].predicted.iloc[0]
                                     for m in ["MOVING_AVG", "LINEAR_TREND"]]})
check
"""),
code("""
bt = fc[fc.is_backtest == 'Y'].pivot(index="target_month", columns="method", values="predicted")
nxt = fc[fc.is_backtest == 'N'].set_index("method")
tail = series.tail(30)
fig, ax = plt.subplots(figsize=(10, 4.2))
ax.plot(tail.month_start, tail.complaints, color=BLUE, lw=2, label="Actual")
ends = {m: nxt.loc[m, "predicted"] for m in ["MOVING_AVG", "LINEAR_TREND"]}
hi = max(ends, key=ends.get)                  # keep the two end labels apart
for m, col, ls, name in [("MOVING_AVG", ORANGE, "--", "Moving average (3 mo)"),
                         ("LINEAR_TREND", AQUA, ":", "Linear trend (24 mo)")]:
    xs = list(bt.index) + [nxt.loc[m, "target_month"]]
    ys = list(bt[m]) + [nxt.loc[m, "predicted"]]
    ax.plot(xs, ys, color=col, lw=2, ls=ls, marker="o", ms=4, label=name)
    ax.annotate(f"{name}: {ys[-1]:.0f}", (xs[-1], ys[-1]), xytext=(6, 9 if m == hi else -9),
                textcoords="offset points", va="center", color=INK, fontsize=9)
ax.axvline(last_actual, color=INK2, lw=0.8, ls="-")
ax.text(last_actual, ax.get_ylim()[1], " last real month", color=INK2, fontsize=8, va="top")
ax.set_title(f"Monthly complaints, backtest and forecast for {pd.Timestamp(runinfo.target_month[0]):%b %Y}", loc="left")
ax.set_ylabel("Complaints in sample"); ax.legend(frameon=False, loc="upper left")
fig.tight_layout(); fig.savefig(CHARTS / "q4_forecast.png", bbox_inches="tight"); plt.show()
runinfo[["last_actual_month", "target_month", "ma_mae", "lt_mae", "chosen_method", "capacity"]]
"""),
code("""
fig, ax = plt.subplots(figsize=(10, 3.6))
ax.plot(series.month_start, series.complaints, color=BLUE, lw=2)
ax.set_title("Complaints per month, whole period (sample)", loc="left"); ax.set_ylabel("Complaints")
fig.tight_layout(); fig.savefig(CHARTS / "q4_monthly.png", bbox_inches="tight"); plt.show()
"""),
md("## Q5 - Which complaints are overdue or unassigned right now? (live complaints)"),
code("q('select * from v_q5_attention order by overdue desc, days_open desc')"),
md("## Findings (computed from the data)"),
code("""
f = []
p1 = prod.iloc[0]
f.append(f"1. {p1['product']} is the most complained-about product: {p1.complaints:,} complaints, "
         f"{p1.pct_of_all}% of all. The top 3 products make up {prod.pct_of_all.head(3).sum():.1f}%.")
c1 = comp.iloc[0]; top3 = comp.complaints.head(3).sum() / prod.complaints.sum() * 100
f.append(f"2. {c1.company} receives the most complaints ({c1.complaints:,}); the top 3 companies receive "
         f"{top3:.1f}% of all complaints.")
lt1 = late.iloc[0]; overall_late = q("select round(100*avg(case when timely='N' then 1 else 0 end),2) p "
                                      "from complaints where timely is not null").p[0]
f.append(f"3. Overall {overall_late}% of company answers were late; the worst large company, {lt1.company}, "
         f"answered {lt1.late_pct}% of its {lt1.complaints:,} complaints late "
         f"({lt1.late_pct / overall_late:.1f}x the average).")
s1 = st.iloc[0]
f.append(f"4. {s1.state} has the most complaints ({s1.complaints:,}, {s1.pct_of_all}%); the top 3 states hold "
         f"{st.pct_of_all.head(3).sum():.1f}%.")
yr = series.assign(y=series.month_start.dt.year).groupby("y").complaints.sum()
full = yr[(yr.index > yr.index.min()) & (yr.index < yr.index.max())]
f.append(f"5. Volume grew from {full.iloc[0]:,} complaints in {full.index[0]} to {full.iloc[-1]:,} in "
         f"{full.index[-1]} ({(full.iloc[-1]/full.iloc[0]-1)*100:+.0f}%). The chosen forecast method is "
         f"{runinfo.chosen_method[0]} (MAE {min(runinfo.ma_mae[0], runinfo.lt_mae[0])}).")
print("\\n".join(f))
"""),
]
nb.metadata["kernelspec"] = {"name": "python3", "display_name": "Python 3", "language": "python"}
out = Path(__file__).with_name("analysis.ipynb")
nbf.write(nb, out)
print("wrote", out)
