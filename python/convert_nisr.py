import os
import pandas as pd

SRC_DIR = "data/raw/Microdata (STATA)/stata"
TARGET_FILES = [
    "S0_General Information.dta",
    "S2_Land tenure and crops planted.dta",
    "S5_Agricultural Inputs.dta",
    "S6_Agricultural Practices.dta",
    "S8_A_Production Use,storage and Expenses.dta",
    "S8_B_Production Use,Storage and Expenses.dta",
]

for fname in TARGET_FILES:
    path = os.path.join(SRC_DIR, fname)
    df = pd.read_stata(path, convert_categoricals=True)
    out_name = fname.replace(".dta", ".csv").replace(" ", "_").replace(",", "_")
    out_path = os.path.join("data/raw", out_name)
    df.to_csv(out_path, index=False)
    print(f"Converted {fname} -> {out_name} ({len(df)} rows, {len(df.columns)} cols)")
