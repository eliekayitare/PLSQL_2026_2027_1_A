"""Phase 6 Part C: reads the Q1-Q5 views and saves one PNG chart per question.
Run from the coldchain-watch folder:  python python/make_charts.py
Output: docs/charts/q1_...png to q5_...png  (and the 3 findings printed on screen)."""
import os
import oracledb
import matplotlib
matplotlib.use("Agg")                      # draw to files, no window needed
import matplotlib.pyplot as plt
from dotenv import load_dotenv

load_dotenv()
OUT = os.path.join("docs", "charts")
os.makedirs(OUT, exist_ok=True)

BLUE, ORANGE, GREY, RED = "#2a6fb0", "#e08a1e", "#8a8f98", "#c0392b"

conn = oracledb.connect(
    user=os.getenv("DB_USER", "coldchain"),
    password=os.getenv("DB_PASSWORD", "ColdChain#2026"),
    dsn=os.getenv("DB_DSN", "localhost:1521/XEPDB1"),
)
cur = conn.cursor()

def rows(sql):
    cur.execute(sql)
    return cur.fetchall()

def clean(ax, title, xlabel="", ylabel=""):
    ax.set_title(title, loc="left", fontsize=13, fontweight="bold")
    ax.set_xlabel(xlabel); ax.set_ylabel(ylabel)
    for s in ("top", "right"):
        ax.spines[s].set_visible(False)
    ax.grid(axis="y", alpha=0.25)
    ax.set_axisbelow(True)

def save(fig, name):
    fig.tight_layout()
    fig.savefig(os.path.join(OUT, name), dpi=150)
    plt.close(fig)
    print("saved", os.path.join(OUT, name))

# ---------- Q1: breach % by produce ----------
q1 = rows("SELECT produce_name, breach_pct, breaches, readings FROM v_q1_breach_by_produce ORDER BY breach_pct DESC")
fig, ax = plt.subplots(figsize=(7, 4.2))
names = [r[0] for r in q1]; vals = [float(r[1]) for r in q1]
bars = ax.bar(names, vals, color=[RED] + [BLUE] * (len(q1) - 1), width=0.5)
for b, r in zip(bars, q1):
    ax.text(b.get_x() + b.get_width() / 2, b.get_height() + 0.3,
            f"{r[1]}%  ({r[2]}/{r[3]})", ha="center", fontsize=10)
clean(ax, "Q1  Share of readings above the limit, by produce", "", "% of readings in breach")
save(fig, "q1_breach_by_produce.png")

# ---------- Q2: stage severity ----------
q2 = rows("SELECT stage, breaches, total_excess_c FROM v_q2_stage_severity ORDER BY total_excess_c DESC")
fig, ax = plt.subplots(figsize=(7, 4.2))
names = [r[0] for r in q2]; vals = [float(r[2]) for r in q2]
bars = ax.bar(names, vals, color=[RED] + [BLUE] * (len(q2) - 1), width=0.5)
for b, r in zip(bars, q2):
    ax.text(b.get_x() + b.get_width() / 2, b.get_height() + 1,
            f"{r[2]} C  ({r[1]} breaches)", ha="center", fontsize=10)
clean(ax, "Q2  Severity by stage (total degrees above the limit)", "", "total excess (degrees C)")
save(fig, "q2_stage_severity.png")

# ---------- Q3: heat by hour per district ----------
q3 = rows("SELECT district_name, hour_of_day, avg_temp_c FROM v_q3_district_hour_heat ORDER BY district_name, hour_of_day")
fig, ax = plt.subplots(figsize=(8, 4.5))
colors = {}
palette = [BLUE, ORANGE, "#3a9d6b", GREY]
for r in q3:
    colors.setdefault(r[0], palette[len(colors) % 4])
for d in colors:
    xs = [r[1] for r in q3 if r[0] == d]; ys = [float(r[2]) for r in q3 if r[0] == d]
    ax.plot(xs, ys, label=d, color=colors[d], linewidth=2)
ax.axhline(25, color=GREY, linestyle="--", linewidth=1)
ax.text(0.2, 25.2, "25 C = heat-risk line", fontsize=9, color=GREY)
ax.set_xticks(range(0, 24, 2))
clean(ax, "Q3  Average temperature by hour of day (2024-2025)", "hour of day", "average temperature (C)")
ax.legend(frameon=False)
save(fig, "q3_heat_by_hour.png")

# ---------- Q4: handler compliance ----------
q4 = rows("SELECT username, score_pct FROM v_q4_handler_compliance ORDER BY score_pct")
fig, ax = plt.subplots(figsize=(7.5, 4.2))
names = [r[0] for r in q4]; vals = [float(r[1]) for r in q4]
bars = ax.barh(names, vals, color=[RED if v < 70 else BLUE for v in vals], height=0.55)
for b, v in zip(bars, vals):
    ax.text(v + 0.8, b.get_y() + b.get_height() / 2, f"{v}%", va="center", fontsize=10)
ax.axvline(70, color=GREY, linestyle="--", linewidth=1)
ax.text(70.5, -0.7, "70% = flagged below", fontsize=9, color=GREY)
ax.set_xlim(0, 112)
clean(ax, "Q4  Compliance score by handler", "compliance %", "")
ax.grid(axis="x", alpha=0.25); ax.grid(axis="y", alpha=0)
save(fig, "q4_handler_compliance.png")

# ---------- Q5: method error + prediction ----------
q5 = rows("SELECT district_name, method, mae_c FROM v_q5_next_day_prediction ORDER BY district_name, method")
dists = sorted({r[0] for r in q5})
fig, ax = plt.subplots(figsize=(8, 4.5))
w = 0.35
for i, (m, c) in enumerate((("MOVING_AVG", BLUE), ("LINEAR_REG", ORANGE))):
    ys = [float(next(r[2] for r in q5 if r[0] == d and r[1] == m)) for d in dists]
    xs = [k + (i - 0.5) * w for k in range(len(dists))]
    bars = ax.bar(xs, ys, w * 0.9, label=m.replace("_", " ").title(), color=c)
    for b, y in zip(bars, ys):
        ax.text(b.get_x() + b.get_width() / 2, y + 0.02, f"{y:.2f}", ha="center", fontsize=9)
ax.set_xticks(range(len(dists))); ax.set_xticklabels(dists)
clean(ax, "Q5  Prediction error per method (smaller is better)", "", "mean absolute error (C)")
ax.legend(frameon=False)
save(fig, "q5_prediction_error.png")

# ---------- the 3 findings ----------
top = rows("SELECT produce_name, breach_pct FROM v_q1_breach_by_produce ORDER BY breach_pct DESC FETCH FIRST 1 ROWS ONLY")[0]
st = rows("SELECT stage, breaches, total_excess_c FROM v_q2_stage_severity ORDER BY total_excess_c DESC FETCH FIRST 1 ROWS ONLY")[0]
tot = rows("SELECT SUM(breaches), SUM(total_excess_c) FROM v_q2_stage_severity")[0]
hot = rows("SELECT district_name, MIN(hour_of_day), MAX(hour_of_day) FROM v_q3_district_hour_heat WHERE heat_risk='HIGH' GROUP BY district_name ORDER BY COUNT(*) DESC FETCH FIRST 1 ROWS ONLY")
low = rows("SELECT username, score_pct FROM v_q4_handler_compliance ORDER BY score_pct FETCH FIRST 1 ROWS ONLY")[0]
print("\n===== 3 FINDINGS FOR THE DEMO =====")
print(f"1. {top[0]} is the most vulnerable produce: {top[1]}% of its readings were above the limit.")
print(f"2. {st[0]} is the most severe stage: {st[1]} of {tot[0]} breaches and {st[2]} of {tot[1]} degrees of excess.")
if hot:
    print(f"3. {hot[0][0]} has the hottest hours ({hot[0][1]}:00-{hot[0][2]}:00 HIGH risk); handler {low[0]} has the lowest compliance ({low[1]}%) and is flagged.")
else:
    print(f"3. Handler {low[0]} has the lowest compliance ({low[1]}%) and is flagged for review.")
conn.close()
