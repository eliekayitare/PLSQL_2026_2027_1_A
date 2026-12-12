#!/usr/bin/env python3
"""Load the preserved raw CSV into Oracle staging (STG_UNHCR_POPULATION) as untouched text, register the batch,
then run the PL/SQL cleaning package. Requires: pip install oracledb ; env HCA_OWNER_PASSWORD (and HCA_DSN)."""
import csv, datetime as dt, json, sys, pathlib
sys.path.insert(0, str(pathlib.Path(__file__).resolve().parents[1]))
from hca_config import RAW_DIR, FIELDS, connect

def latest(pattern):
    files = sorted(RAW_DIR.glob(pattern)); 
    if not files: raise SystemExit(f"No file matching {pattern} in {RAW_DIR}. Run download_unhcr.py first.")
    return files[-1]

def main():
    meta_file = latest("unhcr_population_metadata_*.json"); meta = json.loads(meta_file.read_text())
    raw = RAW_DIR / meta["raw_csv"]
    conn = connect(); cur = conn.cursor()
    # Re-runnable load: remove the previous UNHCR load, otherwise every row is a duplicate (uq_pop_key)
    for table in ("unhcr_population", "rejected_records", "stg_unhcr_population"):
        cur.execute(f"DELETE FROM {table}")
    conn.commit()
    batch_id = cur.callfunc("pkg_data_clean.register_batch", int,
        [meta["dataset_name"], meta["source"], meta["download_url"][:400], meta["licence"][:200],
         dt.datetime.fromisoformat(meta["retrieval_date"]), raw.name])
    cols = ["batch_id", "source_row_no", "year_raw", "coa_name_raw", "coa_iso_raw", "coo_name_raw", "coo_iso_raw",
            "refugees_raw", "asylum_seekers_raw", "returned_refugees_raw", "idps_raw", "returned_idps_raw",
            "stateless_raw", "ooc_raw", "oip_raw", "hst_raw"]
    sql = f"INSERT INTO stg_unhcr_population ({','.join(cols)}) VALUES ({','.join(':%d' % i for i in range(1, len(cols)+1))})"
    buf, total = [], 0
    with open(raw, encoding="utf-8", newline="") as fh:
        for n, r in enumerate(csv.DictReader(fh), start=1):
            buf.append([batch_id, n] + [(r.get(f) or None) for f in FIELDS]); total += 1
            if len(buf) == 20000: cur.executemany(sql, buf); buf = []
    if buf: cur.executemany(sql, buf)
    conn.commit(); print(f"batch {batch_id}: staged {total} raw rows from {raw.name}")
    cur.callproc("pkg_data_clean.run_cleaning", [batch_id]); print("cleaning finished")
    cur.callproc("dbms_output.enable")
    cur.callproc("pkg_data_clean.print_report", [batch_id])
    # fetch DBMS_OUTPUT via get_lines
    chunk = cur.arrayvar(str, 500); num = cur.var(int); num.setvalue(0, 500)
    cur.execute("BEGIN DBMS_OUTPUT.GET_LINES(:l, :n); END;", l=chunk, n=num)
    report = chunk.getvalue()[: num.getvalue()]
    out = pathlib.Path(__file__).resolve().parents[1] / "reports" / f"cleaning_report_batch_{batch_id}.txt"
    out.parent.mkdir(exist_ok=True); out.write_text("\n".join(report)); print("\n".join(report)); print("saved", out)
    cur.execute("UPDATE countries SET is_great_lakes='Y' WHERE iso3_code IN ('BDI','COD','KEN','RWA','SSD','TZA','UGA')"); conn.commit()
if __name__ == "__main__": main()
