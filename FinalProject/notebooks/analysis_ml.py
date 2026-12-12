import os
import json
import urllib.request
import numpy as np
import pandas as pd
import matplotlib.pyplot as plt
import oracledb

ORACLE_DSN = os.getenv("ORACLE_DSN", "localhost:1521/xepdb1")
APP_USER = os.getenv("ORACLE_APP_USER", "clinic_appointment")
APP_PASSWORD = os.getenv("ORACLE_APP_PASSWORD", "ClinicAppt2026")

AI_USER = os.getenv("ORACLE_AI_USER", "clinic_ai_reader")
AI_PASSWORD = os.getenv("ORACLE_AI_PASSWORD", "ReadOnlyAi2026")

OLLAMA_URL = os.getenv("OLLAMA_URL", "http://localhost:11434/api/generate")
OLLAMA_MODEL = os.getenv("OLLAMA_MODEL", "llama3.2")

BASE_DIR = os.path.dirname(os.path.abspath(__file__))
OUT_DIR = os.path.join(BASE_DIR, "charts")
os.makedirs(OUT_DIR, exist_ok=True)


def connect_db(user: str, password: str):
    return oracledb.connect(user=user, password=password, dsn=ORACLE_DSN)


def fetch_df(conn, sql: str, params: dict | None = None) -> pd.DataFrame:
    with conn.cursor() as cur:
        cur.execute(sql, params or {})
        cols = [col[0] for col in cur.description]
        rows = cur.fetchall()
    return pd.DataFrame(rows, columns=cols)


def build_charts():
    with connect_db(APP_USER, APP_PASSWORD) as conn:
        df_lead = fetch_df(conn, "SELECT * FROM vw_noshow_by_leadtime")
        df_sms = fetch_df(conn, "SELECT * FROM vw_sms_impact_by_age")
        df_hot = fetch_df(
            conn, "SELECT * FROM vw_neighborhood_hotspots FETCH FIRST 10 ROWS ONLY"
        )

    plt.figure(figsize=(8, 4.5))
    plt.bar(df_lead["LEAD_TIME_BUCKET"], df_lead["NOSHOW_RATE_PCT"], color="#2b6cb0")
    plt.title("No-Show Rate (%) by Booking Lead-Time Bucket")
    plt.xlabel("Lead-Time Bucket")
    plt.ylabel("No-Show Rate (%)")
    plt.xticks(rotation=15)
    plt.tight_layout()
    plt.savefig(os.path.join(OUT_DIR, "01_leadtime_noshow.png"), dpi=150)
    plt.close()

    piv_sms = df_sms.pivot(
        index="AGE_GROUP", columns="SMS_STATUS", values="NOSHOW_RATE_PCT"
    )
    piv_sms.plot(kind="bar", figsize=(8, 4.5))
    plt.title("No-Show Rate (%) by Age Group and SMS Reminder")
    plt.xlabel("Age Group")
    plt.ylabel("No-Show Rate (%)")
    plt.xticks(rotation=15)
    plt.tight_layout()
    plt.savefig(os.path.join(OUT_DIR, "02_sms_by_age.png"), dpi=150)
    plt.close()

    plt.figure(figsize=(9, 4.5))
    plt.barh(
        df_hot["NEIGHBORHOOD_NAME"][::-1],
        df_hot["LOST_DOCTOR_HOURS"][::-1],
        color="#c53030",
    )
    plt.title("Top Neighborhoods by Estimated Lost Doctor Hours")
    plt.xlabel("Lost Doctor Hours")
    plt.ylabel("Neighborhood")
    plt.tight_layout()
    plt.savefig(os.path.join(OUT_DIR, "03_lost_doctor_hours.png"), dpi=150)
    plt.close()

    print("Saved charts to:", OUT_DIR)
    print("\n--- Lead-Time View ---")
    print(df_lead.to_string(index=False))
    print("\n--- SMS by Age View ---")
    print(df_sms.to_string(index=False))
    print("\n--- Top Hotspots View ---")
    print(df_hot.to_string(index=False))

    return {"lead": df_lead, "sms": df_sms, "hotspots": df_hot}


def run_predictions(test_weeks: int = 8, ma_window: int = 3):
    bucket_sql = """
        SELECT
            TRUNC(a.appointment_date, 'IW') AS week_start,
            CASE
                WHEN a.lead_time_days = 0 THEN 'SAME_DAY'
                WHEN a.lead_time_days BETWEEN 1 AND 7 THEN '1_TO_7_DAYS'
                WHEN a.lead_time_days BETWEEN 8 AND 30 THEN '8_TO_30_DAYS'
                ELSE 'OVER_30_DAYS'
            END AS lead_time_bucket,
            ROUND(SUM(CASE WHEN a.status = 'NO_SHOW' THEN 1 ELSE 0 END) * 100.0 / COUNT(*), 2) AS noshow_rate_pct
        FROM appointments a
        JOIN patients p ON a.patient_id = p.patient_id
        WHERE p.kaggle_patient_ref IS NOT NULL
          AND a.status IN ('COMPLETED', 'NO_SHOW')
        GROUP BY
            TRUNC(a.appointment_date, 'IW'),
            CASE
                WHEN a.lead_time_days = 0 THEN 'SAME_DAY'
                WHEN a.lead_time_days BETWEEN 1 AND 7 THEN '1_TO_7_DAYS'
                WHEN a.lead_time_days BETWEEN 8 AND 30 THEN '8_TO_30_DAYS'
                ELSE 'OVER_30_DAYS'
            END
        HAVING COUNT(*) >= 30
        ORDER BY lead_time_bucket, week_start
    """

    with connect_db(APP_USER, APP_PASSWORD) as conn:
        df_all = fetch_df(conn, bucket_sql)

    df_all["WEEK_START"] = pd.to_datetime(df_all["WEEK_START"])
    rows = []
    summary_stats = []

    for bucket, df_b in df_all.groupby("LEAD_TIME_BUCKET"):
        df_b = df_b.sort_values("WEEK_START").reset_index(drop=True)
        y = df_b["NOSHOW_RATE_PCT"].astype(float).to_numpy()
        n = len(y)

        actual_test = min(test_weeks, max(1, n - ma_window - 1))
        if n <= ma_window + 1:
            continue

        split = n - actual_test
        ma_preds, lr_preds = [], []
        actuals = y[split:]
        weeks = df_b["WEEK_START"].iloc[split:]

        for i in range(split, n):
            ma_val = float(np.mean(y[i - ma_window : i]))
            ma_preds.append(np.clip(ma_val, 0.0, 100.0))

            x_hist = np.arange(i, dtype=float)
            slope, intercept = np.polyfit(x_hist, y[:i], 1)
            lr_val = float(intercept + slope * i)
            lr_preds.append(np.clip(lr_val, 0.0, 100.0))

        ma_preds = np.array(ma_preds)
        lr_preds = np.array(lr_preds)

        ma_mae = float(np.mean(np.abs(actuals - ma_preds)))
        lr_mae = float(np.mean(np.abs(actuals - lr_preds)))
        best_model = "LINEAR_REGRESSION" if lr_mae <= ma_mae else "MOVING_AVERAGE"

        next_week = df_b["WEEK_START"].iloc[-1] + pd.Timedelta(weeks=1)
        current_week = pd.Timestamp.now().to_period("W").start_time

        if best_model == "LINEAR_REGRESSION":
            x_all = np.arange(n, dtype=float)
            slope, intercept = np.polyfit(x_all, y, 1)
            next_val = float(np.clip(intercept + slope * n, 0.0, 100.0))
        else:
            next_val = float(np.clip(np.mean(y[-ma_window:]), 0.0, 100.0))

        for wk, act, m_p, l_p in zip(weeks, actuals, ma_preds, lr_preds):
            rows.append((None, bucket, "MOVING_AVERAGE", wk.to_pydatetime(), round(float(m_p), 2), round(float(act), 2)))
            rows.append((None, bucket, "LINEAR_REGRESSION", wk.to_pydatetime(), round(float(l_p), 2), round(float(act), 2)))

        rows.append((None, bucket, best_model, next_week.to_pydatetime(), round(next_val, 2), None))
        rows.append((None, bucket, best_model, current_week.to_pydatetime(), round(next_val, 2), None))

        summary_stats.append({
            "bucket": bucket,
            "ma_mae": round(ma_mae, 2),
            "lr_mae": round(lr_mae, 2),
            "best_model": best_model,
            "forecast_pct": round(next_val, 2),
        })

    with connect_db(APP_USER, APP_PASSWORD) as conn:
        with conn.cursor() as cur:
            cur.execute("DELETE FROM noshow_predictions")
            cur.executemany(
                """
                INSERT INTO noshow_predictions (
                    neighborhood_id, lead_time_bucket, model_used,
                    predicted_for_week, predicted_noshow_rate, actual_noshow_rate
                ) VALUES (:1, :2, :3, :4, :5, :6)
                """,
                rows,
            )
        conn.commit()

    df_summary = pd.DataFrame(summary_stats)
    print("\n--- Prediction Model Comparison ---")
    print(df_summary.to_string(index=False))
    return df_summary


VIEW_QUERIES = {
    "vw_noshow_by_leadtime": "SELECT * FROM CLINIC_APPOINTMENT.vw_noshow_by_leadtime",
    "vw_sms_impact_by_age": "SELECT * FROM CLINIC_APPOINTMENT.vw_sms_impact_by_age",
    "vw_neighborhood_hotspots": "SELECT * FROM CLINIC_APPOINTMENT.vw_neighborhood_hotspots FETCH FIRST 5 ROWS ONLY",
    "vw_weekly_noshow_series": "SELECT * FROM CLINIC_APPOINTMENT.vw_weekly_noshow_series ORDER BY WEEK_START DESC FETCH FIRST 5 ROWS ONLY",
    "vw_model_comparison": "SELECT * FROM CLINIC_APPOINTMENT.vw_model_comparison",
}

UNAVAILABLE_TERMS = [
    "doctor", "physician", "price", "fee", "cost", "payment",
    "insurance", "medication", "drug", "diagnosis", "symptom"
]


def ask_system(question: str, use_ollama: bool = True) -> str:
    q_low = question.lower()
    if any(term in q_low for term in UNAVAILABLE_TERMS):
        return (
            "The available views do not contain that information. "
            "I can only answer questions about booking lead-time buckets, age groups, "
            "SMS reminder status, neighborhoods, weekly no-show rates, and prediction models."
        )

    data = {}
    with connect_db(AI_USER, AI_PASSWORD) as conn:
        for view_name, sql in VIEW_QUERIES.items():
            df_v = fetch_df(conn, sql)
            data[view_name] = df_v.to_dict(orient="records")

    if not use_ollama:
        return json.dumps(
            {"question": question, "views_used": list(VIEW_QUERIES.keys()), "data": data},
            indent=2,
            default=str,
        )

    prompt = (
        "Answer concisely using ONLY the JSON data from Oracle views below.\n"
        "Never invent facts or numbers. Mention which view name(s) you used.\n"
        "If the answer is not in the data, state clearly that the data does not have it.\n\n"
        f"Question: {question}\n"
        f"Data: {json.dumps(data, default=str)}"
    )
    payload = json.dumps({"model": OLLAMA_MODEL, "prompt": prompt, "stream": False}).encode("utf-8")
    req = urllib.request.Request(OLLAMA_URL, data=payload, headers={"Content-Type": "application/json"})
    with urllib.request.urlopen(req, timeout=240) as resp:
        result = json.loads(resp.read().decode("utf-8"))
        return result.get("response", "No response from Ollama.")


if __name__ == "__main__":
    build_charts()
    run_predictions()
