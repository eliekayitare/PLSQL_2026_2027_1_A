# Health Pulse Rwanda (HPR)

**A Database-Driven Malaria and Vector-Borne Outbreak Early Warning & Surveillance System**

---

## Project Information

| Detail | Information |
|---|---|
| **Student Name** | Atuheire Jean Fiacre |
| **Student ID** | 27391 |
| **Institution** | Adventist University of Central Africa (AUCA) |
| **Course** | Database Development with PL/SQL |
| **Project Title** | Health Pulse Rwanda (HPR) |
| **Database** | Oracle Database 21c Express Edition |
| **Git Branch** | `27391_JeanFiacre_Atuheire_project` |
| **Academic Year** | 2026–2027 |

---

## 1. Project Overview

**Health Pulse Rwanda (HPR)** is a database-driven surveillance and early-warning analytics platform developed to support the management, validation, exploration, and short-term forecasting of Rwanda malaria, climate, vector-control, health-facility antimalarial stock, outbreak alert, and global health reference records.

The system integrates a normalized Oracle relational database, PL/SQL business logic and automated validation rules, read-only analytical views, a multi-page Streamlit web application, a read-only conversational AI assistant, and single-page crimson-themed HTML chart exports.

HPR provides a centralized environment where epidemiologists, district health officers, data analysts, and authorized users can inspect district and provincial malaria incidence, evaluate climate seasonality and consecutive breeding streaks, track bed-net and spraying coverage, monitor facility medication stock and outbreak alerts, and review four-week projections.

---

## 2. Project Objectives

The main objectives of Health Pulse Rwanda are to:

- Design and implement a relational schema and staging pipeline in Oracle Database 21c Express Edition.
- Develop PL/SQL programs and automated database triggers to enforce business rules, access controls, and operational integrity.
- Validate and load raw climate and global health indicator batches with rejection logging and audit history tracking.
- Maintain data integrity through primary keys, foreign keys, check constraints, uniqueness rules, and role or district guards.
- Expose read-only analytical views for reporting, forecasting, and natural-language querying.
- Provide a Streamlit web application with an interactive AI assistant, executive dashboards, and exportable single-page charts.
- Support short-term four-week malaria case and antimalarial stock forecasting alongside outbreak alert lifecycle controls.

---

## 3. Problem Statement

Surveillance, meteorological, vector-control, supply-chain, and reference indicator records can be difficult to analyze consistently when maintained across separate files or entered without uniform validation rules.

Without a centralized relational database, automated business-rule checks, and accessible analytics interfaces, comparing district and provincial incidence, spotting consecutive climate breeding windows, tracking low antimalarial stock or open alerts, and estimating four-week demand can become slow and error-prone.

Health Pulse Rwanda addresses this challenge by consolidating core operational and reference data in Oracle Database, enforcing validation and audit trails in PL/SQL, and delivering read-only analytics through Streamlit dashboards, a conversational assistant, and exported HTML charts.

---

## 4. Data Source and Project Scope

The project works with Rwanda malaria surveillance records, daily climate observations (including Open-Meteo reference series), vector-control coverage records, health-facility antimalarial stock movements, outbreak alerts, and World Health Organization reference indicators.

The system organizes information across core operational and analytical domains:

1. **Geography, Facilities, and Governance:** Provinces, districts, health facilities, authorized system users, and outbreak alert thresholds.
2. **Surveillance, Climate, and Vector Control:** Weekly suspected and confirmed malaria case counts, daily temperature and humidity observations, bed-net and indoor spraying coverage campaigns, and international reference indicators.
3. **Supply Chain, Alerts, and Audit History:** Health-facility antimalarial stock transactions, active and resolved outbreak alerts, data-staging validation records, rejection logs, and system audit trails.

The AI assistant and analytical views operate in a strictly read-only capacity over approved project data, with any data modification commands blocked.

---

## 5. Technologies Used

| Technology | Application in Health Pulse Rwanda |
|---|---|
| Oracle Database 21c XE | Relational database storage, constraints, and read-only analytical views |
| SQL & DDL | Relational definitions, integrity rules, staging structures, and analytical queries |
| PL/SQL | Modular packages, automated validation, audit triggers, forecasting, and Q&A logic |
| Python | Database connectivity, Streamlit web pages, and single-page chart export script |
| Streamlit | Multi-page web application interface (Home, Chatbot, Dashboard, and AI Executive Dashboard) |
| Plotly & HTML | Crimson-themed charts and single-page visual reporting export |

---

## 6. System Architecture

Health Pulse Rwanda is organized into interconnected layers supporting data validation, business logic, interactive exploration, and visual reporting.

### 6.1 Database Layer

Oracle Database 21c XE serves as the central storage layer containing core operational entities, staging structures, rejection and audit logs, integrity constraints, and read-only analytical views.

### 6.2 PL/SQL Business Logic Layer

PL/SQL modules and triggers handle batch staging validation and bulk loading, user role and district access checks, consecutive climate streak calculation, automated audit logging, four-week forecasting, and read-only natural-language Q&A.

### 6.3 Application & AI Assistant Layer

The Streamlit web application provides the home overview, the interactive surveillance chatbot, the standard analytics dashboard, and the crimson AI Executive Dashboard, backed by a strict read-only guard that blocks data modification commands.

### 6.4 Visualization & Export Layer

Interactive charts and the export script generate a single-page crimson layout displaying provincial case share, top districts by confirmed cases, suspected versus confirmed comparisons, and four-week forecast comparisons.

---

## 7. Database Design and Implementation

The Health Pulse Rwanda database is implemented in Oracle Database 21c XE with primary keys, foreign keys, uniqueness constraints, and domain check constraints across three primary layers:

- **Core Operational Entities:** Geographic divisions, health facilities, system users, alert thresholds, weekly malaria surveillance, global health indicators, daily climate records, vector-control coverage, antimalarial stock transactions, and outbreak alerts.
- **Staging & Governance Logs:** Raw climate and health indicator staging records, rejection logs, and system audit trails.
- **Read-Only Analytical Views:** Six dedicated analytical perspectives covering district and provincial incidence, climate seasonality impact, vector-control coverage impact, open alerts and stock risks, consecutive breeding streaks, and four-week demand forecasts.

### 7.1 Data Preparation and Cleaning

Raw inputs are profiled, validated, and promoted before or during analytics reporting:

- Staging climate and global health batches are checked for valid districts, dates, numeric bounds, and duplicates.
- Rejected records are recorded in a dedicated rejection log with explicit failure reasons rather than silently altering invalid entries.
- Surveillance records enforce non-negative case counts and ensure confirmed cases never exceed suspected cases.
- Operational events across stock movements, weekly surveillance, vector control, and outbreak alerts are automatically recorded in the system audit trail.

---

## 8. Main System Modules

### 8.1 Batch Staging and Validation

Validates raw climate and global health indicator batches in bulk, promoting clean records into operational storage while logging invalid rows with diagnostic reasons for review.

### 8.2 Access Control, Climate Streaks, and Alert Lifecycle

Enforces active user accounts, role permissions, District Health Officer district boundaries, valid surveillance dates and counts, antimalarial stock checks, non-decreasing campaign coverage within a cycle, consecutive favorable climate streak calculation (20°C–30°C and humidity of at least 60%), and mandatory acknowledgment plus field-response notes prior to closing alerts.

### 8.3 Analytics, Forecasting, and Read-Only Assistant

Exposes read-only analytical perspectives comparing a four-week moving average baseline against a trend- and climate-adjusted projection model to estimate upcoming confirmed cases and required antimalarial doses, alongside a natural-language chatbot supporting filtering by district, province, and year.

### 8.4 Executive Dashboards and Single-Page Chart Export

Provides interactive analytics pages, a crimson-themed AI Executive Dashboard with KPI cards and automated surveillance briefings, and a single-page HTML chart export.

---

## 9. System & Application Screenshots

The following screenshots illustrate the database compilation checks, live Q&A walkthrough, conversational chatbot, crimson AI Executive Dashboard, and single-page analytics chart export:

### 9.1 Staging & ETL Compilation

![Staging and ETL Compilation](screenshots/02_staging_and_etl_pkg.sql.png)

### 9.2 Security & Business Rules Compilation

![Security and Business Rules Compilation](screenshots/03_security_rules_pkg.sql.png)

### 9.3 Audit & Validation Rules Compilation

![Audit and Validation Rules Compilation](screenshots/04_triggers_and_audit.sql.png)

### 9.4 Analytical Views & Forecasting Compilation

![Analytical Views and Forecasting Compilation](screenshots/05_analytics_forecast_and_views.sql.png)

### 9.5 Read-Only Q&A Compilation

![Read-Only Q&A Compilation](screenshots/6_ask_your_system_pkg.sql.png)

### 9.6 Live Database Demonstration & Q&A Walkthrough

![Live Database Demonstration Walkthrough](screenshots/live_demo.sql.jpg)

### 9.7 Streamlit Read-Only AI Surveillance Chatbot

![Streamlit AI Surveillance Chatbot](screenshots/chatbot.png)

### 9.8 Crimson AI Executive Dashboard

![Crimson AI Executive Dashboard](screenshots/dashboard.png)

### 9.9 Single-Page Analytics Charts Export

![Single-Page Analytics Charts Export](screenshots/charts.png)

---

## 10. Project Directory Structure

27391_JeanFiacre_Atuheire_project/
├── README.md
├── health_pulse_rwanda_report.pdf
├── .gitignore
├── datasets/
│   ├── health_indicators_rwa.csv
│   ├── malaria_indicators_rwa.csv
│   └── open-meteo-1.93S30.07E1510m.csv
├── sql/
│   └── Relational schema, validation, security, audit, and analytics scripts
├── screenshots/
│   ├── 02_staging_and_etl_pkg.sql.png
│   ├── 03_security_rules_pkg.sql.png
│   ├── 04_triggers_and_audit.sql.png
│   ├── 05_analytics_forecast_and_views.sql.png
│   ├── 6_ask_your_system_pkg.sql.png
│   ├── live_demo.sql.jpg
│   ├── chatbot.png
│   ├── dashboard.png
│   └── charts.png
└── website/
    ├── Home.py
    ├── charts.py
    ├── chart_exports/
    │   └── all_charts_one_page.html
    ├── pages/
    │   ├── 1_chatbot.py
    │   ├── 2_Dashboard.py
    │   └── 3_AI_Dashboard.py
    └── src/
        ├── config.py
        └── database/
            └── oracle.py
**Directory descriptions:**

datasets/ – Contains the Rwanda WHO malaria indicators (malaria_indicators_rwa.csv), WHO health indicators (health_indicators_rwa.csv), and daily climate (open-meteo-1.93S30.07E1510m.csv) source datasets used in the project.

sql/ – Contains relational definitions, staging validation, security rules, audit logic, analytical queries, and demonstration scripts.

website/ – Contains the Streamlit multi-page application, database connectivity modules, and single-page chart exporter.

screenshots/ – Stores execution and interface screenshots referenced in README.md.

README.md – Summarizes the project scope, architecture, modules, screenshots, and directory layout.

.gitignore – Excludes sensitive environment files and temporary artifacts from version control.

## 11. Security and Data Integrity

Health Pulse Rwanda applies database and application safeguards to protect data integrity:

- Primary key, foreign key, unique, and domain check constraints across relational entities.
- Active user verification, role authorization, and District Health Officer district boundaries.
- Mandatory acknowledgment and documented field-response action before closing outbreak alerts.
- Automated audit logging and staging rejection logging.
- Strictly read-only analytical queries and application-level blocking of any data modification commands.
- Environment-based database credentials kept out of version control, with all changes maintained on branch `27391_JeanFiacre_Atuheire_project`.

---

## 12. Conclusion

Health Pulse Rwanda demonstrates how Oracle Database 21c XE, PL/SQL business logic and automated validation, read-only analytical queries, a Streamlit web application with a conversational AI assistant and crimson AI Executive Dashboard, and single-page HTML chart exports can work together to organize and explore malaria surveillance and early-warning information.

---

**Developed by:** Atuheire Jean Fiacre  
**Student ID:** 27391  
**Institution:** Adventist University of Central Africa (AUCA)  
**Course:** Database Development with PL/SQL