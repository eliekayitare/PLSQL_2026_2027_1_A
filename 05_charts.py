# ==========================================================
# 05_charts.py : Olist Reporting Charts
# ==========================================================

from getpass import getpass
from pathlib import Path

import matplotlib

matplotlib.use("Agg")

import matplotlib.dates as mdates
import matplotlib.pyplot as plt
import oracledb

output_dir = Path(__file__).resolve().parent / "charts"
output_dir.mkdir(exist_ok=True)

with oracledb.connect(
    user="shop_user",
    password=getpass("Oracle password: "),
    dsn="localhost:1521/XEPDB1",
) as connection:
    with connection.cursor() as cursor:
        cursor.execute("""
            SELECT delivery_month, delivered_orders, late_pct
            FROM v_market_delivery_monthly
            ORDER BY delivery_month
        """)
        monthly = cursor.fetchall()

        cursor.execute("""
            SELECT seller_id, total_brl
            FROM v_seller_penalty_totals
            ORDER BY total_brl DESC, seller_id
            FETCH FIRST 10 ROWS ONLY
        """)
        top_sellers = cursor.fetchall()

        cursor.execute("""
            SELECT delay_group, reviewed_orders, mean_review_score
            FROM v_region_review_delays
            WHERE shipping_state = :state
            ORDER BY CASE delay_group
                WHEN 'On time' THEN 0
                WHEN '1-3 days late' THEN 1
                WHEN '4-7 days late' THEN 2
                ELSE 3
            END
        """, state="AL")
        reviews = cursor.fetchall()

months, volumes, late_rates = zip(*monthly)
fig, (rate_ax, volume_ax) = plt.subplots(
    2, 1, sharex=True, figsize=(10, 6), layout="constrained"
)
rate_ax.plot(months, late_rates, marker="o", color="#a33c24")
rate_ax.set(title="Marketplace delivery performance", ylabel="Late deliveries (%)")
rate_ax.set_ylim(0, 105)
rate_ax.grid(axis="y", alpha=0.25)
volume_ax.bar(months, volumes, width=22, color="#467586")
volume_ax.set_ylabel("Delivered orders")
volume_ax.xaxis.set_major_locator(mdates.MonthLocator(interval=3))
volume_ax.xaxis.set_major_formatter(mdates.DateFormatter("%b %Y"))
fig.savefig(output_dir / "monthly_delivery_performance.png", dpi=160)
plt.close(fig)

fig, ax = plt.subplots(figsize=(9, 5), layout="constrained")
ax.barh(
    [seller_id[:12] for seller_id, _ in top_sellers],
    [float(total) for _, total in top_sellers],
    color="#467586",
)
ax.invert_yaxis()
ax.set(
    title="Top 10 sellers by total assessed penalties",
    xlabel="Penalty amount (BRL)",
    ylabel="Seller ID prefix",
)
fig.savefig(output_dir / "top_seller_penalties.png", dpi=160)
plt.close(fig)

groups, review_counts, scores = zip(*reviews)
fig, ax = plt.subplots(figsize=(9, 4.5), layout="constrained")
bars = ax.bar(groups, scores, color="#467586")
ax.bar_label(
    bars, labels=[f"{score:.2f} (n={count})"
                  for score, count in zip(scores, review_counts)], padding=4
)
ax.set(
    title="Review scores by delivery delay in Alagoas (AL)",
    ylabel="Mean review score out of 5",
    ylim=(0, 5.5),
)
fig.savefig(output_dir / "alagoas_reviews_by_delay.png", dpi=160)
plt.close(fig)

print(f"Saved 3 charts to {output_dir}")