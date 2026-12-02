
from pathlib import Path
import pandas as pd


# STAGE 1: RAW DATA PROFILING

# Project folder locations
BASE_DIR = Path(__file__).resolve().parents[1]

RAW_DIR = BASE_DIR / "raw"
REPORT_DIR = BASE_DIR / "reports"

REPORT_DIR.mkdir(parents=True, exist_ok=True)

# Original dataset locations
INVENTORY_FILE = RAW_DIR / "retail_inventory_ml_apl.csv"
SALES_FILE = RAW_DIR / "retail_sales_ml_apl.csv"


def profile_dataset(file_path, dataset_name):

    print("\n" + "=" * 65)
    print(f"DATA PROFILING: {dataset_name.upper()}")
    print("=" * 65)

    # Check whether the original dataset exists
    if not file_path.exists():
        raise FileNotFoundError(
            f"\nDataset not found: {file_path}\n"
            "Place the original CSV file inside the raw folder."
        )

    # Read the original dataset
    df = pd.read_csv(file_path, low_memory=False)

    # 1. Dataset dimensions
    rows, columns = df.shape

    print("\n1. DATASET DIMENSIONS")
    print(f"Total rows: {rows:,}")
    print(f"Total columns: {columns}")

    # 2. Column information
    print("\n2. COLUMN NAMES")
    for column in df.columns:
        print(f"- {column}")

    # 3. Data types
    print("\n3. DATA TYPES")
    print(df.dtypes.to_string())

    # 4. Missing values
    missing = df.isnull().sum()

    print("\n4. MISSING VALUES")
    print(missing.to_string())
    print(f"Total missing values: {missing.sum():,}")

    # 5. Duplicate records
    duplicates = df.duplicated().sum()

    print("\n5. DUPLICATE RECORDS")
    print(f"Duplicate rows: {duplicates:,}")

    # 6. Numerical statistics
    print("\n6. NUMERICAL STATISTICS")
    print(df.describe(include="number").to_string())

    # 7. Categorical distributions
    print("\n7. CATEGORICAL VALUE DISTRIBUTIONS")

    categorical_columns = df.select_dtypes(
        include=["object", "category"]
    ).columns

    for column in categorical_columns:

        print(f"\nColumn: {column}")

        print(
            df[column]
            .value_counts(dropna=False)
            .head(20)
            .to_string()
        )

    # 8. Column-level profiling report
    profile = pd.DataFrame({
        "Column": df.columns,
        "Data_Type": df.dtypes.astype(str).values,
        "Missing_Values": df.isnull().sum().values,
        "Missing_Percentage": (
            df.isnull().mean().values * 100
        ).round(2),
        "Unique_Values": df.nunique(dropna=False).values
    })

    output_file = (
        REPORT_DIR / f"{dataset_name.lower()}_profile.csv"
    )

    profile.to_csv(output_file, index=False)

    print(f"\nProfile saved to: {output_file}")

    return {
        "Dataset": dataset_name,
        "Total_Rows": rows,
        "Total_Columns": columns,
        "Missing_Values": int(missing.sum()),
        "Duplicate_Rows": int(duplicates)
    }


def main():

    print("\n")
    print("=" * 65)
    print("EVOLUA DATA PROFILING PROCESS")
    print("=" * 65)

    # Profile inventory dataset
    inventory_result = profile_dataset(
        INVENTORY_FILE,
        "Inventory"
    )

    # Profile sales dataset
    sales_result = profile_dataset(
        SALES_FILE,
        "Sales"
    )

    # Combine profiling results
    summary = pd.DataFrame([
        inventory_result,
        sales_result
    ])

    # Save summary report
    summary_file = REPORT_DIR / "profiling_summary.csv"

    summary.to_csv(summary_file, index=False)

    print("\n" + "=" * 65)
    print("FINAL PROFILING SUMMARY")
    print("=" * 65)

    print(summary.to_string(index=False))

    print("\nProfiling summary saved to:")
    print(summary_file)

    print("\nOriginal datasets were not modified.")

    print("\nSTAGE 1 COMPLETED SUCCESSFULLY.")


if __name__ == "__main__":
    main()
