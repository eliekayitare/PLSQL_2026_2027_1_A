import oracledb
import pandas as pd
import numpy as np
from sklearn.linear_model import LinearRegression
from sklearn.metrics import mean_absolute_error

# Connect 
connection = oracledb.connect(
    user="lecturer",
    password="AUCA2025", 
    dsn="localhost:1521/XEPDB1" 
)

# 1. Pull 
print("Pulling data from Oracle...")
df = pd.read_sql("""
    SELECT reading_date, rainfall_mm 
    FROM rainfall_readings 
    WHERE district_id = 1 
    ORDER BY reading_date
""", con=connection)

# Aggregate to monthly averages
df['reading_date'] = pd.to_datetime(df['READING_DATE'])
df['month'] = df['reading_date'].dt.to_period('M')
monthly_df = df.groupby('month')['RAINFALL_MM'].mean().reset_index()
monthly_df['time_index'] = np.arange(len(monthly_df))

# Prepare data for ML
X = monthly_df[['time_index']].values
y = monthly_df['RAINFALL_MM'].values

# Split 
X_train, X_test = X[:-12], X[-12:]
y_train, y_test = y[:-12], y[-12:]

# 2. Method 1:
moving_avg_preds = []
for i in range(len(y_test)):
    prev_months = y_train[-3:] if i == 0 else y[-12+i-3:-12+i]
    moving_avg_preds.append(np.mean(prev_months))

# 3. Method 2: Linear Regression
model = LinearRegression()
model.fit(X_train, y_train)
reg_preds = model.predict(X_test)

# 4. Compare Errors (Mean Absolute Error)
mae_ma = mean_absolute_error(y_test, moving_avg_preds)
mae_reg = mean_absolute_error(y_test, reg_preds)

print(f"\nPrediction Model Comparison (Next 12 Months):")
print(f"Moving Average MAE: {mae_ma:.2f} mm")
print(f"Linear Regression MAE: {mae_reg:.2f} mm")
print(f"Winner: {'Linear Regression' if mae_reg < mae_ma else 'Moving Average'}")

# 5. Predict the next 3 months
next_months_X = np.array([[len(monthly_df) + i] for i in range(1, 4)])
future_preds = model.predict(next_months_X)

# 6. Save predictions 
cursor = connection.cursor()
print("\nSaving predictions to Oracle...")

last_date = pd.to_datetime(monthly_df['month'].astype(str).max())

for i, pred_rain in enumerate(future_preds):
    pred_date = (last_date + pd.DateOffset(months=i+1)).strftime('%Y-%m-%d')
    
    cursor.execute("""
        INSERT INTO predictions (district_id, prediction_date, predicted_rainfall, method_used)
        VALUES (:1, TO_DATE(:2, 'YYYY-MM-DD'), :3, :4)
    """, [1, pred_date, round(pred_rain, 2), 'Linear Regression'])

connection.commit()
cursor.close()
connection.close()

print("Predictions successfully saved to Oracle table 'predictions'!")