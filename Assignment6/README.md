# Assignment 6: Guarding the Registrar Data

**Triggers**

Benitha Uwituze Rutagengwa
ID: 20253SEN054
Branch: 20253SEN054_benitha_uwituze_assignment6

## 1. Files and run order

The Assignment 5 packages (`reg_constants_pkg`, `reg_util_pkg`, `registrar_pkg`, `report_pkg`) must already be in the schema. Then run, in this order:

| #   | File                            | Phase | What it does                                                                           |
| --- | ------------------------------- | ----- | -------------------------------------------------------------------------------------- |
| 1   | `01_setup_and_baseline.sql`     | 0     | Creates `ENROLLMENT_AUDIT` and `ENROLLMENT_AUDIT_SEQ`, runs the three baseline queries |
| 2   | `02_trg_support_pkg.sql`        | 1     | `trg_support_pkg` and its test block                                                   |
| 3   | `03_validation_triggers.sql`    | 2     | The four BEFORE row triggers                                                           |
| 4   | `04_audit_cascade_triggers.sql` | 3     | README Q1 experiment, then the audit, cascade, capacity and maintenance triggers       |
| 5   | `05_report_pkg_audit.sql`       | 4     | `report_pkg` again, with `audit_report` added                                          |
| 6   | `06_go_live_test.sql`           | 5     | Tests G1 to G18 in one transaction, then `ROLLBACK`                                    |
| 7   | `07_trigger_management.sql`     | 5     | Trigger list, disable/enable test, status check, baseline queries again                |

## 2. The triggers

| Trigger                         | Table       | Timing / level     | Events                           | Rules       |
| ------------------------------- | ----------- | ------------------ | -------------------------------- | ----------- |
| `trg_students_validate`         | STUDENTS    | BEFORE / row       | INSERT OR UPDATE                 | R1          |
| `trg_enrollments_before_insert` | ENROLLMENTS | BEFORE / row       | INSERT                           | R2, R3, R11 |
| `trg_enrollments_score`         | ENROLLMENTS | BEFORE / row       | INSERT OR UPDATE OF score, grade | R5, R6      |
| `trg_courses_protect`           | COURSES     | BEFORE / row       | DELETE OR UPDATE OF max_students | R9          |
| `trg_enrollments_audit`         | ENROLLMENTS | AFTER / row        | INSERT OR UPDATE OR DELETE       | R7          |
| `trg_students_status_cascade`   | STUDENTS    | AFTER / row, WHEN  | UPDATE OF status                 | R8          |
| `trg_enrollments_capacity`      | ENROLLMENTS | AFTER / statement  | INSERT OR UPDATE OF status       | R4          |
| `trg_enrollments_maintenance`   | ENROLLMENTS | BEFORE / statement | INSERT OR UPDATE OR DELETE       | R10         |

### How they work together

The triggers do not call each other. They share three helpers. `trg_support_pkg` holds the error codes (-20101 to -20109), the standard error texts, the extra status and action values, and the maintenance switch. Every trigger raises its errors through `trg_support_pkg.raise_error`, so a message always looks the same. `reg_constants_pkg` gives the Assignment 5 constants such as the Active statuses, the score limits and the minimum GPA for 500-level courses. `reg_util_pkg` gives `round_score` and `letter_grade`, which `trg_enrollments_score` uses to set the grade.

Suspending a student (G7) shows how the pieces connect:

1. `UPDATE students SET status = 'Suspended'` fires `trg_students_validate`, which cleans the row and checks that the new status is one of the allowed values.
2. After the row is changed, `trg_students_status_cascade` fires. Its WHEN clause lets it run only when the status goes from Active to something else.
3. The cascade updates the student's Active enrollments to Dropped. That is a normal update on ENROLLMENTS, so the ENROLLMENTS triggers fire too: `trg_enrollments_maintenance` checks the switch, `trg_enrollments_audit` writes an audit row (status Active -> Dropped), and `trg_enrollments_capacity` runs once at the end of the statement.
4. The cascade prints how many enrollments it dropped. For student 1049 the output is `1 Active enrollment(s) set to Dropped`.

After that, `trg_enrollments_before_insert` rejects any new enrollment for that student with -20102 (G8), because the student is no longer Active.

### Firing order for an INSERT on ENROLLMENTS

1. `trg_enrollments_maintenance` (BEFORE statement)
2. For each row: `trg_enrollments_before_insert` and `trg_enrollments_score` (BEFORE row)
3. Constraint checks (primary key, foreign keys, unique)
4. For each row: `trg_enrollments_audit` (AFTER row)
5. `trg_enrollments_capacity` (AFTER statement)

What each step does:

1. The maintenance trigger runs once, before any row is touched. If maintenance mode is on, it stops the statement with -20108.
2. `trg_enrollments_before_insert` fills in the enrollment date and the status when they are missing, then checks that the student is Active and, for a 500-level course, that the GPA is high enough. `trg_enrollments_score` checks that the score is between 0 and 100, rounds it to the nearest 0.5 and sets the grade from the rounded score.
3. Oracle checks the keys on the finished row. An unknown student or course fails here with the normal foreign key error.
4. The audit trigger copies the new row into `ENROLLMENT_AUDIT` as an `I` row. It runs after the constraints, so a row that was rejected is never audited.
5. The capacity trigger counts the Active enrollments of every course once the whole statement is done. If a course is over its limit, it raises -20103 and the whole statement is undone.

The two BEFORE row triggers do not depend on each other. One works on the date, the status and the student checks, the other on the score and the grade. Oracle does not promise an order between triggers of the same type unless `FOLLOWS` is used, so I did not rely on one. The results are the same either way.

## 3. Design decisions

- **Audit column types are copied from ENROLLMENTS.** `01_setup_and_baseline.sql` reads the types from `USER_TAB_COLUMNS` instead of typing them by hand. The old and new columns then always match the real table, and the audit insert never fails because of a size or precision mismatch.
- **`trg_enrollments_before_insert` returns quietly for an unknown student or course.** The foreign keys already reject those rows with a clear error. If the trigger raised its own error, it would hide the real reason or repeat it.
- **A NULL email is allowed, and a NULL GPA is treated as too low.** The email format is only checked when there is an email, because R1 is about a bad email and not a missing one. For the GPA, a student with no GPA cannot show that they meet the 3.0 needed for a 500-level course, so the safe answer is to refuse (`nvl(v_gpa, 0)`).
- **'Active' is written out in the WHEN clause.** A WHEN clause is plain SQL, so it cannot read a package constant. The status checks inside the trigger bodies still use the constants.
- **The status and action values live in `trg_support_pkg`.** The extra student statuses (Inactive, Suspended, Graduated), the Dropped enrollment status and the audit actions (`I`, `U`, `D`) are defined once. The triggers and `report_pkg` use the same names, so a typo cannot make them disagree.

## 4. Phase 0 baseline row counts

| Query            | Rows returned                                                            |
| ---------------- | ------------------------------------------------------------------------ |
| Grade mismatches | 13                                                                       |
| Capacity check   | 0 (empty: no course has more Active enrollments than its `max_students`) |
| Formatting check | 0                                                                        |

## 5. README questions

### Q1. Capacity check in a row-level trigger

![ORA-04091 from INSERT ... SELECT](screenshots/q1_ora04091.png)

The error is `ORA-04091: table ENROLLMENTS is mutating, trigger/function may not see it`. A row-level trigger fires while the statement is still changing the table. If that trigger runs a query on the same table (here, counting the Active enrollments of the course), Oracle refuses, because the answer would depend on how many rows the statement has already changed. I got the error from `INSERT ... SELECT`, even for one row.

A statement-level AFTER trigger fires once, after the whole statement has finished, when ENROLLMENTS is no longer being changed. It can count the Active enrollments of every course safely. If a course is over its limit, it raises -20103 and Oracle undoes the whole statement, which is what G10 shows.

### Q2. ALTER TRIGGER is DDL

`ALTER TRIGGER` is a DDL statement, and Oracle commits the current transaction before it runs. Any uncommitted changes in my session are saved for good and can no longer be rolled back.

The Go-Live test changes data on purpose and has to end with `ROLLBACK` so the tables go back to how they were (G18). If the test contained an `ALTER TRIGGER`, it would commit part of the changes halfway through. This is why trigger management is in its own script, `07_trigger_management.sql`, run after the test.

### Q3. Checks in registrar_pkg that are now redundant

`can_enroll` checks the same three things the triggers now enforce: that the student is Active (R3), that the course has a free seat (R4) and that the GPA is high enough for a 500-level course (R11). The triggers apply these rules to every INSERT, whether it comes from the package, from SQL Developer or from another program. The package checks cannot be relied on for that, because a direct INSERT skips them.

I would keep them. The triggers are the safety net, but `can_enroll` can answer yes or no before any insert is tried, and it can give a friendly message without raising an error. I would not rewrite the rules in two different ways. The best option is to keep the check in `can_enroll` and make sure it uses the same constants and limits as the triggers (`reg_constants_pkg`), so the two can never disagree.

## 6. Lessons learned

- A rule that reads the same table it protects needs a different kind of trigger. The mutating table error showed me why the capacity check belongs in an AFTER statement trigger and not in a row trigger.
- Putting the error codes, texts and shared values in one package (`trg_support_pkg`) made the triggers shorter and made the tests easier to read.
- The grade is better derived than typed in. After G1, the 13 wrong grades from the baseline were fixed, and G14 shows that nobody can change a grade directly any more.
- A trigger can start other triggers. The status cascade updates ENROLLMENTS, so the audit, maintenance and capacity triggers all run as well. I had to think about the whole chain, not about one trigger at a time.
- Testing everything in one transaction and ending with `ROLLBACK` lets me repeat the whole Go-Live test without damaging the data.

## 7. Challenges faced

- **The mutating table error.** I wanted the capacity check in the insert trigger first. It only failed with `INSERT ... SELECT`, so I had to test that case on purpose to see it.
- **The WHEN clause.** I could not use the package constant for 'Active' in it, so I had to write the value out and explain why.
- **Expected numbers that did not match my data.** The brief expects 71 rows in G1, U = 73 in G17 and 75 enrollments in G18. My database has 70 enrollments, 66 of them with a score, so each of my counts is 5 lower. I checked that the counts still add up (66 + 1 + 1 = 68) and explained it in the report.
- **Keeping DDL out of the test.** `ALTER TRIGGER` commits, so I moved the trigger management into a separate script.
- **Reading long error stacks.** The ORA-06512 and ORA-04088 lines made the output long. I learned to look for the ORA-201xx line first, because that is the message from `trg_support_pkg`.
