import pandas as pd

s6 = pd.read_csv("data/raw/S6_Agricultural_Practices.csv", low_memory=False).replace(".", pd.NA)
s6["household_id"] = pd.to_numeric(s6["idquest"], errors="coerce")
s6 = s6.dropna(subset=["household_id"]).copy()
s6["household_id"] = s6["household_id"].astype("int64")

clean_p = (
    pd.DataFrame({
        "household_id": s6["household_id"],
        "province": s6["s0q1"].astype(str).str.strip(),
        "district": s6["s0q2"].astype(str).str.strip(),
        "erosion_control": s6["s6q1_1"].astype(str).str.strip(),
        "erosion_increasing": s6["s6q1_3"].astype(str).str.strip(),
        "irrigation_practiced": s6["s6q2_1"].astype(str).str.strip(),
        "irrigation_technique": s6["s6q2_2_1"].astype(str).str.strip(),
    })
    .drop_duplicates(subset=["household_id"])
)

clean_p.to_csv("data/clean/clean_practices.csv", index=False)
print("Saved data/clean/clean_practices.csv:", clean_p.shape)
print(clean_p.head(5))
