import pandas as pd
import pyreadstat

file_path = "Raw\AHS2024_Section8_SUSTAINABLE AGRICULTURE.dta"

df, meta = pyreadstat.read_dta(
    file_path,
    encoding="cp1252"
)

# Get variable labels from Stata metadata
labels = dict(zip(
    meta.column_names,
    meta.column_labels
))

# Create a profile for every variable
profiles = []

for col in df.columns:

    missing = df[col].isna().sum()

    profile = {
        "Variable": col,
        "Description": labels.get(col, ""),
        "Data_Type": str(df[col].dtype),
        "Total_Records": len(df),
        "Missing_Values": missing,
        "Missing_Percentage": round(
            missing / len(df) * 100, 2
        ),
        "Unique_Values": df[col].nunique(),
        "Examples": str(
            df[col].dropna().unique()[:5].tolist()
        )
    }

    profiles.append(profile)

# Convert profiles into a DataFrame
profile_df = pd.DataFrame(profiles)

# Display the report
print(profile_df.to_string(index=False))

# Save the report
profile_df.to_excel(
    "Variable_Profile_AHS2024_Section8_SUSTAINABLE AGRICULTURE.xlsx",
    index=False
)