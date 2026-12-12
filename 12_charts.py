import oracledb
import pandas as pd
import matplotlib.pyplot as plt
import seaborn as sns

# Set style for the charts
sns.set_theme(style="whitegrid")

# Connect to Oracle
connection = oracledb.connect(
    user="lecturer",
    password="AUCA2025", 
    dsn="localhost:1521/XEPDB1" 
)

# ==========================================
# CHART 1: Heavy Rain Days per Province (2024)
# ==========================================
df1 = pd.read_sql("""
    SELECT province_name, SUM(heavy_rain_days) as total_days
    FROM v_heavy_rain_days
    WHERE rain_year = 2024
    GROUP BY province_name
""", con=connection)

plt.figure(figsize=(10, 6))
sns.barplot(data=df1, x='PROVINCE_NAME', y='TOTAL_DAYS', palette='Blues_d')
plt.title('Total Heavy Rain Days (>= 50mm) by Province in 2024')
plt.xlabel('Province')
plt.ylabel('Number of Days')
plt.xticks(rotation=45)
plt.tight_layout()
plt.savefig('chart1_heavy_rain.png')
plt.close()
print("Chart 1 generated.")

# ==========================================
# CHART 2: Monthly Rainfall Trends
# ==========================================
df2 = pd.read_sql("""
    SELECT rain_month, province_name, avg_rainfall
    FROM v_monthly_rainfall
    ORDER BY rain_month
""", con=connection)

plt.figure(figsize=(12, 6))
sns.lineplot(data=df2, x='RAIN_MONTH', y='AVG_RAINFALL', hue='PROVINCE_NAME', marker='o')
plt.title('Average Monthly Rainfall by Province (2000-2025)')
plt.xlabel('Month (1 = Jan, 12 = Dec)')
plt.ylabel('Average Rainfall (mm)')
plt.xticks(range(1, 13))
plt.legend(title='Province', bbox_to_anchor=(1.05, 1), loc='upper left')
plt.tight_layout()
plt.savefig('chart2_monthly_trends.png')
plt.close()
print("Chart 2 generated.")

# ==========================================
# CHART 3: District Rainfall Comparison (Kigali)
# ==========================================
df3 = pd.read_sql("""
    SELECT district_name, AVG(rainfall_mm) as avg_rain
    FROM rainfall_readings r
    JOIN districts d ON r.district_id = d.district_id
    JOIN provinces p ON d.province_id = p.province_id
    WHERE p.province_name = 'Kigali City'
    GROUP BY district_name
""", con=connection)

plt.figure(figsize=(8, 5))
sns.barplot(data=df3, x='DISTRICT_NAME', y='AVG_RAIN', palette='Oranges_d')
plt.title('Average Daily Rainfall in Kigali City Districts')
plt.xlabel('District')
plt.ylabel('Average Daily Rainfall (mm)')
plt.tight_layout()
plt.savefig('chart3_kigali_districts.png')
plt.close()
print("Chart 3 generated.")

connection.close()
print("All charts saved successfully!")