# make_staging_csv.py
# Turns the UN Excel file (wide table) into a CSV with ONE ROW PER FACT, ready for the staging table.
# Run:  python make_staging_csv.py  undesa_pd_2024_ims_stock_by_sex_destination_and_origin.xlsx  stg_migrant_stock.csv
# Needs:  pip install openpyxl
import csv
import sys
import openpyxl

excel_file, csv_file = sys.argv[1], sys.argv[2]

# 1. Read sheet "Table 1". The real data starts on row 12; column A holds a row number.
sheet = openpyxl.load_workbook(excel_file, read_only=True, data_only=True)["Table 1"]
rows = [r for r in list(sheet.iter_rows(values_only=True))[11:] if r[0] is not None]

# 2. UN location codes below 900 are countries or areas. Codes from 900 up are totals
#    (World, regions, income groups). Code 2003 is "Others" (not a country).
def is_country(code):
    return code < 900

def clean_name(name):
    return str(name).strip().rstrip("*").strip()      # remove the footnote star, e.g. "Denmark*"

# 3. The file has 24 number columns: 8 years for each of Both sexes, Male, Female.
years = [1990, 1995, 2000, 2005, 2010, 2015, 2020, 2024]
number_columns = []
for start, sex in [(7, "Both sexes"), (15, "Male"), (23, "Female")]:
    for i, year in enumerate(years):
        number_columns.append((start + i, sex, year))

# 4. Write one CSV row for every number.
with open(csv_file, "w", newline="", encoding="utf-8") as f:
    out = csv.writer(f)
    out.writerow(["dest_code", "dest_name", "origin_code", "origin_name",
                  "year_value", "sex_name", "value_raw", "data_type", "note_id"])
    for r in rows:
        dest, origin = r[4], r[6]
        # keep country-to-country rows; keep origin "Others" on purpose, so the
        # cleaning package has real bad rows to reject. Skip every row about a total.
        if not is_country(dest) or not (is_country(origin) or origin == 2003):
            continue
        for column, sex, year in number_columns:
            value = r[column]
            out.writerow([dest, clean_name(r[1]), origin, clean_name(r[5]),
                          year, sex, "" if value is None else value,
                          r[3] or "", r[2] or ""])
print("done:", csv_file)
