# Assignment 6: Guarding the Registrar Data - Triggers
# Name: Cedrick Rukundo
# ID: 27946
# Course: Database Development with PL/SQL
# Branch: 27946_cedrick_rukundo_assignment6


## What this project is about

In Assignment 4 and 5 I built the Registrar Module with functions, procedures and packages. The module only protects the data when people use it. Someone can still open SQL Developer and run a plain `UPDATE` or `INSERT` on the tables, and none of my rules would be checked.

In this project I moved the important rules into the database with triggers. A trigger runs by itself on every INSERT, UPDATE and DELETE, so the rules hold even when someone bypasses the module. I also added a package `trg_support_pkg` for the error codes and the maintenance mode, a procedure `audit_report` in `report_pkg`, and a Go-Live test that attacks the tables with plain SQL.

## Files in the Assignment6 folder

| File | What is inside |
|---|---|
| 01_setup_and_baseline.sql | Table `ENROLLMENT_AUDIT` and its sequence, and the 3 baseline queries |
| 02_trg_support_pkg.sql | The package `trg_support_pkg` and its test |
| 03_validation_triggers.sql | The 4 BEFORE row triggers (Phase 2) and 12 tests |
| 04_audit_cascade_triggers.sql | The 4 audit, cascade and statement-level triggers (Phase 3) and tests |
| 05_report_pkg_audit.sql | `report_pkg` created again with the new `audit_report` |
| 06_go_live_test.sql | The Go-Live test G1 to G18, in plain SQL |
| 07_trigger_management.sql | The script for the administrator |
| README.md | This file |
| 27946_cedrick_rukundo_assignment6.pdf | The report with all the code and the screenshots |

To run everything, connect as `lecturer` in XEPDB1 and run the scripts in the order of their numbers (F5 in SQL Developer). Script 01 can be run again, but it drops my triggers, so after running it again I have to run 03 and 04 again (see challenge 1).

## The objects I created

| Object | Type | Table | Timing / level | Events | Rules |
|---|---|---|---|---|---|
| trg_support_pkg | package | | | | error codes, R10 |
| trg_students_validate | trigger | STUDENTS | BEFORE / row | INSERT OR UPDATE | R1 |
| trg_enrollments_before_insert | trigger | ENROLLMENTS | BEFORE / row | INSERT | R2, R3, R11 |
| trg_enrollments_score | trigger | ENROLLMENTS | BEFORE / row | INSERT OR UPDATE OF score, grade | R5, R6 |
| trg_courses_protect | trigger | COURSES | BEFORE / row | DELETE OR UPDATE OF max_students | R9 |
| trg_enrollments_audit | trigger | ENROLLMENTS | AFTER / row | INSERT OR UPDATE OR DELETE | R7 |
| trg_students_status_cascade | trigger | STUDENTS | AFTER / row, with WHEN | UPDATE OF status | R8 |
| trg_enrollments_capacity | trigger | ENROLLMENTS | AFTER / statement | INSERT OR UPDATE OF status | R4 |
| trg_enrollments_maintenance | trigger | ENROLLMENTS | BEFORE / statement | INSERT OR UPDATE OR DELETE | R10 |
| report_pkg.audit_report | procedure | | | | R7 (reads the trail) |

## How the triggers work together

- `trg_support_pkg` is the base. Every error of every trigger goes through `trg_support_pkg.raise_error` with a constant like `c_err_course_full`, so no trigger contains an error number and all messages have the same format.
- The triggers reuse my Assignment 5 packages: `reg_util_pkg.letter_grade` and `reg_util_pkg.round_score` in the score trigger, and `reg_constants_pkg` for the values (minimum GPA, level digit, minimum and maximum score, the status names).
- `trg_enrollments_audit` writes to `ENROLLMENT_AUDIT` after the BEFORE triggers have cleaned the row. So the audit table always contains the final values (the rounded score and the correct grade), not what the user typed.
- `trg_students_status_cascade` updates the ENROLLMENTS table. That update fires the ENROLLMENTS triggers too: the maintenance trigger (a cascade is refused in maintenance mode), the audit trigger (every dropped enrollment is recorded) and the capacity trigger.
- `report_pkg.audit_report` reads the table that `trg_enrollments_audit` fills.

### The order in which the triggers fire for an INSERT on ENROLLMENTS

For one `INSERT INTO enrollments ...`:

1. **BEFORE STATEMENT** - `trg_enrollments_maintenance`: stops everything if the maintenance mode is on (-20108).
2. **BEFORE ROW** - `trg_enrollments_before_insert`: fills the date and status, rejects a student who is not Active (-20102) or a GPA too low for a 500-level course (-20109).
3. **BEFORE ROW** - `trg_enrollments_score`: checks and rounds the score and sets the grade. I wrote `FOLLOWS trg_enrollments_before_insert` in it, so the order of these two row triggers is fixed and not left to Oracle.
4. The row is written to the table.
5. **AFTER ROW** - `trg_enrollments_audit`: writes the `I` row in `ENROLLMENT_AUDIT`.
6. **AFTER STATEMENT** - `trg_enrollments_capacity`: after the whole statement, looks for a course with more Active enrollments than seats (-20103). If it finds one, the whole statement is undone, including the audit row.

For an UPDATE or DELETE it is the same idea: the statement trigger first, then the BEFORE row triggers that apply, then the AFTER row trigger, then the AFTER statement trigger.

## Baseline: how clean the data was before the triggers

| Query | Rows returned |
|---|---|
| Grade mismatches (stored grade is not the grade of R5) | **13** |
| Capacity check (Active enrollments > max_students) | **0** (empty result: no course is over its capacity) |
| Formatting check (e-mail not in lower case, names not in proper case) | **0** |

The 13 mismatches are enrollments like 88.0 stored with grade A, when R5 gives B (enrollments 2, 14, 16, 24, 31, 35, 43, 47, 53, 62, 68, 69 and 73). Script 07 runs the same three queries again at the end and gives 13, 0 and 0 again. This is correct: the Go-Live test ends with ROLLBACK, so test G1 corrected the 13 grades only inside the test transaction. The triggers protect new changes, they do not clean the old data. To clean it for good I would run `UPDATE enrollments SET score = score` and then COMMIT, but I did not do it because the assignment asks to keep the data as it was.

## Design decisions

**One place for the errors.** `raise_error` keeps the standard text of every code in one private function. A detail is added after `': '`, for example `ORA-20103: Course is full: ENG101 has 4 of 3 seats taken`. If a message must change, I change one place.

**The maintenance flag is private.** The variable `g_maintenance_mode` is in the package body, so it can only be changed with `set_maintenance_mode`. Because it is a package variable, it lives only in the session that set it. It is a switch for the session of the Registrar who is doing the maintenance, and it starts as FALSE in every new session.

**`MAX(...)` for the lookups in the BEFORE INSERT trigger.** The brief says the foreign keys already reject an unknown student or course. With `SELECT ... INTO` an unknown student would raise NO_DATA_FOUND before the foreign key could answer. With `MAX` I get NULL, my checks are skipped, and the foreign key gives its own error.

**The e-mail rule.** I check that there is an `@` which is not the first character, a `.` after it with something between them, and that the e-mail does not end with a dot. A missing e-mail (NULL) is accepted because the column allows NULL.

**`UPDATING('SCORE')` is true when the score is in the SET list, even if the value does not change.** I use this on purpose: `UPDATE enrollments SET score = score` re-calculates every grade, and this is how test G1 fixes the 13 wrong grades.

**The audit trigger is AFTER, and it has no foreign key.** AFTER so that it sees the final values. The audit table has no foreign key to ENROLLMENTS, so the `D` row stays when the enrollment is deleted.

**The WHEN clause of the cascade trigger uses the literal `'Active'`.** The WHEN clause is plain SQL, so I kept the literal there. In the body I use the package constant. The WHEN clause means the body runs only when a student goes from Active to another status. A student who goes from Suspended to Graduated does not fire it (test A2b).

**The capacity trigger only looks at courses with Active enrollments.** It runs one GROUP BY / HAVING query over all courses after each INSERT or UPDATE OF status, and takes the first course found. This is simple and correct for a database this small. For a very large table I would restrict the query to the courses touched by the statement.

**No COMMIT or ROLLBACK anywhere in the triggers or the packages they call.** Only my test scripts use ROLLBACK, as the calling program.

## README question 1: the capacity rule in a row trigger

I wrote a trigger `trg_try_capacity_row` (BEFORE INSERT, FOR EACH ROW) that counts the Active enrollments of the course with a `SELECT COUNT(*) FROM enrollments` and compares with `max_students`. Then I tested it with an `INSERT ... SELECT` of 3 rows into course 115. The result:

```
Experiment | SQLCODE = -4091
Experiment | ORA-04091: table LECTURER.ENROLLMENTS is mutating, trigger/function may not see it
ORA-06512: at "LECTURER.TRG_TRY_CAPACITY_ROW", line 6
ORA-04088: error during execution of trigger 'LECTURER.TRG_TRY_CAPACITY_ROW'
```

**What it means.** While a statement is changing a table, Oracle marks the table as "mutating". A row trigger runs in the middle of the statement, when some rows are already changed and others are not. If it could read the table, it would see a half-finished state. So Oracle refuses and raises ORA-04091. The trigger compiled without a problem, the error only comes when it runs. I tested with `INSERT ... SELECT` because this is the case that fails for sure. (I did not test a one-row `INSERT ... VALUES`.)

**Why the statement-level trigger solves it.** `trg_enrollments_capacity` is AFTER STATEMENT. It runs once, after the statement has finished all its rows, so the table is stable and the query can read it. It also checks the result of the whole statement. In test A3b the same 3-row `INSERT ... SELECT` is refused with `ORA-20103: Course is full: ENG101 has 6 of 3 seats taken`, and after the error course 115 still has its 3 original enrollments, because Oracle undoes the whole statement.

## README question 2: ALTER TRIGGER is DDL

`ALTER TRIGGER ... DISABLE` is a DDL statement. In Oracle, a DDL statement commits the current transaction before it runs and again after it. So if I had uncommitted changes in my session when I run it, they would be saved for good, and my ROLLBACK could not undo them any more.

This is why trigger management is kept out of the Go-Live test. The Go-Live test makes many changes on purpose (71 updated scores, a new student, a dropped enrollment) and must end with ROLLBACK to leave the data as it was. If an `ALTER TRIGGER` was inside it, everything done before it would be committed and the rollback would prove nothing. In script 07 there is nothing to lose: the first `ALTER TRIGGER ... DISABLE` runs when nothing is pending, and I use ROLLBACK before the `ALTER TRIGGER ... ENABLE`.

## README question 3: the checks that became redundant in registrar_pkg

Now that the triggers enforce R3 (only Active students), R4 (seats limit) and R11 (GPA 3.0 for 500-level courses), the same three checks in my `registrar_pkg` (the private enrollment check used by `enroll_student`) are redundant for protecting the data. Without them, a bad enrollment would still be stopped, by the trigger.

I would **keep them**. The reasons:
- The package check answers politely. It returns a clear message in the OUT parameter and writes an `ENROLL_REJECTED` row in `registrar_log`, with the reason. If I removed it, the procedure would get an exception from the trigger, and I would have to catch it to keep the same behaviour and the rejection log.
- The trigger is the last line of defence, for the people who bypass the module. The package check is the first line, for the people who use it. Two lines are better than one.
- Checking before the INSERT avoids starting a change that will be refused.

The price is that the same rule is written in two places, so a change in one must be done in the other. I reduced this risk because both read the same values from `reg_constants_pkg`. The only check that the triggers do not repeat is "already enrolled", and the UNIQUE constraint on (student, course) already protects that.

## How I tested

I tested every phase before starting the next one, and every test block ends with ROLLBACK.

- **Phase 0:** the three baseline queries gave 13, 0 and 0 rows. There were 0 triggers before the project.
- **Phase 1:** `raise_error` called with two codes, in two inner blocks: `SQLCODE` was -20103 and -20109, equal to the constants. The maintenance flag went FALSE, TRUE, FALSE. `letter_grade` and `round_score` of Assignment 5 returned the right values (95 A, 89.5 B, 59.5 F, 87.3 gives 87.5).
- **Phase 2:** 12 tests T1 to T12, one for each rule and error. All passed, and after the ROLLBACK there were 50 students, 75 enrollments and 35 seats in course 115.
- **Phase 3:** the experiment (ORA-04091), then A1 (I, U and D rows), A2 and A2b (the cascade and the WHEN clause), A3 and A3b (capacity, single row and `INSERT ... SELECT`) and A4 (maintenance mode on INSERT, UPDATE and DELETE). All passed.
- **Phase 4:** `audit_report` with an empty audit table, after changes, with `p_since` in named notation, and with a time in the future.
- **Phase 5:** the Go-Live test. 18 tests passed, 0 failed.

### Go-Live test results

| Test | Statement (plain SQL) | Expected | Actual |
|---|---|---|---|
| G1 | `UPDATE enrollments SET score = score WHERE score IS NOT NULL` | 71 rows updated; mismatch query returns 0 rows | 71 rows updated; grade mismatches now 0 |
| G2 | Insert student ' jane ', ' DOE', 'Jane.Doe@Email.com', no status | Jane / Doe / jane.doe@email.com / Active | Jane / Doe / jane.doe@email.com / Active |
| G3 | Insert student with e-mail 'jane.doe-at-email' | -20101 | -20101: e-mail jane.doe-at-email is not valid |
| G4 | `UPDATE students SET status = 'Expelled'` for 1001 | -20101 | -20101: status Expelled is not allowed |
| G5 | Insert enrollment 1010 in 103, no date or status | Today's date, status Active | Enrollment 271 inserted, date 2026-11-23, status Active |
| G6 | Insert enrollment 1016 in 110 | -20109 | -20109: student 1016 has GPA 2.70, CS501 needs 3.0 |
| G7 | `UPDATE students SET status = 'Suspended'` for 1049 | 1 enrollment set to Dropped | 1 enrollment set to Dropped |
| G8 | Insert enrollment 1049 in 105 | -20102 | -20102: student 1049 is Suspended |
| G9 | `UPDATE courses SET max_students = 3` for 115 | Allowed (3 Active) | Allowed (3 Active enrollments) |
| G10 | Insert enrollment 1020 in 115 | -20103; insert undone | -20103: ENG101 has 4 of 3 seats taken; 0 rows left |
| G11 | `UPDATE courses SET max_students = 2` for 115 | -20107 | -20107: ENG101 has 3 Active enrollment(s), new limit is 2 |
| G12 | Score 87.3 on the G5 enrollment | 87.5, grade B | 87.5, grade B |
| G13 | Score 105 on enrollment 5 | -20104 | -20104: score 105 is not between 0 and 100 |
| G14 | Grade 'A' on enrollment 5 | -20105 | -20105: grade cannot be changed on its own (enrollment 5) |
| G15 | `DELETE FROM courses` where id 101 | -20106 | -20106: CS101 has 10 enrollment(s) |
| G16 | Maintenance mode on, delete enrollment 75, mode off | -20108 | -20108: maintenance mode is on |
| G17 | Audit rows by action | I = 1, U = 73, D = 0 | I = 1, U = 73, D = 0 |
| G18 | After ROLLBACK | 75 enrollments, 50 students, 35 seats, no audit rows | 75, 50, 35, 0 audit rows |

There is no difference between the actual and the expected results. The number 73 in G17 is 71 (G1) + 1 (the enrollment dropped by the cascade in G7) + 1 (G12). The audit report that the test prints confirms it: 72 enrollments reported (the 71 graded ones plus the new enrollment 271), 1 insert, 73 updates and 0 deletes. Enrollment 59 (Willow Sanchez, student 1049) has two update lines: the score update of G1 and the change to Dropped from G7. The failed statements (G3, G4, G6, G8, G10, G11, G13, G14, G15, G16) left no audit row.

### Script 07 results

- With `trg_enrollments_audit` disabled, `UPDATE enrollments SET score = score WHERE enrollment_id = 1` wrote **0** audit rows. After enabling the trigger again, the same update wrote **1**.
- All 8 triggers are ENABLED and VALID, `trg_support_pkg` and `report_pkg` are VALID (specification and body), and the count of invalid or disabled objects is 0.
- The baseline queries again: 13, 0 and 0 rows (explained above).

## Challenges I faced

1. **Running script 01 again deleted my triggers.** Script 01 drops my triggers before it recreates the audit table (a trigger that points to a dropped table would be invalid). I ran it again after the Phase 2 triggers existed, and I ran script 04 without running 03 first. I saw the problem in test A1: the audit row showed the score 87.3 and no grade, when the trigger should have given 87.5 and B, and the trigger list had only 4 triggers. I ran 03 and then 04 again, and everything was correct. Now I know that the order matters, and that a script which "cleans" must be run first.
2. **The mutating-table error.** I had read about ORA-04091, but I had not seen it. The experiment with the row trigger showed me why Oracle refuses, and why the capacity rule must be a statement-level trigger.
3. **Triggers that fire other triggers.** The cascade trigger updates ENROLLMENTS, which fires the audit, maintenance and capacity triggers. At first I did not expect the dropped enrollment to appear in the audit table. Test A2 and the 73 updates of G17 made it clear. I also understood that `SET score = score` is an update for the trigger, so each of the 71 graded rows gets an audit row even if nothing changed.
4. **Reading error messages.** `SQLERRM` contains a whole stack of ORA-06512 lines. For the Go-Live output I wrote a small local function that prints only the first line, so the test result is easy to read. The full stack is in the Phase 2 and 3 screenshots.
5. **Test data that depends on the data of the course.** Tests G9 to G11 need course 115 to have exactly 3 Active enrollments. The Phase 2 test T12 had already shown that it has 3, and G9 counts them again and prints the number. G5 gets its enrollment ID from `RETURNING ... INTO` and G2 and G3 get the next student ID with `MAX(student_id) + 1`, so no ID is typed by hand.
6. **The maintenance mode lives in one session.** The flag is a package variable, so it exists only in the session that set it. In G16 I switch it off in the exception handler too, so a failed test cannot leave it on.

## What I learned

- A trigger protects the data in a way that a procedure cannot, because it runs whatever the way the data is changed.
- BEFORE triggers are for cleaning and checking the new values (`:NEW`), AFTER triggers are for what must happen after the row is final (audit, cascade).
- A row trigger cannot read its own table. A rule about many rows, like a capacity, needs a statement-level trigger.
- `INSERTING`, `UPDATING('COLUMN')` and `DELETING` let one trigger handle several events, and the WHEN clause keeps the body small.
- The firing order matters, and `FOLLOWS` makes it explicit.
- DDL commits the transaction, so it must never be mixed with a test that has to be rolled back.
- Keeping the errors in one package made the triggers short and made the tests easy: each test compares `SQLCODE` with a constant.
