import random
from datetime import datetime, timedelta
import pandas as pd
import oracledb

DB_USER = "agrihub_rw"
DB_PASS = "AgriHub2026"
DB_DSN  = "localhost:1521/XEPDB1"

SAMPLE_HOUSEHOLDS = 1500
random.seed(8311)

def clean_str(val, default=None):
    if pd.isna(val) or str(val).strip() in ("", "nan", "None"):
        return default
    return str(val).strip()

def clean_float(val, default=0.0):
    try:
        if pd.isna(val):
            return default
        return float(val)
    except (ValueError, TypeError):
        return default

def main():
    print("Connecting to Oracle 21c XE (XEPDB1) as AGRIHUB_RW...")
    conn = oracledb.connect(user=DB_USER, password=DB_PASS, dsn=DB_DSN)
    cur = conn.cursor()

    tables_to_clear = [
        "audit_log", "irrigation_alerts", "weather_observations",
        "farm_finances", "harvest_records", "pesticide_applications",
        "seed_logs", "fertilizer_applications", "soil_tests",
        "farm_plots", "farmers", "app_users"
    ]
    for tbl in tables_to_clear:
        cur.execute(f"DELETE FROM {tbl}")
    conn.commit()
    print("Cleared existing rows.")

    # 1. Weather Observations (all 731 days)
    df_weather = pd.read_csv("data/clean/clean_weather.csv")
    weather_rows = [
        (
            datetime.strptime(str(r["obs_date"])[:10], "%Y-%m-%d"),
            clean_float(r["precipitation_mm"]),
            clean_float(r["temp_mean_c"], None),
            clean_float(r["temp_max_c"], None),
            clean_float(r["et0_mm"], None),
        )
        for _, r in df_weather.iterrows()
    ]
    cur.executemany(
        """INSERT INTO weather_observations
           (obs_date, precipitation_mm, temp_mean_c, temp_max_c, et0_mm)
           VALUES (:1, :2, :3, :4, :5)""",
        weather_rows,
    )
    print(f"Loaded {len(weather_rows)} rows into WEATHER_OBSERVATIONS.")

    # 2. Cleaned NISR Datasets
    df_hh   = pd.read_csv("data/clean/clean_households.csv")
    df_plot = pd.read_csv("data/clean/clean_plots.csv")
    df_prac = pd.read_csv("data/clean/clean_practices.csv")
    df_inp  = pd.read_csv("data/clean/clean_inputs.csv")
    df_harv = pd.read_csv("data/clean/clean_harvest_storage.csv")

    active_ids = set(df_plot["household_id"].dropna().astype(int))
    df_hh_active = df_hh[df_hh["household_id"].isin(active_ids)].drop_duplicates("household_id")
    df_hh_sample = df_hh_active.sample(n=min(SAMPLE_HOUSEHOLDS, len(df_hh_active)), random_state=8311)
    selected_ids = set(df_hh_sample["household_id"].astype(int))

    # 3. Users (Admin + Sector Agronomists + Smallholder Farmers)
    cur.execute(
        """INSERT INTO app_users (full_name, phone_or_email, role_name, district, sector_name, is_active)
           VALUES ('Eric Kayihura', 'admin@agrihub.rw', 'SYSTEM_ADMIN', 'Gasabo', 'Remera', 'Y')"""
    )
    districts = sorted(df_hh_sample["district"].dropna().unique())
    agronomist_by_district = {}
    for dist in districts:
        email = f"agronomist.{dist.lower().replace(' ', '_')}@agrihub.rw"
        cur.execute(
            """INSERT INTO app_users (full_name, phone_or_email, role_name, district, sector_name, is_active)
               VALUES (:1, :2, 'SECTOR_AGRONOMIST', :3, 'Central Sector', 'Y')""",
            (f"Agronomist {dist}", email, dist),
        )
    conn.commit()

    cur.execute("SELECT district, user_id FROM app_users WHERE role_name = 'SECTOR_AGRONOMIST'")
    for dist, uid in cur.fetchall():
        agronomist_by_district[dist] = uid

    farmer_user_rows = []
    for _, r in df_hh_sample.iterrows():
        hh_id = int(r["household_id"])
        dist = clean_str(r["district"], "Kigali")
        name = clean_str(r["head_name"], f"Farmer HH-{hh_id}")
        phone = f"+250{hh_id}"
        farmer_user_rows.append((name, phone, dist))

    cur.executemany(
        """INSERT INTO app_users (full_name, phone_or_email, role_name, district, sector_name, is_active)
           VALUES (:1, :2, 'SMALLHOLDER_FARMER', :3, 'Sector 1', 'Y')""",
        farmer_user_rows,
    )
    conn.commit()

    cur.execute("SELECT phone_or_email, user_id FROM app_users WHERE role_name = 'SMALLHOLDER_FARMER'")
    phone_to_uid = dict(cur.fetchall())

    # 4. FARMERS
    farmer_rows = []
    for _, r in df_hh_sample.iterrows():
        hh_id = int(r["household_id"])
        prov  = clean_str(r["province"], "Unknown")
        dist  = clean_str(r["district"], "Unknown")
        act   = clean_str(r["agri_activity"], "Cropping only")
        coop  = clean_str(r["coop_member"], "No")
        phone = f"+250{hh_id}"
        uid   = phone_to_uid.get(phone)
        agro  = agronomist_by_district.get(dist)
        farmer_rows.append((hh_id, uid, agro, prov, dist, act, coop))

    cur.executemany(
        """INSERT INTO farmers
           (household_id, user_id, agronomist_id, province, district, agri_activity, coop_member)
           VALUES (:1, :2, :3, :4, :5, :6, :7)""",
        farmer_rows,
    )
    conn.commit()
    print(f"Loaded {len(farmer_rows)} rows into FARMERS.")

    # 5. FARM_PLOTS
    df_pp = pd.merge(
        df_plot[df_plot["household_id"].isin(selected_ids)].drop_duplicates("household_id"),
        df_prac[df_prac["household_id"].isin(selected_ids)].drop_duplicates("household_id"),
        on=["household_id", "province", "district"],
        how="left",
    )
    plot_rows = []
    for _, r in df_pp.iterrows():
        plot_rows.append((
            int(r["household_id"]),
            clean_str(r["agro_zone"], "Highland cropland"),
            clean_str(r["owns_land"], "Yes"),
            clean_str(r["rents_land"], "No"),
            clean_str(r["primary_crop_a"], "Bush bean"),
            clean_str(r["secondary_crop_a"]),
            clean_str(r["primary_crop_b"], "Maize"),
            clean_str(r["secondary_crop_b"]),
            clean_str(r["erosion_control"], "No"),
            clean_str(r["irrigation_practiced"], "No"),
            clean_str(r["irrigation_technique"]),
        ))
    cur.executemany(
        """INSERT INTO farm_plots
           (household_id, agro_zone, owns_land, rents_land,
            primary_crop_a, secondary_crop_a, primary_crop_b, secondary_crop_b,
            erosion_control, irrigation_practiced, irrigation_technique)
           VALUES (:1, :2, :3, :4, :5, :6, :7, :8, :9, :10, :11)""",
        plot_rows,
    )
    conn.commit()
    print(f"Loaded {len(plot_rows)} rows into FARM_PLOTS.")

    cur.execute("SELECT household_id, plot_id FROM farm_plots")
    hh_to_plot = dict(cur.fetchall())

    # 6. SOIL_TESTS, FERTILIZER_APPLICATIONS, SEED_LOGS, PESTICIDE_APPLICATIONS
    df_inp_sub = df_inp[df_inp["household_id"].isin(selected_ids)].drop_duplicates("household_id")
    soil_rows, fert_rows, seed_rows, pest_rows, finance_rows = [], [], [], [], []
    base_date = datetime(2025, 9, 15)

    for _, r in df_inp_sub.iterrows():
        hh_id = int(r["household_id"])
        plot_id = hh_to_plot.get(hh_id)
        if not plot_id:
            continue

        lime_used = clean_str(r["lime_season_a"], "No") == "Yes"
        soil_ph = round(random.uniform(5.6, 6.7), 2) if lime_used else round(random.uniform(4.6, 6.5), 2)
        lime_flag = "Y" if lime_used else "N"
        lime_kg = round(random.uniform(150, 600), 2) if lime_used else 0.0
        soil_rows.append((plot_id, base_date, soil_ph, lime_flag, lime_kg))

        org_kg = clean_float(r["organic_fert_kg_a"])
        if org_kg > 0:
            fert_rows.append((plot_id, "2026_A", "ORGANIC", org_kg, base_date + timedelta(days=5)))

        inorg_kg = clean_float(r["inorg_fert_qty_a"])
        if inorg_kg > 0:
            fert_rows.append((plot_id, "2026_A", "INORGANIC", inorg_kg, base_date + timedelta(days=7)))

        seed_raw = clean_str(r["seed_type_a1"], "Traditional seeds")
        seed_cat = "CERTIFIED" if "improved" in seed_raw.lower() or "certified" in seed_raw.lower() else "TRADITIONAL"
        cert_no  = f"RAB-CERT-{hh_id}" if seed_cat == "CERTIFIED" else None
        seed_kg  = clean_float(r["improved_seed_kg_a1"])
        seed_rwf = clean_float(r["seed_spend_a1"])
        if seed_kg > 0 or seed_rwf > 0:
            seed_rows.append((plot_id, "Maize", seed_cat, cert_no, max(seed_kg, 5.0), seed_rwf, base_date + timedelta(days=10)))
            if seed_rwf > 0:
                finance_rows.append((hh_id, "2026_A", "EXPENSE", "SEED_PURCHASE", seed_rwf, base_date + timedelta(days=10)))

        pest_qty = clean_float(r["pesticide_qty_a"])
        pest_rwf = clean_float(r["pesticide_cost_a"])
        if pest_qty > 0:
            safe_max = max(round(pest_qty * 1.25, 2), 5.0)
            pest_rows.append((plot_id, "Cypermethrin 5% EC", pest_qty, safe_max, base_date + timedelta(days=30), 14, pest_rwf))
            if pest_rwf > 0:
                finance_rows.append((hh_id, "2026_A", "EXPENSE", "PESTICIDE_PURCHASE", pest_rwf, base_date + timedelta(days=30)))

    cur.executemany(
        """INSERT INTO soil_tests (plot_id, test_date, soil_ph, lime_applied, lime_qty_kg)
           VALUES (:1, :2, :3, :4, :5)""",
        soil_rows,
    )
    cur.executemany(
        """INSERT INTO fertilizer_applications (plot_id, season_code, fertilizer_type, quantity_kg, application_date)
           VALUES (:1, :2, :3, :4, :5)""",
        fert_rows,
    )
    cur.executemany(
        """INSERT INTO seed_logs (plot_id, crop_name, seed_category, certification_no, quantity_kg, seed_cost_rwf, planted_date)
           VALUES (:1, :2, :3, :4, :5, :6, :7)""",
        seed_rows,
    )
    cur.executemany(
        """INSERT INTO pesticide_applications
           (plot_id, pesticide_name, dose_liters_or_kg, max_safe_dose, application_date, pre_harvest_days, cost_rwf)
           VALUES (:1, :2, :3, :4, :5, :6, :7)""",
        pest_rows,
    )
    conn.commit()
    print(f"Loaded SOIL_TESTS ({len(soil_rows)}), FERTILIZER ({len(fert_rows)}), SEED_LOGS ({len(seed_rows)}), PESTICIDES ({len(pest_rows)}).")

    # 7. HARVEST_RECORDS & FARM_FINANCES
    df_harv_sub = df_harv[df_harv["household_id"].isin(selected_ids)].head(4000)
    harvest_rows = []
    harv_date = datetime(2026, 1, 20)

    for _, r in df_harv_sub.iterrows():
        hh_id     = int(r["household_id"])
        plot_id   = hh_to_plot.get(hh_id)
        crop_en   = clean_str(r["crop_name_en"], "Bush bean")
        crop_rw   = clean_str(r["crop_name_rw"], "Ibishyimbo")
        prod_kg   = clean_float(r["produced_kg"])
        sold_kg   = clean_float(r["sold_kg"])
        price_rwf = clean_float(r["price_per_kg_rwf"])
        stor_kg   = clean_float(r["stored_kg"])
        loss_kg   = clean_float(r["post_harvest_loss_kg"])
        facility  = clean_str(r["storage_facility"], "Household granary")
        pest_cost = clean_float(r["storage_pest_cost_rwf"])
        moisture  = round(random.uniform(11.0, 12.9), 2)

        harvest_rows.append((
            hh_id, plot_id, crop_en, crop_rw, harv_date,
            prod_kg, sold_kg, price_rwf, stor_kg, loss_kg,
            moisture, facility, "APPROVED"
        ))

        rev_rwf = round(sold_kg * price_rwf, 2)
        if rev_rwf > 0:
            finance_rows.append((hh_id, "2026_A", "REVENUE", f"CROP_SALE_{crop_en.upper()[:25]}", rev_rwf, harv_date))
        if pest_cost > 0:
            finance_rows.append((hh_id, "2026_A", "EXPENSE", "STORAGE_PEST_CONTROL", pest_cost, harv_date))

    cur.executemany(
        """INSERT INTO harvest_records
           (household_id, plot_id, crop_name_en, crop_name_rw, harvest_date,
            produced_kg, sold_kg, price_per_kg_rwf, stored_kg, post_harvest_loss_kg,
            moisture_pct, storage_facility, storage_status)
           VALUES (:1, :2, :3, :4, :5, :6, :7, :8, :9, :10, :11, :12, :13)""",
        harvest_rows,
    )
    cur.executemany(
        """INSERT INTO farm_finances
           (household_id, season_label, entry_type, category, amount_rwf, recorded_date)
           VALUES (:1, :2, :3, :4, :5, :6)""",
        finance_rows,
    )
    conn.commit()
    print(f"Loaded HARVEST_RECORDS ({len(harvest_rows)}) and FARM_FINANCES ({len(finance_rows)}).")

    cur.close()
    conn.close()
    print("ETL load completed successfully!")

if __name__ == "__main__":
    main()
