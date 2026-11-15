# INSY 8311 - Assignment 4: Registrar Module

**Author:** Rugema Bill Gates | ID: 28293

A set of stored functions and procedures on the XEPDB1 `lecturer` schema. Staff call
these objects instead of editing the tables by hand, and every change is recorded in a
log table (`REGISTRAR_LOG`).

## Files

| File | Phase | What it contains |
|------|-------|------------------|
| `01_setup_and_baseline.sql` | 0 | `REGISTRAR_LOG` table, `REGISTRAR_LOG_SEQ`, three baseline queries |
| `02_functions.sql` | 1 | `fn_letter_grade`, `fn_student_name`, `fn_seats_left`, `fn_student_average`, `fn_can_enroll`, and a SELECT that calls them |
| `03_procedures.sql` | 2 | `pr_log_action`, `pr_round_score`, `pr_enroll_student`, `pr_record_score`, `pr_recalculate_gpa` |
| `04_batch_and_reports.sql` | 3 | `pr_recalculate_all_gpas`, `pr_course_report` and their test calls |
| `05_registration_day_test.sql` | 4 | The Registration Day integration test (ends with ROLLBACK) |

## How to run

1. Connect to XEPDB1 as `lecturer` on a freshly installed lab database (75 enrollments).
2. In SQL Developer open **View > DBMS Output** and add your connection, otherwise nothing prints.
3. Run the scripts in number order, `01` to `05`. Open each file and run it with **F5** (Run Script).
4. Run `01` only once. It creates a table and a sequence, so a second run gives "name is already used" errors.
5. `02` to `05` use `CREATE OR REPLACE`, so they can be run again.
6. Check that every object compiled. Run `show errors;` if one says "compiled with errors".

`05` can be run as many times as you like. It changes data inside one transaction and ends
with `ROLLBACK`, so the database is back to 75 enrollments and an empty log afterwards.

## Rules the module follows

| Rule | Where it is applied |
|------|---------------------|
| R1 only Active students enroll | `fn_can_enroll` |
| R2 no double enrollment | `fn_can_enroll` |
| R3 no more than `max_students` Active enrollments | `fn_seats_left`, `fn_can_enroll` |
| R4 500-level courses need GPA 3.0 or more | `fn_can_enroll` |
| R5 score between 0 and 100, rounded to the nearest 0.5 | `pr_round_score`, `pr_record_score` |
| R6 letter grades | `fn_letter_grade` |
| R7 GPA recalculation | `pr_recalculate_gpa` |
| R8 every change is logged | `pr_log_action`, used by every other procedure |
| R9 no COMMIT or ROLLBACK in procedures, functions change no data | all objects |

**R7 as implemented:** the new GPA is the average of the student's graded scores
(`fn_student_average`) divided by 25 and rounded to 2 decimals. For example, an average of
89.125 gives 3.57.

## Design notes

- **Reuse, not copy.** `fn_can_enroll` calls `fn_seats_left`. `pr_enroll_student` calls
  `fn_can_enroll`, `fn_student_name` and `pr_log_action`. `pr_record_score` calls
  `pr_round_score` and `fn_letter_grade`. `pr_recalculate_gpa` calls `fn_student_average`.
  `pr_course_report` calls `fn_seats_left` and `fn_letter_grade`.
- **Order of checks in `fn_can_enroll`.** The function returns the first rule that fails, in the
  order the task lists them, so a request that breaks several rules always gets the same answer.
- **`pr_record_score` and a missing enrollment.** The procedure first looks up the student,
  course and old score for the log, then runs the UPDATE and uses `SQL%ROWCOUNT`. A count of 0 means
  the enrollment ID does not exist.
- **Tests that change data roll back.** `pr_recalculate_gpa` really updates `STUDENTS`. The test
  block in `04` therefore runs `ROLLBACK` after each call to `pr_recalculate_all_gpas`, so the
  default call and the `p_min_graded => 3` call start from the same data. The ROLLBACK is in the
  test block, not in the procedure, to respect R9.
- **`pr_course_report`** uses an explicit outer cursor (OPEN, FETCH, CLOSE) over the courses and
  an inner cursor with the parameter `p_course_id`. The grade distribution is counted with a CASE
  inside the inner loop.

## Why `fn_can_enroll` returns VARCHAR2 and not BOOLEAN

There are two reasons.

1. **BOOLEAN does not exist in SQL.** In the Oracle versions that have no SQL BOOLEAN type
   (everything before 23ai), BOOLEAN is a PL/SQL data type only. A function that returns BOOLEAN
   can be called from other PL/SQL code, but not from a SQL statement. If you try
   `SELECT fn_can_enroll(1010, 103) FROM dual` on a BOOLEAN function, Oracle refuses with
   `ORA-06552: PL/SQL: Statement ignored` followed by `ORA-06553: PLS-382: expression is of wrong type`.
   Because the task wants the functions proved inside SELECT statements, a VARCHAR2 result is needed.
2. **A yes/no answer is not enough.** `fn_can_enroll` has to say why a request fails
   ('COURSE FULL', 'GPA TOO LOW', and so on). `pr_enroll_student` writes that reason into the log and
   into its message. A BOOLEAN can only say TRUE or FALSE, so the reason would be lost.

## GPA check compared with `pr_recalculate_all_gpas`

The Phase 0 GPA check lists the students whose stored GPA differs from the R7 value by more than
0.5. `pr_recalculate_all_gpas` updates every Active student who has enough graded courses whose
stored GPA differs from the R7 value at all, however small the difference.

- Phase 0 GPA check: **1 student** differs by more than 0.5 (student 1050, Xander Morris: stored GPA 3.00, R7 GPA 3.62).
- `pr_recalculate_all_gpas` with the default (`p_min_graded` = 1): **50 changed, 0 unchanged**.
- `pr_recalculate_all_gpas(p_min_graded => 3)`: **6 changed, 0 unchanged**.

The procedure changed 50 students while the Phase 0 check found only 1 because they measure different
things. Phase 0 only reports gaps larger than 0.5. The procedure updates every processed student whose
stored GPA is different from the R7 value at all, however small the gap. In the install data none of the
50 stored GPAs equals its R7 value, so every processed student changed and "unchanged" is 0 in both calls.

The `p_min_graded => 3` call changed only 6 students because only students with at least three graded
courses are processed, and the other 44 are skipped (they are in neither count). Both calls were
rolled back by the test block, so the stored GPAs are still the original ones afterwards.

## Registration Day test

`05_registration_day_test.sql` runs the seven enrollment requests, the four score requests and the
two GPA recalculations, prints the Computer Science report, and checks the log and the status of
all objects. It then rolls back. The expected and actual results for T1 to T15 are in the PDF report.
