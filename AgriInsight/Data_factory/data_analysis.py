import glob
import pandas as pd
import pyreadstat

var_rows, file_rows = [], []

for path in sorted(glob.glob("Raw\AHS2024_Section1_HOUSEHOLD MEMBERS CHARACTERISTICS.dta")):
    df, meta = pyreadstat.read_dta(
        path,
        encoding="cp1252"
    )          # reads data and metadata

    file_rows.append({
        "file": path,
        "cases": meta.number_rows,
        "variables": meta.number_columns,
    })

    for name, label in zip(meta.column_names, meta.column_labels):
        s = df[name]

        # Non-missing count (empty strings count as missing for text columns)
        if s.dtype == object:
            non_missing = int((s.astype(str).str.strip() != "").sum())
        else:
            non_missing = int(s.notna().sum())

        is_numeric = pd.api.types.is_numeric_dtype(s)
        var_rows.append({
            "file": path,
            "variable": name,
            "label": label,
            "stata_type": meta.original_variable_types.get(name),
            "non_missing": non_missing,
            "min": s.min() if is_numeric and non_missing else None,
            "max": s.max() if is_numeric and non_missing else None,
            "value_labels": str(meta.variable_value_labels.get(name, "")),
        })

with pd.ExcelWriter("ahs_variables.xlsx") as xl:
    pd.DataFrame(file_rows).to_excel(xl, sheet_name="files", index=False)
    pd.DataFrame(var_rows).to_excel(xl, sheet_name="variables", index=False)

print(pd.DataFrame(file_rows))