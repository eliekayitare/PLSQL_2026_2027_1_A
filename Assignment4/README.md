# Assignment 4 

**Student:** Semigabo Irakoze Klevis | **ID:** 27974
**Branch:** `27974_klevis_semigabo_assignment4`



### Why `fn_can_enroll` returns VARCHAR2 instead of BOOLEAN

1. **It has to explain itself.** A BOOLEAN can only say yes or no. The Registrar needs to know *why* a request was refused, and `pr_enroll_student` writes that reason into the log and into the message ('Rejected: COURSE FULL'). One VARCHAR2 return value carries both the decision and the reason.
2. **It has to work in SQL.** BOOLEAN is a PL/SQL type, not a SQL type (in Oracle versions before 23ai). A function that returns BOOLEAN can be called from PL/SQL, but putting it in a SELECT, for example `SELECT fn_can_enroll_bool(1001, 101) FROM dual`, fails with **ORA-06552 / ORA-06553: PLS-382: expression is of wrong type**, because the SQL engine has no BOOLEAN column type to put the result in. With VARCHAR2, script 02 can call `fn_can_enroll` on every row of a query, which is exactly what the Phase 1 proof query does.

### Other decisions

- **`pr_record_score` copies the IN score into a plain `NUMBER`.** An IN parameter cannot be passed to `pr_round_score` (which is IN OUT), so I work on a local copy. I declared the copy as plain `NUMBER` rather than `enrollments.score%TYPE`, because a column type like `NUMBER(5,2)` would raise a value error on a large value such as 1000 *before* the range check could reject it politely.
- **`pr_record_score` reads the old row with `MAX()`.** `SELECT MAX(score) ... WHERE enrollment_id = 9999` returns NULLs instead of raising `NO_DATA_FOUND`. That leaves the UPDATE followed by `SQL%ROWCOUNT = 0` to detect a missing enrollment, as the task requires, while still letting me log the old score when the row exists.
- **The range check runs before anything is changed** (R5), so a rejected score leaves the row exactly as it was.
- **`fn_can_enroll` blocks any existing row for the same pair, whatever its status.** `ENROLLMENTS` has `UNIQUE(student_id, course_id)`, so even a Dropped row would make the INSERT fail. Checking every status keeps the function's answer consistent with what the INSERT would do. `pr_enroll_student` also catches `DUP_VAL_ON_INDEX` as a safety net in case another session inserts the same pair between the check and the insert.
- **R4 reads the course level from the code, not from a list.** `REGEXP_SUBSTR(course_code, '[0-9]')` takes the first digit of the code (CS501 → 5), so no course ID is hardcoded.
- **`pr_recalculate_gpa` only updates and logs when the value really changes.** Recalculating a GPA that is already correct writes nothing, so the log only holds real changes and `pr_recalculate_all_gpas` can count changed vs unchanged correctly.
- **`pr_course_report` grades from the score, not from the stored `grade` column.** Some original rows were typed in by hand and their grade does not match their score; computing it with `fn_letter_grade` keeps the report consistent with R6. The department total line is written by a small local procedure (`print_dept_total`) so it is not copied in two places.
- **Script 05 records the highest `log_id` before the test** (in a bind variable) so the verification queries count only the rows written by this run, even if the log already had rows from earlier.
- **`%TYPE` everywhere a column value is held**, so the code keeps working if a column's size changes.



With the default threshold, every Active student with at least one graded course is recalculated, so every student who appeared in the Phase 0 GPA check is corrected (apart from any who are not Active, since the batch only loops over Active students). The changed count is larger than the Phase 0 list because Phase 0 only showed differences above 0.5, while the batch also fixes small differences. With `p_min_graded => 3`, students with only one or two graded courses are skipped, so both counts drop.







## Lessons learned

- **Parameter modes matter.** IN is read-only, OUT starts as NULL inside the procedure, IN OUT carries a value both ways. `pr_round_score` only makes sense as IN OUT, and I could not pass an IN parameter into it directly.
- **Named notation makes calls readable and safe** when a procedure has defaults in the middle of its list, for example `pr_recalculate_all_gpas(p_changed => v_c, p_unchanged => v_u)` skips the defaulted first parameter.
- **Functions that are called from SQL must not change data and must return SQL types.** That decided the VARCHAR2 return type.
- **Aggregates never raise `NO_DATA_FOUND`.** `AVG`, `COUNT` and `MAX` over zero rows return NULL (or 0), which made `fn_student_average` and the old-score lookup simpler.
- **Leaving COMMIT to the caller (R9) is what makes testing possible.** Because no object commits, a whole Registration Day can be run and then undone with one ROLLBACK.
- **Small reusable objects pay off.** Once `fn_seats_left` and `fn_letter_grade` existed, the enrollment check and the report needed almost no new logic.

## Challenges

- **Re-running the setup script.** A second run failed on CREATE TABLE because the table already existed. I added drop blocks with an exception handler so script 01 can run on both a fresh and an existing database.
- **Phase 3 test interference.** The second call to `pr_recalculate_all_gpas` reported zero changes because the first call had already fixed every GPA. A ROLLBACK between the two calls lets each one start from the original data.
- **Counting only this run's log rows.** The log could already contain rows from earlier scripts, so Script 05 saves the starting `log_id` and filters on it.
- **Large out-of-range scores.** Declaring the working copy with the column type made a score like 1000 crash with ORA-06502 before reaching the range check; switching to plain NUMBER fixed it.
- **The LEFT JOIN in the capacity query.** Filtering `status = 'Active'` in WHERE dropped the empty courses; moving it into the ON clause kept them.
