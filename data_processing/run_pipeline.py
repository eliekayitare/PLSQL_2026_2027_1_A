#!/usr/bin/env python3
"""End-to-end data pipeline.
  python run_pipeline.py --download            # 1. download from UNHCR API (internet)   -> data/raw
  python run_pipeline.py --manual-csv FILE     # 1'. or convert a manually downloaded Refugee Data Finder CSV
  python run_pipeline.py --offline             # 2. rule check without Oracle (reference implementation)
  python run_pipeline.py --oracle              # 3. stage + PL/SQL clean in Oracle + export CSVs + cleaning report
"""
import argparse, pathlib, subprocess, sys
here = pathlib.Path(__file__).resolve().parent
def py(script, *args): subprocess.run([sys.executable, str(here / script), *args], check=True)
def latest_raw():
    f = sorted((here.parent / "data" / "raw").glob("unhcr_population_raw_*.csv"))
    if not f: raise SystemExit("No raw CSV found. Use --download or --manual-csv first.")
    return str(f[-1])
ap = argparse.ArgumentParser()
ap.add_argument("--download", action="store_true"); ap.add_argument("--manual-csv")
ap.add_argument("--year-from", type=int, help="only download from this year (faster, e.g. 1990)")
ap.add_argument("--offline", action="store_true"); ap.add_argument("--oracle", action="store_true")
a = ap.parse_args()
if a.download: py("import/download_unhcr.py", *(["--year-from", str(a.year_from)] if a.year_from else []))
if a.manual_csv: py("import/convert_manual_csv.py", a.manual_csv)
if a.offline: py("cleaning/clean_offline.py", latest_raw())
if a.oracle: py("import/load_staging.py"); py("import/export_from_oracle.py")
if not (a.download or a.manual_csv or a.offline or a.oracle): ap.print_help()
