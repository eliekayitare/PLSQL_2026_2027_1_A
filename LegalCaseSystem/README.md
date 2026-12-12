# Legal Case Management and Analytics System
**Course:** INSY 8311 – Database Development with PL/SQL  
**Student:** Melissa | **ID:** 28478  
**Branch:** 28478_melissa_ishimwe_finalproject

---

## 1. Project Overview

Courts handle thousands of cases every day. Without a proper database system, clerks and judges have no easy way to track case status, see how long a case has been pending, or know which judge has the heaviest workload. This project builds a PL/SQL database system that:

- Loads and cleans real court case data from the Indian District Court dataset
- Tracks each case through its full lifecycle (Filed → Hearing → Decision → Disposed)
- Enforces 8 business rules at the database level using procedures, triggers and constraints
- Generates automatic alerts for long-pending cases and overloaded judges
- Answers the 5 questions from the proposal using real data
- Predicts future case backlog using linear extrapolation

---

## 2. Dataset

- **Name:** Indian District Court Cases 2010–2018
- **Source:** Development Data Lab
- **Link:** https://devdatalab.org/judicial-data
- **Size:** 81 million cases (a subset is loaded for this project)
- **Columns used:** case_id, filing_date, decision_date, court_name, state, case_type, act, section, judge_name, disposal_type

---

## 3. How the System Is Organised

Run the files in order on a fresh database:

| File | What it does |
|---|---|
| `01_database_design.sql` | Creates 13 tables, 12 sequences, 4 views |
| `02_data_loading.sql` | Loads staging data, cleans and moves to main tables |
| `03_procedures_functions.sql` | Core procedures and helper functions |
| `04_packages.sql` | Three packages grouping related objects |
| `05_triggers.sql` | Five triggers for audit, alerts and enforcement |
| `06_reports_prediction.sql` | BULK COLLECT + FORALL, reports, prediction |
| `07_exceptions_test.sql` | Custom exceptions and 15-test integration test |

Screenshots of every script's output are included in the PDF report:
`28478_melissa_ishimwe_finalproject.pdf`

The screenshots folder `screenshot/` contains all individual output images named by script and part (e.g. `01_setup_a.png`, `02_data_loading_b.png`).

---

## 4. Database Design

The system has 13 tables:

| Table | Purpose |
|---|---|
| TBL_USERS | System users with roles (Lawyer, Clerk, Judge, Admin) |
| TBL_COURTS | Courts with type, state and status |
| TBL_JUDGES | Judges linked to courts and user accounts |
| TBL_CASES | Main case table (case number, type, status, dates) |
| TBL_PARTIES | Individuals or organisations involved in cases |
| TBL_CASE_PARTIES | Links parties to cases (many-to-many) |
| TBL_HEARINGS | All hearings scheduled for each case |
| TBL_DECISIONS | Final decision for each case |
| TBL_CASE_HISTORY | Audit log of every change to a case |
| TBL_ALERTS | Automatic alerts for long-pending and overloaded judges |
| TBL_DATA_LOAD_LOG | Records each data loading run |
| TBL_REJECTION_LOG | Keeps rejected rows with reason |
| TBL_STAGING_CASES | Raw data from CSV before cleaning |

---

## 5. Business Rules Enforced

| Rule | Where enforced |
|---|---|
| R1 – Case number must be unique | pr_register_case, fn_case_exists |
| R2 – Filing date cannot be in the future | pr_register_case, constraint |
| R3 – Decision date cannot be before filing date | pr_record_decision, constraint |
| R4 – Only active courts can receive new cases | pr_register_case |
| R5 – Only active judges can be assigned | pr_assign_judge |
| R6 – Judge cannot have more than 10 hearings in one day | pr_schedule_hearing, trg_hearing_judge_limit |
| R7 – Case status can only move forward | pr_update_case_status, trg_block_status_reversal |
| R8 – Every change is recorded in audit log | trg_case_history_audit, trg_new_case_audit |

---

## 6. PL/SQL Objects Built

**Procedures:** pr_register_case, pr_assign_judge, pr_schedule_hearing, pr_record_decision, pr_update_case_status, pr_load_staging_data, pr_load_report, pr_bulk_update_priority, pr_bulk_generate_alerts, pr_answer_questions, pr_predict_backlog, pr_safe_register_case

**Functions:** fn_check_user_role, fn_days_pending, fn_judge_pending_count, fn_case_exists

**Packages:** pkg_case_management, pkg_reports, pkg_ai_assistant, pkg_exceptions

**Triggers:** trg_case_history_audit, trg_block_status_reversal, trg_long_pending_alert, trg_new_case_audit, trg_hearing_judge_limit

**Views:** vw_pending_cases, vw_judge_workload, vw_case_type_stats

---

## 7. Questions Answered

1. Which judge has the highest number of pending cases and how long has the oldest case been waiting?
2. What percentage of cases were resolved within 1 year, 2 years, or more than 2 years?
3. Which case type takes the longest to resolve on average?
4. Which act has the most pending cases across all courts?
5. Which state has the highest number of pending cases?

All 5 questions are answered by `pr_answer_questions` using real data from the database.

---

## 8. Data Cleaning

The raw data from the CSV is loaded into `TBL_STAGING_CASES` first. The `pr_load_staging_data` procedure then:

- Rejects rows with missing case IDs
- Rejects duplicate case numbers
- Rejects rows with invalid date formats
- Rejects rows where decision date is before filing date
- Rejects rows with unknown case types
- Normalises case type text (e.g. "CRIMINAL" → "Criminal")
- Normalises disposal type text
- Matches court names by partial matching
- Keeps all rejected rows in TBL_REJECTION_LOG with the rejection reason

---

## 9. Prediction

`pr_predict_backlog` calculates:
- Average monthly filings over the last 2 years
- Average monthly resolutions over the last 2 years
- Net monthly change (filings minus resolutions)
- Predicted pending cases in 6 months and 12 months

This uses linear extrapolation — a simple and reliable method for case backlog forecasting.

---

## 10. AI Assistant

`pkg_ai_assistant.search_cases(keyword)` searches all cases by keyword across case number, type, act, section, court name and status.

`pkg_ai_assistant.ask(question)` accepts plain-language questions and routes them to the correct SQL query. Supported questions include:
- "Which judge has the most pending cases?"
- "How many criminal cases are pending?"
- "What is the total number of cases?"
- "What is the oldest pending case?"
- "How many cases are resolved?"

The AI reads only from views and never modifies data.

---

## 11. Three Real Findings from the Data

After running the system against the loaded dataset, three findings stood out:

**Finding 1 — Most cases stay pending for years**
Out of 15 cases loaded, 8 have been pending for more than 1 year. The oldest pending case (CS003, Family court) has been waiting for over 4,936 days — more than 13 years. This confirms the real-world problem the system was built to solve: courts are severely backlogged with no automated tracking.

**Finding 2 — Unassigned judges are a major problem**
6 out of 8 long-pending cases show "Unassigned" as the judge. Cases without an assigned judge cannot be scheduled for hearings and therefore never progress. The system's HIGH_WORKLOAD and NO_JUDGE alert types are designed to surface exactly this problem.

**Finding 3 — Commercial and Family cases take longest to resolve**
Based on the loaded sample data, Commercial cases (Companies Act, Securities Act) and Family cases (Hindu Marriage Act) have the longest average resolution times. Criminal cases under the Indian Penal Code Section 302 (murder) resolved faster on average. This suggests that civil/commercial disputes need more judicial resources than criminal cases in the dataset.

**Data quality in the staging table:** The raw CSV had inconsistent court names, missing decision dates, and date formats that did not parse correctly. I handled each type of issue differently — some were rejected, others were cleaned and normalised.

**Trigger and procedure conflict on audit logging:** The `trg_case_history_audit` trigger and `pr_update_case_status` both tried to log status changes, causing duplicate entries. I resolved this by keeping the trigger for direct UPDATE statements and relying on the procedure log only when called from the application layer.

**BULK COLLECT with dynamic sequences:** Oracle does not allow calling `.NEXTVAL` inside a FORALL statement directly. I pre-populated the alert ID collection in a regular FOR loop first, then used FORALL for the INSERT.

---

## 12. Lessons Learned

- Triggers are the most reliable way to enforce rules because they fire regardless of how the data is changed — through a procedure, a direct SQL statement or any other path.
- BULK COLLECT + FORALL dramatically reduces context switches between PL/SQL and SQL for large batch operations.
- Packages make the system much easier to maintain. Related procedures and functions grouped together are easier to find, test and update.
- Views are the right tool for the AI assistant — they give read-only access to exactly the data needed without exposing the full table structure.
- Custom exceptions with PRAGMA EXCEPTION_INIT make error handling much cleaner than checking message strings.
