#!/usr/bin/env python3
"""Load the AHS 2024 staging CSVs into the Oracle AHS_STG schema as one timestamped batch.

    python sql/loading/load_to_oracle.py --staging ../../staging --dsn localhost:1521/FREEPDB1 --user AHS_STG

Steps: open a batch (AHS_STG_CTL.NEW_BATCH, with etl_manifest.json) → insert the 14 files in
load order with LOAD_ID and SRC_ROW_NUM → register expected row counts → AHS_STG_CTL.END_BATCH
compares row counts and sets the batch to VERIFIED, LOADED or FAILED.
If anything goes wrong the open batch is marked FAILED (its rows are kept for inspection; remove
them with AHS_STG_CTL.PURGE_BATCH).

Password: environment variable AHS_STG_PASSWORD, otherwise you are prompted.
Needs: pip install oracledb   (thin mode – no Oracle Client installation required)
"""
import argparse
import csv
import getpass
import hashlib
import json
import os
import sys
import time
from decimal import Decimal, InvalidOperation
from pathlib import Path

try:
    import oracledb
except ImportError:                      # allows --dry-run without the driver
    oracledb = None

# entity, table, csv file, load order  (must match ETL_ENTITY in 01_control_tables.sql)
FILES = [
    ("HOUSEHOLD", "STG_HOUSEHOLD", "01_household.csv", 1),
    ("HOUSEHOLD_MEMBER", "STG_HOUSEHOLD_MEMBER", "02_household_member.csv", 2),
    ("SUSTAINABLE_AGRICULTURE", "STG_SUSTAINABLE_AGRICULTURE", "03_sustainable_agriculture.csv", 3),
    ("EXTENSION_PROGRAMME", "STG_EXTENSION_PROGRAMME", "04_extension_programme.csv", 4),
    ("AGRICULTURAL_TOOL", "STG_AGRICULTURAL_TOOL", "05_agricultural_tool.csv", 5),
    ("PLOT", "STG_PLOT", "06_plot.csv", 6),
    ("PLOT_CROP", "STG_PLOT_CROP", "07_plot_crop.csv", 7),
    ("PLOT_INPUT_PRACTICE", "STG_PLOT_INPUT_PRACTICE", "08_plot_input_practice.csv", 8),
    ("PLOT_INORGANIC_FERTILIZER", "STG_PLOT_INORGANIC_FERTILIZER", "09_plot_inorganic_fertilizer.csv", 9),
    ("PLOT_PESTICIDE", "STG_PLOT_PESTICIDE", "10_plot_pesticide.csv", 10),
    ("CODEBOOK", "STG_CODEBOOK", "ref_codebook.csv", 11),
    ("DATA_DICTIONARY", "STG_DATA_DICTIONARY", "ref_data_dictionary.csv", 12),
    ("DQ_EXCEPTION", "STG_DQ_EXCEPTION", "dq_exceptions.csv", 13),
    ("PLOT_LINEAGE", "STG_PLOT_LINEAGE", "dq_plot_lineage.csv", 14),
]
# CSV header → Oracle column where the names differ
HEADER_MAP = {
    "STG_CODEBOOK": {"variable": "VARIABLE_NAME", "code": "CODE_VALUE", "label": "CODE_LABEL"},
    "STG_DATA_DICTIONARY": {"entity": "ENTITY_NAME", "file": "FILE_NAME", "position": "POSITION_NO",
                            "column": "COLUMN_NAME", "key": "KEY_ROLE", "constraints": "CONSTRAINTS_TEXT",
                            "source": "SOURCE_VARS"},
    "STG_DQ_EXCEPTION": {"entity": "ENTITY_NAME", "column": "COLUMN_NAME", "value": "VALUE_TEXT"},
}


def sha256(path: Path) -> str:
    return hashlib.sha256(path.read_bytes()).hexdigest()


def target_columns(table, header):
    m = HEADER_MAP.get(table, {})
    return [m.get(h, h).upper() for h in header]


def table_columns(cur, table):
    """{COLUMN: (data_type, char_length)} from the Oracle data dictionary."""
    cur.execute("SELECT column_name, data_type, char_length FROM user_tab_columns WHERE table_name = :t", t=table)
    cols = {r[0]: (r[1], r[2]) for r in cur}
    if not cols:
        raise RuntimeError(f"Table {table} not found – run install.sql first")
    return cols


def converter(data_type):
    if data_type == "NUMBER":
        def conv(v):
            if v == "":
                return None
            try:
                return Decimal(v)
            except InvalidOperation:
                raise ValueError(f"not a number: {v!r}")
        return conv
    return lambda v: None if v == "" else v


def read_rows(path: Path):
    with open(path, newline="", encoding="utf-8") as f:
        reader = csv.reader(f)
        header = next(reader)
        for row in reader:
            yield header, row


def load_file(con, cur, load_id, table, path, batch_size, log):
    with open(path, newline="", encoding="utf-8") as f:
        header = next(csv.reader(f))
    cols = target_columns(table, header)
    meta = table_columns(cur, table)
    missing = [c for c in cols if c not in meta]
    if missing:
        raise RuntimeError(f"{path.name}: columns not in {table}: {missing}")
    convs = [converter(meta[c][0]) for c in cols]
    sizes = [oracledb.DB_TYPE_NUMBER, oracledb.DB_TYPE_NUMBER] + [
        oracledb.DB_TYPE_NUMBER if meta[c][0] == "NUMBER" else (meta[c][1] or 4000) for c in cols]
    binds = ", ".join(f":{i}" for i in range(1, len(cols) + 3))
    sql = f"INSERT INTO {table} (LOAD_ID, SRC_ROW_NUM, {', '.join(cols)}) VALUES ({binds})"

    n, batch = 0, []
    for _, row in read_rows(path):
        n += 1
        if len(row) != len(cols):
            raise RuntimeError(f"{path.name} line {n + 1}: {len(row)} fields, expected {len(cols)}")
        try:
            batch.append([load_id, n] + [cv(v) for cv, v in zip(convs, row)])
        except ValueError as e:
            raise RuntimeError(f"{path.name} line {n + 1}: {e}")
        if len(batch) >= batch_size:
            cur.setinputsizes(*sizes)
            cur.executemany(sql, batch)
            batch = []
    if batch:
        cur.setinputsizes(*sizes)
        cur.executemany(sql, batch)
    con.commit()
    return n


def dry_run(staging):
    """Check the files without a database: present, readable, consistent field counts."""
    ok = True
    for entity, table, fname, order in FILES:
        p = staging / fname
        if not p.exists():
            print(f"  MISSING  {fname}")
            ok = False
            continue
        n, bad = 0, 0
        header = None
        for header, row in read_rows(p):
            n += 1
            bad += len(row) != len(header)
        print(f"  {'OK ' if not bad else 'BAD'}  {order:>2} {fname:<36} {n:>7,} rows  {len(header or [])} cols  -> {table}"
              + (f"  ({bad} malformed rows)" if bad else ""))
        ok &= not bad
    return ok


def main(argv=None):
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--staging", type=Path, default=Path("staging"), help="staging folder from run_etl.py")
    ap.add_argument("--dsn", default="localhost:1521/FREEPDB1", help="host:port/service_name")
    ap.add_argument("--user", default="AHS_STG")
    ap.add_argument("--label", help="batch label (default: 'AHS2024 ETL run <run_started_utc>')")
    ap.add_argument("--batch-size", type=int, default=5000, help="rows per insert round-trip")
    ap.add_argument("--dry-run", action="store_true", help="check the CSV files only, no database")
    a = ap.parse_args(argv)

    manifest_path = a.staging / "etl_manifest.json"
    if not manifest_path.exists():
        sys.exit(f"{manifest_path} not found – run run_etl.py first")
    manifest_text = manifest_path.read_text(encoding="utf-8")
    manifest = json.loads(manifest_text)

    if a.dry_run:
        print(f"Dry run of {a.staging} (ETL run {manifest.get('run_started_utc')})")
        sys.exit(0 if dry_run(a.staging) else 1)
    if oracledb is None:
        sys.exit("python-oracledb is not installed: pip install oracledb")

    label = a.label or f"AHS2024 ETL run {manifest.get('run_started_utc', '')}"
    password = os.environ.get("AHS_STG_PASSWORD") or getpass.getpass(f"Password for {a.user}: ")
    con = oracledb.connect(user=a.user, password=password, dsn=a.dsn)
    cur = con.cursor()
    print(f"Connected to {a.dsn} as {a.user}")

    clob = con.createlob(oracledb.DB_TYPE_CLOB, manifest_text)
    load_id = int(cur.callfunc("AHS_STG_CTL.NEW_BATCH", oracledb.DB_TYPE_NUMBER, [label, clob]))
    print(f"Opened batch LOAD_ID = {load_id}  ({label})")
    t0 = time.time()
    try:
        for entity, table, fname, order in FILES:
            p = a.staging / fname
            if not p.exists():
                print(f"  skip {fname} (not found)")
                continue
            t1 = time.time()
            n = load_file(con, cur, load_id, table, p, a.batch_size, print)
            if order > 10:   # reference files are not in the manifest: register their row count now
                cur.callproc("AHS_STG_CTL.REGISTER_FILE", [load_id, entity, n, sha256(p)])
            print(f"  {order:>2} {table:<32} {n:>7,} rows  ({time.time() - t1:.1f}s)")
        cur.callproc("AHS_STG_CTL.END_BATCH", [load_id])
    except Exception as e:
        con.rollback()
        try:
            cur.callproc("AHS_STG_CTL.FAIL_BATCH", [load_id, f"Python loader: {e}"[:4000]])
        finally:
            print(f"\nLOAD FAILED – batch {load_id} marked FAILED: {e}", file=sys.stderr)
        raise SystemExit(1)

    status = cur.callfunc("AHS_STG_CTL.BATCH_STATUS", str, [load_id])
    print(f"\nBatch {load_id} closed with status {status} in {time.time() - t0:.0f}s")
    cur.execute("""SELECT load_order, entity_name, expected_rows, loaded_rows, status
                   FROM etl_load_file WHERE load_id = :1 ORDER BY load_order""", [load_id])
    print(f"  {'#':>2} {'entity':<27} {'expected':>9} {'loaded':>9}  status")
    for o, ent, exp, got, st in cur:
        print(f"  {o:>2} {ent:<27} {exp if exp is not None else '-':>9} {got if got is not None else '-':>9}  {st}")
    con.close()
    return 0 if status in ("VERIFIED", "LOADED") else 2


if __name__ == "__main__":
    sys.exit(main())
