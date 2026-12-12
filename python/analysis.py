# %% [markdown]
# Rwanda Blood Bank - Data Analysis
# This notebook looks at blood availability, donor eligibility and donation trends.
# The Malaysian donation records are used for historical analysis, while the
# blood bank database provides information about local donors, stock and requests.

# %%
import pandas as pd
import matplotlib.pyplot as plt
from db import get_conn

plt.style.use("ggplot")   # default matplotlib colors are too loud for a report

conn = get_conn()


# small helper so I don't retype cursor boilerplate every cell
def q(sql):
    cur = conn.cursor()
    cur.execute(sql)
    rows = cur.fetchall()
    cols = [c[0].lower() for c in cur.description]
    cur.close()
    return pd.DataFrame(rows, columns=cols)


# %% 1. Blood stock situation
# Compare available units with the minimum critical level.
# This is what hospitals ask about first, so it goes at the top.

stock_data = q("""
    SELECT *
    FROM v_stock_by_type
    ORDER BY blood_type
""")

ax = stock_data.plot(
    kind="bar",
    x="blood_type",
    y=["units_available", "critical_level"],
    figsize=(9, 5)
)
ax.set_title("Available Blood Units and Critical Levels")
ax.set_xlabel("Blood type")
ax.set_ylabel("Number of units")
plt.tight_layout()
plt.show()


# %% 2. Donors who can currently donate

eligible_donors = q("""
    SELECT blood_type, COUNT(*) AS donor_count
    FROM v_eligible_donors
    GROUP BY blood_type
    ORDER BY blood_type
""")

plt.figure(figsize=(8, 5))
plt.bar(
    eligible_donors["blood_type"],
    eligible_donors["donor_count"]
)
plt.title("Number of Eligible Donors by Blood Type")
plt.xlabel("Blood type")
plt.ylabel("Eligible donors")
plt.tight_layout()
plt.show()


# %% 3. Blood types receiving the most requests

request_data = q("""
    SELECT *
    FROM v_request_demand
    ORDER BY requests DESC
""")

request_data.sort_values("requests").plot(
    x="blood_type",
    y="requests",
    kind="barh",
    legend=False,
    figsize=(8, 5),
    title="Blood Request Demand"
)
plt.xlabel("Number of requests")
plt.ylabel("Blood type")
plt.tight_layout()
plt.show()


# %% 4. Expired blood units and request fulfilment
# Two small reports - just print them, no chart needed.

expired_units = q("""
    SELECT *
    FROM v_expired_last_quarter
""")

fulfilment = q("""
    SELECT *
    FROM v_fulfillment_time
""")

print("Expired blood units - previous quarter")
print(expired_units.to_string(index=False))

print("\nRequest fulfilment information")
print(fulfilment.to_string(index=False))


# %% 5. Annual donation trend
# Historical records help show whether donation activity is increasing or falling.

annual_data = q("""
    SELECT year, total_donations, avg_daily_donations
    FROM v_yearly_donations
    WHERE abo_group = 'ALL'
    ORDER BY year
""")

plt.figure(figsize=(10, 5))
plt.plot(
    annual_data["year"],
    annual_data["avg_daily_donations"],
    marker="o",
    linewidth=2
)
plt.title("Average Daily Blood Donations Over the Years")
plt.xlabel("Year")
plt.ylabel("Average daily donations")
plt.tight_layout()
plt.show()

print(annual_data.to_string(index=False))


# %% 6. Donation activity during the week

weekday_data = q("""
    SELECT weekday_no, weekday, avg_daily_donations
    FROM v_weekday_donations
    ORDER BY weekday_no
""")

plt.figure(figsize=(9, 5))
plt.bar(
    weekday_data["weekday"],
    weekday_data["avg_daily_donations"]
)
plt.title("Average Donations on Different Weekdays")
plt.xlabel("Day of the week")
plt.ylabel("Average daily donations")
plt.xticks(rotation=30)
plt.tight_layout()
plt.show()

print(weekday_data.to_string(index=False))


# %% 7. Contribution of each blood group

group_data = q("""
    SELECT abo_group, total_donations, share_pct
    FROM v_group_share
    ORDER BY share_pct DESC
""")

plt.figure(figsize=(7, 7))   # pie charts look cramped smaller than this
plt.pie(
    group_data["share_pct"],
    labels=group_data["abo_group"],
    autopct="%1.1f%%",
    startangle=90
)
plt.title("Percentage Contribution by ABO Blood Group")
plt.axis("equal")
plt.show()

print(group_data.to_string(index=False))


# %% 8. Monthly donation patterns
# Check whether some months generally record more donations than others.

monthly_data = q("""
    SELECT month_start, avg_daily_donations
    FROM v_monthly_donations
    WHERE abo_group = 'ALL'
""")

# month_start sometimes comes back as a string depending on driver version
monthly_data["month_start"] = pd.to_datetime(monthly_data["month_start"])

month_summary = (
    monthly_data
    .groupby(monthly_data["month_start"].dt.month)["avg_daily_donations"]
    .mean()
)

month_summary.index = [
    "Jan", "Feb", "Mar", "Apr", "May", "Jun",
    "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"
]

month_summary.plot(
    kind="bar",
    figsize=(10, 5),
    title="Average Daily Donations by Month"
)
plt.xlabel("Month")
plt.ylabel("Average daily donations")
plt.tight_layout()
plt.show()


# %% 9. Checking whether donation totals are consistent
# The dataset has its own "ALL" total; this confirms the 4 groups add up to it.

quality_check = q("""
    SELECT COUNT(*) AS days_not_matching
    FROM v_total_check
""")

print("Data consistency check:")
print(quality_check.to_string(index=False))


# %% 10. Forecasting donations for blood group O
# Compare historical donation figures with the available forecast.

blood_group = "O"

history = q(f"""
    SELECT month_start, avg_daily_donations
    FROM v_monthly_donations
    WHERE abo_group = '{blood_group}'
    ORDER BY month_start
""")

prediction = q(f"""
    SELECT forecast_month, predicted_avg_daily
    FROM v_forecast_latest
    WHERE abo_group = '{blood_group}'
    ORDER BY forecast_month
""")

history["month_start"] = pd.to_datetime(history["month_start"])
prediction["forecast_month"] = pd.to_datetime(prediction["forecast_month"])

plt.figure(figsize=(11, 5))

plt.plot(
    history["month_start"],
    history["avg_daily_donations"],
    label="Historical donations",
    marker="."
)

plt.plot(
    prediction["forecast_month"],
    prediction["predicted_avg_daily"],
    label="Predicted donations",
    linestyle="--",
    marker="o"
)

plt.title(f"Donation Forecast for Blood Group {blood_group}")
plt.xlabel("Month")
plt.ylabel("Average daily donations")
plt.legend()
plt.tight_layout()
plt.show()


# Review how accurate the forecasts have been.

forecast_results = q("""
    SELECT *
    FROM v_forecast_eval
    ORDER BY abo_group, mae
""")

print("\nForecast evaluation results:")
print(forecast_results.to_string(index=False))

# notebook session - no need to close the connection, Jupyter reruns will reuse it