# AUCA Registrar Module (Assignment 4, INSY 8311)

Author: Shema Remy | ID: 29059

A set of standalone stored functions and procedures that the Registrar's Office calls
instead of editing the tables by hand. Every rule (R1 to R9) is applied inside the database
and every change is written to `REGISTRAR_LOG`.

## 1. How the module is organised

| Script | Phase | Content |
|---|---|---|
| `01_setup_and_baseline.sql` | 0 | `REGISTRAR_LOG` table, `REGISTRAR_LOG_SEQ`, three baseline SQL queries |
| `02_functions.sql` | 1 | `fn_letter_grade`, `fn_student_name`, `fn_seats_left`, `fn_student_average`, `fn_can_enroll` and SQL proof queries |
| `03_procedures.sql` | 2 | `pr_log_action`, `pr_round_score`, `pr_enroll_student`, `pr_record_score`, `pr_recalculate_gpa` |
| `04_batch_and_reports.sql` | 3 | `pr_recalculate_all_gpas`, `pr_course_report` and their tests |
| `05_registration_day_test.sql` | 4 | Registration Day integration test, ends with `ROLLBACK` |

Run the scripts in numeric order. Dependencies between objects:

fn_seats_left --> fn_can_enroll --> pr_enroll_student --> pr_log_action
fn_letter_grade, pr_round_score --> pr_record_score ----> pr_log_action
fn_student_average --> pr_recalculate_gpa --> pr_log_action
pr_recalculate_gpa --> pr_recalculate_all_gpas
fn_seats_left, fn_letter_grade --> pr_course_report


Functions never change data (so they can be used in SQL). Procedures change data and log it,
but none of them issues COMMIT or ROLLBACK (R9): the caller decides.

## 2. Design decisions

* **`fn_can_enroll` returns VARCHAR2, not BOOLEAN.** The function must say *why* an enrollment
  fails, and that reason is logged and shown to the user; a BOOLEAN can only say yes or no.
  A BOOLEAN is also a PL/SQL-only type in Oracle versions before 23ai: calling such a function
  in a `SELECT` fails with `ORA-06552` / `PLS-00382: expression is of wrong type`, so it could
  not be tested with `SELECT ... FROM students`. A VARCHAR2 works in SQL and in PL/SQL.
* **NULL GPA is treated as 0** in R4, so a student without a GPA cannot enter a 500-level course.
* **R2 counts any existing enrollment row** for the student and course, not only Active ones.
* **Check order** in `fn_can_enroll` follows the specification exactly, and the capacity check
  reuses `fn_seats_left` (no duplicated logic).
* **`pr_record_score` reads old values first** with `MAX(...)` aggregates (they return NULL instead
  of raising `NO_DATA_FOUND`), so the log can store the old and new score. A missing enrollment is
  still detected with `SQL%ROWCOUNT`, as required.
* **Rounding to 0.5** is `ROUND(score * 2) / 2`, so 87.3 becomes 87.5 and 91.2 becomes 91.
* **GPA** is computed from `fn_student_average` (already rounded to 2 decimals), divided by 25,
  rounded to 2 decimals and capped with `LEAST(..., 4)`. Because of this double rounding it can
  in rare cases differ by 0.01 from the unrounded Phase 0 query.
* **`pr_course_report`** counts Active enrollments only, consistent with the capacity rule, and
  counts the grade distribution with a `CASE` statement on `fn_letter_grade`.
* **Phase 3 tests roll back** after each call, so Phase 4 starts from the original data and its
  expected GPA changes (3.80 -> 3.57 and 2.80 -> 3.05) are still visible.
* **Logging**: `pr_log_action` writes `USER` and `SYSDATE` explicitly (R8). A rejected score for an
  unknown enrollment is logged with NULL student and course because they cannot be known.

## 3. Phase 3 comparison with the Phase 0 GPA check

* Phase 0 GPA check returned: 1 student (1050, stored 3.00, R7 value 3.62).
* `pr_recalculate_all_gpas` (default): changed = 1, unchanged = 49
* `pr_recalculate_all_gpas(p_min_graded => 3)`: changed = 1, unchanged = 19
* Explanation: the Phase 0 query only shows differences larger than 0.5, while the procedure
  updates every stored GPA that is different at all, so "changed" is expected to be larger.
  With `p_min_graded => 3` fewer students qualify, so both numbers drop.

## 4. Lessons learned

* Reusing small functions (`fn_seats_left`, `fn_letter_grade`) keeps rules in one place.
* Parameter modes matter: `IN OUT` for rounding, `OUT` for messages and GPAs.
* Leaving COMMIT/ROLLBACK to the caller makes the module easy to test and re-run.
* Named notation is needed when an optional parameter is skipped but later OUT parameters are used.

## 5. Challenges faced

* Getting the exact message formats (`Score saved: 91 (A)` without `.0`).
* Handling an unknown enrollment ID while still logging old and new scores.
* Keeping Phase 3 and Phase 4 repeatable without polluting the data (rollbacks).
* Avoiding a division by zero and missing courses in the capacity query (LEFT JOIN and NULLIF).

## 6. Git

Branch: `29059_shema_remy_assignment4`. Work is pushed to this branch only, never to `main`.