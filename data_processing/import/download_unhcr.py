#!/usr/bin/env python3
"""Download the UNHCR population statistics (PopStatsOfficial series) via the public Refugee Data Finder API.
Preserves every raw JSON page, writes a flattened raw CSV, and records source metadata (URL, date, rows, SHA-256).
Standard library only. Needs internet access:   python download_unhcr.py [--year-from 1990] [--year-to 2025]
"""
import argparse, csv, datetime as dt, hashlib, json, sys, time, urllib.parse, urllib.request
sys.path.insert(0, str(__import__("pathlib").Path(__file__).resolve().parents[1]))
from hca_config import RAW_DIR, UNHCR_API, UNHCR_LICENCE, FIELDS

def fetch_page(page, limit, year_from, year_to, retries=4):
    q = {"limit": limit, "page": page, "coo_all": "true", "coa_all": "true"}
    if year_from: q["yearFrom"] = year_from
    if year_to: q["yearTo"] = year_to
    url = UNHCR_API + "?" + urllib.parse.urlencode(q)
    for attempt in range(retries):
        try:
            with urllib.request.urlopen(urllib.request.Request(url, headers={"User-Agent": "HumanCareAfrica-academic/1.0"}), timeout=120) as r:
                return url, r.read()
        except Exception as exc:
            print(f"  page {page} attempt {attempt+1} failed: {exc}", file=sys.stderr); time.sleep(3 * (attempt + 1))
    raise SystemExit(f"Could not download page {page}")

def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--year-from", type=int); ap.add_argument("--year-to", type=int)
    ap.add_argument("--limit", type=int, default=10000)
    a = ap.parse_args()
    today = dt.date.today().isoformat()
    pages_dir = RAW_DIR / f"unhcr_pages_{today}"; pages_dir.mkdir(parents=True, exist_ok=True)
    csv_path = RAW_DIR / f"unhcr_population_raw_{today}.csv"
    rows, page, max_pages, reported_total, first_url = 0, 1, 1, None, None
    with open(csv_path, "w", newline="", encoding="utf-8") as fh:
        w = csv.writer(fh); w.writerow(FIELDS)
        while page <= max_pages:
            url, body = fetch_page(page, a.limit, a.year_from, a.year_to); first_url = first_url or url
            (pages_dir / f"page_{page:04d}.json").write_bytes(body)          # raw preserved untouched
            data = json.loads(body)
            max_pages = int(data.get("maxPages", 1)); reported_total = data.get("total", reported_total)
            for it in data.get("items", []):
                w.writerow(["" if it.get(f) is None else it.get(f) for f in FIELDS]); rows += 1
            print(f"page {page}/{max_pages}: {rows} rows so far"); page += 1
    sha = hashlib.sha256(open(csv_path, "rb").read()).hexdigest()
    meta = {"dataset_name": "UNHCR Population Statistics (population endpoint)", "source": "UNHCR Refugee Data Finder",
            "download_url": first_url, "api_base": UNHCR_API, "licence": UNHCR_LICENCE, "retrieval_date": today,
            "raw_csv": csv_path.name, "raw_pages_dir": pages_dir.name, "rows_downloaded": rows,
            "api_reported_total": reported_total, "sha256": sha}
    (RAW_DIR / f"unhcr_population_metadata_{today}.json").write_text(json.dumps(meta, indent=2))
    print(json.dumps(meta, indent=2))
    if reported_total is not None and str(reported_total).isdigit() and int(reported_total) != rows:
        print("WARNING: downloaded rows differ from API-reported total", file=sys.stderr)
    if rows < 10000: print("WARNING: fewer than 10,000 rows; widen the year range.", file=sys.stderr)

if __name__ == "__main__":
    main()
