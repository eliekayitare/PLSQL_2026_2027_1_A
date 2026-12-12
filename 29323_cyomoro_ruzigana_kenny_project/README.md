# Daily Public Bus Delay & Route Reliability Management System

**Name:** Cyomoro Ruzigana Kenny  
**ID:** 29323  
**Course:** INSY 8311 – Database Development with PL/SQL  
**Instructor:** Elie Kayitare  
**Institution:** Adventist University of Central Africa (AUCA)  
**Date:** 12th December 2026  

---

## Project Overview

This system addresses the problem of unpredictable bus arrivals and unmonitored disruptions on the Toronto Transit Commission (TTC) bus network. Using 13,345 real delay records from 2023 (Kaggle – TTC Bus Delay Dataset), it provides dispatchers, administrators, and passengers with reliable data, automatic alerts, and next-week delay forecasts.

---

## Dataset

| Attribute | Value |
|-----------|-------|
| Source | Kaggle – TTC Bus Delays 2023 |
| File | `extracted_data/ttc-bus-delay-data-2023.xlsx` |
| Rows | 50,913 |
| Columns | Date, Route, Time, Day, Location, Incident, Min Delay, Min Gap, Direction, Vehicle |
| Converted to CSV | `ttc_bus_delays_2023.csv` |



---

## Run Order (SQL Developer)

Run every script in order, connected as your project schema user.

| # | File | Purpose |
|---|------|---------|
| 1 | `sql/01_create_tables.sql` | Creates 12 tables, 12 sequences, 8 indexes |
| 2 | `sql/02_seed_reference_data.sql` | Inserts incident types, users, buses, drivers, routes |
| 3 | `sql/03_load_staging.sql` | Loads 13,345 rows into STG_BUS_DELAYS |
| 4 | `sql/04_packages.sql` | Creates BUS_UTIL_PKG, BUS_CLEAN_PKG, BUS_OPS_PKG |
| 5 | `sql/05_triggers.sql` | Creates 6 triggers |
| 6 | `sql/06_run_cleaning.sql` | Runs BULK COLLECT+FORALL cleaning; prints loading report |
| 7 | `sql/07_analytical_views.sql` | Creates 10 views and 5 answer procedures |
| 8 | `sql/08_prediction.sql` | Creates prediction table, views, package; runs forecasts |
| 9 | `sql/09_ai_feature.sql` | Creates ASK_SYSTEM_PKG; runs 5 demo questions |
| 10 | `sql/10_interface_demo.sql` | Full end-to-end demo of all features |

> **Additionally** I have Set `SET SERVEROUTPUT ON SIZE UNLIMITED` before running any script, this captures and displays the output produced by DBMS_OUTPUT.PUT_LINE().

---

## Database Schema (12 Tables)

| Table | Purpose |
|-------|---------|
| `SYSTEM_USERS` | User accounts (PASSENGER / DISPATCHER / ADMIN) |
| `BUS_ROUTES` | Master route list |
| `BUSES` | Fleet with maintenance status |
| `DRIVERS` | Driver records |
| `INCIDENT_TYPES` | 13 valid incident classification codes |
| `TRIPS` | One row per bus run |
| `DELAY_LOGS` | Core delay incident records |
| `DRIVER_ASSIGNMENTS` | Driver–trip links |
| `SERVICE_ALERTS` | Auto-generated and manual commuter warnings |
| `AUDIT_LOG` | Full change history (who, what, when) |
| `STG_BUS_DELAYS` | Raw staging area for CSV data |
| `REJECTED_RECORDS` | Bad rows kept with rejection reasons |

![Schema Created](screenshots/02_schema_created.png)
*(Screenshot: Show the output of `SELECT table_name FROM user_tables;` proving all 12 tables exist)*

---

## Data Cleaning & Loading

![Staging Loaded](screenshots/03_staging_loaded.png)
*(Screenshot: Show the output of `SELECT COUNT(*) FROM STG_BUS_DELAYS;` proving 13,345 rows are in staging)*

![Cleaning Report](screenshots/04_cleaning_report.png)
*(Screenshot: Show the output of `06_run_cleaning.sql` displaying the BULK COLLECT batch progress and final loading report)*

---

## PL/SQL Objects

### Packages
| Package | Contents |
|---------|----------|
| `BUS_UTIL_PKG` | Helpers: `get_user_id`, `check_active`, `check_role`, `bus_is_available`, `normalise_direction`, `get_incident_id`, `get_route_id`, `get_bus_id` |
| `BUS_CLEAN_PKG` | `clean_staging` (BULK COLLECT + FORALL), `loading_report` |
| `BUS_OPS_PKG` | `log_delay`, `assign_bus`, `resolve_alert`, `set_user_status`, `update_bus_status`, `view_route_alerts`, `view_route_reliability`, `view_top_delayed_routes` |
| `BUS_PREDICT_PKG` | `run_predictions` (4-week moving average + linear regression), `show_prediction_report`, `warn_high_risk_routes` |
| `ASK_SYSTEM_PKG` | `ask` – natural language query handler |

### Triggers (6)
| Trigger | Type | Rule |
|---------|------|------|
| `TRG_HIGH_DELAY_ALERT` | AFTER INSERT on DELAY_LOGS | Auto-creates SERVICE_ALERT when delay > 30 min (Rule 7) |
| `TRG_FLEET_INSPECTION` | AFTER INSERT on DELAY_LOGS | Flags bus NEEDS_INSPECTION after 3 mechanical delays in 30 days (Rule 8) |
| `TRG_AUDIT_DELAY_LOGS` | AFTER INSERT/UPDATE/DELETE on DELAY_LOGS | Full audit trail |
| `TRG_AUDIT_SYSTEM_USERS` | AFTER INSERT/UPDATE/DELETE on SYSTEM_USERS | Account change history |
| `TRG_VALIDATE_DELAY_LOG` | BEFORE INSERT on DELAY_LOGS | Enforces Rules 3 and 6 at DB level |
| `TRG_AUDIT_BUS_STATUS` | AFTER UPDATE OF fleet_status on BUSES | Fleet change history |

---

## Business Rules Enforced

| # | Rule | Where Enforced |
|---|------|----------------|
| 1 | INACTIVE users are blocked from all actions | `BUS_UTIL_PKG.check_active` |
| 2 | Only DISPATCHER/ADMIN can log or update delays | `BUS_UTIL_PKG.check_role` |
| 3 | delay_minutes and gap_minutes must be ≥ 0 | `BUS_OPS_PKG.log_delay` + `TRG_VALIDATE_DELAY_LOG` |
| 4 | Actual arrival cannot precede departure | `TRIPS` table constraint |
| 5 | Buses UNDER_MAINTENANCE or NEEDS_INSPECTION cannot be assigned | `BUS_UTIL_PKG.bus_is_available` |
| 6 | Delays > 15 min must reference a valid incident code | `BUS_OPS_PKG.log_delay` + `TRG_VALIDATE_DELAY_LOG` |
| 7 | Delays > 30 min auto-generate a SERVICE_ALERT | `TRG_HIGH_DELAY_ALERT` |
| 8 | 3+ mechanical delays in 30 days → flag NEEDS_INSPECTION | `TRG_FLEET_INSPECTION` |

![Rule Violation](screenshots/05_rule_violation.png)
*(Screenshot: Run Section 6 of `10_interface_demo.sql`. Show the output where it says "EXPECTED ERROR (Rule 1): Access denied: account is INACTIVE")*

---

## Analytical Questions Answered

| Q | Question | View / Procedure |
|---|----------|-----------------|
| 1 | Top 5 routes by monthly delay minutes and avg bus gap | `V_TOP_DELAYED_ROUTES` / `SHOW_Q1_TOP_ROUTES` |
| 2 | Delay frequency across morning rush, midday, evening rush | `V_PEAK_HOUR_ANALYSIS` / `SHOW_Q2_PEAK_HOURS` |
| 3 | Root cause share: mechanical vs diversion vs traffic | `V_ROOT_CAUSE_BREAKDOWN` / `SHOW_Q3_ROOT_CAUSES` |
| 4 | 10 stations with longest average waiting gaps | `V_STATION_RELIABILITY` / `SHOW_Q4_WORST_STATIONS` |
| 5 | Weekday vs weekend reliability on major corridors | `V_WEEKDAY_VS_WEEKEND` / `SHOW_Q5_WEEKDAY_VS_WEEKEND` |

![Analytical Output Q1](screenshots/06_analytical_q1.png)
*(Screenshot: Show the output of `SHOW_Q1_TOP_ROUTES` displaying the top 10 routes and Finding 1)*

### Key Findings
1. **Top-3 routes by total annual delay minutes** account for a disproportionate share of all delay minutes, confirming that interventions should be route-specific.
2. **Evening Rush hours generate more incidents than Morning Rush**, suggesting outbound traffic load is a larger driver of delays than the morning travel.
3. **Mechanical incidents carry the highest average delay per incident**, confirming that fleet maintenance investment has the strongest return for reducing average passenger wait time.

---

## Prediction Methods

Both methods predict next week's total delay minutes per route.

| Method | Approach |
|--------|----------|
| A – 4-Week Moving Average | Average of the 4 most recent weekly delay totals |
| B – Simple Linear Regression | OLS fit on all historical weekly totals; predicts x = n+1 |

Routes exceeding the threshold (default 500 min) are flagged `is_high_risk = 'YES'` in `ROUTE_PREDICTIONS` and surfaced as standby bus warnings.

![Prediction Warning](screenshots/07_prediction_warning.png)
*(Screenshot: Show the output of Section 8 of `10_interface_demo.sql` displaying the high-risk route warnings)*

---

## AI Feature

`ASK_SYSTEM_PKG.ask(username, question)` accepts plain English questions and answers using only the read-only views. It never modifies data and never invents information.

**Sample questions:**
- `'Which routes are most delayed?'`
- `'What causes the most delays?'`
- `'Show me statistics for route 35'`
- `'Which stations have the worst waits?'`
- `'Which routes are high risk next week?'`
- `'When is the best time to travel?'`

![AI Feature Output](screenshots/08_ai_output.png)
*(Screenshot: Show the output of Section 7 of `10_interface_demo.sql` showing the AI answering "What are the most delayed routes?")*

---

## Audit Log

![Audit Log](screenshots/09_audit_log.png)
*(Screenshot: Show the output of Section 9 of `10_interface_demo.sql` showing the most recent audit entries)*




I encountered ORA-06502 at row 20,001 due to location names exceeding the defined VARCHAR2(200) limit.

