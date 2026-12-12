# ==========================================================
# 05_forecast.py : Compare Monthly Late-Delivery Forecasts
# ==========================================================

import csv
from getpass import getpass
from pathlib import Path
from statistics import mean

import oracledb

ALERT_THRESHOLD_PCT = 10.0
output_path = Path(__file__).resolve().parent / "forecast_backtest.csv"

with oracledb.connect(
    user="shop_user",
    password=getpass("Oracle password: "),
    dsn="localhost:1521/XEPDB1",
) as connection:
    with connection.cursor() as cursor:
        cursor.execute("""
            SELECT delivery_month, 100 * late_orders / delivered_orders AS late_rate
            FROM v_market_delivery_monthly
            WHERE delivery_month >= DATE '2017-12-01'
              AND delivery_month < DATE '2018-09-01'
            ORDER BY delivery_month
        """)
        rows = cursor.fetchall()

expected_months = ["2017-12"] + [f"2018-{month:02d}" for month in range(1, 9)]
actual_months = [month.strftime("%Y-%m") for month, _ in rows]

if actual_months != expected_months:
    raise SystemExit("Expected one row per month from December 2017 to August 2018.")

rates = [float(rate) for _, rate in rows]
results = []
previous_errors = []
average_errors = []

for index in range(3, len(rates)):
    actual = rates[index]
    previous = rates[index - 1]
    average = mean(rates[index - 3:index])
    previous_error = abs(actual - previous)
    average_error = abs(actual - average)

    previous_errors.append(previous_error)
    average_errors.append(average_error)
    results.append([
        actual_months[index],
        f"{actual:.2f}",
        f"{previous:.2f}",
        f"{average:.2f}",
        f"{previous_error:.2f}",
        f"{average_error:.2f}",
    ])

with output_path.open("w", encoding="utf-8", newline="") as file:
    writer = csv.writer(file)
    writer.writerow([
        "month", "actual_pct", "previous_month_pct", "three_month_average_pct",
        "previous_month_error_pp", "three_month_average_error_pp",
    ])
    writer.writerows(results)

previous_mae = mean(previous_errors)
average_mae = mean(average_errors)

print(f"Previous month MAE:      {previous_mae:.2f} percentage points")
print(f"Three-month average MAE: {average_mae:.2f} percentage points")

if previous_mae <= average_mae:
    selected_method = "Previous month"
    forecast = rates[-1]
else:
    selected_method = "Three-month average"
    forecast = mean(rates[-3:])

print(f"Selected method: {selected_method}")
print(f"September 2018 forecast using data through August: {forecast:.2f}%")

if forecast >= ALERT_THRESHOLD_PCT:
    print(f"DEMO ALERT: Forecast meets or exceeds {ALERT_THRESHOLD_PCT:.0f}% late.")
else:
    print(f"Forecast is below the {ALERT_THRESHOLD_PCT:.0f}% demo alert threshold.")

print(f"Saved monthly predictions and errors to {output_path}")