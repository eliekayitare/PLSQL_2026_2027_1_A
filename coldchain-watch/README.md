# ColdChain Watch
**Temperature-driven spoilage risk and produce traceability system** (INSY 8311 - Database Development with PL/SQL, AUCA)

Student: IRAKOZE Nicole Promesse | ID 29185 | Group A | Instructor: Elie Kayitare
Branch: `29185_Irakoze_Nicole_Promesse_finalproject`

## What it does
Milk, fish and tomatoes must stay under a maximum temperature from farm to market. The system records every batch, who holds it, every temperature reading, flags breaches, locks spoiled batches, scores each handler, keeps a tamper-proof history, answers five analytical questions, predicts next-day heat risk and has a chatbot that reads the database.

## Architecture
```
Open-Meteo API --> python/download_weather.py --> CSV --> python/load_staging.py --> WEATHER_STAGING (raw text)
                                                                   | pkg_load (PL/SQL: clean, BULK COLLECT + FORALL)
                                                                   v
                                          DISTRICT_WEATHER (clean)   WEATHER_REJECTS (bad rows + reason)
Website (Flask, app/) --calls only--> PL/SQL packages --> tables --> triggers --> AUDIT_LOG
Chatbot --> AI_READER (SELECT on v_ai_* views only) --> database --> LLM explains the rows
```

## Roles
Farmer, Transporter, Market Agent, Admin. Custody chain: Farmer -> Transporter -> Market Agent; the market agent closes the batch (CLOSED or SPOILED).

## The 7 business rules and where each is enforced
| # | Rule | Enforced in |
|---|------|-------------|
| 1 | One active account per role; inactive users are blocked from every action | `pkg_security.check_access` / `login` (called first by every procedure) |
| 2 | Produce temperature limits: Milk 4 C, Fish 2 C, Tomatoes 13 C | `produce_types`, `pkg_reading.log_temperature`, `pkg_admin.set_limit` |
| 3 | Sequential custody At Farm -> In Transit -> At Market -> Closed/Spoiled | `pkg_batch` (register, handover, close) |
| 4 | Only the current custodian can act on a batch | `pkg_batch`, `pkg_reading` |
| 5 | Spoiled lockout: more than 3 h above the limit in total, or one reading more than 5 C over; only a market agent can close it as spoiled | `trg_reading_spoil`, `pkg_batch.close_batch` |
| 6 | Immutable audit history | `trg_*_audit`, `trg_audit_immutable` |
| 7 | Compliance score below 70% is flagged | `trg_reading_compliance` |

Design principle: **procedures check the rules, triggers do the automatic consequences.**

## The 5 analytical questions
Q1 breach % by produce | Q2 most severe stage | Q3 districts and peak hours for heat risk | Q4 handler compliance | Q5 next-day prediction (moving average vs linear regression, tested on the last 90 days). All are SQL views in `sql/06_views`; the website page `Analytics` reads them live.

## Folder map
- `sql/00_setup` schema user, connection check
- `sql/01_schema` 16 tables, constraints, reference data
- `sql/02_data_load` admin seed, dirty-row test
- `sql/03_packages` pkg_security, pkg_load, pkg_batch, pkg_reading, pkg_admin
- `sql/04_triggers` breach/spoil, compliance, audit
- `sql/05_test_data` users, reset, generator (90 batches)
- `sql/06_views` Q1-Q5 views, pkg_predict
- `sql/07_ai` read-only AI_READER user and v_ai_* views
- `sql/08_web` password columns and seeding
- `sql/09_demo` weather reset, constraint proof
- `python/` weather download and load, charts, chatbot
- `app/` Flask website
- `docs/` ER diagram, charts, demo script

## How to run from scratch
1. Install Oracle XE; in SQL Developer as SYSTEM (XEPDB1) run `sql/00_setup/01_create_user.sql`.
2. As COLDCHAIN run, in order: `sql/01_schema`, `sql/02_data_load/01_seed_admin.sql`, `sql/03_packages`, `sql/04_triggers`, `sql/05_test_data`, `sql/06_views`, `sql/08_web`.
3. As SYSTEM run `sql/07_ai/01_create_ai_reader.sql`; as COLDCHAIN run `sql/07_ai/02_ai_views.sql`.
4. Python 3.12: `python -m venv .venv`, `.venv\Scripts\activate`, `pip install -r requirements.txt`.
5. Copy `.env.example` to `.env` and fill in the passwords and the LLM key (Google Gemini free key; `LLM_MODEL` can be changed there).
6. `python python/download_weather.py`, `python python/load_staging.py`, then in the database `pkg_load.run_load` (or Admin page button) and `pkg_predict.run_predictions`.
7. Website: `python app/app.py` and open http://127.0.0.1:5000. Test users: `admin_nicole`, `farmer_jean`, `transporter_paul`, `market_eric` ... password `Cold#2026` (demo only).

## Honest notes
- Weather is real (Open-Meteo, 4 districts, hourly 2024-2025, 70,176 rows). **Batches and readings are simulated test data** generated on top of the real ambient temperatures, by the real procedures.
- Quantity is stored in the column `quantity_kg`; for milk the number means **liters** (the website and messages show the right unit).
- Each reading counts as one hour above the limit (hourly readings assumption).
- The prediction is for 1 Jan 2026, the day after the last weather day. Moving average was slightly better overall (MAE 1.10 vs 1.16 C); regression won only in Rubavu.
- Passwords are stored as a salted SHA-256 hash (fine for coursework; production should use a slow hash such as bcrypt or Argon2).
- The chatbot cannot write: its database user only has SELECT on the `v_ai_*` views, and it must answer "I don't have that data" when the views do not contain the answer.
