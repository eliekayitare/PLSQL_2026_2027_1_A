# Assignment 4

**Student ID:** 2025SEN002  
**Name:** Mugisha Freddy

## Why `fn_can_enroll` Returns `VARCHAR2` Instead of `BOOLEAN`

1. **It has to explain itself.** A `BOOLEAN` can only say yes or no. The Registrar needs to know why a request was refused. The procedure `pr_enroll_student` writes that reason into the log and the message, for example, `Rejected: COURSE FULL`. One `VARCHAR2` return value can carry both the decision and the reason.

2. **It has to work in SQL.** In Oracle versions before 23ai, `BOOLEAN` is a PL/SQL type, not a SQL type. A function that returns `BOOLEAN` can be called from PL/SQL, but it cannot be used directly in a SQL query such as:

   ```sql
   SELECT fn_can_enroll_bool(1001, 101) FROM dual;
   ```

   This can fail with `ORA-06552 / ORA-06553: PLS-382: expression is of wrong type`, because the SQL engine cannot use the PL/SQL `BOOLEAN` as a SQL result. With `VARCHAR2`, Script 02 can call `fn_can_enroll` for every row in a query, as required by the Phase 1 proof query.

## Other Decisions

- **`pr_record_score` copies the IN score into a plain `NUMBER`.** An `IN` parameter cannot be passed directly to `pr_round_score`, which uses `IN OUT`. Therefore, I work on a local copy. I declared the copy as a plain `NUMBER` instead of `enrollments.score%TYPE`, because a column type such as `NUMBER(5,2)` could raise a value error for a large value such as `1000` before the range check can reject it properly.

- **`pr_record_score` reads the old row using `MAX()`.** The query `SELECT MAX(score) ... WHERE enrollment_id = 9999` returns `NULL` when no matching row exists instead of raising `NO_DATA_FOUND`. The `UPDATE`, followed by `SQL%ROWCOUNT = 0`, can then detect a missing enrollment as required by the task. When the row exists, the old score can also be logged.

- **The range check runs before anything is changed (R5).** This means a rejected score leaves the row exactly as it was.

- **`fn_can_enroll` blocks any existing row for the same student-course pair, regardless of status.** `ENROLLMENTS` has `UNIQUE(student_id, course_id)`, so even a row with `Dropped` status would make another insert fail. Checking every status keeps the function's answer consistent with what the `INSERT` would allow. `pr_enroll_student` also catches `DUP_VAL_ON_INDEX` as a safety measure in case another session inserts the same pair between the check and the insert.

- **R4 reads the course level from the course code, not from a list.** `REGEXP_SUBSTR(course_code, '[0-9]')` takes the first digit of the code. For example, `CS501` gives `5`. This avoids hardcoding course IDs.

- **`pr_recalculate_gpa` only updates and logs when the GPA really changes.** Recalculating a GPA that is already correct writes nothing. This means the log contains only real changes, and `pr_recalculate_all_gpas` can correctly count changed and unchanged records.

- **`pr_course_report` calculates grades from scores, not from the stored `grade` column.** Some original rows were entered manually, and their grades do not match their scores. Using `fn_letter_grade` keeps the report consistent with R6. A small local procedure, `print_dept_total`, prints the department total so the same code does not need to be repeated.

- **Script 05 records the highest `log_id` before the test.** It saves this value in a bind variable. The verification queries can then count only the log rows written during this run, even if the log already contained rows from earlier runs.

- **`%TYPE` is used wherever a column value is held.** This helps the code continue working if a column's data type or size changes.

## GPA Recalculation Results

With the default threshold, every Active student with at least one graded course is recalculated. Therefore, every student who appeared in the Phase 0 GPA check is corrected, except students who are not Active because the batch processes only Active students.

The changed count is higher than the Phase 0 list because Phase 0 showed only differences greater than `0.5`, while the batch also corrects smaller differences.

When using `p_min_graded => 3`, students with only one or two graded courses are skipped. As a result, both counts decrease.

## Lessons Learned

- **Parameter modes matter.** `IN` is read-only, `OUT` starts as `NULL` inside the procedure, and `IN OUT` carries a value into and out of the procedure. `pr_round_score` needs `IN OUT`, so I could not pass an `IN` parameter to it directly.

- **Named notation makes procedure calls clear and safe.** It is useful when a procedure has default values in the middle of its parameter list. For example, `pr_recalculate_all_gpas(p_changed => v_c, p_unchanged => v_u)` skips the defaulted first parameter.

- **Functions called from SQL must return SQL-compatible types and must not change data.** This is why I chose `VARCHAR2` for the return value of `fn_can_enroll`.

- **Aggregate functions do not raise `NO_DATA_FOUND`.** `AVG`, `COUNT`, and `MAX` over zero rows return `NULL` or `0`, depending on the function. This made `fn_student_average` and the old-score lookup simpler.

- **Leaving `COMMIT` to the caller (R9) makes testing possible.** Because the objects do not commit, a complete Registration Day test can be run and then undone with one `ROLLBACK`.

- **Small reusable objects save time.** After creating `fn_seats_left` and `fn_letter_grade`, the enrollment check and course report needed very little additional logic.

## Challenges

- **Re-running the setup script.** The second run failed at `CREATE TABLE` because the table already existed. I added drop blocks with exception handling so Script 01 can run on either a fresh or an existing database.

- **Phase 3 test interference.** The second call to `pr_recalculate_all_gpas` reported zero changes because the first call had already corrected every GPA. Adding a `ROLLBACK` between the two calls allowed each test to start with the original data.

- **Counting only the log rows from the current run.** The log could already contain rows from earlier scripts. To solve this, Script 05 saves the starting `log_id` and filters the verification queries using that value.

- **Large scores outside the allowed range.** Declaring the working copy with the column type caused a score such as `1000` to raise `ORA-06502` before reaching the range check. Changing the working copy to a plain `NUMBER` solved this problem.

- **The `LEFT JOIN` in the capacity query.** Filtering `status = 'Active'` in the `WHERE` clause removed courses with no active enrollments. Moving the condition into the `ON` clause kept those empty courses in the results.
