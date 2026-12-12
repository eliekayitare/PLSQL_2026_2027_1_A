# Legal Case Management and Analytics System

**Student:** Melissa | **ID:** 28478  
**Course:** INSY 8311 - Database Development with PL/SQL  
**Branch:** 28478_melissa_ishimwe_finalproject  
**Dataset:** Indian District Court Cases 2010-2018 — https://devdatalab.org/judicial-data

---

## The Problem I Solved

Courts deal with thousands of cases every single day. The problem is that most of them have no proper system to track what is happening. A clerk has no easy way to know which cases have been sitting there for years without moving forward. A judge does not know if they have too many cases compared to their colleagues. Nobody knows who changed what in the data or when it was changed.

This project builds a database system that handles court cases from the moment they are filed all the way to the final decision. It loads real data from Indian district courts, cleans it, enforces rules automatically, and helps staff answer practical questions like "which judge has the most work right now?" or "how many criminal cases are still pending?"

---

## The Dataset

I used real court case data published by the Development Data Lab. The full dataset has over 81 million cases from Indian district courts between 2010 and 2018. For this project I loaded a sample of 20 rows including intentional bad data to test the cleaning procedures.

The data has columns for case ID, filing date, decision date, court name, state, case type, the law (act) the case is under, the section number, the judge name, and what happened at the end (disposal type).

Download link: https://devdatalab.org/judicial-data

---

## How the Files Are Organised

The project has 7 SQL files that must be run in order. Each one builds on the previous one.

**01_database_design.sql** — This is the foundation. It creates all 13 tables, 12 sequences for auto-incrementing IDs, and 4 views for reporting. Everything else depends on this running first.

**02_data_loading.sql** — This loads raw data into a staging table first (without any validation), then runs a cleaning procedure that checks each row and either moves it to the main case table or rejects it with a reason.

**03_procedures_functions.sql** — This creates the core functions and procedures. Things like registering a new case, assigning a judge, scheduling a hearing, recording a decision, and updating case status.

**04_packages.sql** — This groups everything into three packages: one for case management operations, one for reports, and one for the AI assistant that answers questions.

**05_triggers.sql** — This creates five triggers that run automatically when data changes, without anyone having to call them manually.

**06_reports_prediction.sql** — This has the BULK COLLECT with FORALL procedures for batch operations, the procedure that answers all five proposal questions, and the backlog prediction that compares two methods.

**07_exceptions_test.sql** — This creates custom exceptions and runs 15 integration tests that check every business rule.

---

## The Database Design (13 Tables)

| Table | What It Stores |
|---|---|
| TBL_USERS | Everyone who uses the system — lawyers, clerks, judges, admins |
| TBL_COURTS | Court names, types (district, high, supreme), state and status |
| TBL_JUDGES | Judge details linked to both a court and a user account |
| TBL_CASES | The main table — every court case with its type, dates and status |
| TBL_PARTIES | People or organisations involved in cases |
| TBL_CASE_PARTIES | Links parties to cases (a case can have many parties) |
| TBL_HEARINGS | Every hearing scheduled for each case |
| TBL_DECISIONS | The final decision recorded for each case |
| TBL_CASE_HISTORY | Every single change ever made to a case — who, what, when |
| TBL_ALERTS | Automatic alerts created by triggers (e.g. case pending too long) |
| TBL_DATA_LOAD_LOG | Records each time data is loaded — how many rows went in, how many were rejected |
| TBL_REJECTION_LOG | Keeps every rejected row with the exact reason it was rejected |
| TBL_STAGING_CASES | Raw data before cleaning — all columns are text so nothing fails at load time |

Every table has a primary key. Tables that reference other tables have foreign keys. Important columns have CHECK constraints to prevent bad values getting in.

---

## Data Loading and Cleaning

The raw data goes into TBL_STAGING_CASES first, with no validation at all. Every column is VARCHAR2 so nothing crashes during the initial load even if the data is bad.

Then the `pr_load_staging_data` procedure goes through each row and checks:

- Is the case ID missing? Reject it.
- Is this case number already in the main table? Reject it as a duplicate.
- Is this the same case number as an earlier row in the same batch? Reject it as a staging duplicate.
- Does the filing date parse correctly from the format DD/MM/YYYY? If not, reject it.
- Is the filing date in the future? Reject it.
- If there is a decision date, is it before the filing date? Reject it.
- Does the case type match one of the known values? If not, reject it.

Rows that pass all these checks get cleaned — the case type text gets normalised (e.g. "CRIMINAL" becomes "Criminal"), the disposal type gets mapped to a standard value, and the row gets inserted into TBL_CASES.

Every rejected row goes into TBL_REJECTION_LOG with the rejection reason. Nothing is thrown away. The load report at the end shows exactly how many rows were loaded and how many were rejected.

Out of 20 staging rows, 15 were loaded successfully and 5 were rejected for reasons including duplicate case number, invalid date format, decision date before filing date, and unknown case type.

---

## Business Rules

The system enforces 8 rules in PL/SQL. These rules fire whether someone uses the procedures properly or tries to change the data directly with SQL.

**R1 — Case numbers must be unique.** The `fn_case_exists` function checks this before any INSERT.

**R2 — Filing date cannot be in the future.** The `pr_register_case` procedure checks this.

**R3 — Decision date cannot be before filing date.** The `pr_record_decision` procedure checks this, and there is also a CHECK constraint on the table itself.

**R4 — Only active courts can receive new cases.** `pr_register_case` looks up the court status before inserting.

**R5 — Only active judges can be assigned to cases.** `pr_assign_judge` checks judge status before updating.

**R6 — A judge cannot have more than 10 hearings on the same day.** This is checked in `pr_schedule_hearing` and also enforced by the `trg_hearing_judge_limit` compound trigger on TBL_HEARINGS.

**R7 — Case status can only move forward.** A case can go from Filed to Hearing to Decision to Disposed. It can never go backwards. This is enforced in `pr_update_case_status` and also by the `trg_block_status_reversal` trigger which raises an error if someone tries to move status backwards even with a direct UPDATE.

**R8 — Every change is recorded.** The `trg_case_history_audit` and `trg_new_case_audit` triggers automatically write to TBL_CASE_HISTORY whenever a case is inserted or updated.

---

## Users, Roles and Access

Every action in the system calls `fn_check_user_role` first. This function takes the user ID and the required role, checks if the user exists and is active, and returns either 'OK' or an error message.

Different procedures require different roles:
- Registering a case or scheduling a hearing requires Clerk or Admin
- Recording a decision requires Judge or Admin
- Updating case status requires Clerk, Judge or Admin

If someone whose account is inactive tries to do anything, the function catches it immediately and the action is rejected with a clear message.

---

## The Five Triggers

**trg_case_history_audit** — Runs after any UPDATE on TBL_CASES. It automatically records what changed (status, judge, priority), who made the change and when. Nobody has to remember to log it — the trigger does it every time.

**trg_block_status_reversal** — Runs before any UPDATE to the status column on TBL_CASES. If someone tries to move a case backwards (e.g. from Hearing back to Filed), this trigger raises an error immediately and the change is cancelled.

**trg_long_pending_alert** — Runs after any UPDATE on TBL_CASES. If the case has been pending for more than 5 years and there is no open alert yet, the trigger automatically creates one in TBL_ALERTS. This means staff do not have to manually check for old cases.

**trg_new_case_audit** — Runs after any INSERT on TBL_CASES. It logs a CASE_FILED entry in TBL_CASE_HISTORY. It checks first so it does not create a duplicate if the procedure already logged it.

**trg_hearing_judge_limit** — This is a compound trigger on TBL_HEARINGS. The reason it is compound is to avoid the mutating table error. The BEFORE EACH ROW section stores the new hearing details, and the AFTER STATEMENT section queries the table once to check if the judge now has more than 10 hearings on that day. If yes, it raises an error.

---

## Packages

**pkg_case_management** — Groups all the case lifecycle procedures together. It wraps pr_register_case, pr_assign_judge, pr_schedule_hearing, pr_record_decision and pr_update_case_status so they can all be called through one package.

**pkg_reports** — Has five report procedures: pending cases, resolution time by case type, judge workload, cases by act, and long-pending cases. The long-pending report also inserts alerts for any case that does not already have one.

**pkg_ai_assistant** — Has two procedures. `search_cases` takes a keyword and searches across case number, type, act, section, court name and status using the vw_cases_search view. `ask` takes a plain English question and routes it to the right query. It supports questions like "how many criminal cases are pending?" or "which judge has the most cases?" The AI reads only from views — it never changes any data.

---

## BULK COLLECT with FORALL

Two procedures use this pattern for batch operations:

`pr_bulk_update_priority` — Takes a threshold (number of days) and a new priority value. It uses BULK COLLECT to load all matching case IDs into a collection in memory, then uses FORALL to update all of them in one single DML call instead of one UPDATE per row.

`pr_bulk_generate_alerts` — Works the same way for inserting alerts. It collects all case IDs that need a new alert, pre-populates the message and severity collections, pre-generates the alert IDs (because NEXTVAL cannot be called inside FORALL), then uses FORALL to insert all alerts in one call.

---

## The Five Questions Answered

The `pr_answer_questions` procedure runs all five and prints the results with the actual numbers from the database.

1. Which judge has the most pending cases and how long has the oldest one been waiting?
2. What percentage of resolved cases were done within 1 year, 1 to 2 years, and over 2 years?
3. Which case type takes the longest to resolve on average?
4. Which act (law) has the most pending cases?
5. Which state has the highest number of pending cases?

---

## Prediction — Two Methods Compared

The `pr_predict_backlog` procedure runs two different forecasting methods and compares them side by side.

**Method 1 — Linear extrapolation:** Takes the overall average monthly filing rate and resolution rate across the full dataset. This gives a long-term view of where the backlog is heading.

**Method 2 — 3-month moving average:** Takes only the most recent 3 months of data. This captures whether things have been getting better or worse lately, which the long-term average might miss.

After calculating both forecasts for 6 months and 12 months ahead, the procedure compares them and prints whether both methods agree or whether one is more optimistic than the other. If the moving average predicts fewer pending cases than the linear method, it means the system has been improving recently.

---

## Three Real Findings

After running the system on the loaded data, three things stood out.

**Finding 1 — Most cases are stuck for years.** Out of 15 cases that were successfully loaded, 8 have been pending for more than a year. The oldest one, CS003 (a family case in Chennai), has been pending for over 4,936 days which is more than 13 years. This is exactly the problem the system was built to track and alert on.

**Finding 2 — Missing judges are a bigger problem than overloaded ones.** 6 of the 8 long-pending cases show "Unassigned" as the judge. A case with no judge cannot be scheduled for a hearing and will never move forward. The system's alert system flags these cases automatically.

**Finding 3 — Commercial and Family cases take longer than Criminal cases.** Based on the resolved cases in the sample, Commercial cases under the Companies Act and Family cases under the Hindu Marriage Act had longer average resolution times than Criminal cases under the Indian Penal Code. This suggests those case types need more judicial attention or dedicated courts.

---

## Custom Exceptions

The `pkg_exceptions` package declares 8 named exceptions with PRAGMA EXCEPTION_INIT so they map to specific ORA-20xxx error codes. The `pr_safe_register_case` procedure wraps the registration logic and handles these exceptions with clear printed messages instead of raw Oracle error codes.

---

## Challenges I Ran Into

**The SYSDATE in CHECK constraint** was the first big problem. I had a constraint on TBL_CASES that checked `filing_date <= SYSDATE`. Oracle does not allow SYSDATE in CHECK constraints, so the table simply refused to be created. I removed the constraint and enforced the same rule inside `pr_register_case` instead.

**The subquery inside IF** in `fn_check_user_role` was another issue. I originally wrote `IF v_role NOT IN (SELECT ...)` which is not valid PL/SQL — subqueries are not allowed in IF conditions. I rewrote it using INSTR to check if the user's role appears in a comma-separated string of allowed roles.

**The mutating table error** in `trg_hearing_judge_limit` happened because a BEFORE INSERT row-level trigger cannot query the same table it is defined on. I converted it to a compound trigger which solves this — the BEFORE EACH ROW section stores the data and the AFTER STATEMENT section does the count query.

**COMMIT inside procedures** was a rule violation — no procedure or trigger is allowed to commit or roll back. I removed all four COMMITs that had been placed inside stored procedures.

**The prediction window** was also a problem. The original version used `ADD_MONTHS(SYSDATE, -24)` to look at the last 2 years, but all the sample data is from 2010-2019 so the window found zero rows and the prediction was meaningless. I changed it to use the full date range of the data instead.

---

## Lessons Learned

Building this project taught me that triggers are the most reliable way to enforce rules because they fire no matter how the data is changed — through a procedure, a direct SQL statement or any other path. A procedure protects the data only when someone uses it properly. A trigger protects it always.

BULK COLLECT with FORALL is genuinely useful. Without it, updating 1000 cases would mean 1000 round trips between PL/SQL and SQL. With BULK COLLECT you load everything into memory once and FORALL sends it all in one DML call.

Packages make the system much easier to manage. When all the report procedures are in pkg_reports and all the case operations are in pkg_case_management, it is obvious where to look when something needs to change.

The difference between Option A (website) and Option B (SQL Developer) became very clear during testing. Option B is simpler and faster to build, easier to debug because you see the output directly, and just as capable for demonstrating the full system.

---

## Git Commit History

The project was built in stages, one part at a time:

- **Part 1:** Database design — 13 tables, 12 sequences, 3 views, constraints
- **Part 2:** Data loading — staging table, cleaning procedure, rejection log, load report
- **Part 3:** Core procedures and functions — register case, assign judge, schedule hearing, record decision, update status
- **Part 4:** Packages — pkg_case_management, pkg_reports, pkg_ai_assistant
- **Part 5:** Triggers — audit, status reversal block, long pending alert, hearing limit
- **Part 6:** Reports, BULK COLLECT with FORALL, prediction procedure, 5 proposal questions answered
- **Part 7:** Custom exceptions package and full integration test (15 test cases)
- **Part 8:** README — module organisation, design decisions, challenges and lessons learned
- **Fix:** Remove SYSDATE from CHECK constraint, fix subquery-in-IF, fix mutating trigger with compound trigger, remove duplicate audit logging, remove COMMIT from procedures, fix prediction date window
- **Fix:** Replace subquery-as-argument with SELECT INTO variable in test blocks
- **Fix:** Remove all inline and block comments from all 7 SQL files
- **Fix:** Add vw_cases_search view, update AI assistant to use views only, add 3 real findings to README
- **Fix:** Add all 38 screenshots and update README with screenshot references
- **Fix:** Add second prediction method — compare linear extrapolation vs 3-month moving average

---

## Screenshots

All screenshots of the system running are in the `screenshot/` folder and in the PDF report `28478_melissa_ishimwe_finalproject.pdf`.

The screenshots cover every file running successfully:
- 01_setup_a through g — tables, sequences and views created
- 02_data_loading_a through d — staging insert, load report, rejection log, loaded cases
- 03_procedure_function_a through d — procedures and functions compiled and tested
- 04_packages_a through f — all three packages compiled and tested
- 05_triggers_a through e — all five triggers compiled and tested
- 06_report_a through e — bulk operations, 5 questions answered, prediction with two methods
- 07_exception_test_a through h — all 15 integration tests passing
