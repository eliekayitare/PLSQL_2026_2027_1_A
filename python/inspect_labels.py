import os
import pandas as pd

SRC_DIR = "data/raw/Microdata (STATA)/stata"
FILES = [
    "S0_General Information.dta",
    "S2_Land tenure and crops planted.dta",
    "S5_Agricultural Inputs.dta",
    "S6_Agricultural Practices.dta",
    "S8_A_Production Use,storage and Expenses.dta",
    "S8_B_Production Use,Storage and Expenses.dta",
]

for fname in FILES:
    path = os.path.join(SRC_DIR, fname)
    reader = pd.io.stata.StataReader(path)
    labels = reader.variable_labels()
    print("=" * 70)
    print(f"FILE: {fname} ({len(labels)} columns)")
    for col, desc in list(labels.items())[:30]:
        print(f"  {col:18s} -> {desc}")
    if len(labels) > 30:
        print(f"  ... ({len(labels) - 30} more columns)")
