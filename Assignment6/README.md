# Assignment 6 – Guarding the Registrar Data (Triggers)

**Course:** INSY 8311 – Database Development with PL/SQL
**Student:** MUTAMU KEZA Belinda | **ID:** 28774
**Database:** Oracle XEPDB1, schema of the `lecturer` user
**Builds on:** Assignment 5 packages `reg_constants_pkg`, `reg_util_pkg`, `report_pkg`

## How to run

Run the scripts in order with *Run Script (F5)* in SQL Developer:

| # | Script | Phase | What it does |
|---|--------|-------|--------------|
| 1 | `01_setup_and_baseline.sql` | 0 | Creates `ENROLLMENT_AUDIT` + `ENROLLMENT_AUDIT_SEQ` (only if missing) and runs the three baseline queries |
| 2 | `02_trg_support_pkg.sql` | 1 | Error-code constants, `raise_error`, maintenance mode, plus a test block |
| 3 | `03_validation_triggers.sql` | 2 | The four BEFORE row-level triggers |
| 4 | `04_audit_cascade_triggers.sql` | 3 | Audit, cascade, capacity and maintenance triggers + the README question 1 experiment |
| 5 | `05_report_pkg_audit.sql` | 4 | `report_pkg` re-created with the new `audit_report` |
| 6 | `06_go_live_test.sql` | 5.1 | Go-Live test G1–G18 with plain SQL, ends with ROLLBACK |
| 7 | `07_trigger_management.sql` | 5.2 | DBA script: list, disable/enable, VALID/ENABLED check, baseline again |

## Phase 0 – baseline results (before any trigger existed)

| Query | Rows returned | Meaning |
|-------|---------------|---------|
| Grade mismatches | **13** | 13 graded enrollments had a stored grade that does not match rule R5, e.g. enrollment 2 (88 stored as A, should be B) and enrollment 16 (78.5 stored as B, should be C). They look like they were graded with older, lower boundaries. |
| Capacity check | **0** | No course had more Active enrollments than `max_students`. An empty result is the correct answer here. |
| Formatting check | **0** | Every e-mail was already in lower case and every name already in proper case. |

## The objects

**Package `trg_support_pkg`** (shared trigger logic)
- Public: the nine error-code constants `c_err_*` (-20101 … -20109), status constants (`c_status_inactive`, `c_status_suspended`, `c_status_graduated`, `c_enroll_dropped`), audit action codes (`c_audit_insert/update/delete`), `raise_error`, `set_maintenance_mode`, `is_maintenance_mode`.
- Private: `g_maintenance_mode` (the flag, initialised to FALSE, so it can only be changed through the procedure) and `message_text` (the standard text for each code).

**Triggers**

| Trigger | Table | Timing / level | Events | Rules |
|---------|-------|----------------|--------|-------|
| `trg_students_validate` | STUDENTS | BEFORE / row | INSERT OR UPDATE | R1 |
| `trg_students_status_cascade` | STUDENTS | AFTER / row + WHEN | UPDATE OF status | R8 |
| `trg_enrollments_maintenance` | ENROLLMENTS | BEFORE / statement | INSERT OR UPDATE OR DELETE | R10 |
| `trg_enrollments_before_insert` | ENROLLMENTS | BEFORE / row | INSERT | R2, R3, R11 |
| `trg_enrollments_score` | ENROLLMENTS | BEFORE / row | INSERT OR UPDATE OF score, grade | R5, R6 |
| `trg_enrollments_audit` | ENROLLMENTS | AFTER / row | INSERT OR UPDATE OR DELETE | R7 |
| `trg_enrollments_capacity` | ENROLLMENTS | AFTER / statement | INSERT OR UPDATE OF status | R4 |
| `trg_courses_protect` | COURSES | BEFORE / row | DELETE OR UPDATE OF max_students | R9 |

**Package `report_pkg`** – the Assignment 5 package with the new public procedure `audit_report(p_since)`.

## How the triggers work together

- **BEFORE row triggers clean and validate**, so bad data never reaches the table: names and e-mails are cleaned, missing values are filled in, the score is rounded and the grade is derived.
- **AFTER row triggers react to what was really stored**: the audit trigger records the final values, after the score trigger has rounded them. For example, G12 was audited as `score - -> 87.5 | grade - -> B`, not 87.3.
- **Statement-level triggers handle rules about the whole statement or the whole table**. The maintenance check runs once before anything happens. The capacity check runs once after all rows are in, so it can read ENROLLMENTS without the mutating-table error.
- **Triggers on one table fire triggers on another.** In G7, `UPDATE students SET status = 'Suspended'` fired `trg_students_status_cascade`. Its UPDATE on ENROLLMENTS then fired the maintenance, audit and capacity triggers, so the dropped enrollment was audited too.
- **Every error goes through `trg_support_pkg.raise_error`**, so all messages have the same format (`ORA-201xx: <standard text>: <detail>`). No error number is typed inside a trigger.
- **Rounding and grading reuse Assignment 5**: `reg_util_pkg.round_score` and `reg_util_pkg.letter_grade`. Limits and status names come from `reg_constants_pkg`.

### Firing order for an INSERT on ENROLLMENTS

1. `trg_enrollments_maintenance` – BEFORE statement, once. It rejects the whole statement if maintenance mode is on.
2. For each row:
   1. `trg_enrollments_before_insert` and `trg_enrollments_score` – the BEFORE row triggers. They fill in the date and status, check that the student is Active and the GPA rule for 500-level courses, then check and round the score and set the grade. Oracle does not guarantee which of two BEFORE row triggers runs first, but these two do not depend on each other (one handles date, status and student, the other score and grade), so either order gives the same result.
   2. The row is written, and the constraints (primary key, foreign keys) are checked.
   3. `trg_enrollments_audit` – AFTER row. It writes the 'I' audit row with the final values.
3. `trg_enrollments_capacity` – AFTER statement, once. It runs the GROUP BY / HAVING query. If a course is now over capacity, it raises -20103, and Oracle undoes the whole statement, including the audit rows it wrote. This is why G10 left no enrollment and no audit row behind.

## Design decisions

- **Separate package for trigger support.** The error texts and the maintenance flag live in one place. The triggers stay short and the messages consistent.
- **The maintenance flag is a private package variable.** Nobody can set it with an assignment; they must call `set_maintenance_mode`. Package state is per session (as seen in Assignment 5), so maintenance mode only blocks the session that switched it on. A database-wide switch would need a table instead.
- **No checks repeated that the foreign keys already do.** In `trg_enrollments_before_insert`, an unknown student or course simply skips the checks and lets the foreign key reject the row.
- **Grade derived on every score change, even when the score is the same** (`SET score = score`). That is what makes G1 repair all 13 wrong grades.
- **'Active' as a literal in the WHEN clause.** A WHEN clause is plain SQL and cannot read package constants, so this is the only place where 'Active' is typed. It is explained in the trigger header.
- **Clear course error before the foreign key.** `trg_courses_protect` raises -20106 with a clear message (`CS101 still has 10 enrollment(s)`) before Oracle gets to the foreign-key error ORA-02292.
- **Max_students set to NULL counts as "too low".** A course needs a capacity, so `trg_courses_protect` rejects a NULL `max_students` with -20107 too.
- **The data repair in 07 is optional.** The triggers only fix a row when it is touched. The commented-out section at the end of `07_trigger_management.sql` repairs the 13 old grades for good, but it needs a COMMIT, so I left that decision to the Registrar.

## README question 1 – capacity check in a row-level trigger

I first put the capacity check (count the Active enrollments of the course and compare with `max_students`) into a BEFORE INSERT **row** trigger on ENROLLMENTS. To keep the real `trg_enrollments_before_insert` intact, I did this in a temporary trigger with the same check, `trg_q1_capacity_row_demo`, and dropped it afterwards. I then tested it with an `INSERT ... SELECT`. The result (see the screenshot in the PDF report):

```
Q1 experiment - SQLCODE = -4091
ORA-04091: table LECTURER.ENROLLMENTS is mutating, trigger/function may not see it
ORA-06512: at "LECTURER.TRG_Q1_CAPACITY_ROW_DEMO", line 6
ORA-04088: error during execution of trigger 'LECTURER.TRG_Q1_CAPACITY_ROW_DEMO'
```

**What it means:** while a statement is changing ENROLLMENTS, the table is "mutating", meaning it is in the middle of being changed. A row-level trigger runs once per row, in the middle of the statement, so a query on the same table could see a half-finished state (some rows inserted, others not yet). The count would depend on the order the rows happen to be processed. Oracle refuses to give such an inconsistent answer, so it raises ORA-04091 as soon as the row trigger reads ENROLLMENTS (line 6 is the `SELECT COUNT(*) FROM enrollments`). A single-row `INSERT ... VALUES` would not show the error, but `INSERT ... SELECT` can insert many rows, so Oracle treats it as a multi-row statement.

**Why the statement-level trigger solves it:** `trg_enrollments_capacity` is an AFTER **statement** trigger. It runs once, after the whole statement has finished, when the table is no longer mutating and every new row is visible. Its single GROUP BY / HAVING query therefore sees the real final count for every course. If any course is over capacity, the error undoes the whole statement. G10 proves this: the insert into ENG101 (3 seats) was rejected with `ENG101 has 4 Active enrollments for 3 seats`, and afterwards there were 0 rows for student 1020 in course 115.

## README question 2 – ALTER TRIGGER is DDL

`ALTER TRIGGER` is a DDL statement, like CREATE, DROP or ALTER TABLE. Oracle runs every DDL statement with an **implicit COMMIT before it and another after it**. So any uncommitted INSERT, UPDATE or DELETE in my session is committed permanently as soon as I disable or enable a trigger, even if the ALTER itself fails, and a later ROLLBACK can no longer undo it.

The Go-Live test depends on ending with `ROLLBACK` and proving that the data is back to 75 enrollments, 50 students, 35 seats for course 115 and no audit rows (G18). If `ALTER TRIGGER` were inside `06_go_live_test.sql`, it would silently commit all the test changes: the Suspended student, the dropped enrollment, the inserted Jane Doe, the 71 re-graded rows and the audit rows. The ROLLBACK would then have nothing to undo, and the test data would stay in the real tables. That is why trigger management is kept in its own script, `07_trigger_management.sql`. In that script, the one test UPDATE is placed *after* `ALTER TRIGGER ... DISABLE` and is rolled back *before* `ALTER TRIGGER ... ENABLE`, so the implicit commits have nothing to commit.

## README question 3 – checks in registrar_pkg that are now redundant

The private function `can_enroll` in my Assignment 5 `registrar_pkg` checks:
- `STUDENT NOT ACTIVE`, now also enforced by `trg_enrollments_before_insert` (R3, -20102),
- `COURSE FULL`, now enforced by `trg_enrollments_capacity` (R4, -20103),
- `GPA TOO LOW`, now enforced by `trg_enrollments_before_insert` (R11, -20109).

Also, the rounding and grading in `record_score` are now done again by `trg_enrollments_score`.

**I would keep them.** The triggers are the safety net that stops anyone who bypasses the module, and they guarantee the rules. The package checks do something the triggers cannot: when a check fails inside the package, `enroll_student` returns a clear `'Rejected: COURSE FULL'` message, writes an `ENROLL_REJECTED` row to REGISTRAR_LOG and increases the session counters. If I removed them, the INSERT would fail inside the trigger, `enroll_student` would only catch an `ORA-20103` error, the rejection would not be logged in the usual way, and the session summary would be wrong. Checking first also avoids an INSERT that would only be undone. The risk of two copies of the same rule drifting apart is small, because both use the same constants from `reg_constants_pkg` and the same `reg_util_pkg.seats_left`.

## Go-Live test results (06_go_live_test.sql)

| Test | Expected | Actual |
|------|----------|--------|
| G1 | 71 rows updated; grade-mismatch query returns 0 rows | 71 rows updated; mismatches went from 13 to 0 – PASS |
| G2 | Jane / Doe / jane.doe@email.com / Active | Stored as Jane / Doe / jane.doe@email.com / Active (student 1051) – PASS |
| G3 | -20101 | ORA-20101: Invalid student data: e-mail "jane.doe-at-email" must contain @ and a dot after it – PASS |
| G4 | -20101 | ORA-20101: Invalid student data: status "Expelled" must be Active, Inactive, Suspended or Graduated – PASS |
| G5 | Today's date, status Active | Inserted enrollment 125 with date 2026-12-02 and status Active – PASS |
| G6 | -20109 | ORA-20109: GPA too low: CS501 needs a GPA of 3.0, student 1016 has 2.70 – PASS |
| G7 | 1 enrollment set to Dropped | Trigger printed "student 1049 is now Suspended - 1 enrollment(s) set to Dropped" – PASS |
| G8 | -20102 | ORA-20102: Student is not active: student 1049 is Suspended – PASS |
| G9 | Allowed (3 Active enrollments) | Allowed: max_students = 3 (3 Active enrollments) – PASS |
| G10 | -20103, insert undone | ORA-20103: Course is full: ENG101 has 4 Active enrollments for 3 seats; 0 rows left for 1020/115 – PASS |
| G11 | -20107 | ORA-20107: Capacity too low: ENG101 has 3 Active enrollments, max_students cannot be 2 – PASS |
| G12 | 87.5, grade B | Stored as 87.5, grade B (enrollment 125) – PASS |
| G13 | -20104 | ORA-20104: Invalid score: score 105 is outside 0-100 – PASS |
| G14 | -20105 | ORA-20105: Grade cannot be changed on its own: enrollment 5 – PASS |
| G15 | -20106 | ORA-20106: Course is still in use: CS101 still has 10 enrollment(s) – PASS |
| G16 | -20108 | ORA-20108: Enrollments are in maintenance mode … (mode switched OFF again afterwards) – PASS |
| G17 | I = 1, U = 73, D = 0 | I = 1, U = 73, D = 0 (audit report totals: Inserts 1, Updates 73, Deletes 0) |
| G18 | 75 enrollments, 50 students, 35 seats, no audit rows | 75 / 50 / 35 / 0 audit rows – PASS; students 1001 and 1049 back to Active |

All results match the expected values. The 73 updates are G1 (71 rows), G7 (1 enrollment dropped by the cascade) and G12 (1 score change). The failed statements (G6, G8, G10, G13, G14, G16) left no audit rows, because a failing statement is undone together with everything its triggers did.

In the outputs, every error message is followed by `ORA-06512` / `ORA-04088` lines. They show the path of the error: it was raised in `TRG_SUPPORT_PKG` (line 38, the RAISE_APPLICATION_ERROR), called from the trigger named in the next line. `SQLCODE` is still the -201xx code from the constant, which is what the tests compare.

## Trigger management (07_trigger_management.sql)

- All 8 triggers are listed from USER_TRIGGERS with table, type, event and status.
- After `ALTER TRIGGER trg_enrollments_audit DISABLE`, the status showed DISABLED. `UPDATE enrollments SET score = score WHERE enrollment_id = 1` updated 1 row, and the audit table still had 0 rows (before 0, after 0), so no audit row was written. The update was rolled back and the trigger enabled again.
- All 8 triggers are ENABLED and VALID, and the packages are VALID.
- Baseline queries at the end: **13 / 0 / 0**, the same as in Phase 0. This is expected: the Go-Live test repaired the 13 grades, but it was rolled back, and a trigger only fixes a row when that row is inserted or updated. The optional data repair at the end of 07 would make the first count 0 permanently.

## Lessons learned

- **Triggers protect the data whatever path the change takes.** The Assignment 5 package only protected data when people used it. In the Go-Live test, plain INSERT/UPDATE/DELETE statements were stopped by the same rules.
- **The mutating-table error is about timing.** I saw ORA-04091 myself in the question 1 experiment. A row trigger runs while the table is half-changed, so rules that need other rows of the same table belong in a statement-level trigger that runs when the statement is finished.
- **A failing statement is undone together with its triggers.** In G10 the capacity trigger raised its error *after* the row was inserted and audited, yet both the enrollment and its audit row disappeared. Only the failed statement was undone; the rest of the test transaction stayed.
- **Triggers chain across tables.** One UPDATE on STUDENTS (G7) caused an UPDATE on ENROLLMENTS, which fired three more triggers and produced an audit row.
- **Choosing the right timing and level matters.** BEFORE row to change `:NEW` values, AFTER row to record what was stored, BEFORE statement for a once-per-statement check (maintenance), AFTER statement for whole-table checks (capacity).
- **One place for error codes and texts.** Because every trigger calls `trg_support_pkg.raise_error` with a constant, every error message has the same format and the tests can compare `SQLCODE` with the constant instead of a typed number.
- **DDL commits.** `ALTER TRIGGER` commits the open transaction, which is why trigger management has to stay out of a test that relies on ROLLBACK.

## Challenges

- **Testing the mutating-table error without breaking my real trigger.** Question 1 asks to put the capacity check into the row-level insert trigger. I used a temporary trigger with the same check, ran `INSERT ... SELECT` inside a block that catches and prints the error, and dropped the temporary trigger at the end, so `trg_enrollments_before_insert` stayed clean.
- **The WHEN clause cannot use package constants.** I wanted to compare the status with `reg_constants_pkg.c_status_active`, but a WHEN clause is plain SQL, so I had to write 'Active' there and explain why in the trigger header.
- **Keeping maintenance mode from staying on.** If the G16 DELETE had failed for a different reason, the flag would have stayed ON and blocked every later statement in my session. I turned it off in the exception handler as well as after the statement, and the output confirms `maintenance mode now OFF`.
- **Not typing IDs.** The new student id (1051) is calculated as MAX + 1, and the G5 enrollment id (125) is looked up with SQL before G12 uses it.
- **Long error stacks in the output.** Every trigger error comes with `ORA-06512` and `ORA-04088` lines. At first they looked like extra failures, but they are just the call path. The test only compares `SQLCODE`.
- **Understanding why the baseline did not change.** After the whole project, the grade-mismatch query still returned 13 rows. I had to think about it: the triggers had fixed the grades during the test, but the test was rolled back on purpose, and triggers only act when a row is changed.
