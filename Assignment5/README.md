# ASSIGNMENT 5: AUCA REGISTRAR MODULE 2.0

**Course:** INSY 8311 – Database Development with PL/SQL  
**Student Name:** INEMA MARIE MERVEILLE  
**Student ID:** 29137  
**Project:** AUCA Registrar Module 2.0 – Packages

## 1. Project Overview

This project develops a Registrar Module using Oracle PL/SQL packages.

The main purpose is to organize and manage student registration activities, course enrollment, student scores, GPA calculations, tuition calculations, and academic reports.

The project uses PL/SQL packages to organize related procedures, functions, constants, and operations into reusable modules. This makes the system easier to maintain, understand, and manage.

## 2. Project Objectives

The objectives of this assignment are to:

- Create and manage PL/SQL packages.
- Store reusable constants in a central package.
- Create utility functions for grades, scores, student names, available seats, and currency formatting.
- Manage student enrollment and score recording.
- Calculate and update student GPA.
- Generate tuition information and academic reports.
- Test the integration of the different packages.
- Manage and validate database packages.

## 3. Project Files

The Assignment5 folder contains the following files:

| File | Description |
|---|---|
| `01_setup_and_baseline.sql` | Creates the registrar log table and sequence and runs baseline queries. |
| `02_reg_constants_pkg.sql` | Defines reusable constants for the registrar system. |
| `03_reg_util_pkg.sql` | Contains utility functions for grades, scores, names, seats, and currency formatting. |
| `04_registrar_pkg.sql` | Manages enrollment, score recording, GPA calculations, and registration sessions. |
| `05_report_pkg.sql` | Provides tuition calculations, student transcripts, and course reports. |
| `06_integration_test.sql` | Tests the integration of the registrar packages. |
| `07_package_management.sql` | Checks package objects, dependencies, compilation, and validity. |
| `README.md` | Explains the project and how to execute it. |

## 4. Main Packages

### REG_CONSTANTS_PKG
Stores shared constants used by the registrar system, including grade boundaries, GPA settings, score limits, tuition rates, and log actions.

### REG_UTIL_PKG
Provides reusable utility functions such as:
- `letter_grade`
- `round_score`
- `student_name`
- `seats_left`
- `format_rwf`

### REGISTRAR_PKG
Handles the main registrar operations, including:
- Enrolling students in courses.
- Recording student scores.
- Recalculating student GPA.
- Printing registration session summaries.
- Resetting registration session information.

### REPORT_PKG
Provides reporting and tuition services, including:
- Tuition calculation.
- Student tuition information.
- Student transcripts.
- Course reports.

## 5. Technologies Used

- Oracle Database 21c Express Edition.
- Oracle SQL Developer.
- PL/SQL.
- SQL and PL/SQL packages.

## 6. Execution Order

Run the SQL files in the following order using the `LECTURER` database connection:

1. `01_setup_and_baseline.sql`
2. `02_reg_constants_pkg.sql`
3. `03_reg_util_pkg.sql`
4. `04_registrar_pkg.sql`
5. `05_report_pkg.sql`
6. `06_integration_test.sql`
7. `07_package_management.sql`

Use **F5 (Run Script)** in SQL Developer to execute each complete script.

## 7. Testing and Validation

The project includes integration tests to check whether the packages work correctly together.

The tests cover:
- Package compilation.
- Student enrollment.
- Score recording.
- Grade calculation.
- GPA recalculation.
- Tuition calculation.
- Academic reports.
- Package dependencies and validity.

**Actual test results:**  
(To be completed after running the integration test script.)

**Baseline results:**  
(To be completed using the output from `01_setup_and_baseline.sql`.)

## 8. Final Validation

The final package management script checks the status of the four packages and their package bodies.

Expected validation when all packages compile successfully:

- Total package objects: 8.
- Valid objects: 8.
- Invalid objects: 0.
- Compilation errors: 0.

Record the actual results obtained from Oracle after execution.

## 9. Conclusion

This assignment demonstrates how PL/SQL packages can organize database operations into reusable and manageable modules.

The Registrar Module brings together student enrollment, score management, GPA calculations, tuition services, and academic reporting. It also demonstrates package testing, dependency management, and compilation validation.