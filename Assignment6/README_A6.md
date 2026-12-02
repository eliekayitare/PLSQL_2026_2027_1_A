# Assignment 6 - Guarding the Registrar Data (Triggers)

**Student:** KEZA NTIRIVAMUNDA Belyse | **ID:** 28953
**Course:** INSY 8311 - Database Development with PL/SQL
**Branch:** 28953_belyse_keza_ntirivamunda_assignment6

> HOW TO USE THIS FILE: the facts below come from my real runs. Every part marked
> **[WRITE]** must be finished in your own words, based on what you saw. Delete the
> hints and this note before submitting.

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
**[WRITE: in your own words, describe how the triggers and trg_support_pkg, reg_util_pkg and
reg_constants_pkg cooperate. Example to explain: when a student is suspended, the cascade trigger
updates ENROLLMENTS, and that update fires the audit and capacity triggers.]**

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
**[WRITE: explain what the error means and why the statement-level trigger solves it.]**
Hints: what state is the table in while a multi-row statement is running; when does an AFTER
statement trigger run; which query does trg_enrollments_capacity use.

**Q2 (Phase 5). ALTER TRIGGER is DDL.**
**[WRITE: what DDL does to uncommitted changes in the session, and why trigger management is kept
out of the Go-Live script.]**

**Q3 (Phase 5). Which checks in Assignment 5's registrar_pkg became redundant (R3, R4, R11)?**
**[WRITE: would you remove them or keep them, and why.]**
Hints: what do the package checks do that the triggers do not (messages, REGISTRAR_LOG); what
happens to the rules if someone bypasses the package; cost of keeping the same rule in two places.

## 5. Go-Live results that differ from the handout

| Test | Handout | My result | Reason |
|---|---|---|---|
| G1 | 71 rows updated | 67 | **[WRITE]** |
| G17 | U = 73 | U = 69 | **[WRITE]** |
| G18 | 75 enrollments | 70 | **[WRITE]** |

## 6. Design decisions

**[WRITE your own. Real decisions in my code: every error goes through trg_support_pkg.raise_error;
no error number is typed in a trigger; the maintenance flag is a private package variable;
the capacity rule is a statement-level trigger; the WHEN clause uses a literal 'Active' because
it cannot use package constants; trg_enrollments_score uses FOLLOWS; ENROLLMENT_AUDIT has no
foreign keys so a delete row can outlive its enrollment.]**

## 7. Lessons learned

**[WRITE]**

## 8. Challenges faced

Real problems I met (describe how you solved each in your own words):
- The mutating-table error (ORA-04091) when a row-level trigger reads its own table.
- The WHEN clause cannot use package constants.
- Foreign keys are checked after a BEFORE row trigger, so the enrollment lookups had to tolerate unknown ids.
- My dataset differs from the handout (70 enrollments, 67 scored), so some expected numbers changed.
