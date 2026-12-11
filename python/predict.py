"""Prediction: average donations PER DAY in each of the next 3 months, for each ABO group (A, B, AB, O).
Three methods are compared on the same test period (the last 12 complete months):
  MOVING_AVG_3M      average of the last 3 months (flat forecast)
  SEASONAL_NAIVE     the same month one year earlier
  LINEAR_REGRESSION  straight-line trend on the last 36 training months
The method with the lowest MAE (mean absolute error, in donations per day) is used for each group, refitted on
all months. Results go to the database; then pkg_forecast.raise_forecast_alerts warns the officers when the next
month is expected to be far below the usual level.

  python python/predict.py
"""
import numpy as np
import pandas as pd
from db import get_conn, call_proc

TEST_MONTHS = 12
HORIZON = 3
GROUPS = ["A", "B", "AB", "O"]


def moving_avg(train, h):
    return np.repeat(np.mean(train[-3:]), h)


def seasonal_naive(train, h):
    # assumes at least 12 months of history; caller checks that
    return np.array([train[len(train) - 12 + (k % 12)] for k in range(h)])


def linear(train, h):
    t = train[-36:]
    x = np.arange(len(t))
    slope, intercept = np.polyfit(x, t, 1)
    return np.maximum(intercept + slope * np.arange(len(t), len(t) + h), 0)


METHODS = {
    "MOVING_AVG_3M":     moving_avg,
    "SEASONAL_NAIVE":    seasonal_naive,
    "LINEAR_REGRESSION": linear,
}


def main():
    conn = get_conn()
    cur = conn.cursor()
    cur.execute("""SELECT month_start, abo_group, avg_daily_donations, days_counted
                     FROM v_monthly_donations WHERE abo_group <> 'ALL' ORDER BY month_start""")
    df = pd.DataFrame(cur.fetchall(), columns=["month_start", "abo_group", "avg_daily", "days"])
    if df.empty:
        raise SystemExit("No data in daily_donations yet: run load_staging.py --run first.")

    df["month_start"] = pd.to_datetime(df["month_start"])
    df["avg_daily"] = df["avg_daily"].astype(float)

    cur.execute("DELETE FROM forecast_eval")
    cur.execute("DELETE FROM donation_forecast")

    for g in GROUPS:
        d = df[df["abo_group"] == g].set_index("month_start")
        if d.empty:
            continue
        d = d[d["days"] >= 28]                     # drop an incomplete last month
        months = pd.date_range(d.index.min(), d.index.max(), freq="MS")
        # a month with no valid day repeats the previous one
        s = d["avg_daily"].reindex(months).ffill().bfill().values
        print(f"  group {g}: {len(s)} months of history")

        if len(s) < TEST_MONTHS + 24:
            print(f"  group {g}: skipped (not enough history)")
            continue

        train, test = s[:-TEST_MONTHS], s[-TEST_MONTHS:]

        maes = {}
        for name, fn in METHODS.items():
            pred = fn(train, TEST_MONTHS)
            maes[name] = float(np.mean(np.abs(pred - test)))

        for name, mae in maes.items():
            cur.execute("""INSERT INTO forecast_eval (abo_group, method, test_months, mae)
                           VALUES (:1, :2, :3, :4)""", [g, name, TEST_MONTHS, round(mae, 2)])

        best = min(maes, key=maes.get)
        pred = METHODS[best](s, HORIZON)           # refit on ALL months, then forecast
        usual = float(np.mean(s[-12:]))

        for k in range(HORIZON):
            fm = (months[-1] + pd.DateOffset(months=k + 1)).to_pydatetime()
            cur.execute("""INSERT INTO donation_forecast
                           (abo_group, forecast_month, predicted_avg_daily, historical_avg_daily, method)
                           VALUES (:1, :2, :3, :4, :5)""",
                        [g, fm, round(float(pred[k]), 1), round(usual, 1), best])

        print(f"  {g:>2}: MAE " + ", ".join(f"{n}={m:.1f}" for n, m in maes.items()) + f"  -> use {best}")

    conn.commit()

    cur.execute("SELECT user_id FROM app_users WHERE username = 'officer_grace'")
    row = cur.fetchone()
    if row is None:
        raise SystemExit("Seed users first (sql/03_seed_reference.sql).")
    _, lines = call_proc(conn, "pkg_forecast.raise_forecast_alerts", [row[0]])
    print("\n".join(lines))


if __name__ == "__main__":
    # run from repo root: python python/predict.py
    main()