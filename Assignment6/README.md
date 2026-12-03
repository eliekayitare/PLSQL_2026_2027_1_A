# Assignment 6 — Registrar Module: Database Triggers

**Author:** Rugema Bill Gates | **ID:** 28293  
**Database:** Oracle XEPDB1, LECTURER schema

## Purpose
Protect registrar data even when staff bypass the Assignment 5 procedures and execute SQL directly. The triggers validate data, record changes, enforce capacity and support maintenance mode.

## Setup and execution
Use the existing lab schema and valid Assignment 5 packages (`reg_constants_pkg`, `reg_util_pkg`, `registrar_pkg`, `report_pkg`). Run the seven scripts in numerical order using SQL Developer Run Script (F5), with autocommit off. Run trigger management separately after the test rollback. Use the dedicated class-repository branch `28293_rugema_bill_gates_assignment6`; do not push to main.

## Project files
- `01_setup_and_baseline.sql`
- `02_trg_support_pkg.sql`
- `03_validation_triggers.sql`
- `04_audit_cascade_triggers.sql`
- `05_report_pkg_audit.sql`
- `06_go_live_test.sql`
- `07_trigger_management.sql`

## Baseline results
- Grade mismatches: 13 rows.
- Courses over capacity: 0 rows.
- Student formatting problems: 0 rows.
- After G1: zero grade mismatches within the test transaction. After rollback, the 13 original mismatches return. The final trigger management output confirms both capacity and formatting queries returned no rows.

## Trigger design and rules
| Trigger | Timing and level | Purpose |
|---|---|---|
| trg_students_validate | BEFORE row | R1: normalize student details and reject invalid values |
| trg_enrollments_before_insert | BEFORE row | R2, R3, R11: defaults, student status and GPA |
| trg_enrollments_score | BEFORE row | R5, R6: validate and round scores, derive grade |
| trg_courses_protect | BEFORE row | R9: protect courses from deletion or insufficient capacity |
| trg_enrollments_audit | AFTER row | R7: store old/new values and action, user and time |
| trg_students_status_cascade | AFTER row | R8: drop active enrollments when student leaves Active status |
| trg_enrollments_capacity | AFTER statement | R4: check capacity after the table is stable |
| trg_enrollments_maintenance | BEFORE statement | R10: block enrollment DML in maintenance mode |

## Dependencies and firing order
`trg_support_pkg` exposes error constants, raise_error, set_maintenance_mode and is_maintenance_mode. Its message helper and maintenance flag are private. Validation triggers reuse Assignment 5 constants and utility functions. `report_pkg.audit_report` reads ENROLLMENT_AUDIT with nested cursors and uses existing utility functions. On an enrollment INSERT, maintenance runs first, then the two BEFORE row triggers, then the AFTER row audit, then the AFTER statement capacity check. The relative order of the two BEFORE row triggers is not guaranteed because no FOLLOWS clause is supplied. A failed capacity check rolls back the entire statement including its audit rows. The student cascade issues an enrollment UPDATE and therefore fires the applicable enrollment triggers. The maintenance flag is session-local, not a global lock across database sessions.

## README question 1 — Mutating table
A row-level trigger that queries ENROLLMENTS while that table is being changed can raise ORA-04091. An INSERT ... SELECT can demonstrate this because the table is still being modified during each row trigger. An AFTER statement trigger can query the completed statement's rows safely. Both UPDATE and INSERT ... SELECT experiments produced ORA-04091. The temporary trigger was dropped and all eight original triggers were confirmed VALID and ENABLED. The earlier ORA-00979 was a separate GROUP BY error. It was fixed by placing the grouped query in an inline view and applying WHERE ROWNUM = 1 outside it. The corrected capacity trigger passed the go-live tests.

## README question 2 — DDL and transactions
ALTER TRIGGER is DDL. Oracle implicitly commits pending work before DDL and commits successful DDL afterwards. Running it inside the Go-Live transaction could permanently save test changes. Keep trigger management separate, roll back the demonstration UPDATE before re-enabling audit, and confirm the trigger is enabled afterwards.

## README question 3 — Redundant package checks
The active-student, capacity and restricted-course GPA checks in registrar_pkg overlap with R3, R4 and R11. Keep them as early checks to provide friendly rejection messages and preserve the existing package interface and logging. Triggers remain the database-level protection for direct SQL. Duplicate enrollment checking is not replaced by these three rules. For production, concurrent capacity changes also require a locking or serialization strategy.

## Lessons and challenges
The original capacity trigger raised ORA-00979. After correcting the grouped query, the enrollment and cascade tests passed. G7 initially received an incomplete PL/SQL block; running the complete block resolved the error. G12 was verified using the actual enrollment ID created in G5 (101), including the stored score and grade. Checking SQL%ROWCOUNT and querying stored values helps avoid false PASS messages.

## Final go-live results
| Test | Actual result | Status |
|---|---|---|
| G1 | 71 rows updated; zero grade mismatches | PASS |
| G2 | Jane Doe, jane.doe@email.com, Active | PASS |
| G3 | ORA-20101: invalid email | PASS |
| G4 | ORA-20101: invalid status | PASS |
| G5 | Enrollment 101, student 1010, course 103; date and Active defaults | PASS |
| G6 | ORA-20109: GPA 2.7 below required 3 for CS501 | PASS |
| G7 | Student 1049 Suspended; enrollment 59 Dropped | PASS |
| G8 | ORA-20102: suspended student rejected | PASS |
| G9 | ENG101 capacity reduced to 3; 3 active enrollments | PASS |
| G10 | ORA-20103: course full; 3 active enrollments remain | PASS |
| G11 | ORA-20107: capacity 2 rejected; capacity remains 3 | PASS |
| G12 | Enrollment 101 score rounded from 87.3 to 87.5; grade B | PASS |
| G13 | ORA-20104: score 105 rejected; enrollment 5 remains 80/B | PASS |
| G14 | ORA-20105: manual grade change rejected; 80/B preserved | PASS |
| G15 | ORA-20106: CS101 deletion rejected; 10 enrollments preserved | PASS |
| G16 | ORA-20108: maintenance mode blocked deletion | PASS |
| G17 | 1 insert, 73 updates, 0 deletes; zero grade mismatches | PASS |
| G18 | Rollback restored 50 students, 75 enrollments, ENG101 capacity 35 and zero audit rows | PASS |

**Final result: 18/18 go-live tests passed.**

## Audit report verification
The empty report returned 0 inserts, 0 updates and 0 deletes. A second test updated enrollments 1 and 5 and returned 0 inserts, 2 updates and 0 deletes. The report displayed student names, course codes, old/new scores and grades, database user and timestamps. The test changes were rolled back.

## Trigger management verification
- All eight project triggers: VALID and ENABLED.
- All nine listed package and package body objects: VALID.
- Audit trigger disabled, one enrollment updated, zero audit rows recorded.
- Demonstration update rolled back before the audit trigger was enabled again.
- Baseline: 13 original grade mismatches, zero capacity violations and zero formatting violations.
- Maintenance mode disabled; temporary mutating-table trigger removed.

## Final database state
50 students, 75 enrollments, ENG101 capacity 35, student 1049 Active, enrollment 59 Active, and zero audit records. The original grade mismatches are restored by rollback; the correction was verified within the test transaction.

## Submission notes
The corrected files are `04_audit_cascade_triggers.sql`, `06_go_live_test.sql` and `07_trigger_management.sql`. Keep the other four SQL files unchanged. The final PDF report contains the test evidence. Results above are based on the Oracle outputs and screenshots supplied during testing; the consolidated downloadable scripts have not been independently rerun end to end.
