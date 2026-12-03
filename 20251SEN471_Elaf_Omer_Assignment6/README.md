# Assignment 6 – Guarding the Registrar Data: Triggers

**Course:** INSY 8311 – Database Development with PL/SQL  
**University:** Adventist University of Central Africa (AUCA)  
**Student:** Elaf Omer Bakheet Ahmed  
**Student ID:** 20251SEN471
**Instructor:** Elie Kayitare

---

## 1. Project Overview

This assignment focuses on using Oracle PL/SQL triggers to protect the Registrar database and enforce business rules automatically.

The main purpose is to make sure that important database operations follow the required rules, maintain correct data, prevent invalid changes, and keep an audit record of changes made to student enrollments.

The existing database tables used in this assignment are:

- `STUDENTS`
- `COURSES`
- `ENROLLMENTS`
- `EMPLOYEES`
- `DEPARTMENTS`

A new table, `ENROLLMENT_AUDIT`, was created to store information about enrollment changes.

## 2. Implementation Summary

### Phase 0 – Setup and SQL Baseline

I created the `ENROLLMENT_AUDIT` table and its sequence, `ENROLLMENT_AUDIT_SEQ`.

The audit table stores information about enrollment insertions, updates, and deletions. It includes the enrollment ID, student ID, course ID, action type, old and new values for status, score and grade, the user who made the change, and the date and time of the change.

I also executed three baseline queries:

1. **Grade mismatch check:** Identifies enrollment records where the stored grade does not match the grade calculated from the score. The query returned 11 rows before the trigger-based correction.
2. **Course capacity check:** Identifies courses where the number of active enrollments is greater than the allowed capacity.
3. **Student formatting check:** Identifies student records with incorrectly formatted names or email addresses.

These queries help identify existing data problems and provide a way to check the database after implementing the triggers.

### Phase 1 – Trigger Support Package

I created the package `TRG_SUPPORT_PKG`.

This package provides shared error-code constants and procedures used by the triggers. Instead of writing different error messages inside every trigger, the triggers call the same package when a business rule is violated.

The package includes error codes for:

- Invalid student information: `-20101`
- Student not active: `-20102`
- Course is full: `-20103`
- Invalid score: `-20104`
- Direct grade modification: `-20105`
- Course in use: `-20106`
- Course capacity too low: `-20107`
- Maintenance mode: `-20108`
- GPA too low for a 500-level course: `-20109`

It also contains maintenance-mode functions. The `SET_MAINTENANCE_MODE` procedure changes the maintenance-mode state, while `IS_MAINTENANCE_MODE` checks whether maintenance mode is active.

### Phase 2 – Row-Level Validation Triggers

Four row-level triggers were created.

**1. `TRG_STUDENTS_VALIDATE`**

This trigger runs before inserting or updating a student record. It:

- Removes unnecessary spaces from names and email addresses.
- Converts first and last names to proper capitalization.
- Converts email addresses to lowercase.
- Sets the default student status to `Active` when no status is provided.
- Checks the email format.
- Rejects student records with invalid status values.

**2. `TRG_ENROLLMENTS_BEFORE_INSERT`**

This trigger runs before inserting an enrollment. It:

- Sets the enrollment date to the current date when it is missing.
- Sets the enrollment status to `Active` when it is missing.
- Checks whether the student is active.
- Checks the student's GPA when enrolling in a 500-level course.
- Rejects enrollment when the student does not satisfy the required conditions.

**3. `TRG_ENROLLMENTS_SCORE`**

This trigger runs before inserting or updating enrollment scores or grades. It:

- Rejects scores outside the range of 0 to 100.
- Uses `REG_UTIL_PKG.ROUND_SCORE` to round scores to the nearest 0.5.
- Uses `REG_UTIL_PKG.LETTER_GRADE` to calculate the corresponding letter grade.
- Prevents changing a grade directly without changing the score.
- Sets the grade to `NULL` when the score is `NULL`.

**4. `TRG_COURSES_PROTECT`**

This trigger protects course records. It:

- Prevents deleting a course that already has enrollments.
- Prevents reducing the maximum number of students below the number of currently active enrollments.

### Phase 3 – Audit, Cascade and Statement-Level Triggers

Four additional triggers were created.

**1. `TRG_ENROLLMENTS_AUDIT`**

This trigger records enrollment changes in `ENROLLMENT_AUDIT`.

It records:

- `I` when an enrollment is inserted.
- `U` when an enrollment is updated.
- `D` when an enrollment is deleted.

For updates and deletions, it preserves the old values. This makes it possible to review how enrollment information changed.

**2. `TRG_STUDENTS_STATUS_CASCADE`**

This trigger runs after a student's status changes from `Active` to another status.

It automatically changes all active enrollments belonging to that student to `Dropped`. This prevents a student who is no longer active from keeping active enrollments.

**3. `TRG_ENROLLMENTS_CAPACITY`**

This statement-level trigger checks course capacity after enrollment insertions or status updates.

It counts active enrollments and raises the course-full error if a course exceeds its maximum capacity.

**4. `TRG_ENROLLMENTS_MAINTENANCE`**

This trigger checks whether maintenance mode is active before an enrollment is inserted, updated, or deleted.

If maintenance mode is active, it blocks the operation using error code `-20108`.

### Phase 4 – Audit Report

I added the `AUDIT_REPORT` procedure to the `REPORT_PKG` package.

The procedure uses two cursors:

- An outer cursor retrieves distinct enrollments that have audit records since the requested timestamp.
- An inner parameterized cursor retrieves the changes belonging to each enrollment.

The report displays the enrollment ID, student name, course code, action type, old and new status, score and grade, the user who made the change, and the time of the change.

At the end, it displays the total number of insertions, updates, and deletions.

### Phase 5 – Go-Live Tests and Trigger Management

I executed the Go-Live tests G1–G18 to check the behavior of the triggers and the audit system.

The tests covered:

- Student data validation.
- Enrollment defaults and student eligibility.
- GPA requirements.
- Course capacity protection.
- Score validation and automatic grade calculation.
- Protection against direct grade changes.
- Course deletion protection.
- Maintenance mode.
- Enrollment auditing.
- Data verification after rollback.

I also prepared a trigger management script to list triggers, disable and re-enable the audit trigger for testing, and check the status of database triggers and packages.

---

## 3. Go-Live Test Results

The following table summarizes the actual results recorded during testing.

| Test | Actual result recorded |
|---|---|
| G1 | 58 rows updated; grade mismatch query returned 0 rows |
| G2 | Student stored as Jane / Doe / jane.doe@email.com / Active |
| G3 | Error `-20101` |
| G4 | Error `-20101` |
| G5 | Enrollment 76 created with date 2026-12-03 and status Active |
| G6 | Insert succeeded unexpectedly |
| G7 | One active enrollment was changed to Dropped |
| G8 | Error `-20102` |
| G9 | Course 115 capacity was set to 3 |
| G10 | Error `-20103` |
| G11 | Error `-20107` |
| G12 | Score stored as 87.5 and grade as B |
| G13 | Error `-20104` |
| G14 | Error `-20105` |
| G15 | Error `-20106` |
| G16 | Error `-20108` |
| G17 | Audit counts: I = 2, U = 60, D = 0 |
| G18 | After rollback: 62 enrollments, 50 students, course 115 capacity 45, audit rows 0 |

Some tests did not produce the expected results. These differences are listed in the testing notes below and should be investigated before treating the assignment as fully verified.

---

## 4. Testing Notes and Observations

**G1 – Grade correction**

The update affected 58 rows instead of the expected 71. However, the grade mismatch query returned zero rows afterward. This means the query found no remaining grade mismatches among the records it checked. The difference in the number of updated rows should be investigated.

**G5 and G6 – Enrollment insertion and GPA validation**

G5 successfully inserted enrollment 76. However, G6 was expected to reject an enrollment for student 1016 in course 110 because of the GPA requirement. The recorded output says that the insert succeeded unexpectedly. Therefore, the GPA validation test did not pass as expected and needs further investigation.

**G17 – Audit summary**

The recorded audit summary was I = 2, U = 60, D = 0, while the expected values were I = 1, U = 73, D = 0. The difference should be checked against the audit records generated during the test session.

**G18 – Rollback verification**

The recorded final state was 62 enrollments, 50 students, course 115 capacity of 45, and zero audit rows. The expected state was 75 enrollments, 50 students, course 115 capacity of 35, and zero audit rows. The enrollment count and course capacity do not match the expected values, so the transaction and rollback sequence should be reviewed.

---

## 5. Important PL/SQL Concepts Used

During this assignment, I worked with the following concepts:

- **Database triggers:** PL/SQL programs that execute automatically when specified database events occur.
- **BEFORE triggers:** Execute before the database operation is completed, allowing validation or modification of incoming values.
- **AFTER triggers:** Execute after the triggering operation.
- **Row-level triggers:** Execute once for each affected row.
- **Statement-level triggers:** Execute once for the whole SQL statement.
- **`:OLD` and `:NEW`:** Refer to the previous and incoming values of a row in a row-level trigger.
- **`RAISE_APPLICATION_ERROR`:** Raises a custom application error when a business rule is violated.
- **Sequences:** Generate unique numeric values, such as audit IDs.
- **Cursors:** Retrieve and process query results row by row.
- **Package variables:** Store package state, such as the maintenance-mode flag.
- **Rollback:** Cancels uncommitted changes in the current transaction.

---

## 6. Conclusion

This assignment demonstrates how PL/SQL triggers and packages can be used to enforce business rules and protect the Registrar database.

The implementation includes student validation, enrollment eligibility checks, GPA requirements, score and grade validation, course capacity protection, automatic enrollment status updates, audit logging, and maintenance-mode control.

The Go-Live tests demonstrated that several validation and protection rules returned their expected error codes. However, G1, G5/G6, G17, and G18 contain differences that require further investigation. These issues should be resolved and retested before considering the implementation fully verified.

The assignment provided practical experience with row-level and statement-level triggers, package procedures and functions, audit logging, cursors, exception handling, and transaction management.