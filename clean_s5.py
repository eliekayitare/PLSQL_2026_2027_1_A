import pandas as pd

s5 = pd.read_csv("data/raw/S5_Agricultural_Inputs.csv", low_memory=False).replace(".", pd.NA)
s5["household_id"] = pd.to_numeric(s5["idquest"], errors="coerce")
s5 = s5.dropna(subset=["household_id"]).copy()
s5["household_id"] = s5["household_id"].astype("int64")

clean_i = (
    pd.DataFrame({
        "household_id": s5["household_id"],
        "lime_season_a": s5["s5q1_8"].astype(str).str.strip(),
        "lime_season_b": s5["s5q1_16"].astype(str).str.strip(),
        "organic_fert_used_a": s5["s5q1_1"].astype(str).str.strip(),
        "organic_fert_kg_a": pd.to_numeric(s5["s5q1_2"], errors="coerce").fillna(0.0),
        "inorg_fert_used_a": s5["s5q2_1"].astype(str).str.strip(),
        "inorg_fert_qty_a": pd.to_numeric(s5["s5q2_4"], errors="coerce").fillna(0.0),
        "pesticide_used_a": s5["s5q3_1"].astype(str).str.strip(),
        "pesticide_qty_a": pd.to_numeric(s5["s5q3_4"], errors="coerce").fillna(0.0),
        "pesticide_cost_a": pd.to_numeric(s5["s5q3_6"], errors="coerce").fillna(0.0),
        "seed_type_a1": s5["s5q4_2_a"].astype(str).str.strip(),
        "improved_seed_kg_a1": pd.to_numeric(s5["s5q4_6_a"], errors="coerce").fillna(0.0),
        "seed_spend_a1": pd.to_numeric(s5["s5q4_8_a"], errors="coerce").fillna(0.0),
    })
    .drop_duplicates(subset=["household_id"])
)

clean_i.to_csv("data/clean/clean_inputs.csv", index=False)
print("Saved data/clean/clean_inputs.csv:", clean_i.shape)
print(clean_i.head(5))
