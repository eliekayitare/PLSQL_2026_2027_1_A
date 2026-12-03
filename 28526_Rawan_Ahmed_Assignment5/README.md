# Assignment 5: Registrar Module 2.0 – Packages

**Course:** INSY 8311 – Database Development with PL/SQL  
**University:** Adventist University of Central Africa (AUCA)  
**Student:** Rawan Omer Bakheet Ahmed 
**Student ID:** 28526 
**Branch:** 28526_Rawan_Ahmed_Assignmet5

## 1. Introduction

The purpose of this assignment was to reorganize the Registrar Module from Assignment 4 into four PL/SQL packages.

The packages make the system easier to maintain, reduce repeated code, protect internal routines, and provide a structured way to manage student enrollment, scores, GPA calculations, reports, and tuition.

## 2. Assignment Files

The Assignment5 folder contains:

| File | Description |
|---|---|
| 01_setup_and_baseline.sql | Creates/checks the log table and runs baseline queries |
| 02_reg_constants_pkg.sql | Defines module constants |
| 03_reg_util_pkg.sql | Defines shared utility functions and overloaded functions |
| 04_registrar_pkg.sql | Handles enrollment, scores, GPA, and session information |
| 05_report_pkg.sql | Generates tuition calculations and academic reports |
| 06_integration_test.sql | Tests the packages together |
| 07_package_management.sql | Checks dependencies and retires old standalone routines |
| README.md | Explains the project and answers the required questions |
| [Branch name].pdf | Assignment report and screenshots |

## 3. Description of the Four Packages

### 3.1 REG_CONSTANTS_PKG

This package stores the fixed values used by the Registrar Module, such as grade boundaries, score limits, GPA values, tuition rate, status values, and log action names.

It contains constants in its specification.

### 3.2 REG_UTIL_PKG

This package contains reusable functions:

- `letter_grade`
- `round_score`
- `student_name` (two overloaded versions)
- `seats_left` (two overloaded versions)
- `format_rwf`

These functions help avoid repeating calculations in other packages.

### 3.3 REGISTRAR_PKG

This package manages student enrollment, score recording, GPA recalculation, and session summaries.

**Public elements:**
- `enroll_student` (two overloaded procedures)
- `record_score`
- `recalculate_gpa`
- `print_session_summary`
- `reset_session`

**Private elements:**
- `can_enroll`
- `log_action`
- Session counters
- Session start time
- Current semester variable

The private elements are kept inside the package body because other programs should not call or modify them directly.

### 3.4 REPORT_PKG

This package provides:

- `tuition_for_student`
- `tuition_for_credits`
- `student_transcript`
- `course_report`

It calculates tuition and displays student and course information.

## 4. Package Dependencies

The package dependencies are:

- `REG_UTIL_PKG` uses `REG_CONSTANTS_PKG`.
- `REGISTRAR_PKG` uses `REG_CONSTANTS_PKG` and `REG_UTIL_PKG`.
- `REPORT_PKG` uses `REG_CONSTANTS_PKG` and `REG_UTIL_PKG`.

`REG_CONSTANTS_PKG` is the central package for fixed values.

## 5. Public and Private Elements

Public elements are declared in a package specification. Other PL/SQL programs can access them.

Private elements are declared only inside a package body. They are hidden from outside programs.

In this project, `can_enroll` and `log_action` are private because they are internal operations used by the Registrar package. Session counters and initialization variables are also private because they manage internal session information.

## 6. Answers to README Questions

### Question 1 – Phase 1

**Why does REG_CONSTANTS_PKG have no body, and what must be recompiled if the tuition rate changes?**

The package has no body because its constants are declared and assigned values directly in the specification. It does not need separate procedures or functions to implement.

If the tuition rate changes, the package specification must be updated. Packages that depend on the constants package may be invalidated and need recompilation, including the relevant dependent package bodies.

### Question 2 – Phase 3

**When does the initialization section run? What happens when the package is called again in the same session and in a new session?**

The initialization section runs automatically the first time the package is referenced in a database session.

A second call in the same session does not run the initialization section again. The package keeps its session state.

A new database session has its own package state, so the initialization section runs again when the package is first referenced in that new session.

**My observation during testing:**

[Write what appeared in your DBMS_OUTPUT when you first called the package, called it again in the same connection, and opened a new connection.]

### Question 3 – Phase 5

**After ROLLBACK, why did the session counters return to their earlier values or remain changed?**

Package variables are stored in session memory, not in database tables. Therefore, ROLLBACK reverses database changes such as enrollment and log inserts, but it does not reverse changes to package variables.

The session counters therefore remain changed after ROLLBACK until `reset_session` is called.

**My observation during testing:**

[Write the counter values printed before and after ROLLBACK, and after reset_session.]

### Question 4 – Phase 5

**Why does changing a package body not force calling objects to be recompiled, while changing its specification can?**

The package specification defines the public interface used by other objects.

Changing only the package body does not change that public interface, so dependent objects can continue using the same interface.

Changing the specification can affect public declarations, parameters, or return types. Oracle may therefore invalidate dependent objects, which must be recompiled before they can be used again.

## 7. Integration Testing

The integration test checks that the four packages work together and follow the business rules.

The tests cover:

- Successful enrollment.
- Duplicate enrollment rejection.
- GPA eligibility checking.
- Inactive student rejection.
- Full course rejection.
- Course not found.
- Seat availability.
- Valid and invalid score recording.
- GPA recalculation.
- Tuition calculations.
- Session summary and reset.
- Private routine accessibility.
- Transaction rollback.

**Actual test results:**

[Complete this section using the actual output from your Oracle tests. Include the expected and actual results for P1–P15.]

## 8. Package Management

The package management script checks:

- Package specifications and bodies in `USER_OBJECTS`.
- Package source line counts in `USER_SOURCE`.
- Package dependencies in `USER_DEPENDENCIES`.
- Recompilation of `REGISTRAR_PKG`.
- Removal of old standalone procedures and functions.
- Final object status.

## 9. Lessons Learned

[Write 3–5 lessons you personally learned. For example: package specifications and bodies, overloading, private routines, package initialization, session state, cursors, and transaction management.]

## 10. Challenges Faced

[Describe the real problems you faced while developing and testing the assignment, how you identified them, and how you corrected them.]

## 11. Conclusion

The assignment helped demonstrate how PL/SQL packages can organize a database application into reusable and manageable components. The Registrar Module now separates constants, utility functions, registration operations, and reporting operations into four packages.

The integration and package management scripts are used to verify the package behavior and manage the old standalone routines.