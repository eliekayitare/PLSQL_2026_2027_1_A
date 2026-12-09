# AUCA Registrar Module — Assignment 4

**Course:** INSY 8311 — Database Development with PL/SQL  
**Name:** David Iyera  
**ID:** 28055  

## 1. Project Overview

This assignment develops a PL/SQL Registrar Module that enforces enrollment, score, grade, and GPA rules through standalone stored functions and procedures. Every registrar action is recorded in `REGISTRAR_LOG` for auditability.

## 2. Module Organization

| Phase | File | Main Work |
|---|---|---|
| 1 | `01_setup_and_baseline.sql` | Create `REGISTRAR_LOG` table and sequence; three baseline SQL queries. |
| 2 | `02_functions.sql` | Letter grade, student name, seats left, student average, enrollment eligibility. |
| 3 | `03_procedures.sql` | Logging, score rounding, enrollment, score recording, individual GPA recalculation. |
| 4 | `04_batch_and_reports.sql` | Batch GPA recalculation over all active students; course/department report with explicit cursors. |
| 5 | `05_registration_day_test.sql` | Integration test covering all nine business rules; rolls back at the end. |

## 3. Design Decisions

### Why `fn_can_enroll` returns `VARCHAR2` instead of `BOOLEAN`

I chose `VARCHAR2` because I needed the function to return both a pass/fail signal **and** a human-readable rejection reason in one value. A Boolean can only say `TRUE` or `FALSE`, which forces a second call to find out why a student was rejected. Returning a string like `'gpa too low'` lets the calling procedure log the exact reason and build an informative output message in one step. It also means the function can be called directly in a SQL `SELECT` for quick spot-checks, which a PL/SQL Boolean cannot.

### Why I used `IN OUT` for `pr_round_score`

The rounding rule (nearest 0.5) modifies the caller's value directly. Using `IN OUT` makes the mutation explicit in the procedure signature and avoids the need for a separate return value. The caller passes the score variable, and it comes back already rounded — no extra assignment needed.

### Keeping `pr_log_action` commit-free

`pr_log_action` contains no `COMMIT` or `ROLLBACK`. This is intentional: if the outer transaction (enrollment or score recording) is rolled back, the log entries disappear too, keeping the log consistent with the actual data. The integration test demonstrates this — after `ROLLBACK`, the log count returns to its original value.

### Cursor FOR loop vs explicit cursor

For `pr_course_report` I used an explicit cursor with `OPEN/FETCH/CLOSE` for the outer course loop, which makes it easy to close the cursor cleanly in the `WHEN OTHERS` exception handler. For the inner enrollment loop I used a cursor FOR loop because it is simpler and Oracle closes it automatically.

## 4. Challenges and Lessons Learned

**NULL handling in `fn_can_enroll`:** The GPA column is nullable for new students who have no graded courses yet. I initially compared `v_gpa < 3.0` directly and found that NULL comparisons always evaluate to UNKNOWN, silently passing students with no GPA into 500-level courses. Adding `NVL(v_gpa, 0)` fixed this — a student with no GPA is treated as having 0.0, which correctly blocks 500-level enrollment.

**`SQL%ROWCOUNT` after `UPDATE`:** In `pr_record_score` I check `SQL%ROWCOUNT = 1` after the `UPDATE` statement to confirm the enrollment row actually existed. I had initially used `NO_DATA_FOUND` from a prior `SELECT INTO`, but that raised an exception before the UPDATE was attempted, making the control flow harder to follow. Checking the row count after the update is cleaner and handles the case where `enrollment_id` does not match any row without an exception path.

**GPA formula:** The formula `LEAST(4.00, ROUND(avg_score / 25, 2))` caps GPA at 4.00. I initially forgot the `LEAST` and produced GPAs above 4.00 for students with high averages, which made the comparison between stored and calculated GPA misleading in the baseline query.

**Rolling back the integration test:** I learned that uncommitted DML is part of the current transaction and disappears on `ROLLBACK`. This means I can run the full integration test repeatedly against live data without permanently changing anything — very useful for testing against a shared schema.
