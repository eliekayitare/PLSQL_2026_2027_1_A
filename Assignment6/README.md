# INSY 8311 – Assignment 6: Database Triggers

**Student:** Arnold Gusenga | **ID:** 29820
**Course:** INSY 8311 – Database Development with PL/SQL

## What I built

For this assignment I added triggers to the registrar database so the business rules are enforced by the database itself, whatever application or SQL statement changes the data. I also added a way to audit enrollment changes and to block them during maintenance.

**Supporting objects**
- `TRG_SUPPORT_PKG` holds the error codes and messages, a procedure to raise errors, and the maintenance-mode switch.
- `ENROLLMENT_AUDIT` (with `ENROLLMENT_AUDIT_SEQ`) records every enrollment insert, update and delete: old and new status, score and grade, who made the change, and when.

**The eight triggers**

| Trigger | What it does |
|---|---|
| `TRG_STUDENTS_VALIDATE` | Cleans names and emails, checks the email and status are valid |
| `TRG_ENROLLMENTS_BEFORE_INSERT` | Sets defaults, allows only active students, requires GPA 3.0+ for 500-level courses |
| `TRG_ENROLLMENTS_SCORE` | Checks scores are 0–100, rounds them to the nearest 0.5, sets the grade, and blocks grade changes made without a score change |
| `TRG_COURSES_PROTECT` | Stops deleting courses that have enrollments or lowering capacity below active enrollments |
| `TRG_ENROLLMENTS_AUDIT` | Writes every enrollment change to the audit table |
| `TRG_STUDENTS_STATUS_CASCADE` | Drops a student's active enrollments when they stop being Active |
| `TRG_ENROLLMENTS_CAPACITY` | Rejects enrollments that push a course over capacity |
| `TRG_ENROLLMENTS_MAINTENANCE` | Blocks enrollment changes while maintenance mode is on |

## Assignment questions

**1. Why can a row-level capacity trigger fail, and why is a statement-level trigger better?**
A row-level trigger that counts rows in `ENROLLMENTS` while that same table is being changed hits the mutating-table error (ORA-04091), because the table is in the middle of the change. A statement-level trigger runs once after the whole statement has finished, so it sees the final state and can count safely. That is why `TRG_ENROLLMENTS_CAPACITY` is statement-level.

**2. Why should `ALTER TRIGGER` be run outside the go-live transaction?**
`ALTER TRIGGER` is DDL, and DDL commits implicitly. Running it in the middle of the test transaction would commit my test changes and break the rollback. So I did trigger management separately in Phase 6.

**3. Should the Assignment 5 registrar package checks be kept?**
Yes. The triggers are the final safeguard because they work no matter how the data is changed. The package checks still help because they give users clearer messages before the trigger has to step in. Keeping both is safer.

## Results

**Go-live tests: 18 of 18 passed (G1–G18).**

**Audit report during the tests:** 2 inserts, 2 updates, 1 delete (5 actions in total).

**Rollback check:**
- Enrollment 76 went back to score 92.5, grade A, status Active.
- Student 1049 went back to Active.
- Course 115 went back to capacity 35.
- No test audit records remained.

**Trigger management (Phase 6):** I disabled the audit trigger, updated enrollment 76, and confirmed no audit row was written. I then rolled back the update and re-enabled the trigger. At the end, all eight triggers were ENABLED, and `REPORT_PKG` and `TRG_SUPPORT_PKG` (specification and body) were VALID.

## What I learned

Putting the rules in triggers means they apply to every change to the data, not just the ones that go through my packages. I also learned how the mutating-table error shows up in practice, and why DDL such as `ALTER TRIGGER` has to stay out of a transaction you plan to roll back.