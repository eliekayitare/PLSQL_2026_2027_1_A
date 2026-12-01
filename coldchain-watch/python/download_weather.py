"""
ColdChain Watch - Phase 2, Step 1: download real hourly weather from Open-Meteo.

What it does
  1. Reads the 4 districts (name, latitude, longitude) from YOUR database.
  2. Calls the Open-Meteo Historical Weather API once per district (2024-01-01 to 2025-12-31).
  3. Saves everything, untouched, to data/raw/open_meteo_hourly_2024_2025.csv
     (raw text: empty cell = value missing in the source).

Run (from the coldchain-watch folder, with .venv active):
    python python\\download_weather.py
Uses only the Python standard library for the web call (no extra packages).
"""
import csv
import json
import os
import time
import urllib.error
import urllib.parse
import urllib.request

import oracledb
from dotenv import load_dotenv

API = "https://archive-api.open-meteo.com/v1/archive"
START, END = "2024-01-01", "2025-12-31"
OUT_FILE = os.path.join("data", "raw", "open_meteo_hourly_2024_2025.csv")


def build_url(lat, lon):
    params = {
        "latitude": lat,
        "longitude": lon,
        "start_date": START,
        "end_date": END,
        "hourly": "temperature_2m,relative_humidity_2m",
        "timezone": "Africa/Kigali",
    }
    return API + "?" + urllib.parse.urlencode(params)


def fetch_json(url, tries=4):
    """Call the API; wait and retry if the server says 'too many requests'."""
    for attempt in range(1, tries + 1):
        try:
            req = urllib.request.Request(url, headers={"User-Agent": "ColdChainWatch-student-project"})
            with urllib.request.urlopen(req, timeout=90) as resp:
                return json.loads(resp.read().decode("utf-8"))
        except urllib.error.HTTPError as e:
            print(f"   HTTP {e.code} (attempt {attempt}/{tries})")
            if e.code == 429 or e.code >= 500:
                time.sleep(20 * attempt)
            else:
                raise
        except urllib.error.URLError as e:
            print(f"   Network problem: {e.reason} (attempt {attempt}/{tries})")
            time.sleep(10 * attempt)
    raise SystemExit("Could not download. Check your internet connection and try again.")


def rows_from_response(district_name, data):
    """Turn the API answer into raw text rows: district, time, temp, humidity."""
    h = data["hourly"]
    times, temps, hums = h["time"], h["temperature_2m"], h["relative_humidity_2m"]
    rows = []
    for t, temp, hum in zip(times, temps, hums):
        rows.append([
            district_name,
            t,
            "" if temp is None else temp,
            "" if hum is None else hum,
        ])
    return rows


def main():
    load_dotenv()
    conn = oracledb.connect(
        user=os.getenv("DB_USER", "coldchain"),
        password=os.getenv("DB_PASSWORD", "ColdChain#2026"),
        dsn=os.getenv("DB_DSN", "localhost:1521/XEPDB1"),
    )
    with conn.cursor() as cur:
        cur.execute("SELECT district_name, latitude, longitude FROM districts ORDER BY district_id")
        districts = cur.fetchall()
    conn.close()
    if not districts:
        raise SystemExit("No districts found. Run sql/01_schema/02_seed_reference.sql first.")

    os.makedirs(os.path.dirname(OUT_FILE), exist_ok=True)
    total = 0
    missing = 0
    with open(OUT_FILE, "w", newline="", encoding="utf-8") as f:
        w = csv.writer(f)
        w.writerow(["district", "time", "temperature_2m", "relative_humidity_2m"])
        for name, lat, lon in districts:
            print(f"Downloading {name} ({lat}, {lon}) ...")
            data = fetch_json(build_url(lat, lon))
            rows = rows_from_response(name, data)
            gaps = sum(1 for r in rows if r[2] == "" or r[3] == "")
            w.writerows(rows)
            total += len(rows)
            missing += gaps
            print(f"   {len(rows):,} hourly rows, {gaps} with a missing value")
            time.sleep(3)  # be polite to the free API

    print("-" * 50)
    print(f"DONE. {total:,} rows saved to {OUT_FILE}")
    print(f"Rows with a missing value: {missing}")


if __name__ == "__main__":
    main()
