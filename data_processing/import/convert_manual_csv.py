#!/usr/bin/env python3
"""Convert a MANUALLY downloaded Refugee Data Finder CSV (population.csv from https://www.unhcr.org/refugee-statistics/download/)
into the canonical raw CSV used by the pipeline. Skips the metadata preamble automatically."""
import csv, sys, hashlib, json, datetime as dt, pathlib
sys.path.insert(0, str(pathlib.Path(__file__).resolve().parents[1]))
from hca_config import RAW_DIR, FIELDS, UNHCR_LICENCE
ALIASES = {  # canonical field -> lowercase header fragments tried in order
 "year": ["year"], "coo_name": ["country of origin"], "coo_iso": ["country of origin (iso)", "origin (iso)"],
 "coa_name": ["country of asylum"], "coa_iso": ["country of asylum (iso)", "asylum (iso)"],
 "refugees": ["refugees under unhcr", "refugees"], "asylum_seekers": ["asylum-seekers", "asylum seekers"],
 "returned_refugees": ["returned refugees"], "idps": ["internally displaced"], "returned_idps": ["returned idps"],
 "stateless": ["stateless"], "ooc": ["others of concern"], "oip": ["other people in need"], "hst": ["host community"]}
def pick(header, key):
    h = [c.strip().lower() for c in header]
    if key in ("coo_name", "coa_name"):   # exact name column (not the ISO one)
        for i, c in enumerate(h):
            if c == ALIASES[key][0]: return i
    for frag in ALIASES[key]:
        for i, c in enumerate(h):
            if c == frag or (key not in ("coo_name", "coa_name", "year") and c.startswith(frag)): return i
    return None
def main(src):
    lines = open(src, encoding="utf-8-sig", newline="").read().splitlines()
    start = next(i for i, l in enumerate(lines) if l.lower().startswith("year"))
    rdr = list(csv.reader(lines[start:])); header, body = rdr[0], rdr[1:]
    idx = {k: pick(header, k) for k in FIELDS}
    print("column mapping:", {k: (header[v] if v is not None else None) for k, v in idx.items()})
    today = dt.date.today().isoformat(); out = RAW_DIR / f"unhcr_population_raw_{today}.csv"
    with open(out, "w", newline="", encoding="utf-8") as fh:
        w = csv.writer(fh); w.writerow(FIELDS)
        for r in body:
            w.writerow([(r[idx[k]] if idx[k] is not None and idx[k] < len(r) else "") for k in FIELDS])
    meta = {"dataset_name": "UNHCR Population Statistics (manual CSV download)", "source": "UNHCR Refugee Data Finder",
            "download_url": "https://www.unhcr.org/refugee-statistics/download/", "licence": UNHCR_LICENCE,
            "retrieval_date": today, "raw_csv": out.name, "rows_downloaded": len(body), "original_file": pathlib.Path(src).name,
            "sha256": hashlib.sha256(open(out, "rb").read()).hexdigest()}
    (RAW_DIR / f"unhcr_population_metadata_{today}.json").write_text(json.dumps(meta, indent=2)); print(meta)
if __name__ == "__main__": main(sys.argv[1])
