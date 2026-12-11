import glob
import os
import pandas as pd


csv_files = sorted(glob.glob("data/raw/*.csv"))
print(f"Found {len(csv_files)} CSV files in data/raw/:\n")

for path in csv_files:
    name = os.path.basename(path)
    print("=" * 60)
    print(f"FILE: {name} ({os.path.getsize(path):,} bytes)")
    with open(path, "r", encoding="utf-8", errors="replace") as f:
        for i in range(5):
            line = f.readline().strip()
            if line:
                print(f"  line {i+1}: {line[:120]}")
