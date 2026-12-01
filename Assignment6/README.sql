# INSY 8311 – Assignment 6

## Guarding the Registrar Data: Triggers, Audit and Go-Live Testing

**Student names:** Iragena Liliane
**Student ID:** 28838
**Course:** INSY 8311 – Database Development with PL/SQL
**Branch:** `28838_iragena_liliane_assignment6`

## 1. Project Overview

This assignment implements database triggers to protect the AUCA Registrar Module data and maintain data integrity.

The triggers validate student and enrollment data, prevent invalid operations, maintain enrollment audit records, handle enrollment status changes, and enforce course capacity rules.

The assignment also includes Go-Live tests to verify that the triggers work correctly and trigger management tests to check their behavior when enabled or disabled.

## 2. Project Structure

The `Assignment6` folder contains the following scripts:

- `01_setup_and_baseline.sql` – prepares the required objects and checks the initial database state.
- `02_trigger_support.sql` – creates supporting package functionality used by triggers.
- `03_validation_triggers.sql` – creates validation triggers for registrar data.
- `04_audit_cascade_triggers.sql` – creates audit and enrollment cascade triggers.
- `05_report_pkg_audit.sql` – provides the enrollment audit report.
- `06_go_live_test.sql` – executes the Go-Live test cases.
- `07_trigger_management.sql` – tests trigger disabling and enabling.
- `README.md` – documents the implementation, design decisions, and test results.

## 3. How the Triggers Work Together

The triggers work together to protect the database at the point where data is inserted, updated, or deleted.

Before a row is inserted or updated, validation triggers check the data and reject invalid values. For example, they help prevent invalid student information, invalid scores, and enrollment operations that violate registrar rules.

Audit triggers record important changes in the enrollment data. This provides a history of operations and helps the registrar review changes.

When a student's status changes, the related enrollment trigger logic ensures that enrollments are handled according to the required rules.

The triggers are supported by the `trg_support_pkg` package, which contains shared constants and helper functionality. This avoids repeating the same error definitions in multiple trigger bodies.

## 4. INSERT into ENROLLMENTS – Trigger Firing Order

When an `INSERT` statement is executed on the `ENROLLMENTS` table, the relevant triggers execute according to their timing and level.

1. The `BEFORE STATEMENT` trigger executes once before the insert statement processes rows.
2. The `BEFORE EACH ROW` trigger executes for each row and validates the enrollment.
3. The database performs the insert if the validation succeeds.
4. The `AFTER EACH ROW` trigger executes after each row is inserted and records the required audit information.
5. The `AFTER STATEMENT` trigger executes once after the statement finishes.

If a validation trigger raises an application error, the invalid operation is rejected.

The exact firing order also depends on the trigger definitions and whether multiple triggers exist at the same timing point.

## 5. Design Decisions

### Validation at the database level

Validation is implemented using triggers so that data integrity rules are enforced even when users perform DML outside the application.

### Shared support package

The support package stores common error codes and helper logic. This makes the trigger code easier to maintain and keeps error messages consistent.

### Statement-level trigger for course capacity

Course capacity checks require the database to examine enrollment totals. Performing this check directly from a row-level trigger can cause a mutating-table error.

A statement-level trigger is used to perform the capacity check after the statement has processed its rows. This avoids querying the mutating table from a row-level trigger.

### Audit logging

Enrollment changes are recorded in the audit table so that inserts, updates, and deletes can be reviewed.

## 6. Mutating-Table Error and Capacity Check

A mutating-table error can occur when a row-level trigger queries or modifies the same table that is currently being changed by the triggering statement.

For example, checking the total number of enrollments in a course from an `ENROLLMENTS` row-level trigger can cause this problem.

The solution is to separate the row-level validation from the statement-level capacity check. The statement-level trigger checks the affected course capacity after the DML statement has completed its row processing.

This design avoids the mutating-table problem and allows the capacity rule to be enforced safely.

## 7. Trigger Management and Implicit Commit

The `ALTER TRIGGER` command is a DDL statement. Oracle performs an implicit commit around DDL operations.

Therefore, trigger disabling and enabling should not be performed in the middle of the Go-Live DML transaction.

The trigger management tests are performed separately from the Go-Live tests. After testing, the triggers are enabled again and their status is verified.

## 8. Redundant Checks in REGISTRAR_PKG

Some business rules are checked both by `REGISTRAR_PKG` and by database triggers.

Keeping checks in the package provides clear application-level error handling and allows the package to reject invalid operations before attempting DML.

Keeping the checks in triggers provides an additional layer of protection for direct SQL operations that bypass the package.

Although some checks are duplicated, the duplication is intentional because the package and triggers protect the data at different levels.

## 9. Go-Live Testing

The Go-Live tests cover:

- Baseline data verification
- Student validation
- Enrollment validation
- Course capacity enforcement
- Score and grade validation
- Course deletion protection
- Maintenance mode
- Enrollment audit reporting
- Rollback and baseline verification

The tests include both successful operations and operations that are expected to be rejected with application errors.

### G18 – Rollback and Baseline Verification

The final G18 test executed `ROLLBACK` and verified that the database returned to its original state.

The observed results were:

| Verification          | Result |
| --------------------- | -----: |
| Total students        |     50 |
| Total enrollments     |     78 |
| Course 115 capacity   |     35 |
| Audit rows            |      0 |
| Student 1049 status   | Active |
| Enrollment 59 status  | Active |
| Student 1051 exists   |      0 |
| Enrollment 262 exists |      0 |

These results confirmed that the Go-Live test changes were rolled back and the baseline data was restored.

## 10. Lessons Learned and Challenges

During this assignment, I learned how database triggers can enforce business rules and protect data integrity independently of the application.

One challenge was understanding the mutating-table error when checking enrollment capacity from a row-level trigger. I learned that statement-level triggers are useful when a rule requires examining the table after a DML statement.

I also learned that DDL statements such as `ALTER TRIGGER` cause implicit commits in Oracle. This is important when testing trigger management and transaction rollback.

Finally, I learned to verify the database state after tests instead of assuming that a successful PL/SQL execution means all expected results were achieved.

## 11. Conclusion

This assignment demonstrates how triggers, supporting packages, audit logging, and transaction testing can work together to protect the AUCA Registrar Module.

The final G18 verification confirmed that the database returned to its baseline state after the Go-Live tests.
