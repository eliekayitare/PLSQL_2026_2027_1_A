import os
import pandas as pd

os.makedirs("data/clean", exist_ok=True)

# 1. Clean S0 households
s0 = pd.read_csv("data/raw/S0_General_Information.csv", low_memory=False).replace(".", pd.NA)
s0["household_id"] = pd.to_numeric(s0["idquest"], errors="coerce")
s0 = s0.dropna(subset=["household_id"]).copy()
s0["household_id"] = s0["household_id"].astype("int64")
s0["agri_activity"] = s0["s0q13"].astype(str).str.strip()

clean_hh = (
    s0[["household_id", "s0q1", "s0q2", "s0q7", "agri_activity", "s0q14"]]
    .rename(
        columns={
            "s0q1": "province",
            "s0q2": "district",
            "s0q7": "head_name",
            "s0q14": "coop_member",
        }
    )
    .drop_duplicates(subset=["household_id"])
)
clean_hh.to_csv("data/clean/clean_households.csv", index=False)
print("Saved data/clean/clean_households.csv:", clean_hh.shape)
print(clean_hh.head(3))

# 2. Clean Open-Meteo weather (metadata header is on rows 1-3)
w = pd.read_csv("data/raw/open-meteo-2.36S29.57E1669m.csv", skiprows=3)
clean_w = pd.DataFrame(
    {
        "obs_date": pd.to_datetime(w["time"], errors="coerce").dt.strftime("%Y-%m-%d"),
        "precipitation_mm": pd.to_numeric(w.iloc[:, 1], errors="coerce").fillna(0.0),
        "temp_mean_c": pd.to_numeric(w.iloc[:, 2], errors="coerce"),
        "temp_max_c": pd.to_numeric(w.iloc[:, 3], errors="coerce"),
        "et0_mm": pd.to_numeric(w.iloc[:, 4], errors="coerce"),
    }
).dropna(subset=["obs_date"])

clean_w.to_csv("data/clean/clean_weather.csv", index=False)
print("\nSaved data/clean/clean_weather.csv:", clean_w.shape)
print(clean_w.head(3))
