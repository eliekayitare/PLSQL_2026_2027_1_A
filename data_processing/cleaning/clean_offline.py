#!/usr/bin/env python3
"""Offline reference implementation of the SAME cleaning rules as pkg_data_clean (PL/SQL).
Oracle remains the system of record; this script (a) lets the rules be tested without a database,
(b) cross-checks the Oracle counts, (c) produces the processed/rejected CSV files used by analytics when Oracle is unavailable."""
import csv, datetime as dt, re, sys, json, pathlib
sys.path.insert(0, str(pathlib.Path(__file__).resolve().parents[1]))
from hca_config import FIGURE_FIELDS, TYPE_CODES, FIELDS, PROCESSED_DIR, REJECTED_DIR, REPORT_DIR

def norm(v): v = (v or "").strip(); return v or None
def norm_num(v): v = norm(v); return None if v is None else (v.replace(",", "").replace(" ", "") or None)

def validate(row, this_year=None):
    """Return (reason, detail) if invalid else None. Mirrors pkg_data_clean.validate_row order."""
    this_year = this_year or dt.date.today().year
    y = row["year"]
    if y is None: return "MISSING_YEAR", "year is empty"
    if not re.fullmatch(r"[0-9]{4}", y): return "INVALID_YEAR_FORMAT", f"year={y}"
    if int(y) < 1951 or int(y) > this_year: return "IMPOSSIBLE_YEAR", f"year={y}"
    for side, miss in (("coa", "ASYLUM"), ("coo", "ORIGIN")):
        iso = row[f"{side}_iso"]
        if iso is None: return f"MISSING_COUNTRY_{miss}", f"{side}_iso empty"
        if not re.fullmatch(r"[A-Z]{3}", iso): return "INVALID_COUNTRY_CODE", f"{side}_iso={iso}"
    any_fig = False
    for f in FIGURE_FIELDS:
        v = row[f]
        if v is not None and v != "-":
            if re.fullmatch(r"-[0-9]+", v): return "NEGATIVE_POPULATION", f"value={v}"
            if not re.fullmatch(r"[0-9]{1,14}", v): return "NON_NUMERIC_VALUE", f"value={v[:40]}"
            any_fig = True
    if not any_fig: return "NO_POPULATION_FIGURES", "all figures empty"
    return None

def clean(raw_csv, this_year=None):
    accepted, rejected, seen, normalised, original = [], [], set(), 0, 0
    with open(raw_csv, encoding="utf-8", newline="") as fh:
        for n, r in enumerate(csv.DictReader(fh), start=1):
            original += 1
            row = {k: (norm_num(r.get(k)) if k in FIGURE_FIELDS else norm(r.get(k))) for k in FIELDS}
            for k in ("coa_iso", "coo_iso"):
                row[k] = row[k].upper() if row[k] else None
            normalised += any((r.get(k) or "") != (row[k] or "") for k in FIELDS)
            key = (row["year"], row["coa_iso"], row["coo_iso"])
            if None not in key:                      # first occurrence of a key is kept (same as PL/SQL ROW_NUMBER rn=1)
                if key in seen:
                    rejected.append({"source_row_no": n, "reason": "DUPLICATE_KEY", "detail": "same year/coa/coo already present", **row}); continue
                seen.add(key)
            bad = validate(row, this_year)
            if bad: rejected.append({"source_row_no": n, "reason": bad[0], "detail": bad[1], **row}); continue
            accepted.append(row)
    return original, accepted, rejected, normalised

def unpivot(accepted):
    for r in accepted:
        for f in FIGURE_FIELDS:
            v = r[f]
            if v is not None and v != "-":
                yield {"data_year": int(r["year"]), "coa_iso": r["coa_iso"], "coa_name": r["coa_name"] or r["coa_iso"],
                       "coo_iso": r["coo_iso"], "coo_name": r["coo_name"] or r["coo_iso"],
                       "population_type": TYPE_CODES[f], "population_value": int(v)}

def run(raw_csv):
    original, accepted, rejected, normalised = clean(raw_csv)
    PROCESSED_DIR.mkdir(parents=True, exist_ok=True); REJECTED_DIR.mkdir(parents=True, exist_ok=True); REPORT_DIR.mkdir(parents=True, exist_ok=True)
    prod = list(unpivot(accepted))
    out = PROCESSED_DIR / "unhcr_population_clean.csv"
    with open(out, "w", newline="", encoding="utf-8") as fh:
        w = csv.DictWriter(fh, fieldnames=["data_year","coa_iso","coa_name","coo_iso","coo_name","population_type","population_value"])
        w.writeheader(); w.writerows(prod)
    with open(REJECTED_DIR / "unhcr_rejected_offline.csv", "w", newline="", encoding="utf-8") as fh:
        w = csv.DictWriter(fh, fieldnames=["source_row_no","reason","detail"] + FIELDS); w.writeheader(); w.writerows(rejected)
    reasons = {}
    for r in rejected: reasons[r["reason"]] = reasons.get(r["reason"], 0) + 1
    summary = {"raw_file": pathlib.Path(raw_csv).name, "original_rows": original, "accepted_rows": len(accepted),
               "rejected_rows": len(rejected), "production_rows_after_unpivot": len(prod),
               "rows_with_format_normalisation": normalised, "rejection_reasons": reasons}
    (REPORT_DIR / "cleaning_summary_offline.json").write_text(json.dumps(summary, indent=2)); print(json.dumps(summary, indent=2))
    return summary
if __name__ == "__main__": run(sys.argv[1])
