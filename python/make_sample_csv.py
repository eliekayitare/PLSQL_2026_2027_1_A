"""PIPELINE TEST ONLY. Writes a SYNTHETIC dirty file in the same format as the real MOH CSV
(date,blood_type,donations) so you can test the reject paths of pkg_load before/besides the real load.
It is NOT real data and must NOT be what you submit.

  python python/make_sample_csv.py          ->  data/sample_dirty_daily.csv
  python python/load_staging.py data/sample_dirty_daily.csv --run
"""
import csv
import datetime as dt
import os
import random

random.seed(1)
OUT = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), "data", "sample_dirty_daily.csv")
BASE = {"A": 280, "B": 330, "AB": 70, "O": 520}
rows = []
day = dt.date(2015, 1, 1)
while day <= dt.date(2024, 12, 31):
    vals = {g: max(0, int(random.gauss(m, m * 0.15))) for g, m in BASE.items()}
    for g, v in vals.items():
        rows.append([day.isoformat(), g, v])
    rows.append([day.isoformat(), "all", sum(vals.values())])
    day += dt.timedelta(days=1)
n = len(rows)
for i in random.sample(range(n), 60): rows[i][2] = 0                              # zero days
for i in random.sample(range(n), 25): rows[i][2] = int(rows[i][2]) * 12 + 800      # extreme spikes
for i in random.sample(range(n), 40): rows[i][0] = ""                              # missing date
for i in random.sample(range(n), 40): rows[i][0] = "31-31-2020"                    # bad date
for i in random.sample(range(n), 40): rows[i][0] = "2031-01-05"                    # future date
for i in random.sample(range(n), 80): rows[i][0] = dt.date.fromisoformat(rows[i][0]).strftime("%d/%m/%Y") if rows[i][0][:2] == "20" else rows[i][0]
for i in random.sample(range(n), 40): rows[i][1] = random.choice(["Z", "AB+", "", "unknown"])
for i in random.sample(range(n), 30): rows[i][1] = " " + rows[i][1].lower() if rows[i][1] in BASE else rows[i][1]
for i in random.sample(range(n), 40): rows[i][2] = -abs(int(rows[i][2]) if str(rows[i][2]).lstrip("-").isdigit() else 5)
for i in random.sample(range(n), 40): rows[i][2] = random.choice(["abc", "", "12.5"])
rows += random.sample(rows, 150)                                                   # exact duplicates
random.shuffle(rows)
os.makedirs(os.path.dirname(OUT), exist_ok=True)
with open(OUT, "w", newline="", encoding="utf-8") as f:
    w = csv.writer(f)
    w.writerow(["date", "blood_type", "donations"])
    w.writerows(rows)
print(len(rows), "rows written to", OUT, "(SYNTHETIC, for testing only)")
