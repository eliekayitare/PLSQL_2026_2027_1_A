#!/usr/bin/env python3
"""Reconciliation tests: staging CSVs vs raw Stata files and vs the target schema.

Run after the pipeline:   python tests/test_staging.py --raw raw --out staging
Exit code 0 = all checks passed.
"""
import argparse
import random
import sys
from pathlib import Path

import numpy as np
import pandas as pd

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
from etl_pipeline.extract import extract                  # noqa: E402
from etl_pipeline.schema import ENTITIES, BY_NAME             # noqa: E402
from etl_pipeline.transform import clean, crop_var, group_var,normalise_packed, packed_kind, PLOT_KEY  # noqa: E402

FAILS = []


def check(cond, msg):
    print(("  PASS  " if cond else "  FAIL  ") + msg)
    if not cond:
        FAILS.append(msg)


def load(out):
    st = {}
    for e in ENTITIES:
        st[e["entity"]] = pd.read_csv(out / e["file"], dtype=str, keep_default_na=False, na_values=[""])
    rej = {}
    for e in ENTITIES:
        p = out / "rejected" / e["file"].replace(".csv", "_rejected.csv")
        rej[e["entity"]] = len(pd.read_csv(p, dtype=str)) if p.exists() else 0
    return st, rej


def same(a, b):
    """Compare a staged text value with a raw value."""
    if pd.isna(a) and (b is None or (isinstance(b, float) and np.isnan(b)) or b is pd.NA or str(b).strip() in ("", ".")):
        return True
    if pd.isna(a):
        return False
    try:
        return abs(float(a) - float(b)) <= max(0.006, 1e-6 * abs(float(b)))   # DECIMAL(…,2) rounding
    except (TypeError, ValueError):
        return str(a) == str(b).strip()


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--raw", default="raw", type=Path)
    ap.add_argument("--out", default="staging", type=Path)
    a = ap.parse_args()
    S = {k: clean(v.df) for k, v in extract(a.raw).items()}
    st, rej = load(a.out)

    print("1. Columns match the target schema")
    for e in ENTITIES:
        check(list(st[e["entity"]].columns) == [c["name"] for c in e["columns"]], f"{e['entity']} column names and order")

    print("2. Row counts reconcile with the raw files (staged + rejected = expected)")
    s34 = S["s34"]
    expected = {
        "HOUSEHOLD": len(S["s0"]), "HOUSEHOLD_MEMBER": len(S["s1"]), "SUSTAINABLE_AGRICULTURE": len(S["s8"]),
        "EXTENSION_PROGRAMME": len(S["s6"]), "AGRICULTURAL_TOOL": len(S["s7"]),
        "PLOT": len(pd.concat([S["s2"][PLOT_KEY], s34[PLOT_KEY]]).drop_duplicates()),
        "PLOT_CROP": int(sum(s34[crop_var("s3_q4", n)].notna().sum() for n in range(1, 8))),
        "PLOT_INPUT_PRACTICE": len(s34),
        "PLOT_INORGANIC_FERTILIZER": int(sum(s34[group_var("s4_q6", n)].notna().sum() for n in range(1, 5))),
        "PLOT_PESTICIDE": int(sum(s34[group_var("s4_q13", n)].notna().sum() for n in range(1, 5))),
    }
    for name, exp in expected.items():
        got = len(st[name]) + rej[name]
        check(got == exp, f"{name}: {len(st[name]):,} staged + {rej[name]} rejected = {got:,} (expected {exp:,})")

    print("3. Keys are unique and every foreign key has a parent")
    for e in ENTITIES:
        df = st[e["entity"]]
        check(not df.duplicated(e["primary_key"]).any() and df[e["primary_key"]].notna().all().all(),
              f"{e['entity']} primary key unique and not null")
        for parent in e["parents"]:
            ppk = BY_NAME[parent]["primary_key"]
            m = df[ppk].merge(st[parent][ppk].drop_duplicates(), on=ppk, how="left", indicator=True)
            check(m["_merge"].eq("both").all(), f"{e['entity']} -> {parent}")

    print("4. Cell values match the raw data (random sample of 300 cells per entity)")
    random.seed(1)
    raw_for = {"HOUSEHOLD_MEMBER": ("s1", ["hhid", "pid"]), "SUSTAINABLE_AGRICULTURE": ("s8", ["hhid"]),
               "EXTENSION_PROGRAMME": ("s6", ["hhid", "s6q1"]), "PLOT_INPUT_PRACTICE": ("s34", PLOT_KEY)}
    for name, (src, key) in raw_for.items():
        df = st[name].astype({k: float for k in key}).merge(S[src].astype({k: float for k in key}), on=key,
                                                             suffixes=("", "__raw"))
        cols = [c for c in BY_NAME[name]["columns"] if c["name"] not in key]
        bad = 0
        for _ in range(300):
            c = random.choice(cols); i = random.randrange(len(df))
            rawv = df.at[i, c["name"] + "__raw"]
            k = packed_kind(c)
            if k:
                rawv = normalise_packed(rawv, k)[0]
            bad += not same(df.at[i, c["name"]], rawv)
        check(bad == 0, f"{name}: {bad} mismatches in 300 sampled cells")
    crop = st["PLOT_CROP"].astype({"hhid": float, "Season": float, "s2q1": float, "crop_seq_no": int})
    m = crop.merge(s34.astype({k: float for k in PLOT_KEY}), on=PLOT_KEY)
    attrs = [c for c in BY_NAME["PLOT_CROP"]["columns"] if c["name"] not in PLOT_KEY + ["crop_seq_no"]]
    bad = 0
    for _ in range(300):
        c = random.choice(attrs); i = random.randrange(len(m)); n = int(m.at[i, "crop_seq_no"])
        rawv = m.at[i, crop_var(c["name"], n)]
        k = packed_kind(c)
        if k:
            rawv = normalise_packed(rawv, k)[0]
        bad += not same(m.at[i, c["name"]], rawv)
    check(bad == 0, f"PLOT_CROP (unpivoted): {bad} mismatches in 300 sampled cells")

    print("5. Totals are preserved for key measures")
    tot_raw = sum(pd.to_numeric(s34[crop_var("s3_q20", n)], errors="coerce").sum() for n in range(1, 8))
    tot_st = pd.to_numeric(crop["s3_q20"]).sum()
    rej_crop = a.out / "rejected" / "07_plot_crop_rejected.csv"
    tot_rej = pd.to_numeric(pd.read_csv(rej_crop)["s3_q20"]).sum() if rej_crop.exists() else 0
    check(abs(tot_raw - tot_st - tot_rej) < 1, f"total harvest kg: raw {tot_raw:,.0f} = staged {tot_st:,.0f} + rejected {tot_rej:,.0f}")
    w_raw, w_st = S["s0"]["weight"].sum(), pd.to_numeric(st["HOUSEHOLD"]["weight"]).sum()
    check(abs(w_raw - w_st) < 1, f"sum of household weights: raw {w_raw:,.0f} = staged {w_st:,.0f}")

    print(f"\n{'ALL CHECKS PASSED' if not FAILS else f'{len(FAILS)} CHECK(S) FAILED'}")
    return 1 if FAILS else 0


if __name__ == "__main__":
    sys.exit(main())
