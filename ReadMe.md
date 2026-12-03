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

1. Install Oracle Database XE and Oracle SQL Developer.
2. Create an Oracle schema for Almanac.
3. Create a database directory object for the FAOSTAT CSV.
4. Run the numbered SQL scripts in `sql/` in order.
5. Create and activate the required users and roles.
6. Run the data-loading and cleaning procedures.
7. Install the Python dependencies and create your `.env` file.
8. Start the Streamlit application.

```bash
pip install -r requirements.txt
cp .env.example .env
streamlit run app/app.py
```

The application is available locally at `http://localhost:8501`.
