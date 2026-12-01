"""
ColdChain Watch - Phase 2, Step 2: copy the raw CSV into WEATHER_STAGING.

Rules of this step:
  * NOTHING is cleaned or changed here. Every value goes in as plain text, exactly as downloaded.
  * One row is added to LOAD_RUNS (who ran it, when). All staging rows carry that load_run_id.
  * Cleaning happens in the next step, inside the database, with PL/SQL.

Run (from the coldchain-watch folder, with .venv active), ONCE:
    python python\\load_staging.py
"""
import csv
import os

import oracledb
from dotenv import load_dotenv

CSV_FILE = os.path.join("data", "raw", "open_meteo_hourly_2024_2025.csv")
ADMIN_USERNAME = "admin_nicole"
BATCH_SIZE = 5000

INSERT_STG = """
    INSERT INTO weather_staging (load_run_id, raw_district, raw_time, raw_temp, raw_humidity)
    VALUES (:1, :2, :3, :4, :5)
"""


def read_csv_rows(path):
    """Read the CSV and return rows as plain text (empty cell -> None, i.e. NULL)."""
    rows = []
    with open(path, newline="", encoding="utf-8") as f:
        reader = csv.reader(f)
        next(reader)  # skip header line
        for r in reader:
            rows.append([(c if c != "" else None) for c in r[:4]])
    return rows


def main():
    load_dotenv()
    if not os.path.exists(CSV_FILE):
        raise SystemExit(f"File not found: {CSV_FILE}. Run download_weather.py first.")

    rows = read_csv_rows(CSV_FILE)
    print(f"Read {len(rows):,} rows from {CSV_FILE}")

    conn = oracledb.connect(
        user=os.getenv("DB_USER", "coldchain"),
        password=os.getenv("DB_PASSWORD", "ColdChain#2026"),
        dsn=os.getenv("DB_DSN", "localhost:1521/XEPDB1"),
    )
    cur = conn.cursor()

    cur.execute("SELECT user_id FROM app_users WHERE username = :u", u=ADMIN_USERNAME)
    found = cur.fetchone()
    if not found:
        raise SystemExit(f"User {ADMIN_USERNAME} not found. Run sql/02_data_load/01_seed_admin.sql first.")
    admin_id = found[0]

    # one row in LOAD_RUNS for this load
    new_id = cur.var(oracledb.NUMBER)
    cur.execute(
        "INSERT INTO load_runs (run_by) VALUES (:u) RETURNING load_run_id INTO :id",
        u=admin_id, id=new_id,
    )
    load_run_id = int(new_id.getvalue()[0])
    print(f"Created load run number {load_run_id} (run by {ADMIN_USERNAME})")

    # copy rows into staging in batches
    done = 0
    for i in range(0, len(rows), BATCH_SIZE):
        batch = [[load_run_id] + r for r in rows[i:i + BATCH_SIZE]]
        cur.executemany(INSERT_STG, batch)
        done += len(batch)
        print(f"   inserted {done:,} / {len(rows):,}")

    cur.execute("UPDATE load_runs SET rows_read = :n WHERE load_run_id = :id", n=len(rows), id=load_run_id)
    conn.commit()

    cur.execute("SELECT COUNT(*) FROM weather_staging WHERE load_run_id = :id", id=load_run_id)
    print("-" * 50)
    print(f"DONE. Rows now in WEATHER_STAGING for load run {load_run_id}: {cur.fetchone()[0]:,}")
    conn.close()


if __name__ == "__main__":
    main()
