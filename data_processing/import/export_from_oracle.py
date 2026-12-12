#!/usr/bin/env python3
"""Export cleaned production rows and rejected rows from Oracle to CSV (for analytics notebooks / evidence)."""
import csv, sys, pathlib
sys.path.insert(0, str(pathlib.Path(__file__).resolve().parents[1]))
from hca_config import PROCESSED_DIR, REJECTED_DIR, connect
def dump(cur, sql, path, binds=None):
    cur.execute(sql, binds or {}); cols = [d[0].lower() for d in cur.description]
    with open(path, "w", newline="", encoding="utf-8") as fh:
        w = csv.writer(fh); w.writerow(cols); n = 0
        while True:
            rows = cur.fetchmany(50000)
            if not rows: break
            w.writerows(rows); n += len(rows)
    print(f"{path.name}: {n} rows")
def main():
    PROCESSED_DIR.mkdir(parents=True, exist_ok=True); REJECTED_DIR.mkdir(parents=True, exist_ok=True)
    cur = connect().cursor()
    dump(cur, """SELECT p.data_year, ca.iso3_code AS coa_iso, ca.country_name AS coa_name, co.iso3_code AS coo_iso,
                        co.country_name AS coo_name, p.population_type, p.population_value
                   FROM unhcr_population p JOIN countries ca ON ca.country_id = p.coa_country_id
                   JOIN countries co ON co.country_id = p.coo_country_id ORDER BY 1,2,4,6""", PROCESSED_DIR / "unhcr_population_clean.csv")
    dump(cur, "SELECT reject_id, batch_id, source_row_id, raw_data, rejection_reason, rejection_detail FROM rejected_records ORDER BY reject_id",
         REJECTED_DIR / "rejected_records.csv")
if __name__ == "__main__": main()
