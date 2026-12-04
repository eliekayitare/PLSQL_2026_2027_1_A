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

## 4. Analytical Insights & Oracle AI/NLP (`04_analytics_and_ai/`)
- **Top Hotspot Wards (`vw_ward_compliance_executive`):** Ward 115 (`5,609` listings, `0.12%` compliance), Ward 54 (`3,982` listings, `R2,972` median rate), and Ward 77 (`1,414` listings).
- **Native Oracle AI (`pkg_stayguard_ai`):** `fn_analyze_listing_nlp_json` mines `CLOB` reviews into native `JSON_OBJECT` telemetry, and `fn_generate_enforcement_brief` generates automated inspector memos.

## 5. Running the Interactive Dashboard (`05_app/app.py`)
Run `.venv\Scripts\streamlit.exe run 05_app\app.py --browser.gatherUsageStats false` from the repository root.
