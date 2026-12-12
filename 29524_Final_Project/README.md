# Urban Waste & Recycling Monitoring System

**Course:** INSY8311 PL/SQL Final Project  
**Student:** Ishimwe Divin, ID 29524  
**Branch:** `29524_Ishimwe_Divin_project`  
**Tools:** Oracle XE, SQL Developer (PL/SQL), Python (optional notebook)

## What it is
A PL/SQL system that monitors waste collection bins in cities. Smart bins (unique bin ID, sensor with microcontroller, wireless network) report how full they are. The database turns each reading into a status colour (**GREEN** has space, **YELLOW** filling up, **RED** full), raises alerts, recommends an approved truck for that waste category, tells the driver where to dump the waste, and keeps a history of every change.
A real public dataset (130 Indian cities, 25,203 monthly records, 2015-2026) is cleaned and loaded with PL/SQL and used for analysis, a prediction, and early warnings.

Full explanation, charts and findings: **`Urban_Waste_Recycling_Report.pdf`**.

## Data source
Kaggle, **"Waste Management and Recycling in Indian Cities"** by Krishna Yadu (MIT licence).  
Files used: `Waste_Management_India_20K.csv` (25,203 rows, 42 columns), `Waste_Management_and_Recycling_India.csv` (850 rows), `cities_master.csv` (130 rows).  
These are a published dataset that this project cleans and analyses. The sensors and network are simulated (readings are entered with `RECORD_READING`).

## Files (run in this order in SQL Developer, connection with your own schema)
| Step | File | What it does |
|---|---|---|
| 1 | `01_schema.sql` | 15 operational tables, constraints, thresholds, 6 waste categories |
| 2 | `02_staging.sql` | 3 staging tables (all text) for the CSV files |
| 2b | *(import)* | Right-click each STG table, **Import Data**, choose the CSV, tick Header, **Match By = Position** (for the two files with different column names). Check counts: 25203, 850, 130 |
| 3 | `03_core_tables.sql` | Clean tables: CITIES, CITY_ALIASES, WASTE_TYPE_MAP, WASTE_RECORDS, LANDFILL_SITES |
| 4 | `04_loader.sql` | Package `PKG_WASTE_LOADER`: checks rows, BULK COLLECT + FORALL, rejected rows with reasons, load report |
| 5 | `05_security_rules.sql` | Roles, access control, 10 business rules, 10 triggers, history log, user-action package, demo data |
| 6 | `06_demo_rules.sql` | Demo of the whole flow and each rule blocking a wrong action |
| 7 | `07_analysis.sql` | Answers to 5 questions, 2-method prediction, city early warnings |
| 8 | `08_ai_views.sql` | 8 read-only views for the AI |
| - | `ask_your_system.ipynb` | "Ask your system": question in normal words, answer from the views only |
| - | `charts/` | Charts used in the report |
| - | `screenshots/` | Evidence of each step |

## Roles and test users
| User | Role | Can do |
|---|---|---|
| `admin_divin` | ADMIN | users, thresholds, history, everything |
| `operator_aline` | OPERATOR | readings, assign/cancel trucks, dashboards, forecasts |
| `driver_jean`, `driver_marie`, `driver_paul` | DRIVER | own tasks, confirm collections |
| `driver_old` | DRIVER (INACTIVE) | nothing: refused |

## Try it
```sql
SET SERVEROUTPUT ON
BEGIN
  pkg_waste_ops.record_reading('operator_aline', 'BIN-004', 95);   -- bin turns RED, alert created
  pkg_waste_ops.show_full_bins('operator_aline');
  pkg_waste_ops.assign_truck('operator_aline', 'BIN-004');         -- truck chosen, driver notified
  pkg_waste_ops.show_my_tasks('driver_jean');
END;
/
```
Then the driver confirms with `pkg_waste_ops.complete_collection('driver_jean', <task_id>, 310.5);`  
Other screens: `show_dashboard`, `show_audit('admin_divin')`, `pkg_analytics.show_forecast`, `pkg_analytics.show_warnings`.

## Business rules (all enforced with clear error messages)
R1 fill level 0-100 · R2 weight not negative · R3 one open task per bin · R4 truck must be approved for the waste category · R5 only AVAILABLE trucks · R6 only a FULL (RED) bin can be assigned · R7 a closed task cannot change · R8 a driver closes only his truck's tasks · R9 FULL threshold above NEARLY_FULL · R10 unknown, inactive or wrong-role users are refused.

## Ask your system (AI)
`ask_your_system.ipynb` needs Python, `pip install oracledb requests`, and [Ollama](https://ollama.com) with `ollama pull llama3.2`. The AI may read only the `v_ai_*` views; only a single SELECT is accepted; the query runs in a READ ONLY transaction; if there is no data it says so.

## Limits
Simulated sensors; a published dataset that looks very regular; routing by priority and truck approval (no live traffic); the forecast uses 12 yearly points.
