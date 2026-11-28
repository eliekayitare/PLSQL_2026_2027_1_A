# Guarding the Registrar Data - Triggers (INSY 8311, Assignment 6)

**Author:** Irakoze Nicole Promesse | **ID:** 29185
**Branch:** 29185_Irakoze_Nicole_Promesse_assignment6
**Database:** Oracle XEPDB1, user `lecturer`

> Status: all phases (0 to 5) done.

The Registrar Module of Assignments 4 and 5 only protects the data when people use it. This project moves
the rules into the database with triggers, so they hold even when someone changes `ENROLLMENTS` or
`STUDENTS` with plain SQL. The triggers use `reg_util_pkg` and `report_pkg` from Assignment 5 and a new package,
`trg_support_pkg`.

---

## Files

| File | Phase | Content |
|---|---|---|
| `01_setup_and_baseline.sql` | 0 | `ENROLLMENT_AUDIT` and its sequence, SQL baseline |
| `02_trg_support_pkg.sql` | 1 | `trg_support_pkg`: error codes, `raise_error`, maintenance mode |
| `03_validation_triggers.sql` | 2 | `trg_students_validate`, `trg_enrollments_before_insert`, `trg_enrollments_score`, `trg_courses_protect` |
| `04_audit_cascade_triggers.sql` | 3 | `trg_enrollments_audit`, `trg_students_status_cascade`, `trg_enrollments_capacity`, `trg_enrollments_maintenance`, README question 1 |
| `05_report_pkg_audit.sql` | 4 | `report_pkg` with the new `audit_report` |
| `06_go_live_test.sql` | 5 | Go-Live test G1 to G18 |
| `07_trigger_management.sql` | 5 | Script for the database administrator |
| `29185_Irakoze_Nicole_Promesse_assignment6.pdf` | - | The report with the code and the screenshots |

## How the triggers work together

| Rule | Trigger | Error | Tested by |
|---|---|---|---|
| R1 student data | `trg_students_validate` | -20101 | G2, G3, G4 |
| R2 enrollment defaults | `trg_enrollments_before_insert` | - | G5 |
| R3 only Active students | `trg_enrollments_before_insert` | -20102 | G8 |
| R4 capacity | `trg_enrollments_capacity` (statement) | -20103 | G10, question 1 |
| R5 score and grade | `trg_enrollments_score` | -20104 | G1, G12, G13 |
| R6 grade not alone | `trg_enrollments_score` | -20105 | G14 |
| R7 audit | `trg_enrollments_audit` | - | Phase 3 part B, G17, `audit_report` |
| R8 cascade Dropped | `trg_students_status_cascade` | - | G7 |
| R9 course protection | `trg_courses_protect` | -20106 / -20107 | G9, G11, G15 |
| R10 maintenance mode | `trg_enrollments_maintenance` (statement) | -20108 | G16 |
| R11 500-level GPA | `trg_enrollments_before_insert` | -20109 | G6 |

**Order of the triggers for `INSERT INTO enrollments`**
1. BEFORE STATEMENT: `trg_enrollments_maintenance` (once per statement; rejects while maintenance mode is on).
2. BEFORE EACH ROW: `trg_enrollments_before_insert` and `trg_enrollments_score`. Their order is not defined and does not matter, because they work on different columns.
3. The row is inserted and the constraints are checked.
4. AFTER EACH ROW: `trg_enrollments_audit` writes the audit row.
5. AFTER STATEMENT: `trg_enrollments_capacity` checks all courses once, when all rows are in. An error here undoes the whole statement, including its audit rows.

**A change of the status of a student starts a chain.** `trg_students_validate` (BEFORE ROW) checks the status, `trg_students_status_cascade` (AFTER ROW) sets the Active enrollments to Dropped,
and that update fires `trg_enrollments_maintenance`, `trg_enrollments_audit` (one `U` row per enrollment) and `trg_enrollments_capacity`. This is why the audit report of G7 shows the status change of enrollment 59.

---

## Phase 0 - Setup and SQL Baseline

**Script:** `01_setup_and_baseline.sql`

### 0.1 The audit table

The script creates `ENROLLMENT_AUDIT` and the sequence `ENROLLMENT_AUDIT_SEQ`. Every INSERT, UPDATE and DELETE on
`ENROLLMENTS` will write one row here (rule R7, Phase 3).

| Column | Type | Note |
|---|---|---|
| `audit_id` | `NUMBER` | Primary key, filled from `ENROLLMENT_AUDIT_SEQ` |
| `enrollment_id`, `student_id`, `course_id` | `NUMBER` | Same type as in `ENROLLMENTS` |
| `action` | `CHAR(1)` | `NOT NULL`, only `'I'`, `'U'` or `'D'` (check constraint) |
| `old_status`, `new_status` | `VARCHAR2(20)` | Same type as `ENROLLMENTS.status` |
| `old_score`, `new_score` | `NUMBER(5,2)` | Same type as `ENROLLMENTS.score` |
| `old_grade`, `new_grade` | `VARCHAR2(2)` | Same type as `ENROLLMENTS.grade` |
| `changed_by` | `VARCHAR2(30)` | Default `USER` |
| `changed_at` | `TIMESTAMP` | Default `SYSTIMESTAMP` |

**Design decisions**
- The types of the copied columns are read from `USER_TAB_COLUMNS` by a small local function, so the audit
  columns always match `ENROLLMENTS` and no type is typed by hand.
- The script checks `USER_TABLES` and `USER_SEQUENCES` first and creates each object only if it is missing,
  so it can be run twice without an error.
- The audit table has no foreign keys. The audit row of a deleted enrollment (action `D`) has to stay in the
  table after the enrollment, and possibly its student or course, is gone.
- The sequence uses `NOCACHE`, so the audit numbers follow the order of the changes without gaps from the cache.

### 0.2 SQL baseline

Three plain SQL queries, run before any trigger exists. They are run again at the end of the project in
`07_trigger_management.sql`.

| Query | Rows returned | Result |
|---|---|---|
| 0.2a Grade mismatches | **13** | 13 graded enrollments store a grade that is not the one given by rule R5 |
| 0.2b Capacity check | **0** | No course has more Active enrollments than `max_students` (an empty result is a valid answer) |
| 0.2c Formatting check | **0** | Every e-mail is in lower case and every name is in proper case |

- **0.2a** calculates the correct grade with a `CASE` expression from the score and shows the enrollments where it differs from
  the stored grade. In all 13 rows the stored grade is one letter higher than the correct grade (for example score 88
  with grade A instead of B, score 78.5 with grade B instead of C). The enrollments are 2, 14, 16, 24, 31, 35, 43, 47, 53,
  62, 68, 69 and 73.
- **0.2b** uses `GROUP BY` and `HAVING` on the Active enrollments of each course.
- **0.2c** compares the e-mail with `LOWER` and the names with `INITCAP`.

Only the grades are dirty. Test G1 of the Go-Live test (`UPDATE enrollments SET score = score`) will make the score trigger recalculate every
grade, and the 0.2a query must then return 0 rows.

**Data note.** My database holds **70 enrollments, 50 students and 15 courses**. The Go-Live test table of the assignment is written for
75 enrollments, so the tests that count rows (G1, G17 and G18) will show different numbers on my database. Each difference is explained
in the Phase 5 report, and the rules themselves are tested in the same way.

---

## Phase 1 - trg_support_pkg

**Script:** `02_trg_support_pkg.sql`

`trg_support_pkg` keeps the error codes, the error messages and the maintenance-mode flag in one place. Every trigger will raise its
errors through it, so all messages have the same format and no trigger types an error number.

| Element | Public / private | Purpose |
|---|---|---|
| `c_err_invalid_student` (-20101), `c_err_student_not_active` (-20102), `c_err_course_full` (-20103), `c_err_invalid_score` (-20104), `c_err_grade_change` (-20105), `c_err_course_in_use` (-20106), `c_err_capacity_too_low` (-20107), `c_err_maintenance_mode` (-20108), `c_err_gpa_too_low` (-20109) | Public | One `PLS_INTEGER` constant per rule error |
| `raise_error(p_code, p_detail DEFAULT NULL)` | Public | Calls `RAISE_APPLICATION_ERROR` with the standard text of the code, followed by `: ` and the detail |
| `set_maintenance_mode(p_on BOOLEAN)` | Public | The only way to switch maintenance mode on or off (rule R10) |
| `is_maintenance_mode` | Public | Returns `TRUE` while the mode is on; used by the statement trigger of Phase 3 |
| `error_text(p_code)` | Private | Returns the standard text of each code |
| `v_maintenance` | Private | The flag, initialised to `FALSE` |

**Design decisions**
- `error_text` is private because only `raise_error` needs it, and the texts of all errors must stay in one place.
- The flag is a private variable of the body, so nobody can set it directly. Changing it always goes through `set_maintenance_mode`, which treats a `NULL` as `FALSE`.
- Oracle puts `ORA-20103: ` in front of the message, so `raise_error(c_err_course_full, 'CS202 has 25 of 25 seats taken')` gives
  `ORA-20103: Course is full: CS202 has 25 of 25 seats taken`.
- The package has no `COMMIT` or `ROLLBACK` and uses no table, so a trigger can call it safely.
- The flag lives in the memory of the session, like the counters of `registrar_pkg` in Assignment 5. Switching it on in one session does not affect the other sessions.

**Dependencies:** `trg_support_pkg` uses no other package. The triggers of Phases 2 and 3 use it.

**Test results**
- The specification and the body compiled with `No errors.` and both are `VALID`.
- `raise_error` was called with two codes, each in its own inner block: `c_err_course_full` gave `SQLCODE -20103 - PASS` with the message
  `ORA-20103: Course is full: CS202 has 25 of 25 seats taken`, and `c_err_invalid_score` gave `SQLCODE -20104 - PASS` with the message `ORA-20104: Invalid score`.
- The maintenance flag was `OFF` at the start, `ON` after `set_maintenance_mode(TRUE)` and `OFF` after `set_maintenance_mode(FALSE)`.
- The query that calls `reg_util_pkg.letter_grade` and `round_score` ran without an error. Its result row is wider than the screenshot, so its values are not visible
  there; both functions were tested in Assignment 5 and the triggers will use them in Phase 2.

## Phase 2 - Validation triggers

**Script:** `03_validation_triggers.sql`

Four BEFORE row-level triggers clean and check the data before it is written. All errors go through `trg_support_pkg.raise_error` with a constant,
and no trigger contains a `COMMIT` or a `ROLLBACK`. Each trigger starts with a comment header (purpose, table, timing, level, events, rules, author).

| Trigger | Table and events | Rules | What it does |
|---|---|---|---|
| `trg_students_validate` | `STUDENTS`, INSERT OR UPDATE | R1 | `INITCAP` on the names (after `TRIM`), `LOWER` on the e-mail, missing status becomes Active; rejects a status outside Active, Inactive, Suspended, Graduated and an e-mail without `@` and a dot after it (-20101) |
| `trg_enrollments_before_insert` | `ENROLLMENTS`, INSERT | R2, R3, R11 | Date defaults to `SYSDATE`, status to Active; rejects a student who is not Active (-20102) and a 500-level course for a GPA below 3.0 (-20109) |
| `trg_enrollments_score` | `ENROLLMENTS`, INSERT OR UPDATE OF score, grade | R5, R6 | Rejects a score outside 0 to 100 (-20104), rounds it to 0.5, derives the grade; rejects a change of the grade alone (-20105) |
| `trg_courses_protect` | `COURSES`, DELETE OR UPDATE OF max_students | R9 | Rejects the delete of a course with enrollments (-20106) and a capacity below the number of Active enrollments (-20107) |

**Design decisions**
- A row-level trigger may not read or change its own table (ORA-04091). The two `ENROLLMENTS` triggers read only `STUDENTS` and `COURSES`; `trg_courses_protect` reads `ENROLLMENTS`.
- The student status, the GPA and the course code are read with one query. If the student or the course does not exist, the query finds nothing and the foreign keys reject the row.
- The 500-level test takes the number from the course code with `REGEXP_SUBSTR` and compares it with `reg_constants_pkg.c_advanced_level`; 500 and 3.0 are never typed in the trigger.
- `UPDATING('GRADE') AND NOT UPDATING('SCORE')` tells a change of the grade alone from a change of the score. The grade is always derived from the score with `reg_util_pkg.letter_grade`, and the score is rounded with `reg_util_pkg.round_score`.
- `trg_enrollments_before_insert` and `trg_enrollments_score` both fire BEFORE INSERT on `ENROLLMENTS`. Their order is not defined and does not matter, because they use different columns.

**Dependencies:** `trg_support_pkg` (Phase 1), `reg_constants_pkg` and `reg_util_pkg` (Assignment 5).

**Test results** (plain SQL, uncommitted, undone by one `ROLLBACK` at the end of part C)

| Test | Rule | Result |
|---|---|---|
| Compile | - | All four triggers compiled, `No errors.` four times, `ENABLED` in `USER_TRIGGERS` |
| G2 | R1 | `' jane '`, `' DOE'`, `'Jane.Doe@Email.com'` stored as Jane, Doe, jane.doe@email.com, status Active |
| G3 | R1 | PASS, ORA-20101, e-mail jane.doe-at-email is not valid |
| G4 | R1 | PASS, ORA-20101, status Expelled is not allowed |
| G5 | R2 | Enrollment 76 got today's date and status Active |
| G6 | R11 | PASS, ORA-20109, CS501 needs a GPA of at least 3, the student has 2.7 |
| G8 | R3 | PASS, ORA-20102, student 1049 has status Suspended |
| G12 | R5 | Score 87.3 became 87.5, grade B |
| G13 | R5 | PASS, ORA-20104, score 105 is not between 0 and 100 |
| G14 | R6 | PASS, ORA-20105, enrollment 5: change the score instead |
| G15 | R9 | PASS, ORA-20106, CS101 still has 9 enrollment(s) |
| Rollback | - | 70 enrollments, 50 students, 35 seats for course 115, student 1049 Active |

The result lines of G1, G9 and G11 scrolled out of the two screenshots of part C (for G11 only the error stack of `trg_courses_protect` is visible).
They are repeated in the Go-Live test of Phase 5.

---

## Phase 3 - Audit, cascade and statement-level triggers

**Script:** `04_audit_cascade_triggers.sql`

| Trigger | Timing, level and events | Rules | What it does |
|---|---|---|---|
| `trg_enrollments_audit` | AFTER, ROW; INSERT OR UPDATE OR DELETE on `ENROLLMENTS` | R7 | One row in `ENROLLMENT_AUDIT` per changed enrollment: action `I`, `U` or `D`, old and new status, score and grade; user and time come from the table defaults |
| `trg_students_status_cascade` | AFTER, ROW, WHEN; UPDATE OF status on `STUDENTS` | R8 | Runs only when a student changes from Active to another status; sets the Active enrollments to Dropped and prints the number with `SQL%ROWCOUNT` |
| `trg_enrollments_capacity` | AFTER, STATEMENT; INSERT OR UPDATE OF status on `ENROLLMENTS` | R4 | One `GROUP BY` / `HAVING` query after the statement; a course with more Active enrollments than `max_students` raises -20103 and the whole statement is undone |
| `trg_enrollments_maintenance` | BEFORE, STATEMENT; INSERT OR UPDATE OR DELETE on `ENROLLMENTS` | R10 | Rejects the statement with -20108 while `trg_support_pkg.is_maintenance_mode` is TRUE |

**Design decisions**
- The audit trigger is AFTER ROW, so a change is audited only after the other triggers and the constraints accepted it. `INSERTING`, `UPDATING` and `DELETING` set the action, and `COALESCE(:NEW, :OLD)` finds the keys of a deleted row.
- A `WHEN` clause accepts only SQL, so the status literals are written there; the body of the cascade trigger uses `reg_constants_pkg.c_enroll_active`.
- The cascade updates `ENROLLMENTS`, so it fires the audit trigger (one `U` row per dropped enrollment) and the capacity trigger.
- The capacity check is statement level because `ENROLLMENTS` is no longer mutating there. The loop stops at the first course found, because `raise_error` ends the statement. The baseline (0.2b) found no course over capacity, so old rows are not blocked.
- The maintenance rule is about the statement, not a row: it is checked once, before any row is touched, and also when the statement would change no row.

**Dependencies:** `trg_support_pkg` (error codes, `is_maintenance_mode`), `reg_constants_pkg`, `ENROLLMENT_AUDIT` and `ENROLLMENT_AUDIT_SEQ` (Phase 0).

**Test results** (plain SQL, uncommitted, undone by `ROLLBACK`)

| Test | Rule | Result |
|---|---|---|
| Compile | - | All four triggers compiled, `No errors.` four times, `ENABLED` |
| Audit | R7 | Enrollment 76 inserted, updated (score 87.5, grade B) and deleted gave the rows `I`, `U`, `D`, all by `LECTURER`; the `D` row keeps the old values 87.5 and B |
| G7 | R8 | Student 1049 set to Suspended: `1 enrollment(s) set to Dropped` (enrollment 59, course 104); the audit table has the `U` row Active to Dropped |
| G10 | R4 | PASS, ORA-20103, ENG101 has 4 Active enrollments for 3 seats |
| G16 | R10 | PASS, ORA-20108, ENROLLMENTS cannot be changed now |
| Question 1, row trigger | R4 | ORA-04091: table LECTURER.ENROLLMENTS is mutating |
| Question 1, statement trigger | R4 | PASS, ORA-20103, ENG101 has 5 Active enrollments for 3 seats; 70 enrollments before and after |

The last query of part C (70 enrollments, 50 students, 35 seats, student 1049 Active, 0 audit rows) and the seats of course 115 after part D were below the visible area of the screenshots. The `ROLLBACK` is proved again in the Go-Live test of Phase 5.

### README question 1 - why does the capacity check need a statement-level trigger?

I first put the capacity check in a row-level BEFORE INSERT trigger on `ENROLLMENTS` (a temporary experiment trigger, dropped afterwards). It counted the Active enrollments of the course with a query on `ENROLLMENTS`.
A single-row `INSERT ... VALUES` passes, but an `INSERT ... SELECT` that inserts two students fails with
`ORA-04091: table LECTURER.ENROLLMENTS is mutating, trigger/function may not see it`.

**What it means.** While the statement runs, the table is half changed: some rows are inserted and others are not. A row-level trigger that reads the same table would see a different result
depending on how many rows are already in, so Oracle forbids it. A row trigger may not query or change the table it fires on.

**Why the statement-level trigger solves it.** A statement-level AFTER trigger runs once, after all rows of the statement are inserted. The table is then consistent and no longer mutating, so one
`GROUP BY` / `HAVING` query can count the final situation of every course. If a course has too many Active enrollments, `raise_error` stops the trigger and Oracle undoes the whole statement:
the same `INSERT ... SELECT` then fails with ORA-20103 and the table has 70 enrollments before and after. The count is also made once per statement and not once per row.

---

## Phase 4 - Audit report

**Script:** `05_report_pkg_audit.sql`

`report_pkg` from Assignment 5 is re-created (specification and body) with the new public procedure `audit_report`. The four Assignment 5 routines
(`tuition_for_credits`, `tuition_for_student`, `student_transcript`, `course_report`) are copied unchanged.

| Element | Description |
|---|---|
| `audit_report(p_since IN TIMESTAMP DEFAULT TRUNC(SYSTIMESTAMP))` | Without a parameter it reports the changes of today |
| Outer cursor `c_enr` | Explicit cursor (`OPEN`, `FETCH`, `CLOSE`) over the distinct enrollments that have audit rows since `p_since`, with the student name (`reg_util_pkg.student_name`) and the course code |
| Inner cursor `c_aud(p_enrollment_id)` | Cursor with a parameter, read with a cursor `FOR` loop, over the audit rows of that enrollment since `p_since`, in the order they happened (`ORDER BY audit_id`) |
| Output | A header `Enrollment id \| student \| course`, then one line per change: action, status, score and grade (old -> new), user and time |
| Totals | Inserts, updates and deletes are counted with a `CASE` inside the loop and printed at the end; when there is no audit row the report says so |

**Design decisions**
- The enrollments are read from `ENROLLMENT_AUDIT` and not from `ENROLLMENTS`, because the audit row keeps `student_id` and `course_id`, so a deleted enrollment can still be reported with its student and course.
- The course code comes from a scalar subquery with `NVL`, so a course that was removed later gives `?` instead of an error.
- Each line also shows the status (for example `Active -> Dropped`). The example of the assignment has only score and grade, but the cascade trigger R8 changes only the status, so its line would otherwise be empty.
- Both cursors use `p_since`, so they always cover the same period. The procedure only reads data and has no `COMMIT` or `ROLLBACK`.

**Dependencies:** `reg_constants_pkg` and `reg_util_pkg` (as before) and the table `ENROLLMENT_AUDIT` (Phase 0), filled by `trg_enrollments_audit` (Phase 3).

**Test results**

| Check | Result |
|---|---|
| Compile | `No errors.` twice; `REPORT_PKG` `PACKAGE` and `PACKAGE BODY` are `VALID` |
| Old routines | Tuition of student 1001 is RWF 2,100,000; the transcript of Alice Johnson shows GPA 3.80 and 14 credits; the course report of Computer Science prints (its last courses are below the visible area) |
| Enrollments 2 and 16 | `U` lines: enrollment 2 (Alice Johnson, CS201) score 88.0, grade A -> B; enrollment 16 (Henry Moore, CS101) score 78.5, grade B -> C |
| Enrollment 59 | `U` line from the cascade of student 1049: status Active -> Dropped (Willow Sanchez, CS301) |
| Enrollment 76 | `I`, `U` (score - -> 87.5, grade - -> B) and `D` (old score 87.5, old grade B), Jack Anderson, CS202 |
| Totals | `Reported: 1 insert(s), 4 update(s), 1 delete(s)` |
| Period without changes | `No audit rows since this time.` |
| After `ROLLBACK` | The report is empty; 70 enrollments, 0 audit rows, student 1049 Active |

The four updates are enrollments 2, 16, 59 (the cascade) and the update of enrollment 76. The line of enrollment 16 has the same content as the example of the assignment, with the status added.

---

## Phase 5 - Go-Live test and trigger management

**Scripts:** `06_go_live_test.sql` and `07_trigger_management.sql`

### 5.1 Go-Live test

The test uses plain `INSERT`, `UPDATE` and `DELETE`, so it proves that the rules hold when `registrar_pkg` is bypassed. Everything runs in one transaction and ends with a `ROLLBACK`.

**Design of the script**
- Each test G1 to G17 is in its own inner block. A test that expects an error has a `WHEN OTHERS` handler that passes `SQLCODE`, `SQLERRM` and the expected constant of `trg_support_pkg` to the local procedure `expect_error`, which prints `PASS` or `FAIL` and the first line of the message.
- The IDs that the test table does not give are found with SQL: the enrollment of G5 and G12 with `MAX(enrollment_id)`, the enrollment of G13 and G14 as the first graded enrollment whose grade is not A (otherwise the update of G14 would change nothing), and the enrollment of G16 as the last one.
- The state before the test is kept in bind variables, and G18 compares the data after the `ROLLBACK` with it, so no expected number is typed in the test.
- G17 counts the audit rows by action and compares the updates with the rows of G1 plus two (the cascade of G7 and the update of G12). `report_pkg.audit_report` is called before the end of the transaction. Maintenance mode is switched off again in the handler of G16.

**Before the test:** 70 enrollments, 50 students, 35 seats for course 115, 0 audit rows, 13 wrong grades.

| Test | Rule | Expected (assignment) | Actual result on my database |
|---|---|---|---|
| G1 | R5 | 71 rows updated, no wrong grade left | PASS - 66 rows updated, wrong grades left: 0 |
| G2 | R1 | Jane / Doe / jane.doe@email.com / Active | PASS - Jane / Doe / jane.doe@email.com / Active |
| G3 | R1 | -20101 | PASS - ORA-20101, e-mail jane.doe-at-email is not valid |
| G4 | R1 | -20101 | PASS - ORA-20101, status Expelled is not allowed |
| G5 | R2 | Today and Active | PASS - enrollment 76 dated 2026-11-28, Active |
| G6 | R11 | -20109 | PASS - ORA-20109, CS501 needs a GPA of at least 3, the student has 2.7 |
| G7 | R8 | 1 enrollment set to Dropped | PASS - 1 enrollment set to Dropped |
| G8 | R3 | -20102 | PASS - ORA-20102, student 1049 has status Suspended |
| G9 | R9 | Allowed (3 Active enrollments) | PASS - capacity 3 allowed, 3 Active enrollments |
| G10 | R4 | -20103, insert undone | PASS - ORA-20103, ENG101 has 4 Active enrollments for 3 seats; rows of this insert left: 0 |
| G11 | R9 | -20107 | PASS - ORA-20107, ENG101 has 3 Active enrollment(s), the new capacity is 2 |
| G12 | R5 | 87.5, grade B | PASS - stored as 87.5, grade B |
| G13 | R5 | -20104 | PASS - ORA-20104, score 105 is not between 0 and 100 |
| G14 | R6 | -20105 | PASS - ORA-20105, enrollment 2: change the score instead |
| G15 | R9 | -20106 | PASS - ORA-20106, CS101 still has 9 enrollment(s) |
| G16 | R10 | -20108 | PASS - ORA-20108, ENROLLMENTS cannot be changed now |
| G17 | R7 | I = 1, U = 73, D = 0 | PASS - I = 1, U = 68, D = 0 (expected on my data: 66 + 2 = 68) |
| G18 | - | 75 enrollments, 50 students, 35 seats, no audit rows | PASS - 70 enrollments, 50 students, 35 seats, 0 audit rows, 13 wrong grades again, student 1049 Active |

`report_pkg.audit_report` ended with `Reported: 1 insert(s), 68 update(s), 0 delete(s)`. Enrollment 59 has two `U` lines: the update of G1 and the status change Active -> Dropped of the cascade.

**Differences from the expected results.** My database holds 70 enrollments, not 75, and only 66 of them have a score, while the test table counts 71 graded enrollments among 75 (the same data difference as in Assignment 5). Three tests that count rows therefore show other numbers:
- **G1:** 66 rows are updated instead of 71. The check that matters, no wrong grade left, is 0 as expected (it was 13 before).
- **G17:** 68 updates instead of 73, built the same way: the 66 rows of G1, the dropped enrollment of the cascade and the update of G12 (66 + 2). The script compares with this sum and not with 73. Inserts (1) and deletes (0) are as expected.
- **G18:** 70 enrollments instead of 75, which is the number before the test, as the test has to prove.

All other tests have the expected result (G7 drops one enrollment and G9 finds 3 Active enrollments, as in the assignment). The enrollments of G13, G14 and G16 are chosen with SQL, so their IDs differ from the ones in the test table.

### 5.2 Trigger management

`07_trigger_management.sql` is the script for the database administrator. It starts with a `ROLLBACK` because `ALTER TRIGGER` is DDL (question 2).

| Check | Result |
|---|---|
| 7.1 List of the triggers | Eight triggers with table, type, event and status, all `ENABLED` |
| 7.2 `trg_enrollments_audit` disabled | `UPDATE enrollments SET score = score WHERE enrollment_id = 1` wrote **0** audit rows; then `ROLLBACK` |
| 7.2 Enabled again | The same update wrote **1** audit row; then `ROLLBACK` |
| 7.3 Status | The five packages, their bodies and the visible triggers are `VALID`; the last three triggers and the count query are below the visible area of the screenshot (the triggers were `ENABLED` in 7.1 and the audit trigger worked again in 7.2) |
| Baseline 0.2a / 0.2b / 0.2c | 13 rows / no rows / no rows, the same as in Phase 0 |

The data still has its 13 wrong grades, because the Go-Live test was rolled back. The first real update of the scores corrects them, since `trg_enrollments_score` recalculates the grade (test G1).

### README question 2 - what does it mean that ALTER TRIGGER is DDL?

In Oracle every DDL statement commits the current transaction before it runs and again after it succeeds. An `ALTER TRIGGER` in the middle of a session therefore makes all uncommitted changes of that session permanent, and a later `ROLLBACK` can no longer undo them.

The Go-Live test needs the opposite: all its changes must stay in one transaction, so that one `ROLLBACK` at the end returns the data to its original state. An `ALTER TRIGGER` inside the test would commit the test data half way and the proof of G18 would be wrong.
Trigger management is therefore a separate script. It starts with a `ROLLBACK`, so nothing is pending when the first DDL runs, and in 7.2 the test update is rolled back before the trigger is enabled again.

### README question 3 - which checks of `registrar_pkg` are now redundant?

The private function `can_enroll` of `registrar_pkg` (Assignment 5) checks, before `enroll_student` inserts, that the student is Active, that the course has a free seat and that a student of a 500-level course has a GPA of at least 3.0.
The triggers now make the same checks (R3 and R11 in `trg_enrollments_before_insert`, R4 in `trg_enrollments_capacity`), so for the protection of the data these three checks are redundant. The range and rounding checks of `record_score` are in the same situation as R5.

**I would keep them.** A trigger can only refuse a statement with an error. `enroll_student` does more: it returns a message of the form `Rejected: reason`, writes the rejection in `REGISTRAR_LOG`, counts it for the session summary, and never raises an error to its caller.
A trigger cannot write such a log row, because it may not commit and the failed statement is undone. If the checks were removed, a rejected enrollment would become an exception that the caller has to catch, and the log and the counters would be wrong.
The pre-check also avoids a failed `INSERT` for a case that is known in advance. The triggers stay as the safety net for every other way to change the data.

The cost is that each rule exists in two places. It is limited because both use the same constants of `reg_constants_pkg` and the same functions of `reg_util_pkg`, so a limit is changed once.
If the duplicates had to be reduced, I would remove them only where they add nothing, and keep those that give a message and a log entry.

(Question 1 is answered in Phase 3.)

---

## Lessons learned
- Reading the column types from the data dictionary keeps the audit table in step with the table it audits.
- Measuring the data before writing any trigger shows what the triggers have to fix: here only the grades are wrong, while the formatting and capacity are already clean.
- A package variable is the right place for a flag that only a procedure may change: because it is private, no other code can bypass `set_maintenance_mode`.
- Keeping every error text and code in one package gives all triggers the same message format, and the tests can compare `SQLCODE` with a constant instead of a number.
- Putting the rules in triggers keeps them in force for plain SQL too: the 87.3 score was rounded to 87.5 and graded B without any procedure being called.
- An audit table that keeps the keys of the student and the course lets a report describe even a deleted enrollment, and one explicit outer cursor with a parameterised inner cursor keeps the report in the order of the changes.
- Triggers keep the rules in force for plain SQL, so the Go-Live test could bypass `registrar_pkg` and every rule still held.
- Triggers fire other triggers (the cascade fires the audit and the capacity trigger), so the order must be understood and tested together.
- DDL commits, so trigger management has to stay out of a test that depends on a `ROLLBACK`.
- A rule that needs to count rows of the table being changed belongs in a statement-level trigger: at that level the table is consistent, and one error undoes the whole statement.
- An audit trigger placed AFTER the row is changed records only changes that were accepted, and a cascade is audited automatically because its updates fire the audit trigger too.
- Testing every error in its own block that compares `SQLCODE` with the package constant shows at once whether the right rule fired, and one final `ROLLBACK` leaves the data as it was.

## Challenges faced
- The grade mismatch list is longer than one screen, so the screenshot shows its end; the 13 enrollments are listed in the text.
- The result row of the `reg_util_pkg` check in Phase 1 is very wide, so the Script Output window shows only its column headers.
- The output of the Phase 2 tests is longer than one screen. Compile, part B and part C were each run as a script (F5) and captured in several screenshots; the lines of G1, G9 and G11 were not captured.
- A BEFORE row trigger may not query its own table, so each trigger reads only other tables.
- The database has 70 enrollments (66 graded) and not 75, so G1, G17 and G18 show other numbers; each difference is explained in Phase 5.
- The audit report of the Go-Live test is longer than one screen, so the screenshots show its start, its middle and its end. The last three triggers and the counts of 7.3 are below the visible area.
- Re-creating `report_pkg` means the four Assignment 5 routines had to stay exactly as they were, so Part B of the Phase 4 test runs them again.
- Phase 3 needed several runs: compile, audit, cascade, and the ORA-04091 experiment. The experiment trigger is created and dropped in the script, so the final set of triggers stays clean.
- The final check query of part C and the course 115 seats of part D are below the visible area of the screenshots; the same rollback is proved in Phase 5.