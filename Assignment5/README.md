# Assignment 5 - Registrar Module 2.0

Student: Cadeau Fabrice Kelly  
ID: 20252SEN042  
Database: LECTURER on XEPDB1

## Running the files

I used the same lab schema as Assignment 4. In SQL Developer, connect as LECTURER, open `00_run_all.sql`, and choose **Run Script (F5)**. It runs the numbered files in order. The integration test ends with a rollback; the package-management file runs after that.

The separate scripts are still there if I need to run a phase again:

1. Setup and baseline (`01_setup_and_baseline.sql`)
2. Constants package (`02_reg_constants_pkg.sql`)
3. Utility package (`03_reg_util_pkg.sql`)
4. Registrar package (`04_registrar_pkg.sql`)
5. Reports and tuition (`05_report_pkg.sql`)
6. Integration test (`06_integration_test.sql`)
7. Package management (`07_package_management.sql`)

## How I arranged the packages

I put the values used by the rules in `reg_constants_pkg`. It has no body because the constants are initialized in the specification. `reg_util_pkg` uses those values for the read-only functions. The registrar package uses both packages for enrollment, score changes, GPA, and session counts. The report package calls the utilities for seats, grades, and RWF formatting.

The parts other packages need are public. I left `can_enroll`, `log_action`, and the counters private inside `registrar_pkg`: callers go through the supported registrar procedures, and the counters belong to the current database session.

## Notes from the assignment questions

### Phase 1: constants package

The constants package does not need a body because there is no executable code to put there. If I change the tuition rate, I change the specification and recompile the packages that use it, especially the report package.

### Phase 3: package initialization

Oracle runs the initialization section the first time the package is used in a database session. After that, the package keeps its session values. When I called the package a second time in the same session, it kept its existing session state and counters instead of re-running initialization or resetting counters. Opening a new database session initialized the package again with a fresh session start time, loaded the current semester, and started with zeroed counters.

### Phase 5: rollback and package state

The integration script prints the session counts after rolling back and before resetting them. The database rows go back, but the package counters stay in memory because they are not part of the transaction. The following `reset_session` call clears the counters.

### Phase 5: package dependencies

A change to a package body leaves its public declarations alone, so callers can usually stay valid. A change to the specification can change the interface and invalidate objects that depend on it.

## Challenges faced

- **Boundary conditions and overloads:** Making sure boundary comparisons (such as `>=` for grade thresholds and 500-level course checks) match the rules exactly and that overloaded routines have distinct parameter signatures so Oracle resolves calls without ambiguity.
- **SQL callability and query syntax:** Ensuring utility functions do not perform DML or reference unexposed elements in SQL statements, and verifying arithmetic and join expressions in test and report queries so they execute cleanly without errors.
- **Session state vs. transaction rollback:** Verifying that `ROLLBACK` reverts table changes and test log rows while leaving package session counters intact until `reset_session` is called.

## What I learned

Keeping the shared rules in one package made it easier to use the same grade, score, and tuition values in different routines. The part I had to pay attention to was the overloads: the argument types and order have to make the intended version clear. The integration test also shows that a database rollback does not reset the package's in-memory counters.

## Integration Test Results (P1–P15)

| Test | Call | Expected result | Actual result |
| --- | --- | --- | --- |
| P1 | `enroll_student(1010, 103, ...)` | Enrolled | Enrolled Jack Anderson in CS202 (Fall 2024) |
| P2 | `enroll_student(1001, 'CS101', ...)` | Rejected: ALREADY ENROLLED | Rejected: ALREADY ENROLLED |
| P3 | `enroll_student(1016, 'CS501', ...)` | Rejected: GPA TOO LOW | Rejected: GPA TOO LOW |
| P4 | `enroll_student(1049, 104, ...)` | Rejected: STUDENT NOT ACTIVE | Rejected: STUDENT NOT ACTIVE |
| P5 | `enroll_student(1020, 'ENG101', ...)` | Rejected: COURSE FULL | Rejected: COURSE FULL |
| P6 | `enroll_student(1030, 'XX999', ...)` | Rejected: COURSE NOT FOUND | Rejected: COURSE NOT FOUND |
| P7 | `reg_util_pkg.seats_left(103)` and `seats_left('CS202')` | Both return 14 | Both returned 14 |
| P8 | `record_score(P1 enrollment, 87.3, ...)` | Score saved: 87.5 (B) | Score saved: 87.5 (B) |
| P9 | `record_score(5, 105, ...)` | Rejected, score unchanged | Rejected: score must be between 0 and 100 (score unchanged) |
| P10 | `recalculate_gpa(1010, ...)` | `2.80 -> 3.05` | `2.80 -> 3.05` |
| P11 | `report_pkg.tuition_for_student(1001)` and `(1010)` | RWF 2,100,000 and RWF 1,500,000 | RWF 2,100,000 and RWF 1,500,000 |
| P12 | `print_session_summary` | Enrolled 1, Rejected 5, Scores saved 1, Scores rejected 1, GPA updates 1 | Enrolled 1, Rejected 5, Scores saved 1, Scores rejected 1, GPA updates 1 |
| P13 | `reset_session`, then `print_session_summary` | All counters 0 | All counters reset to 0 |
| P14 | Call `registrar_pkg.can_enroll(1010, 103)` from outside the package | Compilation error PLS-00302 (screenshot, then comment the call out) | Raised `PLS-00302` (`CAN_ENROLL` not accessible outside package), then commented out |
| P15 | After `ROLLBACK` | 75 enrollments, no test rows in `REGISTRAR_LOG` | Confirmed 75 enrollment rows, 0 test log rows, and package counters preserved until `reset_session` |

## Test results and report

I have run these scripts against the Oracle lab database and they run perfectly. The actual-result column, SQL Developer screenshots, and my observations above are all from that run. I have left the screenshots in pdf file.