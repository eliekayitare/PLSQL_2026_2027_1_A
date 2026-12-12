"""
prepare_csv.py
Karengera Fred - 28372 - INSY 8311 final project

the building file (EO4Kigali.shp) has no sector column so i use this script to:
- get the centre point of each building and convert it to lon/lat
- find which sector/district it is in (rwanda sector boundaries from HDX)
- save everything to kigali_buildings.csv for the external table
no cleaning here, the cleaning is done in plsql (06_load_pkg.sql)

data:
  buildings: https://zenodo.org/records/3239271
  sectors:   https://data.humdata.org/dataset/cod-ab-rwa  (admin level 3)

how to run:
  pip install geopandas pyogrio
  python prepare_csv.py --buildings EO4Kigali.shp --sectors rwa_adm3.shp --out kigali_buildings.csv
"""
import argparse
import sys

import geopandas as gpd
import pandas as pd

# same order as the columns in stg_buildings_ext
OUT_COLUMNS = ["UID", "MODEL", "CHANGE", "TY2015", "TY2009", "NAME2015", "NAME2009",
               "HEIGHT", "SHAPE_LENG", "SHAPE_AREA", "LON", "LAT", "SECTOR", "DISTRICT"]

# dbf files sometimes cut the column names so i try a few names
BUILDING_FIELDS = {
    "UID":        ["UID", "uid"],
    "MODEL":      ["Model", "MODEL"],
    "CHANGE":     ["Change", "CHANGE"],
    "TY2015":     ["2015_ty", "F2015_ty", "_2015_ty", "ty2015"],
    "TY2009":     ["2009_ty", "F2009_ty", "_2009_ty", "ty2009"],
    "NAME2015":   ["2015_name", "F2015_name", "_2015_name", "2015_nam", "F2015_nam"],
    "NAME2009":   ["2009_name", "F2009_name", "_2009_name", "2009_nam", "F2009_nam"],
    "HEIGHT":     ["Height", "HEIGHT"],
    "SHAPE_LENG": ["Shape_Leng", "SHAPE_LENG"],
    "SHAPE_AREA": ["Shape_Area", "SHAPE_AREA"],
}
SECTOR_FIELDS = ["ADM3_EN", "admin3Name_en", "ADM3_NAME", "NAME_3", "Sector", "SECTOR"]
DISTRICT_FIELDS = ["ADM2_EN", "admin2Name_en", "ADM2_NAME", "NAME_2", "District", "DISTRICT"]


def pick(columns, candidates, label):
    # returns the first column that exists
    lower = {c.lower(): c for c in columns}
    for cand in candidates:
        if cand.lower() in lower:
            return lower[cand.lower()]
    print(f"WARNING: no column found for {label}. Columns are: {list(columns)}")
    return None


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--buildings", required=True, help="EO4Kigali.shp")
    ap.add_argument("--sectors", required=True, help="Rwanda admin level 3 (sector) boundaries")
    ap.add_argument("--out", default="kigali_buildings.csv")
    args = ap.parse_args()

    print("Reading buildings ...")
    b = gpd.read_file(args.buildings)
    print(f"  {len(b):,} building records, CRS = {b.crs}")

    # centre point, then to lon/lat
    if b.crs is None:
        b = b.set_crs(32736)   # UTM 36S
    centres = b.geometry.representative_point()   # better than centroid, always inside
    pts = gpd.GeoDataFrame(b.drop(columns="geometry"), geometry=centres, crs=b.crs).to_crs(4326)

    # sectors
    print("Reading sector boundaries ...")
    s = gpd.read_file(args.sectors).to_crs(4326)
    sec_col = pick(s.columns, SECTOR_FIELDS, "sector name")
    dis_col = pick(s.columns, DISTRICT_FIELDS, "district name")
    if sec_col is None or dis_col is None:
        sys.exit("Stop: cannot find the sector/district name columns in the boundary file.")
    s = s[[sec_col, dis_col, "geometry"]].rename(columns={sec_col: "SECTOR", dis_col: "DISTRICT"})

    # which sector is each point in
    print("Matching buildings to sectors ...")
    joined = gpd.sjoin(pts, s, how="left", predicate="within")
    joined = joined[~joined.index.duplicated(keep="first")]   # points on a border

    # output
    out = pd.DataFrame()
    for target, candidates in BUILDING_FIELDS.items():
        col = pick(b.columns, candidates, target)
        out[target] = joined[col] if col else ""
    out["LON"] = joined.geometry.x.round(6)
    out["LAT"] = joined.geometry.y.round(6)
    out["SECTOR"] = joined["SECTOR"]
    out["DISTRICT"] = joined["DISTRICT"]
    out = out[OUT_COLUMNS]

    out.to_csv(args.out, index=False, lineterminator="\n", encoding="utf-8")
    missing = out["SECTOR"].isna().sum()
    print(f"Wrote {len(out):,} rows to {args.out}")
    print(f"  rows with no sector (will be rejected in PL/SQL): {missing:,}")
    print(f"  sectors found: {out['SECTOR'].nunique()}")


if __name__ == "__main__":
    main()
