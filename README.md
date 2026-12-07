# Rwanda Cross-Border Remittance & FX Corridor Decision System

**INSY 8311 – Database Development with PL/SQL · Final Project**
**Student:** MUTAMU KEZA Belinda · **ID:** 28774 · Adventist University of Central Africa

An Oracle + PL/SQL system that helps Rwandan senders, compliance officers and administrators compare the
real cost of sending money (fee **and** hidden FX margin), enforce regulatory limits, and predict future
corridor costs, built on **204,469 real price records** from the World Bank.

> Data: *The World Bank, Remittance Prices Worldwide, available at http://remittanceprices.worldbank.org*
> (sheet "Dataset (from Q2 2016)", 2016 Q2 – 2025 Q3, 367 corridors). Licence CC BY 4.0.

---

## 1. What is in this repository

```
sql/
  00_setup_as_system.sql   run ONCE as SYSTEM: users remit_app + remit_ai (read-only), directory
  01_tables.sql            21 tables: PKs, FKs, CHECK/UNIQUE constraints, indexes
  02_staging.sql           external table stg_rpw_ext + raw staging table stg_rpw_raw
  03_core_packages.sql     err_pkg (custom exceptions), sec_pkg (login/roles), rules_pkg, audit_pkg
  04_triggers.sql          automatic actions + history triggers
  05_etl_pkg.sql           cleaning & loading (cursors, BULK COLLECT, FORALL SAVE EXCEPTIONS)
  06_forecast_pkg.sql      prediction: LINEAR vs MOVING_AVG with backtest
  07_business_packages.sql sender_pkg, officer_pkg, admin_pkg (one procedure per user action)
  08_views.sql             views answering the 5 questions (+ grants for the AI user)
  09_seed_data.sql         roles, permissions, limits, ISO currencies, demo users
  10_run_load.sql          admin runs the data load + forecasts
  11_demo_tests.sql        proves every rule / trigger (prints PASS / FAIL)
  run_all.sql              runs 01 → 11 in order
app/
  app.py                   Streamlit website (Option A)
  db.py                    the only place that calls Oracle (packages only)
  ai_helper.py             "Ask your system" (Ollama, read-only views)
  requirements.txt
notebook/analysis.ipynb    answers, charts, 3 findings, forecast check, AI demo
scripts/export_raw_csv.py  Excel → raw text files for the external table (no cleaning)
docs/report.pdf            short project report
docs/charts/               ERD and charts
docs/screenshots/          screenshots of the running system
```

## 2. How to run it

**Requirements:** Oracle 21c XE (or 19c+), SQL Developer, Python 3.10+, Ollama (free).

1. **Data files.** Put the World Bank Excel file in `C:\rpw_data`, then create the four raw text files:
   ```
   pip install openpyxl
   python scripts/export_raw_csv.py "C:\rpw_data\rpw_dataset_2011_2025_q3 (1).xlsx" C:\rpw_data
   ```
   This writes `rpw_raw_part00.csv … rpw_raw_part03.csv` (204,469 rows, no cleaning).
2. **As SYSTEM** (connection to `XEPDB1`): run `sql/00_setup_as_system.sql` with F5.
3. **As remit_app** (password `Remit2026`, service `XEPDB1`): open `sql/run_all.sql` and press F5.
   The data load takes 1–3 minutes. The Script Output shows the load report, the forecast comparison and
   the PASS/FAIL tests. The last query must return **no rows** (all objects valid).
4. **Website:**
   ```
   cd app
   pip install -r requirements.txt
   streamlit run app.py
   ```
5. **AI:** install Ollama, then `ollama pull llama3.2` (keep Ollama running).
6. **Notebook:** `jupyter notebook notebook/analysis.ipynb` → Run All.

### Demo accounts (password `Pass@2026`)

| Username | Role | Status |
|---|---|---|
| `admin` | ADMIN | ACTIVE |
| `officer.jean`, `officer.aline` | OFFICER | ACTIVE |
| `eric`, `grace` | SENDER | ACTIVE |
| `paul` | SENDER | SUSPENDED (shows Rule 1) |
| `diane` | SENDER | INACTIVE (shows Rule 1) |

## 3. Users and roles

| Role | Can do (checked in `role_permissions` by `sec_pkg.check_access`) |
|---|---|
| **Sender** | compare providers, create/cancel own requests, target-rate alerts, trends & forecasts, notifications |
| **Compliance & FX Officer** | everything a sender can + approve/reject over-limit requests, view spread anomalies, suspend corridors, override fees, load report, history |
| **Administrator** | users (create, activate/deactivate), providers, ceilings & thresholds, FX reference rates, data load, forecasts, history |

Every procedure takes the user id and starts with `sec_pkg.check_access(user, action)`. An inactive or
suspended account, or an action the role may not do, stops with a clear error, from the website **or**
from SQL Developer.

## 4. Business rules and where they are enforced

| # | Rule | PL/SQL |
|---|---|---|
| 1 | Inactive / suspended users can do nothing | `sec_pkg.check_access` → `-20001` |
| 2 | Max 2,000,000 RWF/day, 10,000,000 RWF/month without officer approval | `sender_pkg.create_request` → `PENDING_APPROVAL`; trigger `trg_requests_guard` blocks `SUBMITTED`/`APPROVED` without a review record (`-20011`) |
| 3 | FX margin > 8% above interbank = `HIGH_COST`, never the primary recommendation | trigger `trg_quotes_cost_flag`; `sender_pkg.compare_providers` |
| 4 | Officer cannot approve own request; senders cannot change fees or FX rates | `officer_pkg.review_request` + trigger `trg_reviews` (`-20012`); triggers `trg_quotes_protect`, `trg_fx_protect` (`-20013`) |
| 5 | Minimum 10,000 RWF | `sender_pkg.create_request` raises `err_pkg.e_below_minimum` (`-20010`) + trigger check |
| 6 | Every change to fees, corridor status, approvals is logged and the log cannot be changed | `trg_*_audit` triggers → `audit_log`; `trg_audit_immutable` (`-20015`) |

The numbers (2,000,000 / 10,000,000 / 8 / 10,000) live in `rule_settings`, so a rule can be changed live:
```sql
EXEC admin_pkg.set_rule(1, 'DAILY_LIMIT_RWF', 1000000);
```

**Automatic actions (triggers):** calculated total cost + HIGH_COST/PROMO flag · rate alert fires on a
cheaper price (compound trigger) · officers notified of over-limit requests · a review updates the request
and notifies the sender · corridor suspension warns its users · rising forecast warns users · account status
changes time-stamped.

## 5. Data cleaning

Raw file → `stg_rpw_ext` (external table) → `stg_rpw_raw` (all text) → `etl_pkg` → clean tables.
Rejected rows are kept in `rejected_rows` with the reason; fixes are counted in `cleaning_log`.
Report: `EXEC etl_pkg.print_report;` or `SELECT * FROM v_load_report;`

| Problem in the real file | Rows | Decision |
|---|---|---|
| Exact duplicates (only id differs) | 190 | reject `DUPLICATE` |
| FX margin < −20% (parallel-market rates) | 81 | reject `OUTLIER_MARGIN` |
| Total cost > 100% | 33 | reject `OUTLIER_COST` |
| Fee% + margin% ≠ published total (> 0.5 pts) | 31 | reject `COST_MISMATCH` |
| Missing fee / rate / margin / total | 28 | reject `MISSING_COST` |
| Amount typed in USD instead of local currency | 21 | reject `UNIT_MISMATCH` |
| Exchange rate = 0 | 1 | reject `INVALID_FX` |
| 2024 Q4 corridor column is an Excel formula | 6,728 | fix: rebuilt from country codes |
| Two date formats | 13,091 | fix: both parsed |
| Negative margin (promotions) | 9,074 | keep, flag `PROMO` |
| Kosovo KSV vs XKX | 1,406 | fix: `XKX` |
| USD 500 tier missing | 1,069 | keep, tier 2 NULL |
| `CFA` not an ISO code | 335 | fix: `XOF`/`XAF` of that country |
| Extra spaces / mixed case (`Yes`/`yes`, `Low`/`low`) | 463+ | fix: trimmed / standardised |
| `..` placeholders | 179,258 | fix: NULL |

**Expected result: 204,084 rows loaded, 385 rejected.**

## 6. Questions answered (views)

| Question | View(s) |
|---|---|
| Q1 Cheapest providers / channels on Rwanda & East African corridors | `v_q1_cheapest_providers`, `v_q1_channel_costs` |
| Q2 Quarter-over-quarter change of fees and FX markups into Africa | `v_q2_africa_quarterly`, `v_q2_corridor_quarterly` |
| Q3 Most volatile corridors and 8% breaches | `v_q3_corridor_volatility` |
| Q4 Forecast for the next two quarters and best window | `v_q4_forecast_window`, `v_q4_method_comparison` |
| Q5 Records that failed validation, providers with most discrepancies | `v_q5_rejection_reasons`, `v_q5_provider_data_quality` |

![Q1](docs/charts/q1_channels.png)
![Q3](docs/charts/q3_volatility.png)

## 7. Three findings

1. **Sending out of Rwanda got more expensive, receiving got cheaper.** Rwanda→Kenya 6.7% (2016) → 21.4%
   (2025); Tanzania→Rwanda 16.6% → 44.7%; but UK→Rwanda 13.4% → 7.5% and Canada→Rwanda 8.2% → 5.6%.
2. **The channel matters more than the brand.** East African corridors, last 4 quarters: mobile money 6.0%,
   cash 7.3%, bank transfer 24.2%. Even one provider differs: Ecobank Rapidcash charges 2.38% for one product and 34.9% for another (Rwanda→Kenya).
3. **The hidden FX margin is where Africa loses.** Into Sub-Saharan Africa, fees fell 7.3% → 5.7% since 2016
   but FX margins rose 2.27% → 2.76%; 6.2% of African quotes break the 8% threshold, the highest of any region.

## 8. Prediction

`forecast_pkg.run_all` predicts the average total cost of the next two quarters for every corridor with a
**least-squares linear trend** and a **4-quarter moving average**, compared by backtest (hide the last 4
quarters, mean absolute error). Moving average wins on 246 of 367 corridors (MAE 1.28 vs 1.79 points),
including all 5 Rwanda corridors. The forecast is used by trigger `trg_forecasts_warning` (warns users),
by `v_q4_forecast_window` (send now / wait advice) and on the website Trends page.

![Forecast](docs/charts/q4_forecast.png)

## 9. Ask your system (AI)

`app/ai_helper.py` → a local Ollama model writes one `SELECT` on the question views; Python checks it
(SELECT only, allowed views only, ≤ 50 rows); it runs as **`remit_ai`**, a user that only has `SELECT` on
those views (Oracle refuses any change); the model answers only from the returned rows, and an empty result
returns "the data does not contain this" without asking the model, and every number in the model's
answer is checked against the rows (if one is not in the data, the rows are shown instead). Available in the notebook and on the
website's *Ask the data (AI)* page.

## 10. Screenshots of the running system

| | |
|---|---|
| **Login** ![](docs/screenshots/01_login.png) | **Sender compares providers** (green = primary choice, red = HIGH_COST, Rule 3) ![](docs/screenshots/02_compare.png) |
| **Rule 2** – 2,500,000 RWF sent to a Compliance Officer ![](docs/screenshots/03_pending.png) | **Rule 4** – officer cannot approve own request ![](docs/screenshots/04_self_approval.png) |
| **Rule 1** – suspended account blocked ![](docs/screenshots/05_suspended.png) | **Data load report** – 204,469 read / 204,084 loaded / 385 rejected ![](docs/screenshots/06_load_report.png) |
| **Fixed rows** ![](docs/screenshots/06b_fixed_rows.png) | **Rejected rows kept with reason** ![](docs/screenshots/06c_rejected_rows.png) |
| **Trends & forecast** (Tanzania → Rwanda) ![](docs/screenshots/09_trends.png) | **Rule 6** – history: who changed what, when ![](docs/screenshots/10_history.png) |
| **Ask your system (AI)** – correct SQL on the views, answer checked against the data ![](docs/screenshots/08_ai_question1.png) | **AI answers** – 190 duplicates, Tanzania forecast, Bitcoin refused, safety net, and Oracle blocking the AI user from deleting ![](docs/screenshots/08_ai_answers.png) |
| **Forecast check** – Python and PL/SQL backtest errors match ![](docs/screenshots/11_notebook_forecast_check.png) | |

Test output of `11_demo_tests.sql` (**21 passed, 0 failed**): [docs/screenshots/07_tests_output.txt](docs/screenshots/07_tests_output.txt)

## 11. Technical checklist

Procedures ✔ · functions ✔ · cursors (explicit `c_stg`, cursor FOR loops, `SYS_REFCURSOR`) ✔ · packages ✔ ·
triggers (row, statement, compound) ✔ · custom exceptions with clear messages (`err_pkg`) ✔ ·
`BULK COLLECT … LIMIT` with `FORALL … SAVE EXCEPTIONS` ✔ · all business rules in PL/SQL, none in the website ✔
