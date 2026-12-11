# AgriInsight Rwanda: the complete system

AgriInsight turns the NISR Agricultural Household Survey 2024 into a secure database, a website with a
dashboard and reports, a chat assistant (ChartBot) and a yield prediction model.

```
raw .dta files --> ETL (Python) --> staging CSVs --> AHS_STG (Oracle, every load kept with timestamps)
                                                          |
                                                          v
             notebooks (train the model) <-- AGRI (Oracle: final tables, rules, security, audit)
                     |                                    ^
                     v                                    |  AGRI_APP: runs AGRI's packages only
             model file + registration -----> API (FastAPI) + website + ChartBot <---- users
```

## What is in this folder

| Folder | What it is | Main guide |
|---|---|---|
| `etl/` | Python pipeline: raw survey files to clean staging CSVs | `etl/README.md` |
| `database/staging/` | Oracle schema **AHS_STG** and the loader that puts the CSVs in it | `database/staging/README_ORACLE.md` |
| `database/agri/` | Oracle schema **AGRI**: 21 tables, 9 packages, triggers, views, tests | `database/agri/README_AGRI.md` |
| `backend/app/` | The API (FastAPI) and ChartBot | `backend/README.md` |
| `backend/frontend/` | The website (HTML, CSS, JavaScript), served by the API | `backend/README.md` |
| `backend/notebooks/` | 6 notebooks that train, test and register the yield model | `backend/notebooks/README.md` |
| `backend/tests/` | Automatic tests for the API, website files, ChartBot and predictions | |
| `docs/` | Database design document and ERD | |

The raw `.dta` files are not included (they are large and belong to NISR). Put them in `etl/raw/`.

## The four Oracle accounts

| Account | Used by | Can do |
|---|---|---|
| SYSTEM | you, as database administrator | create and unlock the other accounts |
| AHS_STG | the staging loader | owns the staging tables (every load kept) |
| AGRI | you, to install and load | owns all final tables and packages |
| AGRI_APP | the API and the notebooks | runs AGRI's packages only; owns nothing |

People log in to the **website** with application accounts (admin, data officers, general users).
Those are rows in `AGRI.APP_USER`, not Oracle accounts.

## Setting up from scratch

Do these once, in this order. Each step has its own detailed guide.

**Prerequisites:** Oracle Database 21c XE (database `XEPDB1`), SQL Developer, Python 3.11 or newer, VS Code.
Optional: Ollama for ChartBot's AI mode.

1. **ETL.** In `etl/`: `pip install -r requirements.txt`, then `python run_etl.py --raw raw --out staging`
   and check with `python tests/test_staging.py --raw raw --out staging` (ALL CHECKS PASSED).
2. **Staging database.** In SQL Developer, connected as SYSTEM to **XEPDB1** (not XE), run
   `database/staging/sql/00_create_user.sql` with F5. Then, connected as AHS_STG, run `database/staging/sql/install.sql`
   with F5. Then load the CSVs (from the `AgriInsight` folder):
   `python database/staging/load_to_oracle.py --staging etl/staging --dsn localhost:1521/XEPDB1 --user AHS_STG`.
3. **Final database.** Follow `database/agri/README_AGRI.md`: create AGRI and AGRI_APP (as SYSTEM), grant staging
   access (as AHS_STG), run `install.sql` as AGRI (it now includes the dashboard package), then
   `10_initial_load.sql` and `90_tests.sql` (all tests PASS).
4. **Backend.** In `backend/`: create the `.venv`, `pip install -r requirements.txt`, copy `.env.example` to `.env`
   and fill in `DB_PASSWORD` (the AGRI_APP password, in single quotes if it has `$` or `#`) and `JWT_SECRET`.
5. **Admin password.** `python make_hash.py`, then run the printed `EXEC` line in SQL Developer as AGRI.
6. **Yield model.** `pip install -r notebooks/requirements-ml.txt`, then run notebooks 1 to 6 in VS Code
   (choose the `.venv` kernel). Notebook 6 saves the model and registers it in Oracle.
7. **Start.** `python -m uvicorn app.main:app --reload` in `backend/`, then open http://127.0.0.1:8000.

To try the website without Oracle, set `AGRI_DEMO=1` in `.env` (made-up data, clearly labelled).

## Upgrading an existing install (if you set things up before December 11)

Run these as AGRI in SQL Developer with F5, in this order:

1. `database/agri/sql/11_dashboard_pkg.sql`: the website package, now with model versions and prediction history.
2. `database/agri/sql/12_ml_training_view.sql`: only if you have not run it yet.

Then replace `backend/app`, `backend/frontend`, `backend/notebooks/agri_ml.py` and `backend/requirements.txt`
with the ones here, run `pip install -r requirements.txt` again, and keep your own `.env` and `notebooks/data`, `notebooks/models`.

## Every day

1. Start Oracle (it usually starts with Windows).
2. In `backend/`, with the `.venv` active: `python -m uvicorn app.main:app --reload`.
3. Open http://127.0.0.1:8000. `http://127.0.0.1:8000/health` should say `"database":"reachable"`.

## What the website offers

| Page | What it does | Who |
|---|---|---|
| Dashboard | Production, area, households, district map, indicators, top crops, by season | everyone |
| Crop Analytics | Yield summary, best districts, fertilizer and irrigation, change between seasons | everyone |
| District Overview | Map, one district against its province and the country, all districts table | everyone |
| Data Explorer | Search production records and download them | everyone |
| Reports | The proposal's 8 questions (Q8 audit: data officers and administrators) | everyone |
| Yield Prediction | Estimate a plot's yield with an 80% likely range, what-if comparisons, saved history | everyone |
| Insights | Plain-language findings per crop and season | everyone |
| Data Management | Data quality, loads, register farmers; model versions and users for administrators | officers, admins |
| Settings | Account, password, ChartBot status, data sources | everyone |
| ChartBot | Ask questions, get charts and tables, including "what maize yield can I expect in Huye?" | everyone |

**The page shell stays fixed.** `backend/frontend/index.html` (sidebar, top bar, banner, ChartBot) is the same for
every page. Pages are added in `js/pages.js` and listed once in `MENU`. A test fails if `index.html` is edited.

## The yield model in one paragraph

Gradient boosting (scikit-learn) predicts `log(1 + yield)` from 20 facts known before harvest: crop, place, season,
plot size, seeds and practices. Harvest quantities are never inputs (rule 17, enforced in Python and in Oracle).
On 743 households it never saw, its typical miss is about 51% of the real yield (the survey-median lookup misses
53%), and 80% of real yields fall inside its likely range. It is an estimate from survey answers, not a forecast:
there is no rainfall, soil or price data. Every saved prediction records its model version and date (rules 16 and 18).

## When something goes wrong

| Message | Cause | Fix |
|---|---|---|
| `The account is locked` (ORA-28000) | Too many wrong AGRI_APP passwords | As SYSTEM in XEPDB1: `ALTER USER AGRI_APP IDENTIFIED BY "..." ACCOUNT UNLOCK;` and the same password in `.env` |
| ORA-01918 user does not exist | SYSTEM is connected to XE, not XEPDB1 | `ALTER SESSION SET CONTAINER = XEPDB1;` or use service name XEPDB1 |
| ORA-01031 insufficient privileges | Not connected as SYSTEM | Use a SYSTEM connection |
| `package body ... has errors` | A package did not compile | As AGRI: `SELECT line, text FROM user_errors WHERE name = '...';` |
| `DB_PASSWORD is empty` in a notebook | The notebooks folder is not inside `backend` | Move it so `backend/.env` is one level up |
| A notebook cell runs forever | No kernel selected, or a Windows thread freeze | Select the `.venv` kernel; the first cells set `OMP_NUM_THREADS` |
| Yield Prediction says no model | Notebook 6 has not run | Run notebooks 1 to 6 |
| `Cannot reach the AgriInsight server` | uvicorn is not running | Start it (Every day, step 2) |

## How it was checked

- **ETL:** reconciliation tests pass (every raw row is staged or rejected, keys and totals match).
- **API, website files, ChartBot, predictions:** 38 automatic tests pass (`python -m pytest -q` in `backend/`),
  using a demo database, a stand-in for Ollama and a small model trained during the test.
- **Website:** every page opened in a real browser for each role, with no errors.
- **Notebooks:** run end to end on data rebuilt from the staging CSVs, with a stand-in for the Oracle registration.
- **Oracle scripts:** compiled and loaded on your own Oracle XE during the project, with the fixes found along the way
  included here. The newest additions (model versions and prediction history in `11_dashboard_pkg.sql`) still need
  their first run on your database: run `11_dashboard_pkg.sql` and check `AGRI_DASH_PKG` shows VALID twice.

Data: National Institute of Statistics of Rwanda, Agricultural Household Survey 2024.
District boundaries: geoBoundaries (CC BY 4.0). Icons: Boxicons (free basic set). Charts: Chart.js.
