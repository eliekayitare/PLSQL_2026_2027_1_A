# Assignment 6 - Guarding the Registrar Data (Triggers)

**Student:** KEZA NTIRIVAMUNDA Belyse | **ID:** 28953
**Course:** INSY 8311 - Database Development with PL/SQL
**Branch:** 28953_belyse_keza_ntirivamunda_assignment6

## 1. Folder contents

| File | Phase | What it does |
|---|---|---|
| 01_setup_and_baseline.sql | 0 | ENROLLMENT_AUDIT table, sequence, three baseline queries |
| 02_trg_support_pkg.sql | 1 | Error-code constants, raise_error, maintenance mode |
| 03_validation_triggers.sql | 2 | Four BEFORE row-level triggers |
| 04_audit_cascade_triggers.sql | 3 | Audit, cascade, capacity, maintenance triggers |
| 05_report_pkg_audit.sql | 4 | report_pkg re-created with audit_report |
| 06_go_live_test.sql | 5 | Go-Live test G1-G18, one transaction, then ROLLBACK |
| 07_trigger_management.sql | 5 | DBA script: list, disable/enable, validity, baseline again |

## 2. Baseline (Phase 0)

| Query | Rows returned |
|---|---|
| Q1 Grade mismatches | **13** |
| Q2 Capacity check | **[WRITE: your count; an empty result is a valid answer]** |
| Q3 Formatting check | **[WRITE: your count]** |

My database has 70 enrollments (67 with a score) and 50 students, not the 75 and 71 mentioned
in the handout. **[WRITE: one or two sentences on how this affects G1, G17 and G18.]**

After the Go-Live test (07_trigger_management.sql) the three queries returned the same rows as
at the start. **[WRITE: explain why, given that the test ends with ROLLBACK.]**

## 3. The eight triggers

| Trigger | Table | Timing / level | Rules |
|---|---|---|---|
| trg_students_validate | STUDENTS | BEFORE / row | R1 |
| trg_enrollments_before_insert | ENROLLMENTS | BEFORE / row | R2, R3, R11 |
| trg_enrollments_score | ENROLLMENTS | BEFORE / row | R5, R6 |
| trg_courses_protect | COURSES | BEFORE / row | R9 |
| trg_enrollments_audit | ENROLLMENTS | AFTER / row | R7 |
| trg_students_status_cascade | STUDENTS | AFTER / row, WHEN | R8 |
| trg_enrollments_capacity | ENROLLMENTS | AFTER / statement | R4 |
| trg_enrollments_maintenance | ENROLLMENTS | BEFORE / statement | R10 |

### How they work together
The triggers form layers: a gate for maintenance mode, row-level triggers that clean and validate, row-level triggers that audit and cascade, and a statement-level trigger that checks capacity after the statement finishes. They share the error codes and rule values from trg_support_pkg, reg_util_pkg and reg_constants_pkg, and one change can fire several of them, as when suspending a student fires the cascade, which then fires the audit and capacity triggers.

### Order in which they fire for an INSERT on ENROLLMENTS
1. BEFORE statement: trg_enrollments_maintenance
2. BEFORE row: trg_enrollments_before_insert, then trg_enrollments_score
   (the second is created with FOLLOWS, so this order is guaranteed)
3. The row is inserted (foreign keys are checked)
4. AFTER row: trg_enrollments_audit
5. AFTER statement: trg_enrollments_capacity

**[WRITE: confirm this against your code and say why the order matters, for example why the
defaults are filled in before the score is rounded.]**

## 4. Questions

**Q1 (Phase 3). Capacity check in a row-level trigger, tested with INSERT ... SELECT.**
My experiment printed: `ORA-04091: table LECTURER.ENROLLMENTS is mutating, trigger/function may not see it`.
while a statement is still inserting rows, the table is in a half-changed state. Oracle doesn't let a row-level trigger on that table query it, because the count would depend on how many rows had been inserted so far.
the reason Why the statement-level trigger solves it is that trg_enrollments_capacity runs once, after the whole statement has finished, when the table is no longer mutating. It can then count every course's Active enrollments with GROUP BY and HAVING, and if one is over its limit, the error undoes the whole statement.

**Q2 (Phase 5). ALTER TRIGGER is DDL.**
Every DDL statement ends the current transaction with an implicit COMMIT. if the test ran an ALTER TRIGGER in the middle, all its uncommitted changes would be committed. Then the final ROLLBACK couldn't undo them, and the G18 proof (70 enrollments before and after) would fail. it's kept out because 07_trigger_management.sql is a separate DBA script run after the test, where a commit doesn't matter.ALTER TRIGGER commits automatically, which would break my rollback proof, so I run it in a separate script.

**Q3 (Phase 5). Which checks in Assignment 5's registrar_pkg became redundant (R3, R4, R11)?**
I would keep them. The triggers protect the data, and the package gives clear messages and logging. Removing them would also be defensible if you argue for a single source of truth, so say which you picked and why.

## 5. Go-Live results that differ from the handout

| Test | Handout | My result | Reason |
|---|---|---|---|
| G1 | 71 rows updated | 67 | **[WRITE]** |
| G17 | U = 73 | U = 69 | **[WRITE]** |
| G18 | 75 enrollments | 70 | **[WRITE]** |

## 6. Lessons learned

-Put the rules in the database, not only in the code. Before the triggers, anyone running a plain UPDATE could bypass the package. my Go-Live test used plain SQL only, and the triggers still rejected the bad data, while G1 corrected 13 wrong grades. Note that triggers protect from now on and don't repair old data by themselves.

-Choose the right kind of trigger. Row-level triggers clean, validate and audit one row at a time. A rule that must count other rows, like capacity, has to be statement-level, because my ORA-04091 experiment showed that a row-level trigger can't read its own table while the statement is still running.

-One change can set off a chain of triggers. Suspending student 1049 fired the cascade, which then fired the audit and capacity triggers. Also, foreign keys are checked after BEFORE row triggers, so a lookup inside a trigger must handle an unknown ID. Always think about what a trigger triggers.

-Keep errors and constants in one place, and test safely. One raise_error and one set of constants meant consistent messages and a single place to change a rule. Running the Go-Live test in one transaction and proving the ROLLBACK (70 = 70) showed the test left no trace. i also learned to check your starting data first, since it explained every difference from the handout.

## 7. Challenges faced

Real problems I met :
- The mutating-table error (ORA-04091) when a row-level trigger reads its own table.
- The WHEN clause cannot use package constants.
- Foreign keys are checked after a BEFORE row trigger, so the enrollment lookups had to tolerate unknown ids.
- My dataset differs from the handout (70 enrollments, 67 scored), so some expected numbers changed.
