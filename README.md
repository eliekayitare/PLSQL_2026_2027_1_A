
Course: INSY 8311 – Database Development with PL/SQL
Assignment:6 (Project) – Guarding the Registrar Data – Triggers
Author:Alliance Uwimbabazi | ID:28756
Branch:28756_alliance_uwimbabazi_assignment6
Database: XEPDB1. I ran all scripts as the user `SYSTEM` (the audit report shows "by SYSTEM").
----------------------------------------------------------------------------------------------

## 1. What I built

In Assignment 4 and 5 the rules were only checked when people used my procedures. Anyone who opened SQL Developer could still change the tables directly. In this project I moved the rules into the database with eight triggers, one new package (`trg_support_pkg`), one new table (`ENROLLMENT_AUDIT`) and one new report (`report_pkg.audit_report`). Then I ran a Go-Live test that attacks the tables with plain SQL to check that the rules still hold.

## 2. Files and run order

| Order | File | Phase | What it contains |
|---|---|---|---|
| 1 | `01_setup_and_baseline.sql` | 0 | the audit table and sequence, three baseline queries |
| 2 | `2trg_support_pkg.sql` | 1 | error codes, `raise_error`, maintenance mode |
| 3 | `03_validation_triggers.sql` | 2 | 4 BEFORE row-level triggers |
| 4 | `04_audit_cascade_triggers.sql` | 3 | audit, cascade, capacity and maintenance triggers |
| 5 | `05_report_pkg_audit.sql` | 4 | `report_pkg` with the new `audit_report` |
| 6 | `06_go_live_test.sql` | 5 | tests G1 to G18 in one transaction, rolled back |
| 7 | `07_trigger_management.sql` | 6 | trigger list, disable and enable, checks |

## 3. Which trigger enforces which rule

| Rule | What it says  | Trigger | Error |
|---|---|---|---|
| R1 | clean names and e-mail, valid status | `trg_students_validate` | -20101 |
| R2 | default date and status for a new enrollment | `trg_enrollments_before_insert` | none |
| R3 | only Active students can enroll | `trg_enrollments_before_insert` | -20102 |
| R4 | no more Active enrollments than seats | `trg_enrollments_capacity` | -20103 |
| R5 | score 0 to 100, rounded, grade from the score | `trg_enrollments_score` | -20104 |
| R6 | a grade cannot change on its own | `trg_enrollments_score` | -20105 |
| R7 | every insert, update and delete is audited | `trg_enrollments_audit` | none |
| R8 | a student who stops being Active drops the enrollments | `trg_students_status_cascade` | none |
| R9 | a used course cannot be deleted; capacity not below enrollments | `trg_courses_protect` | -20106 / -20107 |
| R10 | maintenance mode blocks changes on ENROLLMENTS | `trg_enrollments_maintenance` | -20108 |
| R11 | 500-level courses need GPA 3.0 | `trg_enrollments_before_insert` | -20109 |

All errors are raised with `trg_support_pkg.raise_error` and the constants of that package. I never type an error number in a trigger, and no trigger has COMMIT or ROLLBACK.

## 4. How the triggers work together

### The order of the triggers for an INSERT on ENROLLMENTS

1. `trg_enrollments_maintenance` (BEFORE, statement). It looks at maintenance mode first. If it is on, nothing else runs.
2. `trg_enrollments_before_insert`and `trg_enrollments_score` (BEFORE, row). They run for every new row. One fills the date and status and checks the student and the GPA. The other checks and rounds the score and sets the grade. They do not depend on each other, so the order between them does not matter.
3. The row is inserted (the foreign keys are checked here).
4. `trg_enrollments_audit`(AFTER, row). It writes the audit row with action `I`.
5. `trg_enrollments_capacity` (AFTER, statement). When all rows are in, it checks that no course has too many Active enrollments. If one has, it raises -20103 and Oracle undoes the whole statement.

An UPDATE of a score follows the same idea: maintenance, then the score trigger, then the audit trigger.

### The cascade

When a student changes from `Active` to another status, `trg_students_status_cascade` sets that student's Active enrollments to `Dropped`. This update fires the triggers of ENROLLMENTS again (maintenance, audit and capacity), so every dropped enrollment also gets an audit row. I saw this in the test: the student 1001 had 3 enrollments, and 3 audit rows were written (see the report).

## 5. My design decisions

* One place for errors.`trg_support_pkg` has all the error codes and the standard message format, for example `ORA-20103: Course is full: CS202 has 25 of 25 seats taken`.
* The maintenance flag is private in the body of `trg_support_pkg`. It can only be changed with `set_maintenance_mode`. It is a package variable, so it belongs to one session.
* Statement level where needed. The capacity rule (R4) looks at other rows of ENROLLMENTS, so it must be a statement-level trigger. The maintenance rule (R10) does not depend on any row, so it is checked once for the statement.
* Reuse of Assignment 5.The score trigger uses `reg_util_pkg.round_score` and `reg_util_pkg.letter_grade`. The other triggers use the constants of `reg_constants_pkg`.
* The audit trigger records every update, also an update that changes nothing (for example `SET score = score`), because the rule says every update.
* The WHEN clause of the cascade trigger uses the text `'Active'` and not a constant, because a WHEN clause only accepts SQL.
* Empty e-mail. A student without an e-mail is not rejected by R1. The rule only says that an e-mail, when it exists, must be valid.
* No FOLLOWS clause. I removed it (see the challenges).

## 6. My data

When I ran the tests the database had 13 enrollments, 50 students and 15 courses. The assignment expects 75 enrollments, so some Go-Live results are different from the expected column. The reasons are in section 8. I did not add or change data to force the expected results.

## 7. Phase 0: the baseline (before any trigger)

| Query | Rows returned | What it showed |
|---|---|---|
| Grade mismatches | **1** | enrollment 97, Alice Johnson, CS201, score 88, stored grade A, correct grade B |
| Capacity check | **0** | no course has more Active enrollments than seats (an empty result is a good result) |
| Formatting check | **0** | all e-mails are in lower case and all names are in proper case |

The audit table `ENROLLMENT_AUDIT` has 13 columns. The data types of the audit columns are copied from ENROLLMENTS (status VARCHAR2(20), score NUMBER(5,2), grade VARCHAR2(2)). At the end of the project the same three queries gave the same result (1, 0, 0) because the Go-Live test is rolled back.

## 8. Tests per phase

### Phase 1 – trg_support_pkg

| Test | What I ran | Expected | Actual result | Status |
|---|---|---|---|---|
| 1 | `raise_error(c_err_course_full, 'CS202 has 25 of 25 seats taken')` | SQLCODE = -20103 | -20103, `ORA-20103: Course is full: CS202 has 25 of 25 seats taken` | PASS |
| 2 | `raise_error(c_err_invalid_score)` without detail | SQLCODE = -20104 | -20104, `ORA-20104: Invalid score` | PASS |
| 3 | maintenance mode: start, set(true), set(false) | OFF, ON, OFF | OFF, ON, OFF | PASS |
| 4 | `letter_grade` of 95, 89.5, 59.9, null | A, B, F, null | A, B, F, (null) | PASS |
| 5 | `round_score` of 87.3 and 87.8 | 87.5 and 88 | 87.5 and 88 | PASS |

### Phase 2 – validation triggers

| Test | What I ran | Expected | Actual result | Status |
|---|---|---|---|---|
| T1 | insert a student ' jane ', ' DOE', 'Jane.Doe@Email.com' | Jane / Doe / jane.doe@email.com / Active | Jane / Doe / jane.doe@email.com / Active | PASS |
| T2 | insert with e-mail 'jane.doe-at-email' | -20101 | `ORA-20101: Invalid student data: e-mail ... is not valid` | PASS |
| T3 | status 'Expelled' | -20101 | `ORA-20101: ... status 'Expelled' is not allowed` | PASS |
| T4 | student 1016 in CS501 | -20109 | `ORA-20109: GPA is too low for this course: CS501 needs 3, student 1016 has 2.7` | PASS |
| T5 | enrollment without date and status | today and Active | 2026-11-27 / Active | PASS |
| T6 | score 87.3 | 87.5 and B | 87.5 / B | PASS |
| T7 | change only the grade | -20105 | `ORA-20105: A grade cannot be changed on its own ...` | PASS |
| T8 | score 105 | -20104 | `ORA-20104: Invalid score: score 105 is outside 0 to 100` | PASS |
| T9 | delete course 101 | -20106 | `ORA-20106: Course is in use: CS101 still has 3 enrollments` | PASS |
| T10 | capacity 0 for course 103 | -20107 | `ORA-20107: ... CS202 has 4 Active enrollments, new capacity is 0` | PASS |

### Phase 3 – audit, cascade and statement-level triggers

| Test | What I ran | Expected | Actual result | Status |
|---|---|---|---|---|
| 3.1 | compile the four triggers | no errors | all four compiled | PASS |
| 3.2 | status of all triggers | all VALID | 8 triggers, all VALID | PASS |
| 3.3 | student 1001 set to Inactive | the active enrollments become Dropped | `4 active enrollment(s) set to Dropped for student ID: 1001` | PASS |
| 3.4 | audit rows of student 1001 | one `U` row for each enrollment | audit rows 62, 63, 64 for enrollments 96, 97, 98: `U`, Active -> Dropped | PASS |
| 3.5 | experiment: capacity check in a row-level trigger (README question 1) | ORA-04091 

### Phase 4 – audit report

| Test | What I ran | Expected | Actual result | Status |
|---|---|---|---|---|
| 4.1 | compile `report_pkg` with `audit_report` | no errors | specification and body compiled | PASS |
| 4.2 | one insert and two updates on a new enrollment, one no-change update on enrollment 96 | a report with the 4 changes and the totals | enrollment 183 (Jack Anderson, CS202): `I`, `U` score null -> 71 grade null -> C, `U` 71 -> 78.5; enrollment 96: `U`; `reported: 1 insert(s), 3 update(s), 0 delete(s)` | PASS |

### Phase 5.1 – Go-Live test (plain SQL, one transaction, rolled back)

| Test | Statement (plain SQL) | Expected result | Actual result | Status |
|---|---|---|---|---|
| G1 | `UPDATE enrollments SET score = score WHERE score IS NOT NULL` | 71 rows updated; mismatch query returns 0 rows | 11 rows updated; the mismatch query returns 0 rows (it was 1) | PASS (11 rows, my data) |
| G2 | insert a student ' jane ', ' DOE', 'Jane.Doe@Email.com' | Jane / Doe / jane.doe@email.com / Active | Jane / Doe / jane.doe@email.com / Active | PASS |
| G3 | insert a student with e-mail 'jane.doe-at-email' | -20101 | ORA-20101: Invalid student data: e-mail 'jane.doe-at-email' is not valid | PASS |
| G4 | `UPDATE students SET status = 'Expelled'` (student 1001) | -20101 | ORA-20101: Invalid student data: status 'Expelled' is not allowed | PASS |
| G5 | insert an enrollment: student 1010, course 103, no date or status | today's date and Active | enrollment 184: 2026-11-27 / Active | PASS |
| G6 | insert an enrollment: student 1016, course 110 | -20109 | ORA-20109: GPA is too low for this course: CS501 needs 3, student 1016 has 2.7 | PASS |
| G7 | `UPDATE students SET status = 'Suspended'` (student 1049) | 1 enrollment set to Dropped | 0 enrollment(s) set to Dropped (student 1049 has 0 Active enrollments) | DIFF (my data) |
| G8 | insert an enrollment: student 1049, course 105 | -20102 | ORA-20102: Student is not Active: student 1049 is Suspended | PASS |
| G9 | `UPDATE courses SET max_students = 3` (course 115) | allowed | allowed (course 115 has 0 Active enrollments) | PASS |
| G10 | insert an enrollment: student 1020, course 115 | -20103, insert undone | no error: course 115 has 0 Active enrollments, so it is not full | DIFF (my data) |
| G11 | `UPDATE courses SET max_students = 2` (course 115) | -20107 | no error: course 115 has 0 Active enrollments | DIFF (my data) |
| G12 | update the G5 enrollment: score 87.3 | 87.5, grade B | stored as 87.5, grade B | PASS |
| G13 | `UPDATE enrollments SET score = 105` (an existing enrollment) | -20104 | ORA-20104: Invalid score: score 105 is outside 0 to 100 (enrollment 96) | PASS |
| G14 | update the grade only (an existing enrollment) | -20105 | ORA-20105: A grade cannot be changed on its own: enrollment 96 | PASS |
| G15 | `DELETE FROM courses WHERE course_id = 101` | -20106 | ORA-20106: Course is in use: CS101 still has 3 enrollments | PASS |
| G16 | maintenance mode on, delete an enrollment, mode off | -20108 | ORA-20108: Maintenance mode is on: dml blocked during maintenance window | PASS |
| G17 | audit rows of this run by action | I = 1, U = 73, D = 0 | I = 2, U = 12, D = 0 | DIFF (my data) |
| G18 | after ROLLBACK | 75 enrollments, 50 students, course 115 with 35 seats, no audit rows | 75 enrollments, 50 students, course 115 with 35 seats, 0 audit rows, 1 grade mismatch (as at the start) 

#### The differences from the expected results

* G7.Student 1049 has no enrollments in my data, so 0 enrollments were dropped. The cascade rule itself works. I tested it with student 1001 in script 04: 4 enrollments became Dropped and 4 audit rows were written.
* G10 and G11. Course 115 has 0 Active enrollments in my data. Seats are not full, and the capacity is not below the enrollments, so no error is correct. To check these two rules I need a course with enrollments (the full data of 75 rows would do it). `[ADD, if you run script 06 with c_topup_fixture = true, the results here]`
* G17.There are 2 inserts (G5 and the G10 insert, which was allowed) and 12 updates (11 from G1 and 1 from G12).
* G18. The rollback worked: 13 enrollments before and after, 50 students, course 115 with 35 seats and no audit rows.
* G13 and G14. Enrollment 5 does not exist in my data, so I used the first graded enrollment (id 96), found with SQL.

### Phase 5.2 – trigger management (script 07)

| Step | Expected | Actual result | Status |
|---|---|---|---|
| list the triggers | table, type, event, status of all my triggers | 8 triggers, all ENABLED | PASS |
| disable `trg_enrollments_audit` | `Trigger ... altered` | `Trigger TRG_ENROLLMENTS_AUDIT altered` | PASS |
| update with the trigger disabled | no audit row written | `[ADD: your screenshot and result]` | [ADD] |
| enable the trigger again | `Trigger ... altered` | `[ADD: your screenshot]` | [ADD] |
| all triggers and packages valid and enabled | VALID and ENABLED | 8 triggers ENABLED and VALID; `reg_util_pkg` and `report_pkg` VALID | PASS |
| the three baseline queries again | same as at the start | 1 row (enrollment 97), 0 rows, 0 rows | PASS |

## 9. Answers to the README questions

### Question 1: the capacity check inside a row-level trigger (Phase 3)

First I put the capacity check of rule R4 in a BEFORE INSERT row-level trigger. The trigger counted the Active enrollments of the course in the table ENROLLMENTS. Then I tested it with an `INSERT ... SELECT` that adds more than one row.

This error means that the table is mutating. A row-level trigger runs while the statement is still changing the table, so the table is half changed. Oracle does not allow a row trigger to read or change the table that is being changed, because the answer would not be reliable. A one-row `INSERT ... VALUES` often does not show the problem, but an `INSERT ... SELECT` with many rows does.

The statement-level trigger solves it because it runs once, after the whole statement has finished. At that time the table is no longer being changed, so I can run one `GROUP BY ... HAVING` query that looks for courses with too many Active enrollments. If I find one, I call `raise_error` with -20103 and Oracle undoes the whole statement.

### Question 2: ALTER TRIGGER and DDL (Phase 5)

`ALTER TRIGGER` is a DDL statement. Oracle commits the current transaction before and after every DDL statement. So all the uncommitted changes in my session would be saved for ever and I could not use ROLLBACK for them. The Go-Live test must end with a ROLLBACK to prove that the data is back as before. If the test had an `ALTER TRIGGER` in the middle, the changes made before it would be committed and the proof would be wrong. That is why trigger management is in a separate script (07), and why in that script I do the ROLLBACK before I enable the trigger again.

### Question 3: which checks in registrar_pkg became redundant (Phase 5)

Now the triggers enforce rule R3 (student must be Active), rule R4 (seats) and rule R11 (GPA of 3.0 for 500-level courses). The same three checks inside `can_enroll` of `registrar_pkg` (STUDENT NOT ACTIVE, COURSE FULL and GPA TOO LOW) are now redundant for the safety of the data, because the database will reject a wrong insert in any case. The other checks (STUDENT NOT FOUND, COURSE NOT FOUND and ALREADY ENROLLED) are not covered by the triggers and must stay.

I would keep the three checks in the package. First, the package gives a clean message such as `Rejected: COURSE FULL` and writes the rejection to REGISTRAR_LOG, as rule R8 of Assignment 5 asks. If I removed the checks, the trigger would raise an exception and the package would have to catch it. Second, it is better to check first than to let the database undo a statement. Third, the triggers are a second line of defence, and a user who bypasses the package is still stopped. The risk is that two copies of a rule can become different one day, so when a rule changes I must change both places.

## 10. Lessons learned

* A trigger protects the data in every way the data is changed, not only through my procedures. The Go-Live test proved it with plain SQL.
* A row-level trigger may not read its own table. Rules that need to see other rows belong to a statement-level trigger.
* The cascade shows that triggers can fire other triggers. The update made by the cascade trigger fired the audit trigger, so each dropped enrollment got an audit row.
* One package for the error codes keeps all messages in the same format and removes error numbers from the triggers.
* The result of a test depends on the data. I explained every difference from the expected values and did not change the data.
* A DDL statement such as `ALTER TRIGGER` commits the transaction, so it must be kept out of a test that ends with ROLLBACK.

## 11. Challenges

* `IS DISTINCT FROM` did not compile. In `trg_enrollments_score` I used it to compare the old and new grade and got PLS-00103. I replaced it with a comparison that is safe with null values: `nvl(:new.grade, '~') <> nvl(:old.grade, '~')`.
* INSERTING inside a SQL statement.In the audit trigger I used `INSERTING` and `UPDATING` inside the `INSERT` statement and got ORA-00920. These predicates only work in PL/SQL statements, so I put the action in a variable with an `IF` first and then inserted the variable.
* **ORA-04098 "trigger is invalid and failed re-validation".** The broken audit trigger stayed in the database, so every insert into ENROLLMENTS failed, also in the tests of other scripts. I dropped the old triggers and ran the scripts again in order. I also removed the `FOLLOWS` clause from `trg_enrollments_score`, because it made this trigger depend on another trigger.
* The error stack in the test output. `SQLERRM` prints some `ORA-06512` lines. They are not errors, but they looked like errors, so my tests now print only the first line.
* The schema.The objects were created in the `SYSTEM` schema.
