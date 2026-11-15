# Assignment 4 – The AUCA Registrar Module
**Course:** INSY 8311 – Database Development with PL/SQL  
**Student:** Melissa | **ID:** 28478  
**Date:** November 2026

---

## 1. Project Overview

This assignment is a small project that builds a Registrar Module inside the Oracle database. Instead of running UPDATE and INSERT statements by hand, the Registrar's Office calls stored functions and procedures that enforce the university's business rules and log every change. The module consists of five SQL scripts that run in order, plus this README and a PDF report.

---

## 2. How the Module Is Organised

The module is split into five numbered scripts that run in order:

| Script | Phase | Contents |
|---|---|---|
| `01_setup_and_baseline.sql` | Phase 0 | REGISTRAR_LOG table, sequence, and 3 baseline SQL queries |
| `02_functions.sql` | Phase 1 | 5 read-only helper functions |
| `03_procedures.sql` | Phase 2 | 5 core procedures for enrolling, scoring, and GPA |
| `04_batch_and_reports.sql` | Phase 3 | Batch GPA recalculation and course report with cursors |
| `05_registration_day_test.sql` | Phase 4 | Integration test simulating a registration day |

Each script depends on the objects created in the previous scripts. For example, `pr_enroll_student` calls `fn_can_enroll` which in turn calls `fn_seats_left`.

---

## 3. Design Decisions

### Why fn_can_enroll returns VARCHAR2 instead of BOOLEAN

Oracle PL/SQL supports the BOOLEAN data type inside procedures and anonymous blocks, but Oracle SQL does not support BOOLEAN in SELECT statements. If I declared fn_can_enroll to return BOOLEAN, I could not call it from a query like:

```sql
SELECT fn_can_enroll(1010, 103) FROM dual;
```

The assignment requires calling functions from SQL in Phase 1 and using fn_can_enroll inside pr_enroll_student. Returning VARCHAR2 ('OK' or the reason for rejection) solves both problems — the function works in SQL and the caller immediately knows which rule failed without a second call.

### Why functions do not modify data

All five functions in Phase 1 are read-only. This is required because Oracle functions that modify database data cannot be called from SQL statements. Keeping them pure means they can be used in SELECT queries, WHERE clauses, and other SQL contexts.

### Why pr_round_score uses IN OUT mode

The score is both read (to compute the rounded value) and written back (to return the result). IN mode alone cannot return a value, and OUT mode alone cannot read the original value. IN OUT is the only mode that does both.

### Why no COMMIT or ROLLBACK inside procedures (R9)

The calling program decides whether to save or undo the work. The Phase 4 test script wraps everything in a single transaction and ends with ROLLBACK, so it can be run repeatedly. If procedures committed internally, the ROLLBACK in the test would not undo their changes.

---

## 4. Business Rules Enforced

| Rule | Where enforced |
|---|---|
| R1 – Only Active students may enroll | fn_can_enroll, pr_enroll_student |
| R2 – No duplicate enrollments | fn_can_enroll |
| R3 – Cannot exceed max_students | fn_seats_left, fn_can_enroll |
| R4 – 500-level courses need GPA >= 3.0 | fn_can_enroll |
| R5 – Scores 0-100, rounded to 0.5 | pr_round_score, pr_record_score |
| R6 – Letter grades A/B/C/D/F | fn_letter_grade, pr_record_score |
| R7 – GPA = average / 25, max 4.00 | fn_student_average, pr_recalculate_gpa |
| R8 – Every action logged | pr_log_action (used by all procedures) |
| R9 – No COMMIT/ROLLBACK in procedures | All functions and procedures |

---

## 5. Testing Process

1. Ran `01_setup_and_baseline.sql` to create the log table and capture baseline data.
2. Ran `02_functions.sql` and tested each function with SELECT statements on real data.
3. Ran `03_procedures.sql` and tested each procedure with anonymous blocks.
4. Ran `04_batch_and_reports.sql` and tested both batch procedures with default and named notation.
5. Ran `05_registration_day_test.sql` and verified all 15 test cases (T1-T15) against the expected results in the assignment.

---

## 6. Challenges I Faced

**Checking for 500-level courses:** The course code contains both letters and numbers (like CS501). I used REGEXP_REPLACE to extract only the numeric part, then checked if the first digit is 5.

**Counting log entries for the current run only:** The Phase 4 test needed to count only log entries created during the test, not old ones from Phase 2 testing. I solved this by capturing the maximum log_id before the test starts and only counting entries with a higher ID.

**Operator precedence in the object validity query:** The WHERE clause `object_type IN (...) AND name LIKE 'FN_%' OR name LIKE 'PR_%'` did not work correctly because AND binds tighter than OR. Adding parentheses around the LIKE conditions fixed it.

**Cursor variable declarations in pr_course_report:** I initially forgot to declare the row variable for the outer cursor and the grade distribution counters. Adding `v_course c_courses%ROWTYPE` and all counter variables in the declaration section fixed the compilation error.

---

## 7. Lessons Learned

- Functions that need to be called from SQL must not modify data. This is a hard Oracle restriction, not just a style choice.
- IN OUT parameters are useful when a procedure both reads and writes the same value, like rounding a score.
- Reusing existing objects (calling fn_seats_left inside fn_can_enroll, calling pr_log_action inside every procedure) keeps the code DRY and ensures consistent behaviour.
- Capturing a "before" state (like the max log_id) is a clean way to isolate results from a specific test run.
- Explicit cursors with OPEN/FETCH/CLOSE give more control than implicit cursors when you need to process rows one at a time with inner loops.
