# AUCA Registrar Module — Assignment 4

**Course:** INSY 8311 – Database Development with PL/SQL
**Student:** AHISHAKIYE Levis
**Student ID:** 27972
**Branch:** `27972_levis_ahishakiye_assignment4`
**Database:** Oracle Database XE — `XEPDB1`, user `lecturer`

## 1. How the module is organised

The project is in the `Assignment4/` folder. There are five SQL scripts, one for each phase, and they must run in this order:

| Script | Phase | What it contains |
|---|---|---|
| `01_setup_and_baseline.sql` | 0 | The `REGISTRAR_LOG` table, its sequence, and the three baseline queries (capacity, GPA check, waiting for grades). |
| `02_functions.sql` | 1 | `fn_letter_grade`, `fn_student_name`, `fn_seats_left`, `fn_student_average`, `fn_can_enroll`, and SELECT statements that call them. |
| `03_procedures.sql` | 2 | `pr_log_action`, `pr_round_score`, `pr_enroll_student`, `pr_record_score`, `pr_recalculate_gpa`. |
| `04_batch_and_reports.sql` | 3 | `pr_recalculate_all_gpas` and `pr_course_report`, with their test calls. |
| `05_registration_day_test.sql` | 4 | The Registration Day integration test, ending with `ROLLBACK`. |

The order matters because each script uses objects created by the earlier ones: the procedures call the functions, the batch procedures call `pr_recalculate_gpa`, and the integration test uses everything. Script 01 drops `REGISTRAR_LOG` and its sequence only if they already exist, so it can be run again without the `ORA-00955` error that I had at the start.

## 2. Design decisions

- **`fn_can_enroll` returns `VARCHAR2`, not `BOOLEAN`.** The function must say *why* an enrollment is refused (`ALREADY ENROLLED`, `COURSE FULL`, `GPA TOO LOW`, and so on), and a BOOLEAN can only say true or false. It is also used in SQL statements. A SQL `SELECT` cannot use a PL/SQL `BOOLEAN`: if `fn_can_enroll` returned a BOOLEAN, calling it in a SELECT would fail with `ORA-00902: invalid datatype`, because the BOOLEAN type exists only inside PL/SQL. A text result can be selected, printed and passed to `pr_enroll_student`, which stores it in the log.
- **Functions never change data, and nothing COMMITs (R9).** The functions only read and calculate, so they can safely be called from SQL. The procedures never use `COMMIT` or `ROLLBACK`, so the caller decides whether to keep or undo the work. This is what lets the integration test finish with a `ROLLBACK`.
- **I reuse my own objects.** `fn_can_enroll` calls `fn_seats_left`, `pr_record_score` calls `pr_round_score` and `fn_letter_grade`, `pr_recalculate_gpa` calls `fn_student_average`, and every procedure that logs calls `pr_log_action`. This way each rule is written once and can be changed in one place.
- **`IN OUT` for `pr_round_score`, `OUT` for the messages.** `pr_round_score` receives a score and gives back the changed value in the same parameter (87.3 becomes 87.5), so `IN OUT` fits. `pr_enroll_student` and `pr_record_score` only need to send a result text back, so they use an `OUT` parameter `p_message`.
- **`SQL%ROWCOUNT` is checked directly after the `UPDATE`** in `pr_record_score`. It always refers to the most recent SQL statement, so a statement in between would give a wrong answer. A value of 0 means the enrollment ID does not exist.
- **Named notation for `pr_recalculate_all_gpas`.** The two `OUT` parameters come after the parameter with a default value, so I call it with `p_changed => ...` and `p_unchanged => ...`.

## 3. Testing and verification

I ran every script as `lecturer` in SQL Developer with **Run Script (F5)** and kept a screenshot of each output for the PDF report.

### Phase 0 — Setup and SQL baseline

- **Capacity overview:** 15 rows, one per course. `CS202` has the highest fill rate (10 of 25 seats, 40%) and `PSY101` the lowest (3 of 45 seats, 6.7%).
- **GPA check:** only student 1050, Xander Morris, appears. His stored GPA is 3.00, but his only graded score is 90.5 and 90.5 / 25 = 3.62, a difference of 0.62 which is more than 0.5.
- **Waiting for grades:** four students (1001 Alice Johnson, 1003 Carol White, 1007 Grace Wilson, 1009 Ivy Taylor), each with one ungraded course.
- The first time I ran the setup I got `ORA-00955` because the table and sequence already existed. I dropped both and ran it again, and I then added the "drop only if it exists" blocks to script 01.

### Phase 1 — Helper functions

All five functions compiled without errors. The SQL tests gave the expected results, for example `fn_student_name(9999)` returns `Unknown student`, `fn_seats_left(999)` returns `NULL`, and `fn_can_enroll(1016, 110)` returns `GPA TOO LOW` while `fn_can_enroll(1001, 110)` returns `OK`.

### Phase 2 — Core procedures

All five procedures compiled with no errors. The test block for `pr_round_score` printed `After call: 87.5` for the input 87.3. The other procedures are tested together in Phase 4.

### Phase 3 — Batch processing and reports

Both procedures compiled with no errors. I called `pr_recalculate_all_gpas` twice in one transaction, then used `ROLLBACK`:

| Call | Changed | Unchanged |
|---|---:|---:|
| Default (`p_min_graded = 1`) | 50 | 0 |
| Named (`p_min_graded => 3`) | 0 | 6 |

**Comparison with the Phase 0 GPA check.** Phase 0 showed only one student whose GPA differs by more than 0.5, but the first call changed 50 GPAs. The reason is that the batch procedure changes a GPA whenever it differs at all from the R7 value, even by 0.01, while Phase 0 only listed differences above 0.5. For example, student 1001 has a stored GPA of 3.80 but an average of 88.5, which gives 3.54 by R7. That is a difference of 0.26, so student 1001 was not in the Phase 0 list, but the batch still changed it. So almost all stored GPAs were slightly out of date, and only student 1050 was far out.

The second call (minimum 3 graded courses) reported 0 changed and 6 unchanged. The 6 students with at least three graded courses had already been recalculated by the first call in the same transaction, so their GPAs were already correct. This is not the result I would get on the original data, because I did not roll back between the two calls.

The course reports worked in all three notations. In my screenshots, Computer Science has 10 courses and 54 graded scores with an average of 84.79, English has 1 course and 3 graded scores with an average of 93, and all departments together have 15 courses and 71 graded scores with an average of 85.1.

### Phase 4 — Registration Day integration test

| Test | Actual result |
|---|---|
| T1 | Enrolled: Jack Anderson in CS202 |
| T2 | Rejected: ALREADY ENROLLED |
| T3 | Rejected: GPA TOO LOW |
| T4 | Rejected: STUDENT NOT ACTIVE |
| T5 | Rejected: COURSE FULL |
| T6 | Rejected: STUDENT NOT FOUND |
| T7 | Rejected: COURSE NOT FOUND |
| T8 | Score saved: 87.5 (B) |
| T9 | Score saved: 91 (A) |
| T10 | Rejected: score must be between 0 and 100, score unchanged |
| T11 | Rejected: enrollment not found |
| T12 | GPA 1001: 3.8 -> 3.57 |
| T13 | GPA 1010: 2.8 -> 3.05 |
| T14 | ENROLL 1, ENROLL_REJECTED 6, GPA_UPDATE 2, SCORE 2, SCORE_REJECTED 2 |
| T15 | 75 enrollments and 0 log rows after `ROLLBACK` |

All results match the expected results, so there is nothing to explain except two points:

- In the Computer Science report inside this test, `CS202` shows 10 graded scores and the total is 56 (instead of 8 and 54 in Phase 3). This is because T8 and T9 saved new scores before the report ran, and the report sees uncommitted changes in the same transaction.
- The `USER_OBJECTS` query lists 18 objects, not only mine. My module has 5 functions and 7 procedures (12 objects). The other six (for example `FN_SALARY_CATEGORY` and `PROC_SWAP_NUMBERS`) come from earlier assignments in the same schema. All 18 are `VALID`.

After the `ROLLBACK`, the enrollment count was 75 and `REGISTRAR_LOG` had 0 rows, which shows that the test left no data behind.

## 4. Lessons learned

I learned how to build a small module out of functions and procedures that call each other, and how the parameter modes `IN`, `OUT` and `IN OUT` are used. I learned that functions used in SQL must not change data and that a BOOLEAN cannot be returned to a SELECT. I also learned why the procedures must not commit: because they do not, my test could change data, check the log, and then undo everything with one `ROLLBACK`. Finally, I practised cursors (a FOR loop for the batch and an outer and inner explicit cursor for the report) and testing each object alone before testing them together.

## 5. Challenges faced

- **`ORA-00955` when running the setup again.** The table and sequence already existed. I dropped them, and then made script 01 drop them safely only if they exist.
- **Useful rejection reasons.** At first I thought of a BOOLEAN for `fn_can_enroll`, but that could not tell the registrar why an enrollment was refused, so I returned `VARCHAR2`.
- **Calling a procedure with `OUT` parameters after a default.** I had to use named notation for `pr_recalculate_all_gpas`.
- **Understanding the batch numbers.** The 0 changed and 6 unchanged result of the second call looked wrong at first. I understood it after remembering that both calls run in the same transaction.
- **Keeping the data clean.** I used `ROLLBACK` after the batch test and at the end of the integration test, and I checked the counts (75 enrollments, 0 log rows) to be sure.

## 6. How to run the project

1. Open Oracle SQL Developer and connect to `XEPDB1` as the `lecturer` user.
2. Run the scripts in order with **Run Script (F5)**: `01_setup_and_baseline.sql`, `02_functions.sql`, `03_procedures.sql`, `04_batch_and_reports.sql`, `05_registration_day_test.sql`.
3. Make sure `SET SERVEROUTPUT ON` is active so the `DBMS_OUTPUT` messages are shown.
4. Run script 05 in one session and do not `COMMIT`. The final `ROLLBACK` restores the data, so it can be run again.
