# fetch_data.py  (resumable version)
import os
import time
import requests
import pandas as pd
from districts import DISTRICTS

START = "2000-01-01"
END   = "2025-12-31"

WEATHER_URL = "https://archive-api.open-meteo.com/v1/archive"
FLOOD_URL   = "https://flood-api.open-meteo.com/v1/flood"

RAIN_CSV  = "data/rainfall_raw.csv"
DISCH_CSV = "data/discharge_raw.csv"

def _get(url, params, retries=3):
    """GET with back-off on 429."""
    for attempt in range(retries):
        r = requests.get(url, params=params, timeout=90)
        if r.status_code == 429:
            wait = 60 * (attempt + 1)   # 60s, 120s, 180s
            print(f"429, sleeping {wait}s ...", end=" ", flush=True)
            time.sleep(wait)
            continue
        r.raise_for_status()
        return r.json()
    raise RuntimeError("still 429 after retries")

def fetch_rainfall(lat, lon):
    params = {"latitude": lat, "longitude": lon,
              "start_date": START, "end_date": END,
              "daily": "precipitation_sum,rain_sum",
              "timezone": "Africa/Kigali"}
    daily = _get(WEATHER_URL, params)["daily"]
    return pd.DataFrame({"reading_date": daily["time"],
                         "precipitation_sum": daily["precipitation_sum"],
                         "rain_sum": daily["rain_sum"]})

def fetch_discharge(lat, lon):
    params = {"latitude": lat, "longitude": lon,
              "start_date": START, "end_date": END,
              "daily": "river_discharge",
              "timezone": "Africa/Kigali"}
    daily = _get(FLOOD_URL, params)["daily"]
    return pd.DataFrame({"reading_date": daily["time"],
                         "river_discharge": daily["river_discharge"]})

def _already_done(csv_path):
    if not os.path.exists(csv_path):
        return set()
    df = pd.read_csv(csv_path, usecols=["district_id"])
    return set(df["district_id"].unique())

def main():
    done_rain  = _already_done(RAIN_CSV)
    done_disch = _already_done(DISCH_CSV)

    new_rain_rows, new_disch_rows = [], []

    for district_id, name, province, lat, lon in DISTRICTS:
        if district_id in done_rain and district_id in done_disch:
            print(f"[{district_id:02d}/30] {name} ... already done, skip")
            continue
        print(f"[{district_id:02d}/30] {name} ...", end=" ", flush=True)
        try:
            if district_id not in done_rain:
                df = fetch_rainfall(lat, lon)
                df.insert(0, "district_id", district_id)
                df.insert(1, "district_name", name)
                new_rain_rows.append(df)
            if district_id not in done_disch:
                df2 = fetch_discharge(lat, lon)
                df2.insert(0, "district_id", district_id)
                df2.insert(1, "district_name", name)
                new_disch_rows.append(df2)
            print("OK")
        except Exception as e:
            print(f"FAILED: {e}")
        time.sleep(3)

    # append mode, write header only if file is new
    def _append(rows, path):
        if not rows:
            print(f"  {path}: nothing new")
            return
        df = pd.concat(rows, ignore_index=True)
        header = not os.path.exists(path) or os.path.getsize(path) == 0
        df.to_csv(path, mode="a", header=header, index=False)
        print(f"  appended {len(df):,} rows to {path}")

    _append(new_rain_rows, RAIN_CSV)
    _append(new_disch_rows, DISCH_CSV)

    # final counts
    for p in (RAIN_CSV, DISCH_CSV):
        if os.path.exists(p):
            n = sum(1 for _ in open(p)) - 1
            print(f"{p}: {n:,} rows total")

if __name__ == "__main__":
    main()

