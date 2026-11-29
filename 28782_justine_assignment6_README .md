# Assignment 6: Guarding the Registrar Data (Triggers)

**Author:** Justine Umutoniwase | **Student ID:** 28782  
**Course:** INSY 8311 — Database Development with PL/SQL (AUCA)  
**Git Branch:** `28782_justine_umutoniwase_assignment6`

---

## Overview

In Assignments 4 and 5, all the business rules of the Registrar Module were checked inside `registrar_pkg`. That worked fine when someone called the package procedures, but anyone opening SQL Developer and running plain `INSERT`, `UPDATE`, or `DELETE` statements directly on the tables could still slip bad data past those checks.

In this assignment, I moved those rules straight into the database layer so they fire automatically no matter how the tables are touched. To make that happen, I built:
* **`ENROLLMENT_AUDIT` & `ENROLLMENT_AUDIT_SEQ`** — a standalone audit table (with no foreign keys so history survives deletes) and its sequence.
* **`trg_support_pkg`** — a shared helper package holding all nine error constants (`-20101` to `-20109`), `raise_error`, and the session-level `maintenance_mode` toggle.
* **Eight database triggers** across `STUDENTS`, `ENROLLMENTS`, and `COURSES` enforcing rules **R1 through R11**.
* **`report_pkg.audit_report`** — a nested-cursor reporting procedure that groups audit changes by enrollment and prints insert, update, and delete totals.

---

## Prerequisites from Assignment 5

Before running the Assignment 6 scripts, the base schema and packages from Assignment 5 must already be compiled and populated in the schema:
* **Tables:** `STUDENTS` (50 rows), `COURSES` (15 rows), `ENROLLMENTS` (70 rows, 66 graded)
* **Sequences:** `student_seq`, `enrollment_seq`
* **Packages:** `reg_constants_pkg`, `reg_util_pkg` (including `round_score`, `letter_grade`, `student_name`, `seats_left`, `format_rwf`), `registrar_pkg`, and `report_pkg`

---

## Repository Files & Execution Order

Run the SQL scripts in SQL Developer in the order below:

| Order | File | Purpose |
| :--- | :--- | :--- |
| 1 | `phase 0.sql` | Creates `ENROLLMENT_AUDIT` and `ENROLLMENT_AUDIT_SEQ` if they do not exist, then runs the three plain-SQL baseline queries (grade mismatches, capacity overflow, name/e-mail formatting). |
| 2 | `trg_support_pkg_phase1.sql` | Compiles `trg_support_pkg` (`-20101` to `-20109`, `raise_error`, `set_maintenance_mode`, `is_maintenance_mode`) and runs unit checks on error codes, maintenance flags, and `reg_util_pkg` helpers. |
| 3 | `03_validation_triggers_phase3.sql` | Compiles the four row-level `BEFORE` triggers (`trg_students_validate`, `trg_enrollments_before_insert`, `trg_enrollments_score`, `trg_courses_protect`) and tests rules R1, R2, R3, R5, R6, R9, and R11. |
| 4 | `04_audit_cascade_triggers_phase2.sql` | Compiles the remaining four triggers (`trg_enrollments_audit`, `trg_students_status_cascade`, `trg_enrollments_capacity`, `trg_enrollments_maintenance`) and tests R4, R7, R8, and R10. |
| 5 | `05_report_pkg_audit_phase4.sql` | Updates `report_pkg` with `audit_report(p_since)` using an explicit outer cursor and parameterized inner cursor loop, then verifies output and rolls back test changes. |
| 6 | `06_go_live_test.sql` | Runs 17 plain-SQL end-to-end tests (`G1`–`G17`) without calling `registrar_pkg`, prints the session `audit_report`, executes `ROLLBACK`, and verifies clean database state (`G18`). |
| 7 | `07_trigger_management.sql` | Lists all 8 triggers, demonstrates disabling `trg_enrollments_audit` (0 audit rows logged), rolls back before DDL re-enable, verifies all triggers and packages are `VALID`/`ENABLED`, and re-runs the Phase 0 baseline queries. |

---

## Rules Enforced by Triggers (R1–R11)

| Rule | Business Requirement | Trigger | Table | Timing & Level | Error Code |
| :--- | :--- | :--- | :--- | :--- | :--- |
| **R1** | Trim and format names (`INITCAP`), lowercase e-mail, validate `@` and `.`, default status to `Active`, restrict allowed statuses | `trg_students_validate` | `STUDENTS` | `BEFORE INSERT OR UPDATE` (Row) | `-20101` |
| **R2** | Default `enrollment_date` to `SYSDATE` and `status` to `Active` when omitted | `trg_enrollments_before_insert` | `ENROLLMENTS` | `BEFORE INSERT` (Row) | None |
| **R3** | Only students with status `Active` may enroll in a course | `trg_enrollments_before_insert` | `ENROLLMENTS` | `BEFORE INSERT` (Row) | `-20102` |
| **R4** | Active enrollments in a course cannot exceed `max_students` | `trg_enrollments_capacity` | `ENROLLMENTS` | `AFTER INSERT OR UPDATE OF status` (Statement) | `-20103` |
| **R5** | Score must be `0..100`, rounded to nearest `0.5`, and letter grade derived automatically | `trg_enrollments_score` | `ENROLLMENTS` | `BEFORE INSERT OR UPDATE OF score, grade` (Row) | `-20104` |
| **R6** | Block manual edits to `grade` unless `score` is also being updated | `trg_enrollments_score` | `ENROLLMENTS` | `BEFORE INSERT OR UPDATE OF score, grade` (Row) | `-20105` |
| **R7** | Log every `INSERT`, `UPDATE`, and `DELETE` on `ENROLLMENTS` into `ENROLLMENT_AUDIT` | `trg_enrollments_audit` | `ENROLLMENTS` | `AFTER INSERT OR UPDATE OR DELETE` (Row) | None |
| **R8** | When a student leaves `Active` status, set all their `Active` enrollments to `Dropped` | `trg_students_status_cascade` | `STUDENTS` | `AFTER UPDATE OF status` (Row, `WHEN`) | None |
| **R9** | Block deleting a course that has enrollments (`-20106`) and block lowering `max_students` below Active count (`-20107`) | `trg_courses_protect` | `COURSES` | `BEFORE DELETE OR UPDATE OF max_students` (Row) | `-20106` / `-20107` |
| **R10** | Reject any `INSERT`, `UPDATE`, or `DELETE` on `ENROLLMENTS` while maintenance mode is on | `trg_enrollments_maintenance` | `ENROLLMENTS` | `BEFORE INSERT OR UPDATE OR DELETE` (Statement) | `-20108` |
| **R11** | Enrolling in a 500-level course requires a student GPA of at least `3.0` | `trg_enrollments_before_insert` | `ENROLLMENTS` | `BEFORE INSERT` (Row) | `-20109` |

---

## Assignment Reflection Questions

### 1. Why must capacity enforcement (R4) live in a statement-level trigger rather than a row-level trigger?
If you put a `SELECT COUNT(*)` query on `ENROLLMENTS` inside a `FOR EACH ROW` trigger on `ENROLLMENTS`, Oracle raises **`ORA-04091: table SYSTEM.ENROLLMENTS is mutating, trigger/function may not see it`** as soon as a multi-row statement (such as `INSERT INTO ENROLLMENTS ... SELECT ...`) executes. Because the table is mid-change, Oracle forbids row-level triggers from reading it to prevent inconsistent half-updated reads.

I verified this directly by temporarily placing a `SELECT COUNT(*)` check inside `trg_enrollments_before_insert` and running an `INSERT ... SELECT` statement, which immediately triggered `ORA-04091`. Moving the check into an `AFTER STATEMENT` trigger (`trg_enrollments_capacity`) solves this cleanly: by the time the statement-level trigger fires, all row changes have finished, `ENROLLMENTS` is no longer mutating, and if any course exceeds `max_students`, raising `-20103` rolls back the entire statement atomically.

### 2. Why does `trg_enrollments_audit` fire `AFTER EACH ROW` instead of `BEFORE EACH ROW`?
An audit log should record what actually happened in the database, not what a user *tried* to insert before validation and formatting ran. Firing `AFTER EACH ROW` gives two big advantages:
1. **Final transformed values are captured:** By the `AFTER` phase, `trg_enrollments_before_insert` has already filled in default dates/statuses and `trg_enrollments_score` has already rounded `87.3` to `87.5` and calculated grade `B`. The audit row captures those exact stored values.
2. **Rejected rows are never logged:** If a `BEFORE` trigger rejects a bad score (`-20104`), a direct grade edit (`-20105`), or an inactive student (`-20102`), execution stops before the `AFTER` trigger ever runs—so no phantom audit records are created for changes that never took place.

### 3. What happens with transactions and `DDL` when managing triggers (`DISABLE` / `ENABLE`)?
In Oracle, `ALTER TRIGGER ... DISABLE` and `ALTER TRIGGER ... ENABLE` are **DDL statements**, which means Oracle issues an **implicit `COMMIT`** immediately before and after executing them. In `07_trigger_management.sql`, after disabling `trg_enrollments_audit` and running a test update on enrollment `1`, I explicitly executed `ROLLBACK` *before* running `ALTER TRIGGER trg_enrollments_audit ENABLE`. Had I enabled the trigger first, the implicit `COMMIT` would have permanently saved my test update to the database.

---

## Design Decisions & Lessons Learned

* **Centralized Error Handling (`trg_support_pkg`):** Keeping every error code (`-20101` to `-20109`) and message template in `trg_support_pkg` meant zero hardcoded numbers across my triggers and test blocks. Even in `06_go_live_test.sql`, exception handlers compare `SQLCODE` directly against package constants like `trg_support_pkg.c_err_course_full`.
* **Keeping `g_maintenance_mode` Private:** Declaring `g_maintenance_mode` inside the package body rather than the spec prevents external scripts from toggling the flag directly; callers must go through `set_maintenance_mode` and `is_maintenance_mode`.
* **Deferring Foreign Key Errors Properly:** In `trg_enrollments_before_insert`, if a `student_id` or `course_id` does not exist, catching `NO_DATA_FOUND` and returning early lets Oracle's native foreign key constraint raise `ORA-02291` instead of masking it with a misleading custom message.
* **No Foreign Keys on `ENROLLMENT_AUDIT`:** Leaving foreign keys off `ENROLLMENT_AUDIT` ensures that deletion audit rows (`action = 'D'`) remain intact even after the parent enrollment row is removed from `ENROLLMENTS`.
* **Dataset Row-Count Awareness:** My database contains **70 enrollments** (66 with scores), **50 students**, and **15 courses** (compared to 75 enrollments / 71 graded in the assignment's reference numbers). Consequently, my Go-Live counts in `G1` (66 rows updated, fixing all 13 baseline grade mismatches), `G17` (`I = 1, U = 68, D = 0`), and `G18` (70 enrollments after rollback) reflect my actual dataset while passing every validation check.
* **No `COMMIT` or `ROLLBACK` Inside Triggers:** None of the eight triggers issue transaction control statements, allowing the caller (such as `06_go_live_test.sql`) to wrap multi-step workflows in a single transaction and roll everything back cleanly at the end.
