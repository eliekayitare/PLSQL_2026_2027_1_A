# Assignment 4 – Registrar Module (PL/SQL)

This assignment implements a small registrar system in Oracle PL/SQL. The solution focuses on student enrollment rules, score recording, GPA recalculation, and reporting, while keeping a full audit trail of important actions.

## What was done

### 1) Setup and baseline checks
File: `01_setup_and_baseline.sql`

This script creates the audit table `registrar_log` and its sequence. It also includes baseline SQL queries to inspect:
- course capacity and fill rate,
- students whose stored GPA is inconsistent with the calculated GPA,
- students waiting for grades.

These checks help verify the data quality before and after module operations.

### 2) Core functions
File: `02_functions.sql`

The following reusable functions were implemented:
- `fn_letter_grade(p_score)`
  - Converts score values to letter grades (`A`, `B`, `C`, `D`, `F`).
- `fn_student_name(p_student_id)`
  - Returns the student’s full name or `Unknown student` if the ID does not exist.
- `fn_seats_left(p_course_id)`
  - Calculates remaining seat capacity for a course based on active enrollments.
- `fn_student_average(p_student_id)`
  - Returns the student’s average graded score rounded to 2 decimals.
- `fn_can_enroll(p_student_id, p_course_id)`
  - Central validation function that checks all registration rules and returns the first failing rule.

The script also includes SQL test queries to validate each function against real data and edge cases such as unknown IDs and missing courses.

### 3) Procedures for enrollment, scoring and GPA updates
File: `03_procedures.sql`

The main stored procedures created are:
- `pr_log_action(...)`
  - Inserts one audit record into `registrar_log` with the action, student, course, user, and timestamp.
- `pr_round_score(p_score IN OUT NUMBER)`
  - Rounds a score to the nearest 0.5 using a mathematical approach: multiply by 2, round, divide by 2.
- `pr_enroll_student(...)`
  - Checks if a student can enroll, inserts the enrollment when valid, and logs success or rejection.
- `pr_record_score(...)`
  - Validates a score, rounds it, assigns a grade, updates the enrollment, and logs the result.
- `pr_recalculate_gpa(...)`
  - Recalculates a student’s GPA from graded scores and updates the data only when the value actually changes.

These procedures ensure the logic is centralized and consistent across the system.

### 4) Batch processing and reporting
File: `04_batch_and_reports.sql`

This file adds two larger utilities:
- `pr_recalculate_all_gpas(p_min_graded, p_changed, p_unchanged)`
  - Recalculates GPA for active students with at least a minimum number of graded courses.
- `pr_course_report(p_department DEFAULT NULL)`
  - Produces a course report by department or for all departments.

The report includes:
- course code and name,
- instructor,
- number of enrolled students,
- seats left,
- average score,
- grade distribution (`A` to `F`),
- total summary for all listed departments.

### 5) Full registration-day simulation
File: `05_registration_day_test.sql`

This is a complete end-to-end test of the registrar module. It simulates a registration day by:
- setting up special conditions,
- testing multiple enrollment attempts,
- recording invalid and valid scores,
- recalculating GPA for selected students,
- generating a course report,
- verifying log entries,
- and finally rolling back the transaction to restore the original database state.

This demonstrates that the module is working as intended without permanently altering the lab data.

## Observations and notes

1. Rule validation is centralized
   - `fn_can_enroll` acts as the single source of truth for registration rules.
   - All procedures rely on it before inserting new enrollments.

2. Audit logging is mandatory
   - Every important operation writes to `registrar_log`.
   - This makes it easier to trace what was approved, rejected, updated, or recalculated.

3. Scores are rounded carefully
   - `pr_round_score` rounds to the nearest 0.5 value, which matches business requirements for academic scoring.

4. GPA logic is consistent with course rules
   - GPA is based on the student’s graded average, then divided by 25 and capped at 4.00.
   - The procedure updates only when the new GPA differs from the old GPA.

5. Invalid actions are rejected with clear messages
   - A student who is inactive, not found, or has a GPA below the required threshold is blocked.
   - A course with no seats left is rejected.
   - Duplicate enrollment is prevented.
   - Scores outside the valid range are rejected.

6. Data safety and testing best practice
   - The final script uses `ROLLBACK` after verification.
   - This confirms the module logic works without leaving the database in a modified state.

7. The solution matches the assignment rules (R1–R9)
   - Student activity and existence checks,
   - course capacity checks,
   - GPA requirements for 500-level courses,
   - allowed score and grade rules,
   - GPA recalculation,
   - audit logging and safe transactions.

## Overall conclusion

Assignment 4 successfully implements a complete registrar module in PL/SQL. The code is structured around reusable functions and procedures, follows the business rules precisely, and includes a strong testing strategy with rollback-safe validation.

The final result shows that the system can handle enrollment decisions, scoring, GPA updates, and reporting in a controlled and auditable way.
