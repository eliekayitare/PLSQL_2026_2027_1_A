# Registrar Module 2.0 – Assignment 5

**Course:** INSY 8311 – Database Development with PL/SQL  
**Student:** Umutoni Hussina  
**Student ID:** 28222  
**Database:** Oracle 21c XE – XEPDB1  
**Connection:** HUSSINA

## Project description

This assignment reorganizes the Registrar Module into four PL/SQL packages. The packages centralize business-rule constants, provide reusable utility functions, manage enrollment and score operations, and generate tuition and academic reports.

## Folder contents

| File | Purpose |
|---|---|
| `01_setup_and_baseline.sql` | Creates the audit log objects when missing and captures the SQL baseline. |
| `02_reg_constants_pkg.sql` | Stores shared business-rule constants. |
| `03_reg_util_pkg.sql` | Provides read-only utility functions and overloaded functions. |
| `04_registrar_pkg.sql` | Handles enrollment, score recording, GPA recalculation and session counters. |
| `05_report_pkg.sql` | Provides tuition functions, student transcripts and course reports. |
| `06_integration_test.sql` | Runs the integration tests and verifies rollback. |
| `07_package_management.sql` | Checks package status, source lines, dependencies and recompilation. |

## Package relationships

- `reg_constants_pkg` is the shared source of fixed business-rule values.
- `reg_util_pkg` uses the constants package and provides helper functions.
- `registrar_pkg` uses both the constants and utility packages.
- `report_pkg` uses the constants and utility packages for tuition and reporting.

## Execution order

Connect to the `HUSSINA` schema in `XEPDB1`. Run the numbered SQL scripts in order, using Run Script (F5) in SQL Developer. Enable DBMS Output when running procedures that print messages.

## Business rules covered

The packages implement the ten rules in the assignment: active-student enrollment, duplicate prevention, course capacity, GPA requirement for 500-level courses, score validation and rounding, letter grades, GPA recalculation, action logging, caller-controlled transactions, and tuition per active enrolled credit.

## Testing evidence and personal observations

Add your actual test outputs and screenshots here.

- Phase 0 baseline results: [record what your queries returned]
- Package compilation results: [record specification/body status]
- P1–P15 actual results: [complete the actual-result column from your test run]
- Rollback verification: [record enrollment count and test-log count]
- Package-management results: [record dependencies and recompilation status]
