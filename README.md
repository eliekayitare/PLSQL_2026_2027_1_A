# Adventist University of Central Africa

**Course Code and Name:** INSY 8311 – Database Development with PL/SQL  
**Name:** Eric Kayihura  
**ID:** 29719  

---

## Script Execution Order

Run the scripts in Oracle SQL Developer in this exact order using **Run Script (`F5`)**:

1. **`01_baseline_queries.sql`** — Phase 0: Baseline checks, `REGISTRAR_LOG` table, and `REGISTRAR_LOG_SEQ` sequence.
2. **`02_functions.sql`** — Phase 1: Helper functions (`fn_letter_grade`, `fn_student_name`, `fn_seats_left`, `fn_student_average`, `fn_can_enroll`).
3. **`03_procedures.sql`** — Phase 2: Core procedures (`pr_log_action`, `pr_round_score`, `pr_enroll_student`, `pr_record_score`, `pr_recalculate_gpa`).
4. **`04_batch_and_reports.sql`** — Phase 3: Batch and report procedures (`pr_recalculate_all_gpas`, `pr_course_report`).
5. **`05_registration_day_test.sql`** — Phase 4: Registration Day integration test (`T1`–`T15`) with `ROLLBACK`.

---

## Phase 0: Baseline Setup and Audit Schema (`01_baseline_queries.sql`)

### What I Learned
1. How to verify initial record counts across `STUDENTS`, `COURSES`, and `ENROLLMENTS` before writing PL/SQL code.
2. How to create the `REGISTRAR_LOG` audit table and `REGISTRAR_LOG_SEQ` sequence.
3. How to capture Oracle session metadata automatically using `USER` and `SYSDATE`.

### Challenges
1. Matching column data types in `REGISTRAR_LOG` to support all five audit action types (`ENROLL`, `ENROLL_REJECTED`, `SCORE`, `SCORE_REJECTED`, `GPA_UPDATE`).
2. Allowing optional columns such as `course_id` to accept `NULL` values during GPA updates without constraint errors.

### Conclusion
1. Created a verified database baseline before introducing automated procedures.
2. Established a reliable audit table structure used across all subsequent phases.

---

## Phase 1: Helper Functions (`02_functions.sql`)

### What I Learned
1. How to encapsulate grading, seat availability, and eligibility rules inside read-only PL/SQL functions.
2. How to use `%TYPE` anchored variables and `CASE` expressions for clean conditional logic.
3. How to handle `NO_DATA_FOUND` exceptions by returning safe values (`NULL` or `0`) so functions never break SQL `SELECT` queries.

### Challenges
1. Ordering validation checks inside `fn_can_enroll` to follow the exact priority of rules **R1–R5**.
2. Ensuring missing student/course IDs (`STUDENT NOT FOUND`, `COURSE NOT FOUND`) are caught before checking status, duplicate enrollment, seat capacity, or GPA thresholds.

### Conclusion
1. Built and verified all 5 helper functions (`fn_letter_grade`, `fn_student_name`, `fn_seats_left`, `fn_student_average`, `fn_can_enroll`).
2. Eliminated duplicate SQL queries by reusing these functions inside Phase 2 and Phase 3 procedures.

---

## Phase 2: Core Transactional Procedures (`03_procedures.sql`)

### What I Learned
1. How to build transactional procedures using `IN`, `OUT`, and `IN OUT` parameters.
2. How to implement half-point score rounding inside `pr_round_score`.
3. How to enforce **Rule R9** by keeping `COMMIT` and `ROLLBACK` out of all stored functions and procedures so callers control transactions.

### Challenges
1. Encountered `ORA-06519: active autonomous transaction detected and rolled back` when testing an early version of `pr_log_action` that used `PRAGMA AUTONOMOUS_TRANSACTION`.
2. Resolved the error by removing `PRAGMA AUTONOMOUS_TRANSACTION` and recompiling `pr_log_action` so all audit inserts share the caller's transaction.

### Conclusion
1. Compiled and tested all 5 core procedures (`pr_log_action`, `pr_round_score`, `pr_enroll_student`, `pr_record_score`, `pr_recalculate_gpa`).
2. Verified that enrollments, score updates, GPA recalculations, and audit logs execute atomically under caller control.

---

## Phase 3: Batch Processing and Reports with Cursors (`04_batch_and_reports.sql`)

### What I Learned
1. How to use an implicit cursor `FOR` loop (`pr_recalculate_all_gpas`) for clean batch updates across active students.
2. How to use an explicit cursor (`OPEN`, `FETCH`, `CLOSE`) paired with a parameterized inner cursor (`pr_course_report`) to calculate course statistics and `A–F` grade counts.
3. How to invoke procedures using both positional and named (`=>`) parameter notation.

### Challenges
1. Encountered `ORA-00904: "DEPARTMENT_NAME": invalid identifier` when compiling `pr_course_report`.
2. Fixed the query by joining `COURSES` to `DEPARTMENTS` on `department_id` and filtering on `d.name`.

### Conclusion
1. Verified bulk GPA recalculations across all active students with customizable minimum graded course thresholds.
2. Generated accurate course enrollment and grade distribution reports filtered by department or across all departments.

---

## Phase 4: Registration Day Integration Test (`05_registration_day_test.sql`)

### What I Learned
1. How to write an end-to-end anonymous PL/SQL test block that simulates a full registration day (`T1`–`T15`).
2. How to validate both successful operations and business-rule rejections in a single run.
3. How to verify object compilation status via `USER_OBJECTS` and restore the database cleanly using `ROLLBACK`.

### Challenges
1. Accounting for prior session state changes (from running the Task 3.1 batch GPA update earlier in the same session) when reviewing starting GPAs and log counts in `T12`, `T14`, and `T15`.
2. Confirming that `ROLLBACK` completely undid every Phase 4 enrollment, score change, GPA update, and audit log entry.

### Conclusion
1. Confirmed all 12 stored PL/SQL objects (5 functions and 7 procedures) have `STATUS = VALID` in `USER_OBJECTS`.
2. Verified that all test cases (`T1`–`T15`) passed and the database returned cleanly to its pre-test state.