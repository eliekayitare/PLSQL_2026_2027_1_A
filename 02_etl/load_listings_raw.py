import csv
import oracledb

conn = oracledb.connect(user="stayguard", password="StayGuard2026#", dsn="localhost:1521/XEPDB1")
cur = conn.cursor()
cur.execute("TRUNCATE TABLE stg_listings")

cols = [
    "id", "listing_url", "scrape_id", "last_scraped", "source", "name",
    "description", "neighborhood_overview", "picture_url", "host_id", "host_url",
    "host_name", "host_since", "host_location", "host_about", "host_response_time",
    "host_response_rate", "host_acceptance_rate", "host_is_superhost",
    "host_neighbourhood", "host_listings_count", "host_total_listings_count",
    "host_verifications", "host_has_profile_pic", "host_identity_verified",
    "neighbourhood", "neighbourhood_cleansed", "neighbourhood_group_cleansed",
    "latitude", "longitude", "property_type", "room_type", "accommodates",
    "bathrooms", "bathrooms_text", "bedrooms", "beds", "amenities", "price",
    "minimum_nights", "maximum_nights", "has_availability", "availability_30",
    "availability_60", "availability_90", "availability_365",
    "calendar_last_scraped", "number_of_reviews", "number_of_reviews_ltm",
    "number_of_reviews_l30d", "first_review", "last_review",
    "review_scores_rating", "review_scores_accuracy", "review_scores_cleanliness",
    "review_scores_checkin", "review_scores_communication",
    "review_scores_location", "review_scores_value", "license",
    "instant_bookable", "calculated_host_listings_count", "reviews_per_month"
]

num_cols = {
    "id", "scrape_id", "host_id", "host_listings_count", "host_total_listings_count",
    "latitude", "longitude", "accommodates", "bathrooms", "bedrooms", "beds",
    "minimum_nights", "maximum_nights", "availability_30", "availability_60",
    "availability_90", "availability_365", "number_of_reviews",
    "number_of_reviews_ltm", "number_of_reviews_l30d", "review_scores_rating",
    "review_scores_accuracy", "review_scores_cleanliness", "review_scores_checkin",
    "review_scores_communication", "review_scores_location", "review_scores_value",
    "calculated_host_listings_count", "reviews_per_month"
}

placeholders = ", ".join(f":{i+1}" for i in range(len(cols)))
sql = f"INSERT INTO stg_listings ({', '.join(cols)}) VALUES ({placeholders})"

batch = []
total = 0
with open(r"C:\Dev\PL\Capetown\listings.csv", mode="r", encoding="utf-8", newline="") as f:
    reader = csv.DictReader(f)
    for row in reader:
        rec = []
        for c in cols:
            val = row.get(c)
            if val is None or val.strip() == "":
                rec.append(None)
            elif c in num_cols:
                try:
                    rec.append(float(val) if "." in val else int(val))
                except ValueError:
                    rec.append(None)
            else:
                rec.append(val[:4000] if c not in ("description", "neighborhood_overview", "host_about", "amenities") else val)
        batch.append(rec)
        if len(batch) == 5000:
            cur.executemany(sql, batch)
            conn.commit()
            total += len(batch)
            print(f"Inserted {total} raw listings...")
            batch.clear()

if batch:
    cur.executemany(sql, batch)
    conn.commit()
    total += len(batch)

print(f"DONE: {total} raw listings loaded into STG_LISTINGS.")
cur.close()
conn.close()
