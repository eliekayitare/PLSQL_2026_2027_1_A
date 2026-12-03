# Assignment 5: PL/SQL Registrar Module

**Student Name:** Murisa Francine  
**Student ID:** 20252SEN235  

---

## 1. Overview
This project rebuilds the Assignment 4 Registrar Module into four PL/SQL packages so the code is easier to manage and reuse. Instead of keeping standalone functions and procedures with repeated values and exposed helper routines, the module puts shared constants in one place, hides internal logic in package bodies, supports enrollment by course ID or course code, tracks session activity, and keeps tuition and reporting organized.

## 2. Project Organization
The project is organized inside the `Assignment5` folder with the following files:
* `01_setup_and_baseline.sql`
* `02_reg_constants_pkg.sql`
* `03_reg_util_pkg.sql`
* `04_registrar_pkg.sql`
* `05_report_pkg.sql`
* `06_integration_test.sql`
* `07_package_management.sql`

## 3. Business Rules
The module enforces the business rules (R1–R10) using constants from `reg_constants_pkg` and without calling `COMMIT` or `ROLLBACK` inside packaged routines:

1. Only students with status `Active` may enroll.
2. A student cannot be enrolled twice in the same course.
3. Active enrollments in a course must not exceed `max_students`.
4. 500-level courses require a GPA of at least 3.0.
5. Scores must be between 0 and 100 and are rounded to the nearest 0.5.
6. Letter grades follow the score thresholds (90+ A, 80–89.5 B, 70–79.5 C, 60–69.5 D, below 60 F).
7. GPA is calculated from graded scores divided by 25, rounded to 2 decimal places, capped at 4.00, and updated only when at least one course is graded.
8. Enrollments, rejected enrollments, score changes, and GPA changes are written to `REGISTRAR_LOG`.
9. Tuition is RWF 150,000 per credit over a student's `ACTIVE` enrollments.

## 4. Testing
* Testing valid and rejected enrollments (by course ID and course code, duplicate enrollment, low GPA for 500-level courses, inactive student, full course, and unknown course).
* Checking available seats (`seats_left`) by course ID and course code.
* Recording valid/rounded scores and rejecting invalid scores.
* Recalculating student GPA and checking tuition totals.
* Checking session summaries before and after `reset_session`.
* Confirming `registrar_pkg.can_enroll` cannot be called from outside the package (`PLS-00302`).
* Verifying `ROLLBACK` restores `ENROLLMENTS` and `REGISTRAR_LOG`, and checking dependencies, recompilation, and removal of old standalone routines in `07_package_management.sql`.

## 5. Lessons Learned
During this project, I learned how to structure PL/SQL code into package specifications and bodies and how to separate public interfaces from private helpers and session state.

I also improved my understanding of:
* Centralizing constants so fixed rules are not repeated across routines.
* Function overloading and delegating between overloaded routines.
* Package initialization sections and session state vs. transaction `ROLLBACK`.
* Explicit cursors, parameterized cursors, and cursor `FOR` loops.
* Checking `USER_DEPENDENCIES` and `USER_OBJECTS` before and after retiring standalone objects.

## 6. Challenges Faced
Some challenges I faced during this project were:
* Understanding how to pass the single-transaction integration test (`P1`–`P15`).
* Package inspection, recompilation, and retirement of standalone objects.

## 7. Conclusion
Rebuilding the Registrar Module into packages made the code cleaner, easier to maintain, and safer to use. Keeping shared constants in one place, hiding internal routines, and verifying everything with integration and dependency scripts showed how packages help organize real PL/SQL applications.
