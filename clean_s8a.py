import pandas as pd

s8a = pd.read_csv("data/raw/S8_A_Production_Use_storage_and_Expenses.csv", low_memory=False).replace(".", pd.NA)
s8a["household_id"] = pd.to_numeric(s8a["idquest"], errors="coerce")
s8a = s8a.dropna(subset=["household_id"]).copy()
s8a["household_id"] = s8a["household_id"].astype("int64")

clean_h = pd.DataFrame({
    "household_id": s8a["household_id"],
    "crop_name_en": s8a["s8q1_1_2"].astype(str).str.strip(),
    "crop_name_rw": s8a["s8q1_1_1"].astype(str).str.strip(),
    "produced_kg": pd.to_numeric(s8a["s8q1_1_3"], errors="coerce").fillna(0.0),
    "sold_kg": pd.to_numeric(s8a["s8q1_1_5"], errors="coerce").fillna(0.0),
    "price_per_kg_rwf": pd.to_numeric(s8a["s8q1_1_7"], errors="coerce").fillna(0.0),
    "stored_kg": pd.to_numeric(s8a["s8q1_1_15"], errors="coerce").fillna(0.0),
    "post_harvest_loss_kg": pd.to_numeric(s8a["s8q1_1_16"], errors="coerce").fillna(0.0),
    "storage_facility": s8a["s8q1_1_18"].astype(str).str.strip(),
    "storage_pest_cost_rwf": pd.to_numeric(s8a["s8q1_1_24"], errors="coerce").fillna(0.0),
})

clean_h.to_csv("data/clean/clean_harvest_storage.csv", index=False)
print("Saved data/clean/clean_harvest_storage.csv:", clean_h.shape)
print(clean_h.head(5))
