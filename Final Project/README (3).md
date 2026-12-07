# Rwanda Food Affordability Monitor

**Course:** INSY 8311 – Database Development with PL/SQL, AUCA
**Instructor:** Elie Kayitare
**Student:** Keza NTIRIVAMUNDA Belyse — ID 28953 — Group A

## 1. What the system does

A system that uses real WFP Food Prices records for Rwanda to calculate the cost of a basic food basket and its affordability by market, enforce data and access rules in PL/SQL, alert users when food becomes less affordable, and forecast next month's cost.

- **Data:** WFP Food Prices for Rwanda (HDX): https://data.humdata.org/dataset/wfp-food-prices-for-rwanda — 157,793 data rows.
- **Database:** Oracle XE 21c (PDB `XEPDB1`), PL/SQL packages and triggers.
- **Website:** Streamlit (Python). All business rules run in Oracle, so the website cannot bypass them.
- **Analysis:** Jupyter notebook with 7 charts and written findings.
- **AI feature:** a question box that can only read approved views (`v_ai_*`) through a read-only user.

## 2. Folder map

| Folder / file | Content |
|---|---|
| `sql/` | Numbered SQL scripts (run order below) |
| `app/` | Streamlit website, database helper, AI engine, start scripts |
| `notebook/analysis.ipynb` | Analytics, charts and findings |
| `docs/erd.png` | ER diagram (23 tables) |
| `install_libs.bat` | Installs the Python libraries, retrying on slow internet |

## 3. How to run it

### 3.1 Database (SQL Developer)
1. As **SYSTEM** (service `XEPDB1`): create the user `food_afford` with its tablespace quota, then run `sql/00_admin_setup.sql` (creates the directory `food_dir`; put `wfp_food_prices_rwa.csv` in `C:\oracle_data\food`).
2. As **food_afford**, run with F5, in this order:

| # | Script | Purpose |
|---|---|---|
| 1 | `01_schema.sql` | 23 tables, constraints, seed data |
| 2 | `02_staging.sql` | External table over the CSV (all text) |
| 3 | `03_load_package.sql` | Cleaning and loading package, load report |
| 4 | `04_security.sql` | Roles, active-account checks, custom errors, demo users |
| 5 | `05_price_rules.sql` | Price entry, review and correction rules |
| 6 | `06_test_rules.sql` | 13 rule tests |
| 7 | `07_triggers.sql` | Outlier, edit-blocking, audit triggers |
| 8 | `08_basket.sql` | Basket cost, affordability levels, jump alert |
| 9 | `09_fixes.sql` | Named primary keys, alert closing, admin-only catalog |
| 10 | `10a_admin_ai_user.sql` | (as SYSTEM) read-only user `ai_reader` |
| 11 | `10_forecast.sql` | Forecast, forecast-risk trigger, AI views |
| 12 | `11_questions.sql` | One view per analytical question |

3. Load and calculate:
```sql
SET SERVEROUTPUT ON
BEGIN pkg_data_load.run_full_load; END;
/
BEGIN pkg_basket.calc_costs('analyst1'); END;
/
```

### 3.2 Notebook
`install_libs.bat`, then `python -m notebook` and open `notebook/analysis.ipynb`. The Oracle password is asked at run time.

### 3.3 Website
Double-click `app/run_app.bat`. It asks for the Oracle password and (optional) an AI key, then opens http://localhost:8501.
Passwords and API keys are **never stored in the repository**.

Demo users (training data only):

| User | Role |
|---|---|
| admin | Administrator |
| analyst1 | Analyst |
| officer1 | Market officer (markets 1076 and 1091) |
| citizen1 | Citizen (read only) |
| closed1 | Inactive account (blocked) |

## 4. Data cleaning (load report)

The load reads the CSV through an external table (everything as text), then a PL/SQL package validates each row with `BULK COLLECT ... LIMIT` and `FORALL ... SAVE EXCEPTIONS`. Rows that fail are stored in `rejected_row` with a reason code; every run is summarised in `load_run`.

- 157,793 rows read.
- Valid rows loaded: 156,102.
- Flagged for review (outliers, status `PENDING_REVIEW`): 1,691.
- Rejected with a reason: 14 (including extreme outliers, more than 10 times the median).
- 13 cleaning decisions are documented in the header of `03_load_package.sql`.

## 5. Rules enforced in PL/SQL

- Only an **active** user can act; each action checks the **role** (`pkg_security.require_role`).
- A market officer can enter prices only for **assigned markets**.
- A price must be positive, not in the future, and not a duplicate (market, product, unit, date, type).
- A price far from the market's norm is **held for review**; only an analyst or admin can approve or reject it, with a written reason.
- Saved prices cannot be edited directly; changes go through a **correction request** with a reason and a decision.
- Only the Admin changes basket items, income references and system settings (the alert limits can be changed live).
- Every rule violation raises a numbered error (`ORA-20201` … `ORA-20218`) shown as-is on the website.

Triggers: fill normalized price, block direct edits, outlier alert, price audit, affordability level, cost-jump alert, forecast-risk alert. History is kept in `audit_log` with the application user name.

## 6. Basket and affordability

- **Basket:** 7 staple items, quantities from the NISR EICV7 methodological note (Table 9.2), multiplied by 30 days.
- **Income reference:** NISR EICV7 Poverty Profile, Table 5.3 (median consumption per adult by province, 2024), divided by 12.
- **Affordability %** = basket cost ÷ monthly income reference. Levels: AFFORDABLE below 18%, STRAINED 18–22%, UNAFFORDABLE above 22%.
- A market-month needs at least 5 of the 7 items; missing items are filled with the national monthly median.
- **Forecast:** a 3-month moving average and a linear regression are tested on the last 6 months of each market; the method with the lower average error is used. Next-month results feed the forecast-risk alert.

## 7. AI question feature

1. The question goes to the language model, which can **only return a JSON plan** (view, columns, filters).
2. Python checks the plan against a whitelist of views and columns and builds a parameterised `SELECT`.
3. The query runs as `ai_reader`, which has `SELECT` on the `v_ai_*` views only.
4. The answer is written **only from the returned rows**. If the data cannot answer the question, the fixed reply "I don't have that data" is returned.

## 8. Findings

1. **Western Province is the least affordable, Eastern the most** (`v_q1_top_markets`). Karongi (13,388 RWF average basket, 24.9% of median consumption), Kiziba Camp (24.5%) and Mubuga (24.3%) are the most expensive; Eastern markets such as Mugera are cheapest (18.6%).
2. **Affordability worsened every year from 2024 to 2026 in every province** (`v_q2_share_by_region`): West 21.1% to 24.4%, South 19.6% to 21.8%, East 16.7% to 19.3%. The income reference is fixed at 2024, so this reflects price changes only.
3. **Rice and oil drove the rise** (`v_q3_price_change`): imported rice +29.7%, long-grain local rice +17.7%, local rice +15.9%, palm oil +14.2%; dry beans -2.6%, Irish potatoes -2.1%, bananas -0.7%.

Seasonality (`v_q4_seasonality`): dry bean prices are lowest in January to March and highest in October and November.

**Prediction:** the 3-month moving average (MAE 628 RWF) beat linear regression (MAE 740 RWF) on 120 test points, so it is the selected method; selected forecasts feed the FORECAST_RISK alert trigger.

## 9. Limits of the data and method (honest notes)

- Kigali has only 3 market-months in the data; Northern Province has no markets since 2023.
- Income is a fixed 2024 reference, not a monthly income per market.
- The 18% / 22% affordability bands are relative bands chosen for this project, **not** an official poverty line.
- The basket is a partial staple basket, not a full food and non-food budget.
- The proposal says 157,794 rows; that number included the header line. There are 157,793 data rows.

## 10. Screenshots

### Load report
![Load report](docs/01_load_report.png)

### Rule broken and the Oracle error
![Rule error](docs/02_rule_error.png)

### Inactive user blocked
![Inactive user](docs/03_inactive_user.png)

### Triggers and history
![History](docs/04_history.png)

### Charts and findings
![Finding 1](notebook/figures/q1_top_markets.png)
![Finding 2](notebook/figures/q2_share_by_region.png)
![Finding 3](notebook/figures/q3_price_change.png)

### Prediction
![Forecast methods](notebook/figures/q6_method_comparison.png)

### Ask the data
![AI answer](docs/05_ai_answer.png)
![AI cannot answer](docs/06_ai_no_data.png)

### ER diagram
![ER diagram](docs/erd.png)
