# Assignment 6: Guarding the Registrar Data – Triggers

**Course:** Database Development with PL/SQL  
**Student:** Alaa Balhusn  
**Student ID:** 28530

## 1. Project Overview

The purpose of this assignment was to protect the Registrar database using Oracle database triggers. The triggers automatically validate data, enforce business rules, maintain consistency, and record changes.

The main goal was to make sure that the database remains protected even when users perform INSERT, UPDATE, or DELETE statements directly, without using the procedures in `REGISTRAR_PKG`.

## 2. How the Triggers Work Together

The triggers work together to enforce the assignment's business rules.

### Student triggers

- **TRG_STUDENTS_VALIDATE:** Validates student information, including names, email addresses, and status values. It also applies the default student status when necessary.
- **TRG_STUDENTS_STATUS_CASCADE:** When an Active student changes to a non-Active status, the trigger automatically changes that student's Active enrollments to Dropped.

### Enrollment triggers

- **TRG_ENROLLMENTS_MAINTENANCE:** Checks whether maintenance mode is enabled. If it is enabled, enrollment INSERT, UPDATE, and DELETE operations are blocked.
- **TRG_ENROLLMENTS_BEFORE_INSERT:** Applies enrollment defaults and checks enrollment requirements, including student eligibility and the GPA requirement for 500-level courses.
- **TRG_ENROLLMENTS_SCORE:** Validates scores, rounds them to the nearest 0.5, calculates the corresponding grade, and prevents independent grade changes.
- **TRG_ENROLLMENTS_AUDIT:** Records enrollment INSERT, UPDATE, and DELETE operations in the `ENROLLMENT_AUDIT` table. It stores old and new values, the database user, and the date and time of the change.
- **TRG_ENROLLMENTS_CAPACITY:** Checks course capacity after an enrollment INSERT or status UPDATE statement. It prevents the number of Active enrollments from exceeding the course's maximum capacity.

### Course trigger

- **TRG_COURSES_PROTECT:** Prevents a course from being deleted when it has enrollments and prevents its capacity from being reduced below the current number of Active enrollments.

## 3. Order of Triggers for an INSERT on ENROLLMENTS

When an INSERT statement is executed on the `ENROLLMENTS` table, the triggers work in the following order:

1. **BEFORE STATEMENT:** `TRG_ENROLLMENTS_MAINTENANCE` checks whether maintenance mode is enabled. If maintenance mode is ON, the operation is rejected.
2. **BEFORE EACH ROW:** `TRG_ENROLLMENTS_BEFORE_INSERT` applies the required defaults and validates enrollment requirements.
3. **BEFORE EACH ROW:** `TRG_ENROLLMENTS_SCORE` validates and processes the score and grade.
4. **AFTER EACH ROW:** `TRG_ENROLLMENTS_AUDIT` records the enrollment change in the audit table.
5. **AFTER STATEMENT:** `TRG_ENROLLMENTS_CAPACITY` checks the total number of Active enrollments against the course capacity.

**Important:** The two BEFORE EACH ROW triggers operate at the same timing point. Oracle does not guarantee their execution order unless an explicit trigger ordering relationship is defined. The important sequence is that both row-level validations happen before the AFTER EACH ROW audit and the final AFTER STATEMENT capacity check.

If a validation fails, Oracle rejects the operation. The related changes made by that statement, including its audit changes, are rolled back.

## **4. Phase 0 – Baseline Checks**

Before creating the triggers, I checked the existing database to identify possible data-quality problems.

The first query checked whether the stored grades matched the grades calculated from the students' scores. It initially returned **13 rows**, showing that 13 enrollments had incorrect stored grades. After updating the affected scores to their existing values, the score trigger recalculated the grades automatically. The final query returned **0 rows**, confirming that all grades were correct.

The second query checked whether any course had more Active enrollments than its maximum capacity. It returned **0 rows**, meaning there were no course capacity violations.

The third query checked student information formatting, including first names, last names, email addresses, and statuses. It also returned **0 rows**, confirming that all student records followed the required formatting rules.

Therefore, the initial baseline revealed 13 grade mismatches, but no capacity or formatting issues. After correcting the grades, all three final baseline checks returned zero rows.

## 5. Phase 3 – Mutating Table Error

### README Question 1

**First, I tried to put the capacity check for Rule R4 inside `TRG_ENROLLMENTS_BEFORE_INSERT` and tested it using an `INSERT ... SELECT` statement.**

The test produced the following Oracle error:

`ORA-04091: table ALAA.ENROLLMENTS is mutating, trigger/function may not see it`

**What does the error mean?**

A mutating-table error happens when a row-level trigger tries to query or modify the same table that is currently being changed by the SQL statement.

In this case, the row-level trigger tried to check the number of Active enrollments in `ENROLLMENTS` while an INSERT statement was still inserting rows into that table.

The `INSERT ... SELECT` statement made the problem visible because it could insert multiple rows as part of one statement.

**Why does a statement-level trigger solve the problem?**

A statement-level trigger runs once after the complete SQL statement has finished processing its rows. Therefore, it can query the `ENROLLMENTS` table without encountering the row-level mutating-table restriction.

For this reason, I moved the capacity check to `TRG_ENROLLMENTS_CAPACITY`, an AFTER STATEMENT trigger.

This design allows the database to check the total number of Active enrollments after the INSERT or status UPDATE statement has completed.


## 6. Phase 5 – Design Questions

### README Question 2: ALTER TRIGGER and DDL

**ALTER TRIGGER is a DDL statement. What does this mean for uncommitted changes, and why is trigger management kept out of the Go-Live test script?**

DDL means Data Definition Language. DDL statements change database objects or their definitions.

`ALTER TRIGGER` is a DDL statement because it changes the state of a database trigger, for example, enabling or disabling it.

In Oracle, DDL statements cause an implicit COMMIT before execution and another COMMIT after successful execution. This means that any uncommitted changes in the current transaction can be committed automatically and cannot later be undone using ROLLBACK.

For this reason, trigger management was kept in a separate script, `07_trigger_management.sql`, rather than being included in `06_go_live_test.sql`.

The Go-Live script needs to run its tests in one transaction so that all test changes can be undone with a final ROLLBACK. Including ALTER TRIGGER statements in that script could commit test changes unexpectedly and prevent the expected rollback.

### README Question 3: Redundant Checks in REGISTRAR_PKG

**Now that triggers enforce Rules R3, R4, and R11, which checks inside the Assignment 5 REGISTRAR_PKG have become redundant? Would you remove them or keep them? Why?**

The checks that have become redundant are:

- **R3:** Checking whether a student is Active before allowing enrollment.
- **R4:** Checking whether the course has available capacity.
- **R11:** Checking whether a student has the required GPA of at least 3.0 for a 500-level course.

These rules are now enforced by database triggers. Therefore, even if someone inserts an enrollment directly using SQL instead of calling `REGISTRAR_PKG`, the database still protects the data.

I would keep these checks inside `REGISTRAR_PKG` rather than remove them.

There are several reasons for this decision:

1. The package provides validation when users use its public procedures.
2. It can provide clear error messages before attempting an operation.
3. The triggers provide an additional layer of protection for direct SQL statements and other applications.
4. Keeping both layers makes the system safer and helps maintain data integrity.

Although the checks are repeated, they serve different purposes: the package provides application-level validation, while the triggers enforce database-level protection.

## 7. Design Decisions

Several design decisions were important in this assignment:

- I used row-level triggers when the operation required checking or changing individual records.
- I used statement-level triggers for capacity validation to avoid the mutating-table error.
- I created a separate support package, `TRG_SUPPORT_PKG`, to centralize error codes, error messages, and maintenance-mode management.
- I used `REG_UTIL_PKG` for reusable functions such as score rounding and grade calculation.
- I created an audit table and sequence to record enrollment changes.
- I kept trigger management separate from the Go-Live tests because ALTER TRIGGER is DDL and can cause implicit commits.
- I avoided COMMIT and ROLLBACK inside triggers and stored procedures called by triggers.

## 8. Lessons Learned

During this assignment, I learned:

1. How Oracle triggers automatically enforce business rules when data changes.
2. The difference between row-level and statement-level triggers.
3. Why querying a mutating table inside a row-level trigger causes ORA-04091.
4. How triggers can work together to maintain data integrity.
5. How to use triggers to audit INSERT, UPDATE, and DELETE operations.
6. How DDL statements affect transaction control.
7. Why database-level validation is important even when application packages already validate data.
8. How to test database triggers using SQL statements and verify the results.

## 9. Challenges Faced

One of the main challenges was the mutating-table error encountered when I first tried to implement the course capacity check inside a row-level trigger. I solved this by moving the capacity check to an AFTER STATEMENT trigger.

Another challenge was making sure that the score and grade remained consistent. The trigger had to round scores correctly, calculate grades automatically, and reject independent grade changes.

I also had to test the maintenance-mode trigger, audit trigger, and student-status cascade to make sure that they worked together correctly.

During the Go-Live tests, the initial database contained 71 enrollments instead of the expected 75. I continued using the existing database rather than recreating the missing records. After ROLLBACK, the enrollment count correctly returned to 71.

The audit report recorded 1 INSERT, 70 UPDATE operations, and 0 DELETE operations, instead of the expected 1 INSERT, 73 UPDATE operations, and 0 DELETE operations. This difference reflects the actual operations performed during testing on the existing database.

The initial grade check also identified 13 mismatches. I corrected them through score updates, and the final mismatch count became zero.

## 10. Final Verification

At the end of the assignment, I verified the status of the triggers and packages.

- All eight triggers were VALID and ENABLED.
- The packages and package bodies were VALID.
- The audit trigger was successfully disabled and re-enabled during testing.
- The grade mismatch count was zero.
- The course capacity violation count was zero.
- The student formatting issue count was zero.
- The audit table contained zero records after the Go-Live rollback and cleanup.

The final checks confirmed that the triggers were working and that the database satisfied the tested business rules.

## 11. Conclusion

This assignment helped me understand how Oracle triggers can protect database information automatically. I learned how to enforce business rules at the database level, handle mutating-table errors, maintain an audit trail, and manage transactions safely.

The combination of packages and triggers provides multiple layers of protection and helps ensure that the Registrar database remains consistent and reliable.