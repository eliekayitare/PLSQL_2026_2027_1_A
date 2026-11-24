# Assignment 5: Registrar Module 2.0

**Student Name:** Uwingeli Romeo  
**Student ID:** 28418  
**Database:** Oracle Database XE 21c

## 1. Introduction

This assignment is about using packages in PL/SQL. In Assignment 4, we used standalone functions and procedures. In this assignment, we organised them into packages to make the code easy to maintain and reuse.

## 2. Files Used

| File name | Description |
|---|---|
| setup_Baseline.sql | Database preparation and baseline results |
| reg_constants_pkg.sql | Common constants |
| reg_util_pkg.sql | Utility functions |
| registrar_pkg.sql | Enrollment, scores and GPA management |
| report_pkg.sql | Tuition and reports |
| integration_test.sql | Testing packages |
| package_management.sql | Managing packages and removing old routines |
| README.md | Assignment documentation |

## 3. Packages Created

- **reg_constants_pkg:** Keeps constants used by other packages.
- **reg_util_pkg:** Helps to calculate grades, round scores, display student names and available seats.
- **registrar_pkg:** Manages student enrollment, scores and GPA.
- **report_pkg:** Generates student transcripts, course reports and calculates tuition fees.

## 4. How to Run

Open Oracle SQL Developer and connect to the database. Run the files using F5 in the following order:

1. setup_Baseline.sql
2. reg_constants_pkg.sql
3. reg_util_pkg.sql
4. registrar_pkg.sql
5. report_pkg.sql
6. integration_test.sql
7. package_management.sql

## 5. Questions and Answers

### Q1. Why does reg_constants_pkg not have a package body?

It only contains constants which are declared in the package specification. There is no function or procedure that needs implementation.

Changing a constant in the specification can make dependent objects invalid.

### Q2. When does package initialization run?

Package initialization normally runs once when the package is first used in a database session. It does not run every time we call a procedure from the same package.

### Q3. Does rollback reset package variables?

No. Rollback reverses changes made in database transactions but does not reset package variables. We use reset_session to reset the counters.

### Q4. What is the difference between changing a package body and specification?

Changing the package body normally does not affect dependent objects because the specification remains the same.

Changing the specification can make dependent objects invalid and they may need recompilation.

## 6. Testing Results

Different tests were performed to check if the packages are working correctly.

| Test | Result |
|---|---|
| P1 | Student enrolled successfully |
| P2 | Already enrolled |
| P3 | GPA too low |
| P4 | Student not active |
| P5 | Course full |
| P6 | Course not found |
| P7 | Both functions returned 15 seats |
| P8 | Score saved as 87.5 (B) |
| P9 | Score rejected |
| P10 | GPA changed from 2.8 to 3.5 |
| P11 | Tuition calculated |
| P12 | Session summary displayed |
| P13 | Session counters reset |
| P14 | Private function access rejected |
| P15 | Rollback completed |

Some results were different from the assignment examples because of the existing records in my database.

## 7. Rollback Results

| Table | Before testing | After rollback |
|---|---:|---:|
| Students | 50 | 50 |
| Courses | 15 | 15 |
| Enrollments | 71 | 71 |
| Registrar logs | 13 | 13 |

The record counts remained the same after rollback.

## 8. Package Management

All four packages were created successfully. The 12 old functions and procedures from Assignment 4 were removed.

Other functions and procedures which are not related to this assignment were kept.

All seven package objects were valid after final verification.

## 9. Conclusion

In this assignment, I learned how to use packages, public and private functions, overloading and session variables in PL/SQL.

Packages help us to organise our code and make database development more easy to manage.