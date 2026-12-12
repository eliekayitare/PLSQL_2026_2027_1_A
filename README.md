# EcoTrail: National Park Visitation & Seasonal Trend Analyzer
**Student:** GAJU Belyse | **ID:** 28915 | **Course:** INSY 8311 Database Development with PL/SQL

## Problem
Park agencies collect monthly visitor counts, but raw spreadsheets do not show seasonal spikes, yearly growth or decline, or overcrowding early.

## Users and roles
- **Ranger:** views alerts
- **Planner:** runs analytics and predictions
- **Admin:** manages users, thresholds and data loads

## Data
NPS Visitor Use Statistics Data Package, 2025 (U.S. Department of the Interior)
https://catalog.data.gov/dataset/nps-visitor-use-statistics-data-package-2025
- `Main_Data.csv`: 2,905,440 rows = 15 statistics x 193,696 park-month records, 406 parks, 1979-2025
- Analyzed statistic: `TRV` = Recreation Visits (from the dataset's metadata XML)
- `Main_State_Data.csv`: 743,040 rows, used only as a park-to-state lookup

## 1. Setup (`01_setup_user.sql`)
Schema `ECOTRAIL` created in the pluggable database XEPDB1.

![Connection](screenshots/01_connection_ecotrail.png)

## 2. Staging with external tables (`02`, `03`)
The raw CSV is read as text through an external table, so nothing is rejected on load.

![Staging count](screenshots/02_staging_count.png)
![Statistic codes](screenshots/03_statistic_codes.png)

## 3. Database design (`04_create_tables.sql`)
12 tables with primary keys, foreign keys and CHECK constraints, plus 2 staging tables.

![Tables](screenshots/04_tables_list.png)
![Constraints per table](screenshots/04_tables_constraints.png)

## 4. Data cleaning and loading (`05_load_data.sql`)
Loaded with BULK COLLECT (LIMIT 20000) and FORALL. Rejected rows are kept with the reason.

| Problem | Rows | Decision |
|---|---|---|
| Negative visits | 4 | Rejected, kept in `rejected_rows` with the reason |
| Zero visits | 3,581 | Loaded and flagged (seasonal closures are real) |
| NULL / non-numeric values | 0 | Checked, nothing to reject |

Load result: 193,696 read, 193,692 loaded, 4 rejected.

![Load run](screenshots/05_load_run.png)
![Rejected rows by reason](screenshots/05_load_report.png)
![Negative rows](screenshots/05_negative_rows.png)

## 5. Business rules, roles and access (`06_packages.sql`)
Packages: `pkg_access`, `pkg_load`, `pkg_planner`, `pkg_admin`. Every action first checks the user.
- Inactive users are blocked (ORA-20001)
- A role can only do its allowed actions (ORA-20002)
- Only an admin can set thresholds, and the limit must be above 0 (ORA-20005)

![Packages compiled](screenshots/06_packages_compiled.png)
![Role blocked and inactive user](screenshots/06_role_blocked.png)
![Rule broken on purpose](screenshots/06_rule_broken.png)

## 6. Triggers and prediction (`07_triggers_prediction.sql`)
- `trg_vs_zero_flag`: fills the zero flag
- `trg_vs_capacity_alert`: creates an alert when a month passes the limit
- `trg_vs_alert_close`: closes the alert when visits fall back under the limit
- `trg_ct_block`: blocks non-admin threshold changes
- `trg_audit_thresholds`, `trg_audit_users`: history in `audit_log`
- `pkg_predict`: moving average vs linear regression, back-tested on 2025

![Triggers compiled](screenshots/07_triggers.png)
![Alert trigger: YELL July 2025 passes a limit of 100](screenshots/07_trigger_alert.png)
![Audit history](screenshots/07_audit_log.png)

## 7. Analytics views and findings (`08_findings_views.sql`)
Views answer the 5 questions and feed the AI feature (`v_ai_*`).

![Views created](screenshots/08_views_created.png)

**Finding 1: the busiest units are parkways and recreation areas.** The top 10 by total recreation visits since 1979 are BLRI (777.1 million), GOGA (727.2 million), GRSM (463.4 million), GATE (371.3 million) and LAKE (352.5 million), followed by NATR, GWMP, GUIS, CACO and LINC. The dataset has no park names, only unit codes.

![Finding 1](screenshots/08_finding1_top_parks.png)

**Finding 2: visits are strongly seasonal.** Nationally, July is the busiest month (1.92 billion visits) and January the quietest (0.51 billion), so July has about 3.8 times the visits of January. June, July and August together hold about 40% of all visits.

![Finding 2](screenshots/08_finding2_seasonality.png)

**Overcrowding:** capacity limits are my own assumption (each park's 95th-percentile month), not official NPS figures, so about 5% of months exceed them by design.

![Overcrowding](screenshots/08_overcrowding.png)

**Finding 3: national visits grew for 40 years, dropped sharply in 2020, and have recovered.** Total recreation visits rose from 205.4 million in 1979 to a peak of 331.9 million in 2024, about 62% more. In 2020 visits fell to 237.1 million, down 27.6% from 327.5 million in 2019. They recovered to 297.1 million in 2021 and passed the 2019 level again in 2024. In 2025 they were 323.0 million.

## 8. Prediction (`pkg_predict`)
Two methods predict a park's visits for the next year (2026): a 3-year moving average and a linear regression on the last 5 years. Each is back-tested by predicting 2025, which is already known, and comparing the error. The method with the smaller error is used to estimate the busiest month and warn if it would pass the park's limit.

For Yellowstone (YELL), 2026:

| Method | Prediction | Back-test error on 2025 |
|---|---|---|
| Moving average (3 years) | 4,669,575 | 584,331 |
| Linear regression | 4,809,724 | 67,315 |

Regression was much closer, so it is used. The system then warned that the expected peak month (about 984,679 visits) exceeds the limit of 900,000 that I set for YELL. The limit is my own assumption, not an official figure.


## 9. Ask your system (`09_ask_system.sql`)
A user types a question in normal words with `pkg_ask.ask(user_id, 'question')`. The package checks the user, reads only the `v_ai_` views, and sends the question and those rows to a free local Ollama model (llama3.2:1b) using UTL_HTTP. The model is told to answer only from that data, and to say so when the answer is not there. It cannot change any data.

Examples from my tests:
- "Which park had the most visits overall?" gave "BLRI had the most visits overall with 777,104,811 visits."
- "Which month is the busiest nationally?" gave "month 7 with 1,922,087,652 visits."
- "Which year had the lowest visits?" gave "1979 with 205,369,795 visits."
- "What is the weather in Paris?" gave "I do not have that information in the system data."

At first the small model answered "January" for the busiest month, which was wrong. I fixed it by having Oracle work out simple facts like the highest and lowest values and give them to the model as plain lines.

## Interface
Option B: PL/SQL packages, one procedure per user action, run in SQL Developer.
