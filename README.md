# StayGuard: Municipal Short-Term Rental Compliance & AI Intelligence Platform
**Student:** Kelly Tuyisenge (ID: `28417`) | **Institution:** Adventist University of Central Africa (AUCA)  
**Database Engine:** Oracle Database 21c Express Edition (`XEPDB1`) | **Domain:** City of Cape Town STR Regulation

## 1. Architecture & 3NF Schema (`01_schema/01_create_tables.sql`)
StayGuard models Cape Town short-term rentals in 3NF across 11 tables: `DIM_NEIGHBOURHOODS`, `DIM_HOSTS`, `DIM_REVIEWERS`, `LISTINGS`, `LISTING_CALENDAR`, `LISTING_REVIEWS`, `COMPLIANCE_RULES`, `COMPLIANCE_VIOLATIONS`, `APP_USERS`, `AUDIT_LOG`, and `ETL_REJECTED_ROWS`.

## 2. ETL & Quarantine Audit Results (`02_etl/`)
Using `pkg_stayguard_etl.run_full_etl` (`BULK COLLECT` + `FORALL ... SAVE EXCEPTIONS`), raw Cape Town CSVs were cleansed and validated:
- **Clean Hosts Loaded (`DIM_HOSTS`):** `12,436`
- **Clean Listings Loaded (`LISTINGS`):** `24,950`
- **Clean Calendar Rows (`LISTING_CALENDAR`):** `219,365`
- **Clean Guest Reviews (`LISTING_REVIEWS`):** `141,113`
- **Quarantined Invalid Rows (`ETL_REJECTED_ROWS`):** `42,332` (`2,808` missing/non-positive prices, `2` extreme ZAR outliers > R250k, `30,635` orphan calendar rows, `8,887` orphan reviews)

## 3. Core PL/SQL Logic, Triggers & RBAC (`03_core_logic/`)
- `pkg_stayguard_core.pr_run_compliance_scan` audited all `24,950` listings and flagged **`25,142` violations** (`16,222` `R01_UNLICENSED`, `5,364` `CRITICAL` & `3,299` `HIGH` `R02_PORTFOLIO_CAP`, and `257` `R04_SAFETY_RISK`).
- Triggers `trg_listings_audit_and_guard` and `trg_compliance_rules_guard` enforce 4-tier RBAC (`CITIZEN`, `ANALYST`, `OFFICER`, `ADMIN`) and persist both `ALLOWED` and `BLOCKED` (`ORA-20001`) attempts into `AUDIT_LOG` via `PRAGMA AUTONOMOUS_TRANSACTION`.

## 4. Analytical Questions Answered (Q1-Q5: Ward 115/54 Hotspots, 50.6%/53.0% Commercial Share, R2,972 Median Rate, 257 Safety Flags, Top 6 Inspection Wards) & & Oracle AI/NLP (`04_analytics_and_ai/`)
- **Top Hotspot Wards (`vw_ward_compliance_executive`):** Ward 115 (`5,609` listings, `0.12%` compliance), Ward 54 (`3,982` listings, `R2,972` median rate), and Ward 77 (`1,414` listings).
- **Native Oracle AI (`pkg_stayguard_ai`):** `fn_analyze_listing_nlp_json` mines `CLOB` reviews into native `JSON_OBJECT` telemetry, and `fn_generate_enforcement_brief` generates automated inspector memos.

## 5. Running the Interactive Dashboard (`05_app/app.py`)
Run `.venv\Scripts\streamlit.exe run 05_app\app.py --browser.gatherUsageStats false` from the repository root.

## 6. Two-Method Risk Forecasting & Early-Warning System (`05_app/app.py`)
Module 6 queries monthly risk-flag trends from `vw_review_sentiment_trends` and compares two forecasting models:
- **Method A (SMA-3):** `3.0` projected risk flags (`MAE: 4.74`, `RMSE: 5.91`)
- **Method B (OLS Linear Trend Regression):** `11.3` projected risk flags (`MAE: 5.21`, `RMSE: 6.05`)
- **Early-Warning Queue:** Wards below `35%` compliance or exceeding `1,000` projected next-month violations (led by Ward 115, Ward 54, Ward 77, Ward 23, Ward 64, and Ward 74) receive `CRITICAL_INSPECTION_WARNING` field-audit alerts.

﻿## 7. Live Application Screenshots (`docs/screenshots/`)
1. **Executive Ward Analytics:**  
   ![Executive Ward KPIs](docs/screenshots/01a_executive_kpis.png)  
   ![Executive Ward Charts](docs/screenshots/01b_executive_ward_charts.png)  
   ![Executive Ward Table](docs/screenshots/01c_executive_ward_table.png)
2. **Commercial Operators & Portfolio-Cap Violations:**  
   ![Commercial Operators](docs/screenshots/02a_commercial_operators_table.png)  
   ![Review Risk Trend](docs/screenshots/02b_review_risk_trend.png)
3. **AI / NLP Listing & Review Risk Inspector:**  
   ![AI Enforcement Brief](docs/screenshots/03a_ai_enforcement_brief.png)  
   ![AI JSON Payload](docs/screenshots/03b_ai_json_payload.png)
4. **Natural Language Municipal Q&A (Read-Only View):**  
   ![Natural Language QA](docs/screenshots/04_nl_qa_assistant.png)
5. **RBAC Security & Autonomous Audit Console:**  
   ![RBAC and Audit Log](docs/screenshots/05_rbac_and_audit_log.png)
6. **Two-Method Risk Forecasting & Early-Warning Alerts:**  
   ![Forecasting Methods](docs/screenshots/06a_prediction_methods.png)  
   ![Early Warning Wards](docs/screenshots/06b_early_warning_wards.png)
7. **Oracle SQL Developer Database Verification:**  
   ![SQL Constraints](docs/screenshots/07a_sql_constraints.png)  
   ![SQL Triggers](docs/screenshots/07b_sql_triggers.png)  
   ![SQL ETL Quarantine Report](docs/screenshots/08_sql_etl_quarantine_report.png)  
   ![SQL RBAC Block ORA-20001](docs/screenshots/09_sql_rbac_block_ora20001.png)

## 8. Database ER Diagram & Project Structure

![StayGuard 3NF ER Diagram](docs/er_diagram.png)

```text
PLSQL_2026_2027_1_A/
|-- 01_schema/              # 11-table 3NF DDL (pk_, fk_, ck_ constraints & indexes)
|-- 02_etl/                 # Staging tables, BULK COLLECT/FORALL ETL & quarantine logs
|-- 03_core_logic/          # Core governance packages, RBAC triggers & verification scripts
|-- 04_analytics_and_ai/    # Read-only executive views & native Oracle JSON/NLP package
|-- 05_app/                 # 6-module Streamlit web application (app.py)
|-- docs/
|   |-- er_diagram.png      # 11-table 3NF Entity-Relationship Diagram
|   `-- screenshots/        # Live application screenshots (01a through 06b)
|-- notebooks/              # Exploratory data analysis & forecasting verification notebook
|-- .env.example            # Environment variable template (credentials excluded via .gitignore)
|-- requirements.txt        # Python dependencies
|-- README.md               # Project documentation
`-- report.pdf                      # Final academic project report
-- 28417_Kelly_Tuyisenge_report.pdf  # Student-ID named copy of final report
```

## 9. Known Limits & Reproducibility Notes
- **Point-in-Time Public Snapshot:** Cape Town Inside Airbnb records represent a static public snapshot rather than a live municipal registration feed.
- **Demonstration Role Switcher:** The Streamlit interface uses an active database user-role selector mapped to APP_USERS; all role checks and blocks (ORA-20001) execute inside Oracle PL/SQL triggers.
- **Deterministic NLP Rules:** Review risk scoring uses deterministic Oracle PL/SQL keyword rules over CLOB text rather than a fine-tuned neural language model.
