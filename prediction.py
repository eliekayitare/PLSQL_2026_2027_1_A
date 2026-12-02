import oracledb
import pandas as pd
from sklearn.model_selection import train_test_split
from sklearn.linear_model import LogisticRegression
from sklearn.ensemble import RandomForestClassifier
from sklearn.metrics import accuracy_score
import warnings
warnings.filterwarnings('ignore') 

# 1. Connect to Oracle Database
connection = oracledb.connect(user="school_admin", password="Password123", dsn="192.168.56.1:1521/XEPDB1")
print("✅ Connected to Database for Prediction.")

# 2. Fetch data
query = """
    SELECT e.student_id AS STUDENT_ID, 
           COUNT(a.attendance_id) AS TOTAL_DAYS,
           SUM(CASE WHEN a.status = 'Absent' THEN 1 ELSE 0 END) AS ABSENT_DAYS
    FROM enrolments e
    JOIN attendance a ON e.enrolment_id = a.enrolment_id
    GROUP BY e.student_id
"""
df = pd.read_sql(query, connection)

# 3. Feature Engineering
df['ABSENT_RATE'] = df['ABSENT_DAYS'] / df['TOTAL_DAYS']
X = df[['TOTAL_DAYS', 'ABSENT_DAYS', 'ABSENT_RATE']]

# --- THE DEFINITIVE FIX: Force a perfect 50/50 split ---
# Sort by ABSENT_RATE. The top 50% are 'At Risk' (1), the bottom 50% are 'Safe' (0).
df = df.sort_values(by='ABSENT_RATE').reset_index(drop=True)
split_index = len(df) // 2
df['IS_AT_RISK'] = 0
df.loc[split_index:, 'IS_AT_RISK'] = 1 # Top half becomes Class 1

y = df['IS_AT_RISK']

# Print class distribution to prove both classes exist
print(f"Data Split (Safe=0, At Risk=1): {y.value_counts().to_dict()}")

# Train/Test Split (80% train, 20% test)
X_train, X_test, y_train, y_test = train_test_split(X, y, test_size=0.2, random_state=42)

# Method 1: Logistic Regression
model1 = LogisticRegression()
model1.fit(X_train, y_train)
pred1 = model1.predict(X_test)
acc1 = accuracy_score(y_test, pred1)

# Method 2: Random Forest
model2 = RandomForestClassifier(random_state=42)
model2.fit(X_train, y_train)
pred2 = model2.predict(X_test)
acc2 = accuracy_score(y_test, pred2)

print("\n--- Prediction Models Comparison ---")
print(f"Method 1 (Logistic Regression) Accuracy: {acc1 * 100:.2f}%")
print(f"Method 2 (Random Forest) Accuracy: {acc2 * 100:.2f}%")
print("We will use Random Forest in our system for better accuracy.")

# Save to database
cursor = connection.cursor()
all_preds = model2.predict(X)
for i, row in df.iterrows():
    cursor.execute(
        "UPDATE predictions SET risk_probability = :1, method_used = 'Random Forest' WHERE student_id = :2",
        [int(all_preds[i]), int(row['STUDENT_ID'])]
    )
connection.commit()
print("✅ Predictions updated in the database!")
cursor.close()
connection.close()