"""
prep_data.py  --  Download, clean and sample source data into ./data/
Requires: pip install duckdb requests
Run:      python scripts/prep_data.py
"""
import re, gzip, os, sys, urllib.request, duckdb

OUT = os.path.join(os.path.dirname(__file__), '..', 'data')
os.makedirs(OUT, exist_ok=True)

NASA_URLS = [
    'https://ita.ee.lbl.gov/traces/NASA_access_log_Jul95.gz',
    'https://ita.ee.lbl.gov/traces/NASA_access_log_Aug95.gz',
]
TLC_BASE   = 'https://d37ci6vzurychx.cloudfront.net/trip-data/'
TLC_MONTHS = [f'yellow_tripdata_2025-{m:02d}.parquet' for m in range(11,13)] + \
             [f'yellow_tripdata_2026-{m:02d}.parquet' for m in range(1,11)]
ZONE_URL   = 'https://d37ci6vzurychx.cloudfront.net/misc/taxi_zone_lookup.csv'

LOG_RE = re.compile(
    r'(\S+) - - \[(\d+/\w+/\d+:\d+:\d+:\d+)[^\]]*\] '
    r'"(\S+) (\S+) [^"]*" (\d+) (\S+)'
)

MONTH_MAP = {'Jan':'01','Feb':'02','Mar':'03','Apr':'04','May':'05','Jun':'06',
             'Jul':'07','Aug':'08','Sep':'09','Oct':'10','Nov':'11','Dec':'12'}

def parse_ts(raw):
    d,mo,rest = raw.split('/')
    y,hms     = rest.split(':',1)
    return f"{y}-{MONTH_MAP[mo]}-{d} {hms}"

def download(url, dest):
    if not os.path.exists(dest):
        print(f"Downloading {os.path.basename(url)} ...", flush=True)
        urllib.request.urlretrieve(url, dest)

# --- NASA logs ---------------------------------------------------------------
print("Processing NASA logs...")
req_rows, bad = 0, 0
with open(os.path.join(OUT, 'requests.csv'), 'w') as fout:
    fout.write('host,req_ts,method,url,status,bytes\n')
    for url in NASA_URLS:
        dest = os.path.join(OUT, os.path.basename(url))
        download(url, dest)
        with gzip.open(dest, 'rt', encoding='latin-1', errors='replace') as f:
            for line in f:
                m = LOG_RE.match(line.strip())
                if not m:
                    bad += 1
                    continue
                host, ts_raw, method, path, status, bytes_ = m.groups()
                bytes_ = '0' if bytes_ == '-' else bytes_
                ts = parse_ts(ts_raw)
                url_clean = path.replace('"','').replace(',',';')[:900]
                fout.write(f'"{host}","{ts}","{method}","{url_clean}",{status},{bytes_}\n')
                req_rows += 1
print(f"  requests.csv: {req_rows:,} rows, {bad:,} skipped")

# --- Taxi zone lookup --------------------------------------------------------
print("Processing taxi zones...")
zone_dest = os.path.join(OUT, '_zones_raw.csv')
download(ZONE_URL, zone_dest)
db = duckdb.connect()
db.execute(f"""
    COPY (
        SELECT LocationID AS zone_id, Borough AS borough, Zone AS zone_name
        FROM   read_csv_auto('{zone_dest}')
        WHERE  LocationID IS NOT NULL
    ) TO '{os.path.join(OUT,'zones.csv')}' (HEADER TRUE)
""")
cnt = db.execute(f"SELECT COUNT(*) FROM read_csv_auto('{os.path.join(OUT,'zones.csv')}')").fetchone()[0]
print(f"  zones.csv: {cnt} rows")

# --- NYC TLC taxi trips ------------------------------------------------------
print("Processing taxi trips (10 % sample, Nov 2025 – Oct 2026)...")
parquets = []
for fname in TLC_MONTHS:
    dest = os.path.join(OUT, fname)
    try:
        download(TLC_BASE + fname, dest)
        parquets.append(dest)
    except Exception as e:
        print(f"  Warning: {fname} unavailable ({e})", file=sys.stderr)

if parquets:
    files_expr = "', '".join(parquets)
    db.execute(f"""
        COPY (
            SELECT
                tpep_pickup_datetime  AS pickup_ts,
                tpep_dropoff_datetime AS dropoff_ts,
                passenger_count       AS passengers,
                trip_distance         AS distance,
                PULocationID          AS pu_zone,
                DOLocationID          AS do_zone,
                payment_type,
                fare_amount           AS fare,
                tip_amount            AS tip,
                total_amount          AS total
            FROM   read_parquet(['{files_expr}'])
            WHERE  tpep_pickup_datetime IS NOT NULL
              AND  tpep_dropoff_datetime > tpep_pickup_datetime
              AND  fare_amount >= 0
              AND  total_amount > 0
              USING SAMPLE 10 PERCENT (bernoulli)
        ) TO '{os.path.join(OUT,'trips.csv')}' (HEADER TRUE)
    """)
    cnt = db.execute(f"SELECT COUNT(*) FROM read_csv_auto('{os.path.join(OUT,'trips.csv')}')").fetchone()[0]
    print(f"  trips.csv: {cnt:,} rows")
else:
    print("  No trip files downloaded; trips.csv not created.")

print("Done. Copy the data/ folder into the Docker container at /opt/oracle/tmdata/")
