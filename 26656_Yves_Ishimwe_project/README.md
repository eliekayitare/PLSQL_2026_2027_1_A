# MindCheck Rwanda
Mental health awareness and screening system built with Oracle PL/SQL (INSY 8311 final project).

## Structure
- `sql/`        numbered scripts (see run order)
- `web/`        Flask chatbot for citizens, plus counsellor/admin pages (`/staff`)
- `data/raw/`   dataset (`data.csv`, `codebook.txt`) - not pushed to Git
- `notebooks/`  inspect, analysis (charts + findings), prediction, ask-your-system
- `tools/`      `make_staging.py` generates the staging SQL from the real CSV header
- `docs/`       ERD, screenshots, report outline

## Run order
1. As the project user: `sql/01` to `sql/07` (tables, seed, packages, triggers, staff).
2. Copy `data.csv` to `C:\mindcheck_data`, then from the project root:
   `python tools/make_staging.py --dir C:\mindcheck_data` (creates `00` and `08`).
3. As SYS: `sql/00_directory_setup.sql`. As project user: `sql/08_staging.sql`, `sql/09_cleaning.sql`.
4. `SET SERVEROUTPUT ON` then `EXEC load_dass_dataset;` and `SELECT * FROM v_load_report;`
5. `sql/10_views.sql`, then `sql/13_prediction.sql`.
6. As SYS: Part A of `sql/12_readonly_user.sql`; as project user: Part B.
7. Notebooks: `analysis`, then `prediction` (trains and stores the model), then `ask_system`.
8. Website: see `web/README.md`.

## Environment variables
`DB_USER`, `DB_PASSWORD`, `DB_DSN` (default `localhost:1521/FREEPDB1`); optional `DB_RO_USER`, `DB_RO_PASSWORD`.
