import pandas as pd

path = "data/raw/Microdata (STATA)/stata/S5_Agricultural Inputs.dta"
labels = pd.io.stata.StataReader(path).variable_labels()

for col, desc in labels.items():
    low = desc.lower()
    if any(k in low for k in ["seed", "pesticide", "herbicide", "fungicide", "insecticide", "lime", "fertilizer"]):
        print(f"  {col:18s} -> {desc}")
