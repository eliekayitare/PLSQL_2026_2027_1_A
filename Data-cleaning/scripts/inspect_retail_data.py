
import pandas as pd
from pathlib import Path

raw_folder = Path("raw")

for file in raw_folder.glob("*.csv"):

    df = pd.read_csv(file)

    print("\n" + "=" * 60)
    print("FILE:", file.name)
    print("=" * 60)

    print("TOTAL ROWS:", len(df))

    print("\nMISSING VALUES:")
    missing = df.isna().sum()
    print(missing[missing > 0].to_string())

    print("\nFULL PRODUCT DESCRIPTION EXAMPLES:")

    descriptions = df["Product Description"].drop_duplicates().head(10)

    for description in descriptions:
        print(description)

    print(
        "\nUNIQUE PRODUCT DESCRIPTIONS:",
        df["Product Description"].nunique()
    )

    print("\nDESCRIPTION LENGTHS:")
    print(df["Product Description"].str.len().describe())

    print("\nEMPTY OR WHITESPACE-ONLY DESCRIPTIONS:")

    empty = (
        df["Product Description"]
        .dropna()
        .str.strip()
        .eq("")
        .sum()
    )

    print(empty)
