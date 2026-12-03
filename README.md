# Assignment 6: Guarding the Registrar Data (Triggers)

**Course:** INSY 8311 | **Author:** Umubyeyi Alida | **ID:** 26459
**Database:** Oracle XEPDB1, user `lecturer`
**Needs:** the Assignment 5 packages (`reg_constants_pkg`, `reg_util_pkg`, `registrar_pkg`, `report_pkg`) installed first.

The Registrar rules are moved into the database, so they hold even when someone changes STUDENTS, ENROLLMENTS or COURSES directly in SQL Developer.

## Files

| Script | Phase | Content |
| --- | --- | --- |
| `01_setup_and_baseline.sql` | 0 | ENROLLMENT_AUDIT + sequence (created only if missing), three baseline queries |
| `02_trg_support_pkg.sql` | 1 | `trg_support_pkg`: error codes, `raise_error`, maintenance mode, validators |
| `03_validation_triggers.sql` | 2 | four BEFORE row triggers |
| `04_audit_cascade_triggers.sql` | 3 | audit, cascade, capacity and maintenance triggers |
| `05_report_pkg_audit.sql` | 4 | `report_pkg` re-created with `audit_report` |
| `06_go_live_test.sql` | 5.1 | G1-G18 with plain SQL, one transaction, ends with ROLLBACK |
| `07_trigger_management.sql` | 5.2 | list, disable/enable, VALID/ENABLED check, baseline again |

## The triggers and the rules they enforce

| Trigger | Table | Timing / level | Events | Rules |
| --- | --- | --- | --- | --- |
| `trg_students_validate` | STUDENTS | BEFORE / row | INSERT OR UPDATE | R1 |
| `trg_enrollments_before_insert` | ENROLLMENTS | BEFORE / row | INSERT | R2, R3, R11 |
| `trg_enrollments_score` | ENROLLMENTS | BEFORE / row | INSERT OR UPDATE OF score, grade | R5, R6 |
| `trg_courses_protect` | COURSES | BEFORE / row | DELETE OR UPDATE OF max_students | R9 |
| `trg_enrollments_audit` | ENROLLMENTS | AFTER / row | INSERT OR UPDATE OR DELETE | R7 |
| `trg_students_status_cascade` | STUDENTS | AFTER / row, WHEN | UPDATE OF status | R8 |
| `trg_enrollments_capacity` | ENROLLMENTS | AFTER / statement | INSERT OR UPDATE OF status | R4 |
| `trg_enrollments_maintenance` | ENROLLMENTS | BEFORE / statement | INSERT OR UPDATE OR DELETE | R10 |

## How the triggers work together

All triggers share `trg_support_pkg`: every error goes through `raise_error` with a code constant, so all messages have the same format, and the maintenance flag is reached only through `set_maintenance_mode` / `is_maintenance_mode`. The BEFORE triggers clean and validate the data, the AFTER triggers record and propagate it:

- **Cleaning and checking** (BEFORE row): names, e-mail and status of students; defaults, student status and GPA rule for a new enrollment; score range, rounding and grade; protection of courses.
- **Recording and propagating** (AFTER row): every enrollment change goes to ENROLLMENT_AUDIT; a student who stops being Active drops his or her Active enrollments.
- **Looking at other rows of the same table** (statement level): the capacity of every course (R4) and the maintenance lock (R10).

### Order of firing for an INSERT on ENROLLMENTS

1. `trg_enrollments_maintenance` (BEFORE statement): rejects the whole statement in maintenance mode.
2. For each row: `trg_enrollments_before_insert` (BEFORE row: defaults, student Active, GPA for 500-level courses), then `trg_enrollments_score` (BEFORE row, declared `FOLLOWS trg_enrollments_before_insert`: range, rounding, grade).
3. The row is inserted and its constraints (primary key, foreign keys) are checked.
4. `trg_enrollments_audit` (AFTER row): writes the `I` row to ENROLLMENT_AUDIT.
5. `trg_enrollments_capacity` (AFTER statement): looks for any course with more Active enrollments than seats; if found, the whole statement is undone.

For `UPDATE students SET status = ...` away from Active: `trg_students_validate` (BEFORE row) then `trg_students_status_cascade` (AFTER row), whose UPDATE on ENROLLMENTS in turn fires the maintenance trigger, the audit trigger (one `U` row per dropped enrollment) and the capacity trigger.

## Design decisions

- **Unknown student or course** in `trg_enrollments_before_insert`: the trigger returns without error and lets the foreign key reject the row, so the check is not repeated.
- **`trg_courses_protect` counts ENROLLMENTS directly** and does not call `reg_util_pkg.seats_left`, because `seats_left` reads COURSES, the table the row trigger is defined on (that would raise ORA-04091).
- **`FOLLOWS`** fixes the order of the two BEFORE row INSERT triggers, so eligibility is checked before the score is processed.
- **WHEN clause of the cascade trigger** uses the literal `'Active'`: a WHEN clause is plain SQL and cannot read a package constant. The trigger body uses the constants.
- **Capacity is a statement-level trigger** (see question 1) and checks all courses with one GROUP BY / HAVING query. It is simple, but it scans every course on every INSERT or status UPDATE; on a large table a compound trigger limited to the affected courses would scale better.
- **Maintenance mode is a package variable**, so it lives in one session only. It demonstrates the trigger, but it does not lock other sessions; a real lock would need a table row or a context value.
- **Standard messages in one private function** (`error_text`) and no error number typed in any trigger.

## Baseline (Phase 0)

Rows returned by the three baseline queries before any trigger existed:

| Query | Rows returned |
| --- | --- |
| (a) Grade mismatches | _fill in from your run of `01_setup_and_baseline.sql`_ |
| (b) Capacity check | _fill in (an empty result is valid)_ |
| (c) Formatting check | _fill in_ |

`07_trigger_management.sql` runs the same three queries again. Because the Go-Live test ends with ROLLBACK, the data is not repaired by the test, so the counts are expected to be the same as before; the triggers prevent *new* bad data and correct a row when it is updated.

## README questions

### Question 1 (Phase 3): capacity check inside `trg_enrollments_before_insert`

Experiment: add a query on ENROLLMENTS to the row trigger and run `INSERT INTO enrollments (...) SELECT enrollment_seq.NEXTVAL, 1010, 103 FROM dual;`. The result is

`ORA-04091: table LECTURER.ENROLLMENTS is mutating, trigger/function may not see it`

*(insert your screenshot here; the steps are at the end of `04_audit_cascade_triggers.sql`)*

**Meaning.** A row-level trigger fires while the statement is still changing the table. At that moment the table is half changed, so a query inside the trigger would return a result that depends on how many rows were already processed. Oracle forbids it and raises ORA-04091. A single-row `INSERT ... VALUES` is allowed to read its own table, which is why the experiment needs `INSERT ... SELECT`.

**Why the statement-level trigger solves it.** `trg_enrollments_capacity` is AFTER / statement: it runs once, after the whole statement has finished, when ENROLLMENTS is no longer mutating. One query then sees the final state of all rows and can count Active enrollments per course. If a course is over capacity the trigger raises the error and Oracle undoes the entire statement, so no row of a bad statement remains (test G10).

### Question 2 (Phase 5): `ALTER TRIGGER` is DDL

DDL statements commit implicitly: Oracle commits the open transaction before the statement and again after it. Any uncommitted change in the session would be made permanent, and a following ROLLBACK could not undo it. The Go-Live test depends on one transaction that is rolled back at the end, so an ALTER TRIGGER in the middle would commit the test data. Trigger management is therefore a separate script (`07`), run only after the test has finished and rolled back.

### Question 3 (Phase 5): which checks in `registrar_pkg` are now redundant?

`can_enroll` repeats rules that the triggers now enforce: R3 (student must be Active), R4 (course not full) and R11 (GPA for 500-level courses), plus the duplicate check that the primary or unique key also catches. They are redundant for *protecting the data*: with the triggers on, a bad enrollment can no longer be stored by any route.

I would keep them. `can_enroll` lets `enroll_student` reject politely: it returns a message such as `Rejected: COURSE FULL`, writes an `ENROLL_REJECTED` row to REGISTRAR_LOG and updates the session counters. Without it, the trigger error would arrive as an unhandled exception, the rejection would not be logged and the Assignment 5 tests P2-P5 would fail. The checks give the friendly interface; the triggers are the safety net for everyone who bypasses it. The cost is that the rules exist in two places and must be changed together.

## Test results

The Go-Live table G1-G18 with the actual results is in the PDF report. Notes on the script:

- Plain SQL only; the IDs needed later (the enrollment of G5) are found with SQL.
- Every expected error compares `SQLCODE` with the `trg_support_pkg` constant, never with a typed number.
- G1 and G17 compute the expected row counts from the data (`COUNT(*)` of graded rows) instead of typing 71 and 73.

## Lessons learned

- Procedures only protect the data when they are used; triggers protect it whatever the route.
- BEFORE row triggers are the place to clean and validate (:NEW can be changed); AFTER triggers are the place to record and propagate.
- The mutating-table error comes from the row-level/statement-level difference, and it is solved by moving the check to the right level, not by working around it.
- A trigger can fire other triggers (the cascade fires the audit and capacity triggers), so the order and the side effects must be thought through.
- Central error codes and messages (`raise_error`) keep the triggers short and the tests simple.

## Challenges

- Finding the right level for each rule: row, statement, BEFORE or AFTER.
- Avoiding the mutating-table error in `trg_courses_protect` by not using `seats_left`.
- Limits of the WHEN clause (no package constants).
- Making the Go-Live test repeatable and independent of typed IDs and row counts, and checking afterwards that the data is back in its original state.
- Keeping the Assignment 5 packages working together with the new triggers.
