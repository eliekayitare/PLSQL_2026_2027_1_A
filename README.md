# AgriHub Rwanda

- **Name:** Eric Kayihura (ID: `29719`)
- **Course:** INSY 8311 — Database Development with PL/SQL
- **Branch:** `29719_eric_kayihura_finalproject`
- **Database:** Oracle Database 21c Express Edition (`localhost:1521/XEPDB1`, user `agrihub_rw`)
- **AI Advisor:** Local Ollama (`http://localhost:11434`, model `llama3.2:3b` in `D:\OllamaModels`)
- **Web App:** Flask (`web_app/app.py` with `website="pages"` serving `web_app/pages/index.html`)

## Project Structure

- `data/raw/` — Raw NISR survey CSVs (`S0`, `S2`, `S5`, `S6`, `S8a`) and Open-Meteo climate CSV.
- `data/clean/` — Cleaned CSV datasets for households, plots, inputs, practices, harvest/storage, and weather.
- `database/` — Oracle SQL schema (`schema.sql`), staging/batch load scripts, triggers (`triggers.sql`), PL/SQL packages (`plsql_packages.sql`), analytical views (`01_analytical_views.sql`), business rule demos, and verification queries (`verification.sql`).
- `python/` — Data cleaning scripts (`clean_s0_weather.py`, `clean_s2.py`, `clean_s5.py`, `clean_s6.py`, `clean_s8a.py`) and Oracle loader (`load_data.py`).
- `web_app/` — Flask backend (`app.py`) and role-based web dashboard (`pages/index.html`).
- `screenshots/` — Screenshots of the setup, database verification, role views, and AI advisor.

## Steps Followed

1. **Clean Raw Datasets:** Processed NISR agricultural survey tables (`S0`, `S2`, `S5`, `S6`, `S8a`) and Open-Meteo weather data using `python/clean_s*.py` into `data/clean/` across 1,500 households and 1,500 farm plots.
2. **Build Oracle Schema & Load Data:** Created the `AGRIHUB_RW` schema in `XEPDB1` (`database/schema.sql`) and loaded the cleaned CSV files via `python/load_data.py`.
3. **Implement PL/SQL Triggers & Packages:** Added validation rules and autonomous audit logging (`AUDIT_LOG`) in `database/triggers.sql` (including grain moisture limits above 13.0%, RAB seed checks, and pre-harvest pesticide rules), along with PL/SQL packages in `database/plsql_packages.sql` for RWF profitability, soil acidity checks, and dry-spell alert evaluation.
4. **Create Analytical Views:** Built `vw_plot_agronomy_climate_risk`, `vw_household_seasonal_profit_rwf`, and `vw_irrigation_forecast_advisory` in `database/01_analytical_views.sql` and verified objects with `database/verification.sql`.
5. **Build Web App & AI Advisor:** Connected Flask (`web_app/app.py`) to Oracle views/packages and `llama3.2:3b` on Ollama (`http://localhost:11434`), implementing:
   - **Farmer View:** Auto-loads the logged-in farmer's household info, plots, and forecast immediately on startup without a household selector.
   - **Agronomist View:** District agronomy triage with a live district selector.
   - **Administrator View:** System-wide KPIs, dry-spell simulation trigger, and the `AUDIT_LOG` table.

## Problems Faced & How They Were Solved

- **NISR missing values and Open-Meteo header rows:** NISR CSVs used `.` for missing values and Open-Meteo had metadata header rows at the top; handled with `.replace(".", pd.NA)` and `skiprows=3` in `python/clean_s*.py`.
- **Audit records rolling back on trigger errors:** Raising application errors in triggers rolled back inserts into `AUDIT_LOG`; solved using `PRAGMA AUTONOMOUS_TRANSACTION` with a commit inside the logging routine.
- **Flask template path (`TemplateNotFound`):** Set `template_folder="pages"` in `web_app/app.py` to match `web_app/pages/index.html`.
- **Farmer View not showing until switching roles:** Fixed the `runDrySpell()` syntax block, set `roleSelect.value = "farmer"` on load, and called `applyRoleView()` inside `loadDashboard()` after `/api/dashboard` loads.
- **AI Advisor staying on topic and using RWF:** Configured strict AgriHub Rwanda agronomist instructions in `web_app/app.py` so off-topic questions are politely declined and financial figures use `RWF`.

## What I Learned

- Enforcing agricultural compliance rules and audit trails directly inside Oracle PL/SQL triggers and packages.
- Using `PRAGMA AUTONOMOUS_TRANSACTION` so blocked actions remain recorded in `AUDIT_LOG`.
- Structuring SQL views to serve role-specific views (Farmer, Agronomist, Administrator) cleanly in Flask.
- Integrating Python data cleaning, Oracle 21c XE, and a local Ollama model (`llama3.2:3b`) into one workflow.

## Screenshots

### 1. Data Cleaning & Oracle Ingestion
![Data Cleaning and Oracle Ingestion](/screenshoots/data_cleaning_load.png)

### 2. Oracle Objects, Triggers & `AUDIT_LOG`
![Oracle Objects, Triggers and Audit Log](screenshoots/oracle_triggers_audit_log.png)

### 3. Farmer View
![Farmer View](screenshoots/farmer_view.png)

### 4. Agronomist View
![Agronomist View](screenshoots/agronomist_view.png)

### 5. Administrator View & `AUDIT_LOG`
![Administrator View and Audit Log](screenshoots/admin_view_audit.png)

### 6. AI Agronomist Advisor
![AI Agronomist Advisor](screenshoots/ai_advisor.png)