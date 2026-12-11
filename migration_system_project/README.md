# ADVENTIST UNIVERSITY OF CENTRAL AFRICA(AUCA)


# International Migration Monitoring System

Oracle PL/SQL project for **INSY 8311 Database Development with PL/SQL**
Names: Gashemeza James| ID :20252SEN062.

# International Migration Monitoring System

A database that loads the UN International Migrant Stock 2024, cleans it with PL/SQL, answers questions about it, flags big changes automatically, controls who may change data, and lets people ask questions in normal words.

## The problem

The UN publishes migrant numbers as one wide Excel sheet that mixes countries with regional totals, so simple questions are hard to answer. This system turns it into clean, related tables that planners, researchers and NGOs can query safely.

## Data

UN DESA Population Division, *International Migrant Stock 2024* (by sex, destination and origin). Free and public. Eight years: 1990, 1995, 2000, 2005, 2010, 2015, 2020, 2024.

| Step | Rows |
|---|---|
| Raw rows in staging (one row per destination, origin, year, sex) | 229,944 |
| Loaded into `MIGRANT_STOCK` | 224,351 |
| Rejected into `REJECTED_RECORDS` | 5,593 (5,592 origin "Others", 1 bad value) |

`make_staging_csv.py` reshapes the Excel file into `stg_migrant_stock.csv`.

## Database (11 tables + 1 staging table)

```mermaid
erDiagram
    REGION ||--o{ COUNTRY : has
    COUNTRY ||--o{ MIGRANT_STOCK : "destination"
    COUNTRY ||--o{ MIGRANT_STOCK : "origin"
    YEAR_REF ||--o{ MIGRANT_STOCK : year
    SEX_REF ||--o{ MIGRANT_STOCK : sex
    DATA_TYPE_REF ||--o{ MIGRANT_STOCK : type
    MIGRANT_NOTE ||--o{ MIGRANT_STOCK : note
    COUNTRY ||--o{ ARRIVAL_ALERT : "destination and origin"
    MIGRANT_STOCK { number stock_id PK
        number destination_id FK
        number origin_id FK
        number year_value FK
        number sex_id FK
        number migrants }
```

Also: `REJECTED_RECORDS`, `AUDIT_LOG`, `APP_USER`, and the staging table `STG_MIGRANT_STOCK`.

## Roles and rules

| Role | Can do |
|---|---|
| `MIGRATION_ADMIN` | Everything, including delete and data load |
| `DATA_ENTRY_USER` | View, insert, update |
| `ANALYST_USER` | View views and run reports only |

Two layers: Oracle GRANTs, then `PKG_SECURITY` (reads `APP_USER`) and a trigger. Refused attempts are logged as `DENIED` in `AUDIT_LOG`.

Six business rules: valid year; migrants not negative; origin and destination are real countries; origin differs from destination; a rise of 100 percent or more is flagged in `ARRIVAL_ALERT`; only the admin deletes, and every update and delete is logged.

## PL/SQL

| Package | Does |
|---|---|
| `PKG_DATA_LOAD` | Cursor, BULK COLLECT, FORALL SAVE EXCEPTIONS, reject codes R01 to R09 |
| `PKG_SECURITY` | `get_role`, `is_allowed`, `check_permission`, autonomous logging |
| `PKG_REPORTS` | The 5 questions: top destinations, top origins, country trend, sex report, rejected rows |
| `PKG_ANALYSIS` | 3 findings and the 2030 prediction (REGR_SLOPE) |
| `PKG_MENU` | One procedure per user action, clear error messages |

Triggers on `MIGRANT_STOCK`: value and year check, same-country block, arrival-jump alert (compound), audit log, security check.

Custom exceptions: -20010 and -20011 (load), -20020 (security), -20030 (country not found), -20040 to -20042 (rules).

## Run order

Run in SQL Developer as the table owner (`PROJECT`), unless stated.

1. Create `REGION` and `COUNTRY`, then `01_insert_region_country.sql`
2. `02_create_tables.sql`, then the sequences script
3. Reference data: `03_reference_data.sql` and `04_step2_insert_country_types_notes.sql` (do not insert the same rows twice)
4. Import `stg_migrant_stock.csv` into `STG_MIGRANT_STOCK`. Check: 229,944 rows
5. `06_pkg_security.sql`, register the owner in `APP_USER`
6. `05_pkg_data_load_simple.sql`, then `BEGIN pkg_data_load.load_staging_to_clean; END;`
7. `07_pkg_reports.sql`, `08_triggers.sql` (after the load)
8. `09_views_roles_grants.sql`: part A and C as `PROJECT`, part B as `SYSTEM` inside `FREEPDB1`
9. `10_pkg_analysis.sql`, `11_pkg_menu.sql`, `12_ai_views.sql`
10. Demo: `13_final_demo.sql`

## Ask the system in normal words (AI)

`ask_migration_system.ipynb` (or `.py`). A local Ollama model (`llama3.2`) writes one SELECT, our code allows only SELECT on 6 views, it runs as read-only `analyst1`, and the answer uses only the returned rows.



Set `DB_PASSWORD` in the settings cell. Never put real passwords in this repository.

## Results

1. Migrants doubled: 140.8 million (1990) to 282.0 million (2024).
2. Biggest route in 2024: Mexico to United States of America, 11.28 million.
3. Female share fell from 49.3 percent to 47.9 percent.
4. Prediction for 2030: about 294 to 313 million.

## Limits

- No public data exists on illegal border crossings. This measures migrants living in a country (stock), not crossings.
- Totals exclude origin "Others", so they are lower than the UN headline figure.
- Findings are links, not causes. The prediction is a trend line.
