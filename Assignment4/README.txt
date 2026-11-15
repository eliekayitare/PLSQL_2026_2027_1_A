# Assignment 4 – Registrar Module

**Student:** Cyubahiro Ivan | **ID:** 28314
**Branch:** `28314_cyubahiro_ivan_assignment4`
**Database:** Oracle XE, pluggable database `XEPDB1`, user `LECTURER`




## 1. How the module is organised

Run the scripts in numeric order on a fresh lab database.

| Script | Phase | Contents |
|---|---|---|
| `01_setup_and_baseline.sql` | 0 | `REGISTRAR_LOG` table (with CHECK constraint on `action`), `REGISTRAR_LOG_SEQ`, three baseline queries |
| `02_functions.sql` | 1 | `fn_letter_grade`, `fn_student_name`, `fn_seats_left`, `fn_student_average`, `fn_can_enroll`, and a test SELECT |
| `03_procedures.sql` | 2 | `pr_log_action`, `pr_round_score`, `pr_enroll_student`, `pr_record_score`, `pr_recalculate_gpa`, and the 87.3 test block |
| `04_batch_and_reports.sql` | 3 | `pr_recalculate_all_gpas`, `pr_course_report` |
| `05_registration_day_test.sql` | 4 | Registration Day test, ends with `ROLLBACK` |

### Which object calls which

```
fn_seats_left      ──► fn_can_enroll ──► pr_enroll_student ──► pr_log_action
fn_student_name    ──────────────────────► pr_enroll_student
fn_letter_grade    ──► pr_record_score ──► pr_log_action
pr_round_score     ──► pr_record_score
fn_student_average ──► pr_recalculate_gpa ──► pr_log_action
pr_recalculate_gpa ──► pr_recalculate_all_gpas
fn_seats_left      ──► pr_course_report
```

### Where each rule is applied

| Rule | Object(s) |
|---|---|
| R1, R2, R3, R4 | `fn_can_enroll`, used by `pr_enroll_student` |
| R5 | `pr_round_score`, `pr_record_score` |
| R6 | `fn_letter_grade` |
| R7 | `fn_student_average`, `pr_recalculate_gpa` |
| R8 | `pr_log_action`, called by every procedure that changes data |
| R9 | No `COMMIT` or `ROLLBACK` in any function or procedure; only the test script rolls back |

---

## 2. Design decisions

- **Functions never change data.** They only run SELECTs, so they can be called from SQL (`SELECT fn_seats_left(course_id) FROM courses`). I proved this in the Phase 1 test SELECT.
- **One place for each piece of logic.** Logging goes only through `pr_log_action`, grades only through `fn_letter_grade`, seat counting only through `fn_seats_left`, and rounding only through `pr_round_score`.
- **Errors are reported, not raised.** Procedures return a text in an OUT parameter (`p_message`) or the old and new GPA (`p_old_gpa`, `p_new_gpa`). Only `NO_DATA_FOUND` handlers are used.
- **Functions return a safe default on "not found":** `fn_student_name` returns `'Unknown student'` and `fn_seats_left` returns `NULL`, as the assignment asks.
- **`fn_can_enroll` checks in a fixed order** (student found, active, course found, not already enrolled, seats, GPA) and returns at the first failure.

### Why `fn_can_enroll` returns VARCHAR2 instead of BOOLEAN

- SQL has no BOOLEAN data type. A PL/SQL function returning BOOLEAN cannot be used in a `SELECT` statement; Oracle rejects it with an error such as `ORA-06552: 

---

## 3. How to run

```sql
-- connected as LECTURER@XEPDB1
@01_setup_and_baseline.sql
@02_functions.sql
@03_procedures.sql
@04_batch_and_reports.sql
SET SERVEROUTPUT ON
@05_registration_day_test.sql
```

---

## 4. Testing process and results

| Phase | What I ran | What I saw |
|---|---|---|
| 0 | The three baseline queries | 15 courses in the capacity overview; 1 student in the GPA check (1050 Xander Morris, stored 3 vs calculated 3.62); 4 students waiting for grades (1001, 1003, 1007, 1009) |
| 1 | Compile script, then a SELECT with `fn_seats_left` and `fn_can_enroll(1001, course_id)` on 5 courses | All 5 functions compiled. 1001 gets `ALREADY ENROLLED` for CS101, CS201, CS202 and `OK` for CS301, CS302; seats 25, 21, 15, 24, 29 |
| 2 | Compile script, then a block with a variable holding 87.3 | All 5 procedures compiled; `Original: 87.3 \| Rounded: 87.5` |
| 3.1 | `pr_recalculate_all_gpas` with the default, then with `p_min_graded => 3` | Default: Changed=50, Unchanged=0. Named: Changed=0, Unchanged=6 |
| 3.2 | `pr_course_report('Computer Science')` | Report for CS101 to CS601 with seats, graded count, average and A–F counts |
| 4 | `05_registration_day_test.sql` | 13 of 15 tests matched; T3 and T14 differed (see below) |

### Phase 3.1 compared with the Phase 0 GPA check

The Phase 0 check found only one student whose stored GPA was more than 0.5 away from the R7 value. The default batch run changed 50 GPAs, because `pr_recalculate_gpa` updates any difference, however small. So most stored GPAs were slightly off the R7 value. The second run (`p_min_graded => 3`) changed nothing because the first run had already corrected the GPAs in that session; it considered the 6 students with at least 3 graded courses.

### Phase 4 results (details and screenshots are in the PDF)

| Test | Result |
|---|---|
| T1, T2, T4–T11 | Matched the expected messages |
| T3 |  Student 1016 was enrolled in CS601 instead of being rejected with `GPA TOO LOW` |
| T12, T13 | 3.8 -> 3.57 and 2.8 -> 3.05 (same as 3.80 and 2.80) |
| T14 |  `no rows selected`, because the Step 6 query ran after the `ROLLBACK` |
| T15 | 75 enrollments and 0 test rows in the log after the rollback |

---

## 5. Known problems found by my own testing

1. **R4 is not enforced (T3).** In `fn_can_enroll` the check `SUBSTR(v_code, 1, 1) = '5'` looks at the first character of the course code, which is a letter, so it never matches. The digits of the code must be read instead. Also, course 110 is CS601 (number 601), so the check must be written so that this course is covered, otherwise T3 still fails.
2. **Step 6 is in the wrong place (T14).** The REGISTRAR_LOG and USER_OBJECTS queries are after the block and the `ROLLBACK`. They must run inside the block before the rollback to show the counts per action.

---

## 6. Lessons learned

- A function that returns a clear text is more useful than one that returns TRUE/FALSE, and it is the only option when the function has to be used inside a SELECT.
- A test that ends with `ROLLBACK` is repeatable, but anything I want to show as evidence has to be queried before the rollback, or it will be empty. That is what happened with T14.
- A rule can pass "all the tests" and still be wrong if I do not check each expected message against the real output. Comparing every actual result with the expected table is how I found the R4 problem.
- Calling `pr_log_action`, `fn_seats_left` and the other helpers instead of repeating their logic keeps every procedure short and makes each rule live in one place.

## 7. Challenges faced

- Getting the order of the checks in `fn_can_enroll` right, so each of the seven requests returns the right reason.
- Seeing that the course report after the test shows CS601 with 17 seats instead of 18

---

## 8. Git workflow

- Cloned the class repository (no fork) and worked only on branch `28314_cyubahiro_ivan_assignment4`.
- All files are inside the `Assignment4/` folder, committed per phase; nothing was pushed to `main`.
