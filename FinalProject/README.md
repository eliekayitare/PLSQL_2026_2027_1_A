# Clinic Appointment No-Show Management System

* **Student:** Inema Marie Merveille (`29137`)
* **Course:** INSY 8311 — Database Development with PL/SQL
* **Tech Stack:** Oracle Database 21c XE (`XEPDB1`), PL/SQL, Python (`oracledb`, `pandas`, `matplotlib`), Streamlit, and Ollama

---

## Why I Built This
Every week, outpatient clinics lose valuable consultation time when patients miss scheduled appointments without canceling ahead of time. Instead of handling scheduling checks in application code—where rules can easily be bypassed—I built a database-first system in **Oracle PL/SQL** that protects appointment integrity directly inside the database.

Four user roles interact with the system:
* **Patients** can book and view their own visits.
* **Receptionists** manage bookings, cancellations, and attendance statuses.
* **Doctors** view their daily schedule and mark visits completed or canceled.
* **Admins** adjust live clinic rules, manage user accounts, and review audit logs.

---

## Database Design (12 Core Tables)
I normalized the schema to Third Normal Form (3NF) inside the `CLINIC_APPOINTMENT` schema, separating access control, daily clinic operations, and analytics:

* **Access & Security:** `ROLES`, `PERMISSIONS`, `USERS`
* **Clinic Operations:** `NEIGHBORHOODS`, `DEPARTMENTS`, `DOCTORS`, `PATIENTS`, `APPOINTMENTS`
* **Alerts, Analytics & Governance:** `APPOINTMENT_ALERTS`, `DEPARTMENT_STATS`, `NOSHOW_PREDICTIONS`, `AUDIT_LOGS` (backed by `BUSINESS_RULES` and ETL staging tables `STG_APPOINTMENTS_RAW`, `LOAD_LOG`, and `REJECTED_ROWS`)

![12-Table ER Diagram](screenshots/02_erd_diagram.png)
![Database Constraints Verification](screenshots/03_user_constraints.png)

---

## Data Cleaning & Bulk ETL (`PKG_ETL`)
To stress-test the database with realistic clinical volume, I imported **110,527 records** from the Kaggle Medical Appointment No-Shows dataset into `STG_APPOINTMENTS_RAW`. 

Instead of row-by-row inserts, `PKG_ETL.LOAD_CLEAN_DATA` processes data in batches of 1,000 using `BULK COLLECT` and `FORALL ... SAVE EXCEPTIONS`. Corrupted records—such as negative ages (`Age = -1`), appointment dates earlier than the scheduled date, invalid genders, and duplicate IDs—are quarantined into `REJECTED_ROWS` with clear reasons logged in `LOAD_LOG`.

![ETL Load & Rejection Report](screenshots/04_etl_report.png)

---

## Database Rules, Security & Triggers
All business logic lives inside Oracle PL/SQL packages (`PKG_SECURITY`, `PKG_RULES`, and `PKG_APPOINTMENTS`) and table triggers (`04_triggers.sql`):

* **10 Enforced Rules (`R1`–`R10`):** Prevents booking in the past (`R1`), booking more than 90 days ahead (`R2`), double-booking the same patient on the same day (`R3`), booking restricted chronic no-show patients (`R4`), late cancellations (`R5`), actions by inactive accounts (`R6`), unauthorized role actions (`R7`), editing another patient's or doctor's records (`R8`), scheduling inactive doctors or departments (`R9`), and exceeding daily department capacity (`R10`).
* **Automated Triggers (`04_triggers.sql`):** Automatically calculates lead time on insert, raises `HIGH_RISK_NOSHOW` alerts when predicted risk crosses the configured threshold, tracks patient no-show counts (automatically switching status to `RESTRICTED` at the limit), updates `DEPARTMENT_STATS`, and writes every change to `AUDIT_LOGS` with the application user's name.

![PL/SQL Rule Validation (Blocked)](screenshots/05_rules_blocked.png)
![PL/SQL Rule Validation (Valid)](screenshots/05_rules_valid.png)
![PL/SQL Role & Account Security Check](screenshots/06_security_test.png)
![Automated Trigger Alerts](screenshots/07_triggers_alerts.png)
![Audit Trail](screenshots/08_audit_logs.png)

---

## What the Data Revealed & Forecasting Comparison
Using five Oracle analytical views (`05_analytics_views.sql`) and Python (`notebooks/analysis_ml.py`), three practical patterns stood out:

1. **Lead Time Drives No-Shows:** Same-day appointments had the lowest miss rate (`~4.65%`), while visits booked more than 30 days ahead jumped to `~33.03%`.
2. **SMS Reminders Show Selection Bias:** In this observational dataset, SMS-flagged appointments actually showed higher raw no-show rates (`~27.6%` vs. `~16.7%` overall). Because clinics selectively send SMS reminders to advance bookings rather than same-day walk-ins, this reflects correlation rather than causation.
3. **Lost Doctor Capacity:** Missed appointments concentrated in top neighborhoods translate into hundreds of wasted consultation hours—making targeted reminder calls and smart overbooking worthwhile.

To forecast weekly risk, I compared a **3-Period Moving Average** against **Linear Regression** across each lead-time bucket using Oracle's virtual `ABS_ERROR` column (`VW_MODEL_COMPARISON`). The lower-error model populates `NOSHOW_PREDICTIONS`, which my alert trigger checks whenever a new visit is scheduled.

![Lead Time No-Show Chart](notebooks/charts/01_leadtime_noshow.png)
![SMS Impact by Age Chart](notebooks/charts/02_sms_by_age.png)
![Lost Doctor Hours Chart](notebooks/charts/03_lost_doctor_hours.png)
![Prediction Model Comparison](screenshots/09_ml_comparison.png)

---

## Web Interface & Read-Only AI Assistant
* **Streamlit Portal (`app/streamlit_app.py`):** Built with zero validation logic in Python—every custom `ORA-200xx` error message and rule update comes directly from Oracle PL/SQL.
* **Read-Only AI (`clinic_ai_reader`):** Connects through a locked-down Oracle user granted `SELECT` exclusively on the 5 analytical views (`VW_NOSHOW_BY_LEADTIME`, `VW_SMS_IMPACT_BY_AGE`, `VW_NEIGHBORHOOD_HOTSPOTS`, `VW_WEEKLY_NOSHOW_SERIES`, `VW_MODEL_COMPARISON`), ensuring the AI can answer data questions while refusing out-of-scope clinical queries and never touching base tables.

![Live Rule Configuration](screenshots/11_live_rule_edit.png)
![Read-Only AI Assistant](screenshots/10_ai_chat.png)

---

## How to Run the Project
1. In Oracle SQL Developer (`XEPDB1`), run `sql/00_drop_tables.sql` (for a clean reset), followed by `sql/01_create_tables.sql` through `sql/05_analytics_views.sql`.
2. Import `KaggleV2-May-2016.csv` into `STG_APPOINTMENTS_RAW`, then execute `EXEC pkg_etl.load_clean_data;` and `EXEC pkg_etl.seed_demo_patient;`.
3. Run `sql/06_readonly_ai_user.sql` as `SYSTEM` on `XEPDB1` to set up `clinic_ai_reader`.
4. From the `FinalProject/` directory, generate the charts and ML forecasts:
   ```bash
   py notebooks/analysis_ml.py
   ```
5. Launch the web portal and AI assistant:
   ```bash
   streamlit run app/streamlit_app.py
   ```

## Live Demo Video
- **Walkthrough Video (Screen + Face):** [29137_Inema_Marie_Merveille_FinalProject_Demo](https://www.loom.com/share/15c33b7e981047ef80ecfe14b8fc7ef5)
