# Assignment 6 – Guarding the Registrar Data (Triggers)

- **Student:** Rutaro Ngabonziza Didace
- **ID:** 26591
- **Course:** INSY 8311 – Database Development with PL/SQL
- **Branch:** `26591_rutaro_ngabonziza_didace_assignment6`
- **Database:** Oracle Database 21c XE, pluggable database XEPDB1, schema DIDACE
- **Requires:** the Assignment 5 packages (`reg_constants_pkg`, `reg_util_pkg`, `registrar_pkg`, `report_pkg`)

---

## 1. Project layout

| Script | Phase | Contents |
|---|---|---|
| `01_setup_and_baseline.sql` | 0 | Creates `ENROLLMENT_AUDIT` and `ENROLLMENT_AUDIT_SEQ` if they are missing, then runs the baseline queries: grade mismatches, capacity check and formatting check |
| `02_trg_support_pkg.sql` | 1 | `trg_support_pkg`: error codes, `raise_error`, maintenance mode, validation helpers, plus a test block |
| `03_validation_triggers.sql` | 2 | The four BEFORE row-level triggers, plus quick checks |
| `04_audit_cascade_triggers.sql` | 3 | The audit, status cascade, capacity and maintenance triggers, the mutating-table demo, and quick checks |
| `05_report_pkg_audit.sql` | 4 | `report_pkg` re-created with `audit_report` added |
| `06_go_live_test.sql` | 5.1 | Go-Live test G1–G18 with plain SQL, in one transaction that ends with ROLLBACK |
| `07_trigger_management.sql` | 5.2 | Lists the triggers, disables and re-enables the audit trigger, checks status, and runs the baseline queries again |
| `26591_rutaro_ngabonziza_didace_assignment6.pdf` | – | Report |

## 2. The triggers

| Trigger | Table | Timing / level | Events | Rules |
|---|---|---|---|---|
| `trg_students_validate` | STUDENTS | BEFORE / row | INSERT OR UPDATE | R1 |
| `trg_students_status_cascade` | STUDENTS | AFTER / row, WHEN | UPDATE OF status | R8 |
| `trg_enrollments_maintenance` | ENROLLMENTS | BEFORE / statement | INSERT OR UPDATE OR DELETE | R10 |
| `trg_enrollments_before_insert` | ENROLLMENTS | BEFORE / row | INSERT | R2, R3, R11 |
| `trg_enrollments_score` | ENROLLMENTS | BEFORE / row (FOLLOWS before_insert) | INSERT OR UPDATE OF score, grade | R5, R6 |
| `trg_enrollments_audit` | ENROLLMENTS | AFTER / row | INSERT OR UPDATE OR DELETE | R7 |
| `trg_enrollments_capacity` | ENROLLMENTS | AFTER / statement | INSERT OR UPDATE OF status | R4 |
| `trg_courses_protect` | COURSES | BEFORE / row | DELETE OR UPDATE OF max_students | R9 |

### Shared logic: `trg_support_pkg`

| Public | Private |
|---|---|
| Error codes `c_err_invalid_student` (-20101) … `c_err_gpa_too_low` (-20109) | `message_for`: the standard text for each code |
| Status constants `c_status_inactive`, `c_status_suspended`, `c_status_graduated`, `c_enroll_dropped` | `g_maintenance`: the maintenance flag, initialised to FALSE |
| `raise_error(p_code, p_detail)`, which gives every trigger error the same format | |
| `set_maintenance_mode(p_on)`, `is_maintenance_mode` | |
| `is_valid_email`, `is_valid_student_status` | |

- The triggers also reuse `reg_util_pkg.round_score` and `reg_util_pkg.letter_grade` from Assignment 5.
- They take the values 'Active', the score range, the 500-level digit and the minimum GPA from `reg_constants_pkg`.

### How they work together

- The **STUDENTS** triggers clean and validate every row, R1.
- When a student stops being Active, the cascade updates that student's enrollments to 'Dropped', R8. That update fires the ENROLLMENTS triggers in turn: audit, capacity and maintenance.
- **ENROLLMENTS** has the most triggers:
  - The BEFORE statement trigger can block the whole statement, R10.
  - The BEFORE row triggers fill defaults and validate each row: R2, R3, R11, R5 and R6.
  - The AFTER row trigger audits the final values, R7.
  - The AFTER statement trigger checks capacity once the statement has finished, R4. It may query ENROLLMENTS at that point without causing the mutating-table error.
- **COURSES** is protected against deleting a course that is in use, and against lowering `max_students` below the number of Active enrollments, R9.
- No row-level trigger queries or changes its own table.

## 3. How to run

```bash
git checkout 26591_rutaro_ngabonziza_didace_assignment6
cd Assignment6
```

Connect as the schema owner (SQL Developer F5, or SQL*Plus) with autocommit OFF. The Assignment 5 packages must already be installed. Then run:

```sql
@01_setup_and_baseline.sql
@02_trg_support_pkg.sql
@03_validation_triggers.sql
@04_audit_cascade_triggers.sql
@05_report_pkg_audit.sql
@06_go_live_test.sql
@07_trigger_management.sql
```

- **Script 01** keeps an existing audit table, so the audit history is never thrown away.
- **Scripts 03 to 06** roll back their test changes.
  - Script 04 creates a temporary row-level trigger, `trg_capacity_rowlevel_demo`, to show the ORA-04091 error, then drops it.
  - Script 06 uses only plain INSERT, UPDATE and DELETE statements, and ends with ROLLBACK, so it can be run again and again.
- **Script 07** contains `ALTER TRIGGER`, which is DDL. Run it after the Go-Live test, never in the middle of it.

---

## 4. Baseline row counts (script 01)

- **Grade mismatches:** 13 rows. All of them have scores just under a grade boundary, like 88 stored as A or 78.5 stored as B.
- **Capacity check:** 0 rows. No course is over capacity, so an empty result is correct.
- **Formatting check:** 0 rows. All names and e-mails were already clean.

## 5. Trigger firing order for an INSERT on ENROLLMENTS

1. `trg_enrollments_maintenance`: BEFORE statement, once.
2. `trg_enrollments_before_insert`: BEFORE row. Sets defaults, checks the student is Active, checks the GPA.
3. `trg_enrollments_score`: BEFORE row. Rounds the score and sets the grade. It runs second because of `FOLLOWS`.
4. The row is written and constraints (foreign keys, unique keys) are checked.
5. `trg_enrollments_audit`: AFTER row. Writes the audit row.
6. `trg_enrollments_capacity`: AFTER statement, once, after all rows.

Without `FOLLOWS`, Oracle does not guarantee the order of two triggers with the same timing and level.

## 6. README questions

### Question 1 – ORA-04091

When I ran INSERT ... SELECT with the row-level capacity trigger, I got ORA-04091, which means "table is mutating". The row trigger fires for each row while the INSERT is still changing ENROLLMENTS. If the trigger counts rows in that same table, the answer is unreliable, because some rows are already in and some are not yet, so Oracle refuses. A single-row INSERT ... VALUES does not raise it, which is why I tested with INSERT ... SELECT.

A statement-level AFTER trigger runs once, after the statement has finished changing the table, so it can safely count the rows. If it finds a problem it raises an error, and Oracle undoes the whole statement. Test G10 showed this: the insert was undone.

### Question 2 – ALTER TRIGGER is DDL

ALTER TRIGGER is a DDL statement, and Oracle commits the current transaction before and after any DDL. If I ran ALTER TRIGGER ... DISABLE in the middle of the Go-Live test, everything done up to that point would be saved permanently. The final ROLLBACK could not undo it, so G18 would fail and the test could not be repeated. That is why trigger management is in script 07, which runs separately after the test.

### Question 3 – Checks now done twice (package and triggers)

In `registrar_pkg.can_enroll`, three checks are now also done by triggers: STUDENT NOT ACTIVE (R3), COURSE FULL (R4) and GPA TOO LOW (R11).

I would keep them in the package:

- The package checks run first and return a friendly message through the OUT parameter. They also log the rejection.
- The triggers are a safety net for anyone who inserts directly and bypasses the package.
- If I removed the package checks, `enroll_student` would have to catch the trigger errors instead.

The downside is that each rule now lives in two places, so changing a rule means changing both.

## 7. Design decisions, lessons and challenges

**Design decisions**

- I moved the capacity check to statement level, because a row-level trigger counting its own table raises ORA-04091.
- The audit trigger is AFTER, so it records the final rounded score and derived grade, not the raw input.
- The WHEN clause cannot use package constants, so 'Active' is written as a literal there.

**Lessons**

- ROLLBACK does not reset package state, so the maintenance flag must always be switched off again.
- Triggers only act on rows that are touched. The 13 grade mismatches came back after the ROLLBACK, because nobody updated those rows.

**Challenge**

- The SYSDATE column default delivered the date with a time part before the trigger ran, so I had to account for that in the trigger.
