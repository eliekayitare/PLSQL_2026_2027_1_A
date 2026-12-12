# ==========================================================
# 02_import_order_items.py : Import Raw Order Items into Staging
# ==========================================================

import csv
from getpass import getpass
from pathlib import Path

import oracledb

csv_path = (
    Path.home()
    / "Downloads"
    / "archive"
    / "olist_order_items_dataset.csv"
)

expected_rows = 112_650
batch_size = 1_000

columns = (
    "order_id",
    "order_item_id",
    "product_id",
    "seller_id",
    "shipping_limit_date",
    "price",
    "freight_value",
)

insert_sql = """
    INSERT INTO stg_order_items (
        order_id,
        order_item_id,
        product_id,
        seller_id,
        shipping_limit_date,
        price,
        freight_value
    )
    VALUES (:1, :2, :3, :4, :5, :6, :7)
"""

if not csv_path.is_file():
    raise SystemExit(f"CSV file not found: {csv_path}")

with csv_path.open(encoding="utf-8-sig", newline="") as csv_file:
    reader = csv.DictReader(csv_file, strict=True)

    if tuple(reader.fieldnames or ()) != columns:
        raise SystemExit("The CSV headers do not match the Olist order items file.")

    with oracledb.connect(
        user="shop_user",
        password=getpass("Oracle password: "),
        dsn="localhost:1521/XEPDB1",
    ) as connection:
        with connection.cursor() as cursor:
            cursor.execute("SELECT COUNT(*) FROM stg_order_items")
            existing_rows = cursor.fetchone()[0]

            if existing_rows:
                raise SystemExit(
                    f"STG_ORDER_ITEMS already has {existing_rows:,} rows. "
                    "Import stopped to avoid duplicates."
                )

            batch = []
            loaded = 0

            for row in reader:
                if None in row or any(row[column] is None for column in columns):
                    raise ValueError(
                        f"Unexpected number of fields near CSV line {reader.line_num}."
                    )

                batch.append(tuple(row[column] for column in columns))

                if len(batch) == batch_size:
                    cursor.executemany(insert_sql, batch)
                    loaded += len(batch)
                    batch.clear()

            if batch:
                cursor.executemany(insert_sql, batch)
                loaded += len(batch)

            if loaded != expected_rows:
                raise ValueError(
                    f"Expected {expected_rows:,} order items, but read {loaded:,}."
                )

        connection.commit()

print(f"Imported {loaded:,} rows into STG_ORDER_ITEMS.")