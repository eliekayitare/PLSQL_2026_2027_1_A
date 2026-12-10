# Rwanda Blood Bank and Donor Matching System
INSY 8311 final project · Rugema Bill Gates · ID 28293 · Oracle PL/SQL + Streamlit + Ollama

**Problem:** hospitals cannot see live blood stock, nobody tracks when a donor may give again, units expire unnoticed, and shortages are seen too late.
**Users:** Donor · Hospital Staff · Blood Bank Officer · Admin.

## Data: what is real and what is not
- **REAL, public:** *Daily Blood Donations by Blood Group*, Ministry of Health Malaysia / National Blood Centre, on data.gov.my (CC BY 4.0).
  Page: https://data.gov.my/data-catalogue/blood_donations · CSV: https://storage.data.gov.my/healthcare/blood_donations.csv
  Columns `date, blood_type (A/B/AB/O/all), donations`, daily from 2006-01-01. It is loaded to staging, cleaned in PL/SQL, and used for the questions and the forecast.
  **After you download it, count the rows (`python python/load_staging.py` prints the count) and put the exact number in your report and proposal.**
- **DEMO operational data:** users, hospitals, and the 120 "Demo Donor" records, donations and requests created by `sql/09_seed_demo_stock.sql` and by using the system. This is test data for the demo, not part of the real-data claim. Say so in the report.

## 1. Setup (VS Code, Windows)
1. VS Code extensions: **Oracle SQL Developer Extension for VS Code** (`Oracle.sql-developer`), **Python**, **Jupyter**.
2. `python -m venv .venv` → activate → `pip install -r requirements.txt`
3. Copy `.env.example` to `.env` and put your SYSTEM password in it (`.env` is git-ignored).
4. Oracle XE service name is assumed to be `XEPDB1` (`DB_DSN` in `.env`).

## 2. Build order
```
python python/run_sql.py --admin sql/00_admin_setup.sql      # as SYSTEM: creates BLOOD_BANK + AI_READER users
python python/run_sql.py sql/01_tables.sql sql/02_rules_security_audit.sql sql/03_seed_reference.sql
python python/run_sql.py sql/04_pkg_load.sql sql/05_pkg_actions.sql sql/06_triggers.sql sql/07_views.sql sql/08_ai_reader.sql
python python/load_staging.py --run                           # downloads the CSV, loads staging, runs the PL/SQL cleaning load
python python/run_sql.py sql/09_seed_demo_stock.sql           # demo donors + today's stock, through the real procedures
python python/predict.py                                      # forecast (3 methods compared) + alerts
streamlit run python/app.py                                   # website
```
Any `.sql` file also runs in the SQL Developer extension (it understands `/`). `run_sql.py` prints compile errors at the end.
To test the reject paths first: `python python/make_sample_csv.py` then `python python/load_staging.py data/sample_dirty_daily.csv --run` (synthetic test file, never for submission; reload the real file afterwards).

## 3. Where each requirement lives
| Requirement | Where |
|---|---|
| 10+ related tables, PK/FK/CHECK | `sql/01_tables.sql`: 18 tables + 1 staging (`pk_ fk_ uq_ ck_` names) |
| Real data → staging → PL/SQL → clean table; rejects kept with reason; load report | `stg_daily_raw` → `pkg_load.run_load` (`BULK COLLECT … LIMIT` + `FORALL`) → `daily_donations`, `load_rejects`, `v_load_report` |
| Data problems found and decisions | header of `sql/04_pkg_load.sql`: bad date/group/number, negatives, duplicates → rejected; zero days and extreme days → kept and flagged (`quality_flag`); extreme days left out of monthly averages |
| Business rules in PL/SQL, clear errors | R1 90-day gap `-20010` · R2 zero stock `-20011` · R3 admin-only delete `-20012` · R4 inactive `-20001` · R5 wrong role `-20002` · R6 age 18-65 `-20013` · R7 volume 350-550 ml `-20014` · R8 not enough usable stock `-20015`. Constants in `pkg_rules`; R1/R2/R3/R6/R7 are triggers so they also stop direct SQL |
| Users, roles, active check on every action | `pkg_security.require_role`, first line of every public procedure |
| 4+ automatic actions | `trg_donation_verified`, `trg_unit_stock_sync`, `trg_stock_low_alert`, `trg_request_urgent_alert`, `trg_request_times` |
| History (who/what/when) | `audit_log` + `trg_audit_*` + `pkg_audit` (application user and DB user; APPROVE/VERIFY/LOAD logged too) |
| 5+ questions answered | Q1 stock, Q2 eligible donors, Q3 most requested, Q4 expiry waste, Q5 fulfilment time (system); Q6 yearly trend, Q7 weekday, Q8 ABO share (real data): views in `sql/07_views.sql`, charts in `python/analysis.py` and the dashboard |
| 3 findings | `python/analysis.py` prints Findings 1-3 from the real data; write the sentences with the real numbers in your report |
| Prediction (3 methods compared, used in the system) | `python/predict.py` → `forecast_eval`, `donation_forecast` → `pkg_forecast.raise_forecast_alerts` (alert if next month is >20% below usual) |
| Ask your system (AI, views only, never invents) | `python/ask_ai.py`: Ollama → one validated `SELECT` on `v_ai_*` → run as read-only `AI_READER` |
| Easy to use | Option A: `python/app.py` (Streamlit calls only PL/SQL packages) |

## 4. Demo order (matches the instructor's demo video)
1 problem (30 s) → 2 `git branch` + `git log` → 3 ER diagram → 4 constraint query → 5 load + reject report → 6 break each rule → 7 inactive / wrong role → 8 triggers → 9 audit → 10 charts + 3 findings → 11 prediction → 12 Ask the data (one answerable question, one it cannot answer) → 13 website → 14 live rule change. `sql/10_demo_script.sql` covers steps 4-11 and 14.
**Step 14 example:** set `c_min_gap_days` to 60 in `pkg_rules`, run `ALTER PACKAGE pkg_rules COMPILE;`, repeat the R1 test.

## 5. Git (own branch, many small commits)
Repository: `eliekayitare/PLSQL_2026_2027_1_A` (class repository). Work only on your own branch.
```
git clone https://github.com/eliekayitare/PLSQL_2026_2027_1_A.git
cd PLSQL_2026_2027_1_A
git checkout -b 28293_Bill_Rugema_finalproject
git add <files of this step> && git commit -m "Add tables" && git push -u origin 28293_Bill_Rugema_finalproject
```
Branch name: `ID_firstname_lastname_finalproject` (instruction 8). Per instruction 8 the proposal and the final project are both pushed to this branch. The proposal PDF is `docs/28293_Bill_Rugema_proposal.pdf`. Step 1 of the brief also names a `..._proposal` branch, so the proposal is also pushed to `28293_Bill_Rugema_proposal`.
Suggested commits: tables → reference data → rules/security/audit → load package → load run → triggers → action packages → views → forecast → AI → Streamlit → notebook and charts → README/report. Never push to `main`, never open a pull request, never commit `.env`.

## 6. Know your code
You must explain every part when asked (a section you cannot explain scores 0). For each file, be ready to say what it does, why, and which rule or requirement it serves.

## 7. Known limits (be honest in the report)
- Run on Oracle XE 21c (XEPDB1): scripts 00 to 09 ran with 0 statement errors and the real data loaded (38,240 rows, 0 rejected). Rules R2 and R6 still need their live error screenshots.
- The real data is national (Malaysia), aggregate and by ABO group only. It cannot describe individual donors or Rwandan hospitals; those parts are demo data created by the system.
- Streamlit login is a demo user picker with no passwords; real use needs authentication.
- Forecasts are averages per day per ABO group. The last month in the file is usually incomplete and is dropped before forecasting.

## 8. Results and screenshots
Load run 1: 38,240 rows read, 38,240 loaded, 0 rejected, 52 ZERO_DAY and 52 HIGH_OUTLIER days flagged. The 'all' total is 1 or 2 higher than A+B+AB+O on 299 days (3.9%); rows kept as published.
Forecast (MAE, donations per day, last 12 months): A 17.11, B 23.07, AB 6.21, O 28.52 with linear regression, the best of three methods for every group.
Report: `docs/28293_Bill_Rugema_report.pdf` (rebuild with `python docs/make_report.py`). ER diagram: `docs/ER_diagram.png`. Notebook: `python/analysis.ipynb`.

| Screenshot | What it shows |
|---|---|
| `docs/screenshots/01_total_check_299_days.png` | v_total_check: 299 days where 'all' differs from the group sum |
| `docs/screenshots/02_data_load_report.png` | Load report and rejected-rows table |
| `docs/screenshots/03_admin_users_page.png` | Admin page: accounts, status change, delete donor |
| `docs/screenshots/04_rule_R1_90_day_gap.png` | Rule R1 error |
| `docs/screenshots/05_rule_R7_volume.png` | Rule R7 error |
| `docs/screenshots/06_donation_recorded_pending.png` | A valid donation, waiting for verification |
| `docs/screenshots/07_hospital_request_sent.png` | Hospital staff request |
| `docs/screenshots/08_rule_R8_insufficient_stock.png` | Rule R8 error |
| `docs/screenshots/09_demo_tables_and_constraints.png` | Tables with PK, FK and check counts |
| `docs/screenshots/10_triggers_and_stock.png` | Triggers installed and stock by blood type |
| `docs/screenshots/11_audit_history_and_questions.png` | History (who, what, when) and the real-data questions |
| `docs/screenshots/12_forecast_mae_and_predictions.png` | Forecast methods compared and predictions |
| `docs/screenshots/13_ai_answer_O_positive_stock.png` | AI answers from the views |
| `docs/screenshots/14_ai_refuses_passwords.png`, `15_ai_refuses_delete.png` | AI refuses to answer or change data |
| `docs/charts/*.png` | Charts from the notebook |
