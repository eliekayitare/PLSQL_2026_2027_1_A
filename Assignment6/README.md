# Assignment 6 - Triggers and Auditing

**Author:** Karengera Fred  
**Student ID:** 28372  
**Branch:** `28372_karengera_fred_assignment6`

## Environment
Oracle Database XE 21c, SQL Developer, LECTURER schema. Requires the Assignment 5 packages and existing registrar tables.

## Execution order
Run each script using F5, in order. Verify compilation before proceeding. Do not run trigger management before rolling back Go-Live tests.

- `01_setup_and_baseline.sql` — Audit table, sequence and baseline.
- `02_trg_support_pkg.sql` — Shared error codes and maintenance flag.
- `03_validation_triggers.sql` — Row-level validation.
- `04_audit_cascade_triggers.sql` — Audit, cascade and statement triggers.
- `05_report_pkg_audit.sql` — Report package and audit report.
- `06_go_live_test.sql` — G1–G18 tests and rollback.
- `07_trigger_management.sql` — Trigger management and baseline checks.

## Baseline and results
- 50 students, 75 enrollments, 13 grade mismatches, zero capacity violations and zero formatting violations.
- All eight triggers compiled and were enabled in the management output.
- G1–G16 and G18 passed; G17 failed due to an invalid REPORT_PKG body.
- G18 restored 75 enrollments, 50 students, zero audit rows, course 115 capacity 35 and student 1049 Active.
- Disabling the audit trigger allowed one update with zero audit rows; the update was rolled back and the trigger re-enabled.

## Review questions
1. A row-level trigger that queries its own mutating table can raise ORA-04091. The capacity check is therefore statement-level. A separate demonstration and cleanup are still to be evidenced.
2. ALTER TRIGGER is DDL and implicitly commits pending work. Roll back the test transaction before disabling or enabling triggers.
3. Registrar checks for active students, capacity and GPA overlap with trigger enforcement (R3, R4 and R11). Keep service-level checks where useful for early feedback; triggers protect direct SQL and remain the database enforcement layer.

## Outstanding verification
Repair REPORT_PKG and verify both specification and body are VALID. Rerun file 06 and capture G17 with expected audit counts I=1, U=73, D=0. Capture the mutating-table demonstration. The supplied evidence does not establish these as passed.
