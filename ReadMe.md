# Almanac

Almanac is a database application that analyses Rwanda's crop and livestock production data. It validates agricultural records, calculates crop yield, identifies trends and declines, forecasts future output, creates alerts, and supports agricultural planning and food-security decisions.

**Course:** INSY 8311 Database Development with PL/SQL  
**Institution:** Adventist University of Central Africa  
**Student:** Benitha Uwituze Rutagengwa  
**Student ID:** 20253SEN054

## Features

- Oracle database with related tables, keys, constraints, views, and audit history
- FAOSTAT Rwanda data loaded through an external table and staging table
- PL/SQL data cleaning and rejection reports
- Eight database-enforced business rules
- Admin, Analyst, and Cooperative Leader role controls
- Automatic yield calculation, alerts, status changes, and audit triggers
- Crop and livestock trend, growth, decline, and production-share analytics
- Next-year forecasts using linear regression and random forest
- Three data findings supported by charts
- Natural-language questions answered only from approved database views
- Streamlit interface for authorised users

## Data Source

The project uses **FAOSTAT: Crops and Livestock Products (QCL)** data for Rwanda.

- [FAOSTAT Crops and Livestock Products](https://www.fao.org/faostat/en/#data/QCL)
- File: `data/raw/FAOSTAT_data_en_11-13-2026.csv`
- 11,414 lines: 1 header line and 11,413 data rows
- Years 1961 to 2024, 87 items, 14 measures (elements)
- 501 rows have no value (flag M); removing only these leaves 10,912 rows
- Each record includes an agricultural item, year, measure, value, unit, and quality flag
- Load result: 10,885 rows loaded and 528 rejected (501 empty value, 24 crop production without harvested area, 3 production with zero area). The 27 rule 1 rejections explain the gap from 10,912.

## Users and Roles

| Role | Organisation | Access |
|---|---|---|
| Admin | MINAGRI | Manage users and records, approve records, and change alert thresholds |
| Analyst | RAB | Add and clean records, approve records, manage alerts, reports, and forecasts |
| Cooperative Leader | For example, NAICO | View reports, alerts, and forecasts only |

Inactive accounts cannot perform actions. Cooperative Leaders cannot add, edit, approve, delete, or manage records.

## Business Rules

1. Harvested area and production cannot be negative. Crop production requires harvested area.
2. Crop yield is production divided by harvested area when the area is greater than zero.
3. Alerts are created when yield or production drops below the configured threshold.
4. Only Admin users can create or deactivate accounts.
5. Only Admin users can change the alert threshold.
6. Only Admin and Analyst users can approve records.
7. Analysts must provide an action note before closing an alert.
8. All important record changes and decisions are recorded in history.

## Technology

- Oracle Database XE
- Oracle SQL Developer
- Oracle PL/SQL
- Python, pandas, python-oracledb
- scikit-learn
- Matplotlib and Streamlit
- Gemini API
- Git

## Database and Architecture

The data follows this processing flow:

```text
FAOSTAT CSV
  -> Oracle External Table
  -> Staging Table
  -> PL/SQL Cleaning Procedures
  -> Clean Tables / Rejected Records
  -> Oracle Views
  -> Python Analytics and Streamlit Interface
```

The application is built in **Streamlit** and calls Oracle PL/SQL packages for all data actions. It does not implement business rules in application code.

The database has 14 related tables: roles, users, role_permissions, elements, items, load_runs, production_records, other_measures, rejected_records, alert_settings, alerts, forecasts, prediction_eval and change_history. Units are stored in `elements` and `items`, and quality flags are short codes checked by constraints.

## ER Diagram

![Almanac ER diagram](docs/erd.png)

## Analytics

The system answers the following questions:

1. What is the expected yield or production for each agricultural item next year?
2. Which crops or livestock products had the greatest five-year declines?
3. Which items are forecast to produce less next year?
4. Which crops or livestock products had the fastest growth?
5. Is agricultural production becoming dependent on a few items?
6. Which years experienced low output across many items?

Analytics use Oracle views and SQL window functions such as `LAG` and `SUM OVER`. The forecasting notebook compares linear regression and random forest using the same test period.

## Project Structure

```text
.
|-- sql/               numbered SQL scripts, run in order
|-- data/raw/          FAOSTAT CSV read by the external table
|-- notebook/          charts, findings and forecast notebook
|-- models/            saved forecast model used by the app
|-- app/               Streamlit app
|-- docs/              ER diagram, report and screenshots
|-- requirements.txt   Python packages
|-- .env.example       settings to copy into .env
`-- ReadMe.md
```

## Setup

Requirements: Oracle Database XE (pluggable database `XEPDB1`), Oracle SQL Developer, Python 3.11 and a Gemini API key.

### 1. Database

Run each script with F5 in SQL Developer, with **View > Dbms Output** turned on.

| Step | Connect as | Script | What it does |
|---|---|---|---|
| 1 | SYSTEM | `00_create_schema.sql` | Creates the `ALMANAC` user and the `ALMANAC_DATA` directory (asks for a password and the full path of `data/raw`) |
| 2 | almanac | `01_tables.sql` | Creates the 14 tables (drops them first, so it also rebuilds from empty) |
| 3 | almanac | `02_staging.sql` | Reads the CSV through the external table into `stg_fao_raw` |
| 4 | almanac | `03_seed.sql` | Roles, permissions, demo users, alert thresholds, elements and items |
| 5 | almanac | `04_load.sql`, `05_run_load.sql` | Creates and runs the load procedure, then prints the load report |
| 6 | almanac | `06_rules.sql`, `07_packages.sql`, `08_triggers.sql` | Business rules, packages and triggers |
| 7 | almanac | `09_first_checks.sql` | Marks extreme yield jumps for review and creates the first drop alerts |
| 8 | almanac | `10_test_rules.sql` | Tries to break each rule and prints PASS or FAIL (changes are rolled back) |
| 9 | almanac | `11_views.sql`, `12_forecasts.sql` | Analytics views and the forecast package |
| 10 | SYSTEM | `13_ai_reader.sql` | Creates the read-only `AI_READER` user |
| 11 | almanac | `14_ai_views.sql` | Creates the `v_ai_` views and lets `AI_READER` read only those |

`check_design.sql` lists the keys and checks per table, the foreign key links and the triggers.

On Windows the Oracle service must be able to read the CSV folder, or step 3 fails with KUP-04040. Run once in an administrator PowerShell:

```powershell
icacls "<repo>\data" /grant "NT SERVICE\OracleServiceXE:(RX)"
icacls "<repo>\data\raw" /grant "NT SERVICE\OracleServiceXE:(OI)(CI)(RX)"
```

### 2. Python, notebooks and app

```powershell
python -m venv .venv
.venv\Scripts\activate
pip install -r requirements.txt
copy .env.example .env
```

Fill in `.env` (Oracle passwords and the Gemini key), then run `notebook/01_analytics.ipynb` and `notebook/02_forecast.ipynb`. The forecast notebook saves the forecasts in Oracle, which the app's prediction page needs.

```powershell
streamlit run app/app.py
```

The application is available locally at `http://localhost:8501`. Log in as `admin`, `analyst` or `leader`; `former_analyst` is inactive and is refused. To test the ask feature on its own, run `python app/ask.py`.

## Live Rule Change

The fixed limits are constants at the top of `pkg_rules` in `sql/06_rules.sql`. To change one, edit the value and run `06_rules.sql` again; the packages that use it recompile on their next call.

| Constant | Value | Used by |
|---|---|---|
| `c_min_note_length` | 10 | Rule 7: shortest note that closes an alert |
| `c_min_threshold_pct`, `c_max_threshold_pct` | 1, 100 | Rule 3: allowed range for the alert thresholds |
| `c_yield_jump_ratio` | 3 | Cleaning check 12: yield jump that marks a record for review |
| `c_first_year`, `c_last_year` | 1961, 2100 | Allowed years for a new record |

Example: set `c_min_note_length` to 20 and recompile. Closing an alert with the note `Checked: poor rains` (19 characters) is now refused with ORA-20007, while `Checked with the cooperative: poor rains` still closes it.

```sql
DECLARE
  v_analyst users.user_id%TYPE;
  v_alert   alerts.alert_id%TYPE;
BEGIN
  SELECT user_id INTO v_analyst FROM users WHERE username = 'analyst';
  SELECT MIN(alert_id) INTO v_alert FROM alerts WHERE status = 'OPEN';
  pkg_alerts.close_alert(v_analyst, v_alert, 'Checked: poor rains');
END;
/
ROLLBACK;
```
