# Assignment 6 – PL/SQL Triggers

**Student Name:** Uwingeli Romeo  
**Student ID:** 28418  

## 1. Introduction

This assignment focuses on using PL/SQL triggers to protect data and enforce business rules in the student registration system.

It continues the previous assignment on PL/SQL packages by adding automatic validation, enrollment auditing, course protection and maintenance mode.

## 2. Project Files

| File | Description |
|---|---|
| setup_and_baseline.sql | Prepares the audit table, sequence and baseline verification. |
| trg_support_pkg.sql | Contains error codes, error handling and maintenance mode. |
| validation_triggers.sql | Contains triggers for data validation and business rules. |
| audit_cascade_triggers.sql | Contains enrollment auditing and student status cascade triggers. |
| trigger_management.sql | Contains trigger management and mutating table demonstration. |
| report_pkg.sql | Contains the reporting package. |
| report_pkg_audit.sql | Extends the reporting package with the audit report. |
| go_live_test.sql | Contains tests for the implemented triggers. |
| README.md | Contains project documentation. |

## 3. Database Requirements

- Oracle Database XE 21c
- Oracle SQL Developer
- Existing student registration tables
- Packages implemented in Assignment 5
- XEPDB1 database connection

## 4. Implemented Triggers

| Trigger | Purpose |
|---|---|
| trg_students_validate | Validates student information. |
| trg_enrollments_before_insert | Validates students and enrollment requirements. |
| trg_enrollments_score | Validates scores and manages grades. |
| trg_enrollments_capacity | Prevents enrollment beyond course capacity. |
| trg_courses_protect | Protects courses from invalid deletion and capacity reduction. |
| trg_enrollments_audit | Records enrollment changes. |
| trg_students_status_cascade | Drops active enrollments when a student is suspended. |
| trg_enrollments_maintenance | Prevents enrollment changes during maintenance mode. |

## 5. Error Codes

| Error Code | Description |
|---|---|
| ORA-20101 | Invalid student |
| ORA-20102 | Student is not active |
| ORA-20103 | Course is full |
| ORA-20104 | Invalid score |
| ORA-20105 | Invalid grade change |
| ORA-20106 | Course is in use |
| ORA-20107 | Course capacity is too low |
| ORA-20108 | Maintenance mode is active |
| ORA-20109 | GPA is too low |

## 6. Execution Order

Make sure the packages from Assignment 5 are available before running this assignment.

1. setup_and_baseline.sql
2. trg_support_pkg.sql
3. validation_triggers.sql
4. audit_cascade_triggers.sql
5. trigger_management.sql
6. Reporting package specification and updated body
7. go_live_test.sql

Run the SQL scripts using F5 in Oracle SQL Developer.

## 7. Testing

The system was tested using valid and invalid database operations.

The tests covered student validation, GPA requirements, course capacity, score validation, course protection, student suspension, maintenance mode and enrollment auditing.

A mutating table error was also demonstrated to understand the limitations of row-level triggers.

Savepoints and rollback were used during testing to restore the original data.

## 8. Audit Report

The reporting package was extended with the audit_report procedure.

The report displays:

- Enrollment ID
- Student ID
- Course ID
- Type of action
- Old and new status
- Old and new score
- Old and new grade
- User responsible for the change
- Total inserts, updates and deletes

## 9. Final Database Verification

| Table | Before Testing | After Testing |
|---|---:|---:|
| Students | 50 | 50 |
| Courses | 15 | 15 |
| Enrollments | 71 | 71 |
| Registrar log | 13 | 13 |
| Enrollment audit | 0 | 0 |

The original record counts were restored after testing.

## 10. Final Trigger Status

All eight implemented triggers were verified successfully.

- Total triggers: 8
- Enabled triggers: 8
- Valid triggers: 8
- Invalid triggers: 0
- Disabled triggers: 0

## 11. Conclusion

This assignment helped me understand how PL/SQL triggers can automatically control database operations.

The implemented triggers protect student registration data, prevent invalid operations and record enrollment changes. Testing and rollback were also used to verify the system without permanently changing the original test data.