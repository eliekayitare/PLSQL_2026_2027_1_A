# Assignment 6: Guarding the Registrar Data

**Course:** INSY 8311 – Database Development with PL/SQL  
**Student:** Desiree Monconjay Jacobs  
**Student ID:** 25902  
**Group:** A  
**Schema:** DESIREE  
**Database:** Oracle Database – XEPDB1

## 1. Introduction

The purpose of this assignment was to protect the Registrar database using Oracle triggers. I created triggers to validate student and enrollment information, prevent invalid changes, enforce course capacity, and keep a record of enrollment activities.

I also updated the existing `REPORT_PKG` package to include an enrollment audit report.

## 2. Files Included

| File | Purpose |
|---|---|
| `01_setup_and_baseline.sql` | Creates the audit table and sequence and checks the original data. |
| `02_trg_support_pkg.sql` | Defines error codes and maintenance mode support. |
| `03_validation_triggers.sql` | Handles student, enrollment, score, and course validation. |
| `04_audit_cascade_triggers.sql` | Handles enrollment auditing, status changes, capacity, and maintenance mode. |
| `05_report_pkg_audit.sql` | Adds the audit report while preserving existing report functions. |
| `06_go_live_test.sql` | Tests the requirements and checks that rollback restores the data. |
| `07_trigger_management.sql` | Tests trigger disabling and enabling and checks database objects. |

## 3. Baseline Checks

Before making changes, I checked the existing data in my database.

The initial enrollment count was **75**. I also found **13 existing grade mismatches**. These were part of the original data, so I did not manually change them during the baseline check.

There were no existing course capacity violations or student name and email formatting violations.

I created the `ENROLLMENT_AUDIT` table and `ENROLLMENT_AUDIT_SEQ` sequence to store enrollment changes.

## 4. Trigger Implementation

I created eight main triggers to enforce the assignment requirements.

| Trigger | Main responsibility |
|---|---|
| `TRG_STUDENTS_VALIDATE` | Cleans student names and email addresses and validates status. |
| `TRG_ENROLLMENTS_BEFORE_INSERT` | Sets enrollment defaults and checks student status and 500-level GPA requirements. |
| `TRG_ENROLLMENTS_SCORE` | Validates scores and automatically calculates grades. |
| `TRG_COURSES_PROTECT` | Prevents deleting courses with enrollments or reducing capacity too far. |
| `TRG_ENROLLMENTS_AUDIT` | Records enrollment inserts, updates, and deletes. |
| `TRG_STUDENTS_STATUS_CASCADE` | Changes active enrollments to Dropped when a student becomes inactive or otherwise stops being Active. |
| `TRG_ENROLLMENTS_CAPACITY` | Checks course capacity after enrollment statements. |
| `TRG_ENROLLMENTS_MAINTENANCE` | Blocks enrollment changes when maintenance mode is enabled. |

I used `TRG_SUPPORT_PKG` to keep the error codes and maintenance mode logic in one place. The triggers use the required application error codes when a rule is violated.

## 5. Audit Report

I extended the existing `REPORT_PKG` instead of replacing its previous functionality.

The new `audit_report` procedure uses an explicit cursor to find affected enrollment IDs and a parameterized cursor to display their audit records.

The report displays the student, course, action, old and new values, database user, and time of each change. It also counts inserts, updates, and deletes.

During testing, I inserted, updated, and deleted a test enrollment. The report correctly showed **1 insert, 1 update, and 1 delete**. I then rolled back the test and confirmed that the test enrollment and its audit records were removed.

## 6. Mutating Table Test

I tested what happens when a row-level trigger tries to query the same `ENROLLMENTS` table that is being changed.

The test produced the expected `ORA-04091` mutating-table error. This helped me understand why checking the total course capacity inside a row-level trigger is not suitable.

I solved this by using the statement-level `TRG_ENROLLMENTS_CAPACITY` trigger. It checks capacity after the enrollment statement has finished processing.

## 7. Go-Live Testing

I ran the go-live tests to check that the triggers enforced the required rules.

The tests confirmed that:

- Student names, emails, and statuses were validated.
- Inactive students could not enroll.
- Students below the required GPA could not enroll in 500-level courses.
- Course capacity was enforced.
- Invalid scores and independent grade changes were rejected.
- Protected courses could not be deleted or have their capacity reduced below active enrollments.
- Maintenance mode blocked enrollment changes.
- Enrollment changes were recorded in the audit table.

The audit report showed **1 insert, 73 updates, and 0 deletes**, for a total of **74 audit records** during the go-live tests.

After reviewing the report, I rolled back the test transaction. The final checks confirmed that the database returned to its original state: **75 enrollments, 50 students, course 115 capacity of 35, and 0 audit records**.

## 8. Trigger Management

I also tested disabling and enabling the enrollment audit trigger.

When the trigger was disabled, an enrollment update created **0 audit records**. After enabling it, another update created **1 audit record**. Both test changes were rolled back.

The final checks showed:

- All **8 required triggers** were enabled.
- All **6 package objects** were valid.
- Enrollment count remained 75.
- Student count remained 50.
- Course 115 still had a maximum capacity of 35.
- The original 13 grade mismatches remained unchanged.
- There were no capacity or student formatting violations.
- The audit table contained 0 records.

## 9. Questions

### Q1. Why did the row-level capacity check cause a mutating-table error?

The row-level trigger tried to read the `ENROLLMENTS` table while Oracle was still changing it. Oracle does not allow this because the table is in a mutating state. I moved the capacity check to a statement-level trigger so it could check the completed statement instead.

### Q2. Why should trigger management be separate from the go-live transaction?

Commands such as `ALTER TRIGGER` cause Oracle to commit the current transaction implicitly. This means they can affect work that has not yet been committed or rolled back. I therefore kept trigger management separate from the go-live transaction.

### Q3. How are the Assignment 5 package checks different from the Assignment 6 triggers?

In Assignment 5, `REGISTRAR_PKG` used its private `can_enroll` function to check student status, available seats, and the GPA requirement for 500-level courses before enrolling a student.

In Assignment 6, I moved these important protections to database triggers. For example, `TRG_ENROLLMENTS_BEFORE_INSERT` checks student status and GPA, while `TRG_ENROLLMENTS_CAPACITY` checks course capacity.

The main difference is that the Assignment 5 checks depended on using the Registrar package. The Assignment 6 triggers protect the database even when changes are made directly to the tables.

## 10. Conclusion

This assignment helped me understand how triggers can protect database data automatically. I learned how to validate information, prevent invalid operations, handle mutating-table errors, and keep an audit trail of changes.

All eight required triggers were enabled, all six package objects were valid, and the final rollback checks confirmed that the original database records were preserved.