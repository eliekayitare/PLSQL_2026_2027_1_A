"""Load the REAL data: Malaysia MOH "Daily Blood Donations by Blood Group" (data.gov.my, CC BY 4.0).
Step 1 (this script): download the CSV and copy it, untouched and as text, into STG_DAILY_RAW.
Step 2 (PL/SQL): pkg_load.run_load validates it into DAILY_DONATIONS and keeps rejects with the reason.

  python python/load_staging.py --run              # download (if needed) + load staging + run the PL/SQL load
  python python/load_staging.py path/to/file.csv   # use a file you already have (columns: date,blood_type,donations)
  python python/load_staging.py --download         # force a fresh download
"""
import os
import sys
import pandas as pd
import requests
from db import ROOT, get_conn, call_proc

URL = "https://storage.data.gov.my/healthcare/blood_donations.csv"
DEFAULT = os.path.join(ROOT, "data", "blood_donations.csv")


def main():
    args = [a for a in sys.argv[1:] if not a.startswith("--")]
    path = args[0] if args else DEFAULT

    if not args and ("--download" in sys.argv or not os.path.exists(path)):
        print("Downloading", URL)
        r = requests.get(URL, timeout=120)
        r.raise_for_status()
        print(f"  got {len(r.content) / 1e6:.1f} MB")
        os.makedirs(os.path.dirname(path), exist_ok=True)
        open(path, "wb").write(r.content)

    df = pd.read_csv(path, dtype=str, keep_default_na=False, encoding="utf-8-sig")
    missing = {"date", "blood_type", "donations"} - set(df.columns)
    if missing:
        sys.exit(f"CSV is missing columns {missing}; found {list(df.columns)}")
    print(f"CSV: {len(df):,} rows. Series: {df['blood_type'].value_counts().to_dict()}")

    rows = [[(str(v).strip()[:200] or None) for v in (d, b, n)]
            for d, b, n in zip(df["date"], df["blood_type"], df["donations"])]

    conn = get_conn()
    cur = conn.cursor()
    # TRUNCATE auto-commits (Oracle DDL). The inserts are committed below in one go.
    cur.execute("TRUNCATE TABLE stg_daily_raw")
    sql = "INSERT INTO stg_daily_raw (raw_date, raw_blood_type, raw_donations) VALUES (:1, :2, :3)"
    for i in range(0, len(rows), 5000):
        cur.executemany(sql, rows[i:i + 5000])
    conn.commit()

    cur.execute("SELECT COUNT(*) FROM stg_daily_raw")
    print(f"Loaded {cur.fetchone()[0]:,} raw rows into STG_DAILY_RAW.")

    if "--run" in sys.argv:
        cur.execute("SELECT user_id FROM app_users WHERE username = 'officer_grace'")
        row = cur.fetchone()
        if row is None:
            sys.exit("Seed users first (sql/03_seed_reference.sql).")
        _, lines = call_proc(conn, "pkg_load.run_load", [row[0]])
        print("\n".join(lines))


if __name__ == "__main__":
    main()