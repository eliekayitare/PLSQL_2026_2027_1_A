import pandas as pd

s2 = pd.read_csv("data/raw/S2_Land_tenure_and_crops_planted.csv", low_memory=False).replace(".", pd.NA)
s2["household_id"] = pd.to_numeric(s2["idquest"], errors="coerce")
s2 = s2.dropna(subset=["household_id"]).copy()
s2["household_id"] = s2["household_id"].astype("int64")

clean_pl = (
    pd.DataFrame({
        "household_id": s2["household_id"],
        "province": s2["s0q1"].astype(str).str.strip(),
        "district": s2["s0q2"].astype(str).str.strip(),
        "agro_zone": s2["s0q3"].astype(str).str.strip(),
        "owns_land": s2["s2q2"].astype(str).str.strip(),
        "rents_land": s2["s2q3"].astype(str).str.strip(),
        "primary_crop_a": s2["s2q15_1"].astype(str).str.strip(),
        "secondary_crop_a": s2["s2q15_2"].astype(str).str.strip(),
        "primary_crop_b": s2["s2q16_1"].astype(str).str.strip(),
        "secondary_crop_b": s2["s2q16_2"].astype(str).str.strip(),
    })
    .drop_duplicates(subset=["household_id"])
)

clean_pl.to_csv("data/clean/clean_plots.csv", index=False)
print("Saved data/clean/clean_plots.csv:", clean_pl.shape)
print(clean_pl.head(5))
