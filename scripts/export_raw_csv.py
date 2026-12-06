"""
Step 0 - Convert the World Bank RPW Excel file into a raw text file
that Oracle can read through an EXTERNAL TABLE.

IMPORTANT: this script does NOT clean anything. It only changes the
file format (Excel -> pipe-separated text). Every problem in the data
(duplicates, mixed spellings, missing values, outliers, two date
formats...) is kept as it is, so that the PL/SQL package etl_pkg can
find and handle it inside the database.

The output is split into 4 files with no header row
(rpw_raw_part00.csv ... rpw_raw_part03.csv). The external table
stg_rpw_ext reads all four. Column order is the same as the Excel sheet.

Usage:
    python export_raw_csv.py "C:\\rpw_data\\rpw_dataset_2011_2025_q3 (1).xlsx" C:\\rpw_data
"""
import csv
import datetime as dt
import os
import sys

import openpyxl

SHEET = "Dataset (from Q2 2016)"
N_COLS = 42  # the sheet has 42 real columns, the rest are empty


def cell_to_text(v):
    if v is None:
        return ""
    if isinstance(v, dt.datetime):
        # Excel stored ~13,000 dates as real dates, the rest are text
        # like 14/Jun/2021. We write real dates as YYYY-MM-DD so the
        # two different formats stay visible for the PL/SQL cleaning.
        return v.strftime("%Y-%m-%d")
    if isinstance(v, float) and v.is_integer():
        return str(int(v))
    return str(v)


N_PARTS = 4


def main(src, out_dir):
    wb = openpyxl.load_workbook(src, read_only=True)
    ws = wb[SHEET]
    data = [[cell_to_text(v) for v in r[:N_COLS]]
            for r in ws.iter_rows(min_row=2, values_only=True)]
    size = -(-len(data) // N_PARTS)  # ceiling division
    for p in range(N_PARTS):
        path = os.path.join(out_dir, f"rpw_raw_part{p:02d}.csv")
        with open(path, "w", newline="", encoding="utf-8") as f:
            w = csv.writer(f, delimiter="|", quoting=csv.QUOTE_NONE,
                           quotechar="\x07", lineterminator="\n")
            w.writerows(data[p * size:(p + 1) * size])
        print(f"{path}: {len(data[p * size:(p + 1) * size])} rows")
    print(f"Total data rows: {len(data)}")


if __name__ == "__main__":
    main(sys.argv[1], sys.argv[2])
