# Assignment 6 – Guarding the Registrar Data (Triggers)

**Course:** INSY 8311 – Database Development with PL/SQL  
**Student:** Umutoni Hussina  
**Student ID:** 28222  
**Assignment 6:**
**Institution:** Adventist University of Central Africa (AUCA)  
**Database:** Oracle Database 21c XE  
**Tool:** Oracle SQL Developer

## Overview

This assignment implements database triggers and supporting PL/SQL packages to protect registrar data. The implementation covers student validation, enrollment validation, score and grade enforcement, course-capacity protection, enrollment auditing, student-status cascading, maintenance mode, and audit reporting.

## Files

| File | Description |
|---|---|
| `01_setup_and_baseline.sql` | Creates audit support objects and records baseline data-quality counts. |
| `02_trg_support_pkg.sql` | Defines shared application error codes, error handling, and maintenance-mode controls. |
| `03_validation_triggers.sql` | Implements student, enrollment, score/grade, and course-protection validation. |
| `04_audit_cascade_triggers.sql` | Implements enrollment audit logging, status cascading, capacity enforcement, and maintenance-mode enforcement. |
| `05_report_pkg_audit.sql` | Adds the audit-report procedure to `REPORT_PKG`. |
| `06_go_live_test.sql` | Contains go-live tests for the implemented rules and rollback verification. |
| `07_trigger_management.sql` | Lists triggers, tests disabling/re-enabling the audit trigger, and checks object validity. |

## Baseline Results

The Phase 0 baseline checks recorded:

- Grade mismatches: **13**
- Course-capacity issues: **4**
- Student-formatting issues: **4**

The G1 test output reported 71 rows updated and zero remaining grade mismatches.

## Implemented Controls

- Student names and email are normalized and validated.
- Student status values are checked.
- Enrollment inserts check student status and course-related eligibility.
- Scores are validated, rounded using `REG_UTIL_PKG`, and grades are derived using `REG_UTIL_PKG`.
- Course deletion is prevented when enrollments exist.
- Course capacity cannot be reduced below the active enrollment count.
- Enrollment inserts, updates, and deletes are recorded in `ENROLLMENT_AUDIT`.
- A student's active enrollments are dropped when the student's status changes from Active to a non-active status.
- Course capacity is checked at statement level to avoid a mutating-table error.
- Maintenance mode can block enrollment changes.
- `REPORT_PKG.AUDIT_REPORT` reports audit activity.

## Verification

The recorded trigger-management output showed eight triggers enabled:

- `TRG_COURSES_PROTECT`
- `TRG_ENROLLMENTS_AUDIT`
- `TRG_ENROLLMENTS_BEFORE_INSERT`
- `TRG_ENROLLMENTS_CAPACITY`
- `TRG_ENROLLMENTS_MAINTENANCE`
- `TRG_ENROLLMENTS_SCORE`
- `TRG_STUDENTS_STATUS_CASCADE`
- `TRG_STUDENTS_VALIDATE`

Both `TRG_SUPPORT_PKG` (specification and body) and `REPORT_PKG` (specification and body) were reported as `VALID`.

The audit trigger was successfully disabled and re-enabled during the trigger-management test. The corrected test used an existing enrollment ID (132).

## Questions

### 1. Why can a row-level trigger cause a mutating-table error?

A row-level trigger cannot safely query or modify the same table that is currently being changed by the triggering statement. A statement-level trigger or compound-trigger design can be used for checks that need to inspect the affected table after row processing.

### 2. Why should DDL such as `ALTER TRIGGER` be handled carefully in a test transaction?

Oracle DDL causes implicit commits. Disabling or enabling a trigger is therefore not undone by a later `ROLLBACK`. Trigger-management tests should be planned separately from data changes that must remain rollback-safe.

### 3. Why might some Assignment 5 checks be redundant?

Some checks may overlap with existing utility routines or constraints. Identify the specific rule numbers from the assignment brief and explain whether each trigger adds protection, duplicates an existing check, or enforces the rule at a different stage.
