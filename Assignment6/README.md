# ASSIGNMENT 6: GUARDING THE REGISTRAR DATA

**Course:** INSY 8311 – Database Development with PL/SQL  
**Student Name:** INEMA MARIE MERVEILLE  
**Student ID:** 29137  
**Project:** Guarding the Registrar Data – Triggers

## 1. Project Overview

This project improves the AUCA Registrar database by using Oracle PL/SQL triggers to protect data and enforce business rules automatically.

Triggers execute automatically when specified database events occur, such as inserting, updating, or deleting records.

The project focuses on protecting student information, controlling course enrollment, validating scores and grades, recording database changes, and preventing invalid operations.

## 2. Project Objectives

The objectives of this assignment are to:

- Validate student names, emails, and status.
- Ensure that only active students can enroll in courses.
- Prevent courses from exceeding their enrollment capacity.
- Validate and round student scores.
- Automatically calculate grades.
- Prevent users from changing grades independently of scores.
- Record enrollment changes in an audit table.
- Automatically drop active enrollments when a student becomes inactive.
- Protect courses that already have enrollments.
- Introduce a maintenance mode to control enrollment operations.
- Enforce the GPA requirement for 500-level courses.
- Generate reports showing enrollment audit history.

## 3. Project Files

The Assignment6 folder contains the following files:

| File | Description |
|---|---|
| `01_setup_and_baseline.sql` | Creates the enrollment audit table and sequence and runs baseline queries. |
| `02_trg_support_pkg.sql` | Creates the support package for trigger error handling and maintenance mode. |
| `03_validation_triggers.sql` | Creates triggers for validating students, enrollments, scores, grades, and courses. |
| `04_audit_cascade_triggers.sql` | Creates audit, student-status cascade, capacity, and maintenance triggers. |
| `05_report_pkg_audit.sql` | Extends REPORT_PKG with enrollment audit reporting. |
| `06_go_live_test.sql` | Tests the trigger rules and verifies the system behavior. |
| `07_trigger_management.sql` | Manages triggers and checks their status and validity. |
| `README.md` | Explains the project, execution order, and testing. |

## 4. Main Components

### ENROLLMENT_AUDIT Table

Stores information about changes made to enrollment records.

It records:
- Enrollment ID.
- Student ID.
- Course ID.
- Action performed (Insert, Update, or Delete).
- Old and new enrollment status.
- Old and new scores.
- Old and new grades.
- User who made the change.
- Date and time of the change.

### TRG_SUPPORT_PKG

Provides common functionality for the triggers.

Its responsibilities include:
- Defining standard error codes.
- Displaying meaningful error messages.
- Raising application errors.
- Enabling and disabling maintenance mode.
- Checking whether maintenance mode is active.

### Validation Triggers

These triggers enforce the registrar's business rules.

They validate:
- Student names, emails, and status.
- Student eligibility for enrollment.
- Course enrollment capacity.
- Student GPA requirements for 500-level courses.
- Score ranges and score rounding.
- Automatic grade calculation.
- Course deletion and capacity restrictions.

### Audit and Cascade Triggers

These triggers:
- Record enrollment inserts, updates, and deletes.
- Automatically drop active enrollments when a student becomes inactive.
- Check course capacity after enrollment statements.
- Block enrollment changes during maintenance mode.

### REPORT_PKG Audit Extension

Extends the existing Assignment 5 reporting package with the `audit_report` procedure.

The procedure displays enrollment changes, old and new values, the user responsible, timestamps, and action counts.

## 5. Technologies Used

- Oracle Database 21c Express Edition.
- Oracle SQL Developer.
- SQL and PL/SQL.
- Database triggers.
- PL/SQL packages.
- Sequences and audit tables.

## 6. Execution Order

Run the files in the following order using the `LECTURER` database connection:

1. `01_setup_and_baseline.sql`
2. `02_trg_support_pkg.sql`
3. `03_validation_triggers.sql`
4. `04_audit_cascade_triggers.sql`
5. `05_report_pkg_audit.sql`
6. `06_go_live_test.sql`
7. `07_trigger_management.sql`

Use **F5 (Run Script)** in SQL Developer to execute each complete script.

**Important:** Assignment 6 builds on the database objects and packages created in earlier assignments, especially Assignment 5. Make sure the required tables and packages already exist before running these scripts.

## 7. Testing and Validation

The go-live test script checks the behavior of the triggers using different test cases.

The tests cover:
- Student information validation.
- Enrollment date and status defaults.
- Active student restrictions.
- Course capacity restrictions.
- GPA requirements for 500-level courses.
- Score validation and rounding.
- Automatic grade calculation.
- Grade-change restrictions.
- Course deletion protection.
- Maintenance mode.
- Enrollment audit records.
- Student-status cascade operations.
- Transaction rollback and data restoration.

**Actual test results:**  
(To be completed after executing `06_go_live_test.sql`.)

**Baseline query results:**  
(To be completed using the output from `01_setup_and_baseline.sql`.)

## 8. Trigger Management

The trigger management script checks the triggers created in the project.

It includes:
- Listing triggers in the database.
- Checking trigger status.
- Disabling and enabling the audit trigger for a controlled test.
- Verifying package and trigger validity.
- Re-running baseline queries.

## 9. Important Implementation Considerations

- Trigger error messages are handled through `TRG_SUPPORT_PKG`.
- The existing `REG_UTIL_PKG` is reused for score rounding and grade calculation.
- Triggers do not contain COMMIT or ROLLBACK statements.
- Statement-level triggers are used where necessary to avoid mutating-table errors.
- Audit records are used to track enrollment changes.
- Maintenance mode prevents enrollment operations during controlled maintenance.

## 10. Conclusion

This assignment demonstrates how Oracle PL/SQL triggers can protect database information and automatically enforce business rules.

The system improves data accuracy, maintains enrollment capacity, validates student records, calculates grades, records changes, and protects the registrar database from invalid operations.