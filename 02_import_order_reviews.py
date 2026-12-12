# ==========================================================
# 02_import_order_reviews.py : Import Raw Reviews into Staging
# ==========================================================

import csv
from getpass import getpass
from pathlib import Path

import oracledb

csv_path = Path(
    r"C:\Users\Lewis\Downloads\archive\olist_order_reviews_dataset.csv"
)

columns = (
    "review_id",
    "order_id",
    "review_score",
    "review_comment_title",
    "review_comment_message",
    "review_creation_date",
    "review_answer_timestamp",
)

insert_sql = """
    INSERT INTO stg_order_reviews (
        review_id, order_id, review_score, review_comment_title,
        review_comment_message, review_creation_date, review_answer_timestamp
    ) VALUES (:1, :2, :3, :4, :5, :6, :7)
"""

with csv_path.open(encoding="utf-8-sig", newline="") as file:
    reader = csv.DictReader(file, strict=True)
    if tuple(reader.fieldnames or ()) != columns:
        raise SystemExit("The CSV headers do not match the Olist reviews file.")

    with oracledb.connect(
        user="shop_user",
        password=getpass("Oracle password: "),
        dsn="localhost:1521/XEPDB1",
    ) as connection:
        with connection.cursor() as cursor:
            cursor.execute("SELECT COUNT(*) FROM stg_order_reviews")
            if cursor.fetchone()[0]:
                raise SystemExit("STG_ORDER_REVIEWS already has rows. Import stopped.")

            batch = []
            loaded = 0

            for row in reader:
                if None in row or any(row[column] is None for column in columns):
                    raise ValueError(f"Unexpected fields near CSV line {reader.line_num}")

                batch.append(tuple(row[column] for column in columns))
                if len(batch) == 1000:
                    cursor.executemany(insert_sql, batch)
                    loaded += len(batch)
                    batch.clear()

            if batch:
                cursor.executemany(insert_sql, batch)
                loaded += len(batch)

            if loaded != 99_224:
                raise ValueError(f"Expected 99,224 reviews, but read {loaded:,}.")

        connection.commit()

print(f"Imported {loaded:,} rows into STG_ORDER_REVIEWS.")