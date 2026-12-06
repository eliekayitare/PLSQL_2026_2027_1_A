# Assignment 4

**Student ID:** 28915  
**Name:** GAJU Belyse

## Why `fn_can_enroll` Returns `VARCHAR2` Instead of `BOOLEAN`

1. **It carries the reason along with the outcome.** A `BOOLEAN` only answers true or false, whereas `pr_enroll_student` needs a clear status code (such as `COURSE FULL` or `GPA TOO LOW`) to explain why a request failed in both the return message and `registrar_log`.

2. **It works directly in SQL queries.** Outside newer Oracle versions with SQL boolean support, returning a PL/SQL `BOOLEAN` from a function called inside `SELECT` statements triggers a type error (`ORA-06552` / `ORA-06553` / `PLS-382`). Returning `VARCHAR2` lets `fn_can_enroll` run smoothly in SQL verification queries.

## Implementation Notes

- **`pr_record_score` copies `p_score` into an unconstrained `NUMBER`.** Because `p_score` is an `IN` parameter and `pr_round_score` takes `IN OUT`, I copy it into a local variable. Using a plain `NUMBER` rather than `enrollments.score%TYPE` prevents a precision overflow error on out-of-range inputs (like `1000`) before the `0`–`100` check can reject them cleanly.

- **`pr_record_score` fetches prior values with `MAX()`.** Querying with `MAX(score)`, `MAX(student_id)`, and `MAX(course_id)` avoids `NO_DATA_FOUND` when an `enrollment_id` does not exist, letting `SQL%ROWCOUNT = 0` after the `UPDATE` report the missing enrollment while still capturing the previous score for valid rows.

- **Range checks happen first (R5).** Invalid or `NULL` scores exit early without modifying `enrollments` and log a `SCORE_REJECTED` entry.

- **`fn_can_enroll` checks for any existing student-course row.** Because `enrollments` enforces `UNIQUE(student_id, course_id)`, any prior row—regardless of status—would block a new insert. Checking all statuses keeps the validation aligned with the table constraint, and `DUP_VAL_ON_INDEX` in `pr_enroll_student` serves as a backup against concurrent inserts.

- **Course level comes from the course code (R4).** `REGEXP_SUBSTR(v_course_code, '[0-9]')` pulls the first digit of the code (such as `5` in `CS501`), avoiding hardcoded course IDs.

- **`pr_recalculate_gpa` skips no-op updates.** If a student has no graded courses or the recalculated GPA matches the current one, no update or `GPA_UPDATE` log row is written, keeping `p_changed` and `p_unchanged` accurate.

- **`pr_course_report` derives grades from scores.** Calling `fn_letter_grade(e.score)` ensures reported A–F counts follow R6 even if legacy `enrollments.grade` values were entered manually. The nested `print_dept_total` procedure avoids duplicating department summary formatting.

- **Test run isolation.** Script 05 records `:g_log_start` before running tests so verification queries isolate log entries from that execution.

- **Column-anchored types.** Using `%TYPE` for variables tied to table columns keeps declarations aligned with schema definitions.

## Batch GPA Recalculation Behavior

Running `pr_recalculate_all_gpas` with the default minimum (`1`) evaluates all `Active` students with at least one graded course, updating GPAs whose rounded R7 value differs from the stored GPA (including differences smaller than `0.50` that did not show up in the baseline discrepancy query). Raising `p_min_graded` to `3` narrows the pool to `Active` students with at least three graded courses, reducing the counts accordingly.

## Takeaways

- **Parameter modes matter.** `IN` values cannot be passed directly where `IN OUT` is expected, so working copies are sometimes necessary.
- **Named arguments improve clarity.** Passing `p_changed` and `p_unchanged` by name makes skipping defaulted parameters straightforward.
- **SQL-callable functions need SQL-compatible return types.** Choosing `VARCHAR2` avoids PL/SQL-only type mismatches in queries.
- **Aggregates handle empty sets quietly.** `AVG`, `COUNT`, and `MAX` return `NULL` or `0` on zero rows without raising `NO_DATA_FOUND`.
- **Leaving commits to the caller (R9) simplifies testing.** Full test runs can be rolled back cleanly after verification.
- **Small helper functions pay off.** Reusing `fn_seats_left` and `fn_letter_grade` kept validation and reporting concise.

## Issues Encountered & Fixes

- **Re-running setup objects.** `CREATE TABLE` and `CREATE SEQUENCE` fail if objects already exist, so I added safe `DROP` blocks with exception handlers at the top of the setup script.
- **State carryover between batch runs.** Re-running `pr_recalculate_all_gpas` without rolling back the first run would find GPAs already updated; placing `ROLLBACK` between tests keeps each run independent.
- **Filtering log rows to a single test run.** Saving the initial maximum `log_id` in `:g_log_start` separates new test entries from earlier log records.
- **Precision errors on large scores.** Declaring the working score variable with column precision caused `ORA-06502` on values like `1000`; switching to `NUMBER` let the range check handle it cleanly.
- **Outer join filtering.** Putting `e.status = 'Active'` in `WHERE` instead of `ON` would drop courses with no active enrollments; keeping it in `ON` preserves them.