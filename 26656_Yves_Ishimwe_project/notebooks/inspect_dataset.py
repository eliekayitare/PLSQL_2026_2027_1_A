import pandas as pd

df = pd.read_csv("data/raw/data.csv", sep="\t")
print(df.shape)
print(list(df.columns))

qa = [f"Q{i}A" for i in range(1, 43)]
print(df[qa].stack().value_counts().sort_index())

print(df["age"].describe())
print("age > 100:", (df["age"] > 100).sum(), " age < 10:", (df["age"] < 10).sum())
print(df["country"].value_counts().head(10))
print("Rwanda rows:", (df["country"] == "RW").sum())
for c in ["gender", "education"]:
    print(c, df[c].value_counts().to_dict())
na = df.isna().sum()
print(na[na > 0])
print("duplicate rows:", df.duplicated().sum())
qe = [f"Q{i}E" for i in range(1, 43)]
print((df[qe].sum(axis=1) / 1000).describe())
