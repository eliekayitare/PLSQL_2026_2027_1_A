# Assignment 4 – The AUCA Registrar Module (INSY 8311)

**Author:** MUTAMU KEZA Belinda | **ID:** 28774 | **Branch:** 28774_belinda_mutamu_assignment4

A set of stored functions and procedures that the Registrar's Office calls instead of
editing tables by hand. The module enforces rules R1–R9, logs every action in
`REGISTRAR_LOG`, and is proven by a "Registration Day" test that rolls itself back.

## 1. How the module is organised

| File | Phase | Contents |
|---|---|---|
| `01_setup_and_baseline.sql` | 0 | `REGISTRAR_LOG` + `REGISTRAR_LOG_SEQ`, three baseline SQL queries |
| `02_functions.sql` | 1 | `fn_letter_grade`, `fn_student_name`, `fn_seats_left`, `fn_student_average`, `fn_can_enroll`, plus SELECTs that call them |
| `03_procedures.sql` | 2 | `pr_log_action`, `pr_round_score`, `pr_enroll_student`, `pr_record_score`, `pr_recalculate_gpa` |
| `04_batch_and_reports.sql` | 3 | `pr_recalculate_all_gpas`, `pr_course_report` (cursors) |
| `05_registration_day_test.sql` | 4 | Integration test T1–T15, ends with `ROLLBACK` |

Dependency layers (each layer only calls the one below it):

```
pr_course_report / pr_recalculate_all_gpas      (Phase 3)
pr_enroll_student / pr_record_score / pr_recalculate_gpa   (Phase 2)
pr_log_action, pr_round_score                   (Phase 2 helpers)
fn_can_enroll -> fn_seats_left; fn_letter_grade; fn_student_average; fn_student_name   (Phase 1)
```

Run the scripts in numeric order as `LECTURER` on `XEPDB1`.

## 2. Design decisions

- **Functions never change data.** They contain no DML, COMMIT or ROLLBACK, so they can be
  called from SELECT statements (verified in `02_functions.sql`).

- **R9 – procedures never COMMIT or ROLLBACK.** The caller decides. Only the test
  scripts issue `ROLLBACK`. Because the sequences are not transactional, rolled-back runs
  leave gaps in `enrollment_seq` and `registrar_log_seq`; this is expected.

- **Logging in one place.** Every procedure logs through `pr_log_action`; `logged_by` and
  `logged_at` come from the column defaults (`USER`, `SYSDATE`).

- **Reuse instead of duplication.** `fn_can_enroll` calls `fn_seats_left`;
  `pr_enroll_student` calls `fn_can_enroll`, `fn_student_name`, `pr_log_action`;
  `pr_record_score` calls `pr_round_score`, `fn_letter_grade`, `pr_log_action`;
  `pr_recalculate_gpa` calls `fn_student_average`; the batch procedure calls
  `pr_recalculate_gpa`; the report calls `fn_seats_left` and `fn_letter_grade`.

- **Why `fn_can_enroll` returns VARCHAR2, not BOOLEAN.**
  BOOLEAN is a PL/SQL type, not a SQL type in this database version, so a BOOLEAN function cannot
  be used in a SELECT. A VARCHAR2 also tells the caller *which* rule failed, which a
  TRUE/FALSE cannot. I tested this: a function `fn_bool_test RETURN BOOLEAN` compiled without problems, but
  `SELECT fn_bool_test FROM dual` failed with **ORA-00902: invalid datatype** (screenshot in the report).

- **Rule R4 detection.** The first digit in the course code is found with
  `REGEXP_SUBSTR(course_code, '[0-9]') = '5'` instead of hardcoding course IDs. The values 5
  and 3.0 are declared as constants. A student with a NULL GPA is treated as 0 for this check.

- **`SQL%ROWCOUNT` in `pr_record_score`.** The UPDATE itself detects a missing enrollment.
  A separate SELECT only fetches the old score and the student/course for the log; a missing row
  there is deliberately ignored.

- **Score formatting.** A small local function turns `91` into `'91'` and `0.5` into `'0.5'`,
  because plain `TO_CHAR` gives `'.5'`.

- **GPA recalculation.** `LEAST(ROUND(avg / 25, 2), 4)` where `avg` comes from
  `fn_student_average`. The UPDATE and the `GPA_UPDATE` log row happen only when the value changes.

- **Batch procedure.** `p_min_graded` has a default, so the OUT parameters must be passed by
  name to use it. Students below the minimum are skipped and counted in neither OUT value.

- **Report procedure.** Outer explicit cursor (OPEN/FETCH/CLOSE); inner cursor with parameter
  `c_enr(p_course_id)`; grade distribution counted by a `CASE` statement with an `ELSE NULL` branch
  (a CASE statement without ELSE raises an error on unmatched values).

- **Test repeatability.** Steps 1–6 of the Registration Day test run in a single transaction
  (no DDL, no COMMIT) and step 7 rolls back; I ran the script twice and got identical output.

## 3. Testing and results

- Registration Day table T1–T15: see the PDF report (the "Actual result" column is filled in from my output).

- Differences from the expected results: none in substance. All 15 results matched. For T10 and T11 my
  messages are more specific than the table's wording ("Rejected: score must be between 0 and 100",
  "Rejected: enrollment not found"); the score was left unchanged and `SCORE_REJECTED` was logged. In T8
  the new enrollment got ID 102, not 76, because sequences are not rolled back and earlier test runs had
  used values; the ID is looked up with SQL, so this has no effect. A second run gave identical results.


- Phase 0 GPA check vs. Phase 3 batch: the Phase 0 check listed only **one** student (1050, stored 3.00
  against an R7 value of 3.62), because it only shows differences larger than 0.5. The batch counts any
  change at all: the default call (`p_min_graded` = 1) gave **changed = 50, unchanged = 0**, and the named call
  (`p_min_graded => 3`) gave **changed = 6, unchanged = 0** (only the students with three graded courses).
  The stored GPAs were hand-entered approximations, so almost none equals the exact R7 value. Both calls were
  followed by `ROLLBACK`, and 1001 / 1010 still showed 3.80 / 2.80 afterwards.

- Run check: I ran the five scripts on `lecturer_xepdb1` (schema rebuilt from the install guide). Every
  compile check returned "no rows selected" from `USER_ERRORS` and all functions and procedures were `VALID`.
  `05_registration_day_test.sql` gave identical results on two consecutive runs.

## 4. Lessons learned

- Small reusable pieces pay off: every rule lives in one function or procedure, so `fn_can_enroll`,
  `pr_log_action` and the others are written once and reused everywhere.

- Functions that change no data can be called from SQL. BOOLEAN cannot: my own test failed with
  ORA-00902, which is why `fn_can_enroll` returns VARCHAR2 and also says *why* a request failed.

- Procedures must not COMMIT or ROLLBACK (R9). Letting the test script control the transaction made
  Registration Day repeatable, with identical output on every run.

- To skip a parameter that has a default, the later parameters must be passed by name.

- `SQL%ROWCOUNT` must be read right after the UPDATE, before any other statement runs.

- Always check which connection and schema a script runs in before pressing F5.

## 5. Challenges faced

- My first set of tables was in the SYSTEM schema, not in `lecturer`. I had to create `lecturer` in
  XEPDB1 (the first login failed with ORA-01017) and rebuild everything there.

- Rebuilding the data from the install guide left a hidden line break in two instructor names (CS301 and
  CS501). I noticed it in the course report output. It is cosmetic and affects no test result, so I left it.

- Keeping the data untouched: the Phase 4 results (3.80 to 3.57, 2.80 to 3.05) only work on the original
  data, so I never committed during testing and rolled back between the two batch calls.

- Sequences are not rolled back, so the new enrollment in the test got ID 102 and not 76. I look the ID up
  with SQL instead of typing it.

- Running the whole script (F5) instead of one statement (F9), and checking the connection dropdown first.
