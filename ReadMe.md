# Almanac

Almanac is an Oracle PL/SQL database that loads Rwanda's FAOSTAT crop and livestock data, enforces business rules and roles inside the database, raises alerts when yield or production drops, forecasts next year's output and answers questions in plain words. A Streamlit app sits on top of the PL/SQL packages.

**Course:** INSY 8311 Database Development with PL/SQL  
**Institution:** Adventist University of Central Africa  
**Student:** Benitha Uwituze Rutagengwa  
**Student ID:** 20253SEN054

The full write-up (design, data cleaning, results, findings and prediction) is in `docs/Almanac_Report.pdf`.

## Demo video

Demo video: [View Canva Video](https://canva.link/yfq5coh6i4ojo9c)

## Try it out

Once the [setup](#setup) is done, start the app from the repository folder:

```powershell
.venv\Scripts\activate
streamlit run app/app.py
```

Open `http://localhost:8501` and log in with one of the demo users:

| Username         | Role                       | What they see                                          |
| ---------------- | -------------------------- | ------------------------------------------------------ |
| `admin`          | Admin (MINAGRI)            | Every page, including User accounts and alert settings |
| `analyst`        | Analyst (RAB)              | Reports, alerts, Ask Alma, Records and Change history  |
| `leader`         | Cooperative Leader (NAICO) | Reports, alerts and Ask Alma, read-only                |
| `former_analyst` | Inactive account           | Refused at login                                       |

## Data

FAOSTAT Crops and Livestock Products (QCL) for Rwanda, 1961 to 2024: [fao.org/faostat/en/#data/QCL](https://www.fao.org/faostat/en/#data/QCL). The file is `data/raw/FAOSTAT_data_en_11-13-2026.csv` (11,413 data rows). The load keeps 10,885 rows and rejects 528 with a reason: 501 empty values, 24 crop production without harvested area and 3 with zero area.

## ER Diagram

![Almanac ER diagram](docs/erd.png)

## Project structure

```text
.
|-- sql/               numbered SQL scripts, run in order
|-- data/raw/          FAOSTAT CSV read by the external table
|-- notebook/          analytics and forecast notebooks
|-- models/            saved forecast models
|-- app/               Streamlit app and the ask feature
|-- docs/              report, ER diagram and charts
|-- requirements.txt   Python packages
`-- .env.example       settings to copy into .env
```

## Setup

Requirements: Oracle Database XE (pluggable database `XEPDB1`), Oracle SQL Developer, Python 3.11 and a Gemini API key.

### 1. Database

Run each script with F5 in SQL Developer, with **View > Dbms Output** turned on.

| Step | Connect as | Script                                               | What it does                                                                                                      |
| ---- | ---------- | ---------------------------------------------------- | ----------------------------------------------------------------------------------------------------------------- |
| 1    | SYSTEM     | `00_create_schema.sql`                               | Creates the `ALMANAC` user and the `ALMANAC_DATA` directory (asks for a password and the full path of `data/raw`) |
| 2    | almanac    | `01_tables.sql`                                      | Creates the 14 tables (drops them first, so it also rebuilds from empty)                                          |
| 3    | almanac    | `02_staging.sql`                                     | Reads the CSV through the external table into `stg_fao_raw`                                                       |
| 4    | almanac    | `03_seed.sql`                                        | Roles, permissions, demo users, alert thresholds, elements and items                                              |
| 5    | almanac    | `04_load.sql`, `05_run_load.sql`                     | Creates and runs the load procedure, then prints the load report                                                  |
| 6    | almanac    | `06_rules.sql`, `07_packages.sql`, `08_triggers.sql` | Business rules, packages and triggers                                                                             |
| 7    | almanac    | `09_first_checks.sql`                                | Marks extreme yield jumps for review and creates the first drop alerts                                            |
| 8    | almanac    | `10_test_rules.sql`                                  | Tries to break each rule and prints PASS or FAIL (changes are rolled back)                                        |
| 9    | almanac    | `11_views.sql`, `12_forecasts.sql`                   | Analytics views and the forecast package                                                                          |
| 10   | SYSTEM     | `13_ai_reader.sql`                                   | Creates the read-only `AI_READER` user                                                                            |
| 11   | almanac    | `14_ai_views.sql`                                    | Creates the `v_ai_` views and lets `AI_READER` read only those                                                    |

On Windows the Oracle service must be able to read the CSV folder, or step 3 fails with KUP-04040. Run once in an administrator PowerShell:

```powershell
icacls "<repo>\data" /grant "NT SERVICE\OracleServiceXE:(RX)"
icacls "<repo>\data\raw" /grant "NT SERVICE\OracleServiceXE:(OI)(CI)(RX)"
```

### 2. Python and notebooks

```powershell
python -m venv .venv
.venv\Scripts\activate
pip install -r requirements.txt
copy .env.example .env
```

Fill in `.env` (Oracle passwords and the Gemini key), then run `notebook/01_analytics.ipynb` and `notebook/02_forecast.ipynb`. The forecast notebook saves the forecasts in Oracle, which the app's Prediction page needs. Then start the app as shown in [Try it out](#try-it-out).

## Testing each part

Run the SQL in SQL Developer as `almanac`.

| Part                      | How to test                                                                                                                                                | What you should see                                                                                                                                            |
| ------------------------- | ---------------------------------------------------------------------------------------------------------------------------------------------------------- | -------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| Database design           | Run `sql/check_design.sql`                                                                                                                                 | 14 tables, each with a primary key; 21 foreign keys; 9 triggers                                                                                                |
| Data load                 | The report printed by `05_run_load.sql`, then `SELECT reason_code, raw_item, raw_year, raw_value, raw_flag FROM rejected_records FETCH FIRST 3 ROWS ONLY;` | 11,413 read, 10,885 loaded, 528 rejected by reason; three rejected rows with their raw values                                                                  |
| Rules, roles and triggers | Run `sql/10_test_rules.sql`                                                                                                                                | `Passed: 24   Failed: 0`                                                                                                                                       |
| History                   | `SELECT changed_at, changed_by, action, table_name, record_id, new_value FROM change_history ORDER BY history_id DESC FETCH FIRST 4 ROWS ONLY;`            | The latest changes with the app user who made them                                                                                                             |
| Answers and findings      | Run `notebook/01_analytics.ipynb`                                                                                                                          | A chart for questions 2, 4, 5 and 6 and the three findings                                                                                                     |
| Prediction                | Run `notebook/02_forecast.ipynb`, then `SELECT * FROM v_q1_next_year;`                                                                                     | 70 forecasts for 2025; the method comparison saved in `prediction_eval`                                                                                        |
| Ask your system           | `python app/ask.py`                                                                                                                                        | Connected as `AI_READER`; the maize question is answered with its source view, the beans price question gets a no-data reply and the delete request is refused |
| App                       | See the steps below                                                                                                                                        | Rule errors in a red box, successful actions in a green box                                                                                                    |

In the app, log in as `analyst`, open **Records > Add a record** and try:

| Item and year           | Values                   | Result                                                     |
| ----------------------- | ------------------------ | ---------------------------------------------------------- |
| Maize (corn) 2025       | area -5, production 100  | ORA-20001: values cannot be negative                       |
| Maize (corn) 2025       | area 100, production 200 | Saved, waiting for approval                                |
| Beans, dry 2025         | area 100, production 40  | Saved, with a yearly-drop alert and a below-forecast alert |
| Sorghum 2025            | production 100, no area  | ORA-20001: production needs harvested area                 |
| Maize (corn) 2025 again | area 100, production 200 | ORA-20014: a record already exists                         |

Then on **Alerts**, close an alert with the note `ok` (ORA-20007) and again with a longer note (closed). Log in as `leader` to see that Records is not offered, and as `former_analyst` to see the inactive account refused. These records stay in the database; run the scripts again from `01_tables.sql` to start clean.

## Live Rule Change

The fixed limits are constants at the top of `pkg_rules` in `sql/06_rules.sql`. To change one, edit the value and run `06_rules.sql` again; the packages that use it recompile on their next call.

| Constant                                     | Value      | Used by                                                      |
| -------------------------------------------- | ---------- | ------------------------------------------------------------ |
| `c_min_note_length`                          | 10         | Rule 7: shortest note that closes an alert                   |
| `c_min_threshold_pct`, `c_max_threshold_pct` | 1, 100     | Rule 3: allowed range for the alert thresholds               |
| `c_yield_jump_ratio`                         | 3          | Cleaning check 12: yield jump that marks a record for review |
| `c_first_year`, `c_last_year`                | 1961, 2100 | Allowed years for a new record                               |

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

## Challenges

- **Oracle could not read the CSV folder.** The external table failed (KUP-04040, then KUP-04005 when it tried to write its log files). Giving the Oracle service read access to `data/raw` and turning off the external table's log and bad files fixed it.
- **The mutating table error.** The alert check reads `production_records` while a row in it is being saved, which a normal row trigger cannot do (ORA-04091). The alert trigger became a compound trigger that checks the saved rows after the statement.
- **Tests that depended on the clock.** One history test looked for rows saved in the last few minutes and failed in SQL Developer because of a time zone difference. It now looks for rows after the last history id instead.

## Lessons

- Keeping the rules and role checks in PL/SQL means the app and SQL Developer behave the same way, and the app stays simple.
- Loading the raw file into staging first means no row fails during the load, and every rejected row can be explained.
- Testing both forecasting methods on the same years showed that no single method fits every item, so Almanac keeps the better one per item.
