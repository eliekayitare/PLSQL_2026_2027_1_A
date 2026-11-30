## Triggers, Auditing and Database Management

---

# PHASE 0: Setup and SQL Baseline

## 0.1 Audit Table

The `ENROLLMENT_AUDIT` table stores a history of changes made to enrollment records. It allows the database administrator to track who performed an operation, what was changed, and when the change occurred.

| Column | Purpose |
|---|---|
| `audit_id` | Unique identifier for each audit record |
| `enrollment_id` | Identifies the affected enrollment |
| `student_id` | Identifies the student |
| `course_id` | Identifies the course |
| `action` | Operation performed: I = Insert, U = Update, D = Delete |
| `old_status` | Enrollment status before the change |
| `new_status` | Enrollment status after the change |
| `old_score` | Score before the change |
| `new_score` | Score after the change |
| `old_grade` | Grade before the change |
| `new_grade` | Grade after the change |
| `changed_by` | Database user who performed the operation |
| `changed_at` | Date and time when the operation occurred |

## 0.2 Initial SQL Baseline

Before implementing the triggers, I performed three baseline checks to understand the existing database state.

**1. Grade mismatch check**

The query identified 13 records with grade mismatches across different courses.

**2. Course capacity check**

No course had an active enrollment count greater than its maximum capacity.

**3. Data formatting check**

No records with improperly formatted student names or email addresses were returned.

These queries established the initial state of the database and provided a reference for validating the trigger implementation.

---

# PHASE 1: TRG_SUPPORT_PKG, Error Codes and Maintenance Mode

## 1.1 Package Implementation

I implemented `trg_support_pkg` to centralize trigger-related error codes, error handling, and maintenance-mode management.

The package provides:
- Centralized error-code constants.
- A `raise_error` procedure for raising application-specific errors.
- A `set_maintenance_mode` procedure for controlling maintenance mode.
- An `is_maintenance_mode` function for checking the current maintenance state.

## 1.2 Package Testing

The package was tested using three cases.

**Test 1: Course Full Error**

Called `raise_error` using `c_err_course_full` and verified that the expected SQL error code was returned.

**Test 2: Invalid Score Error**

Called `raise_error` using `c_err_invalid_score` and verified that the expected error code was returned.

**Test 3: Maintenance Mode**

Enabled maintenance mode and verified that `is_maintenance_mode()` returned TRUE. Maintenance mode was then disabled and verified to return FALSE.

All three tests were designed to confirm that the package correctly manages error handling and maintenance mode.

---

# PHASE 2: Row-Level Validation Triggers (BEFORE Triggers)

This phase focused on implementing row-level triggers to enforce validation rules before database changes are completed.

## 2.1 `trg_students_validate`

**Objective:** Maintain student data quality by cleaning names and email addresses, providing default values, and rejecting invalid data.

**Requirements:**
- Remove unnecessary whitespace from student names.
- Normalize student names.
- Convert email addresses to lowercase and remove unnecessary whitespace.
- Provide a default student status when none is supplied.
- Reject invalid email addresses or statuses using error `-20101`.

**Testing:**

Inserted a student record with inconsistent formatting:

```sql
INSERT INTO students (
    student_id,
    first_name,
    last_name,
    email,
    status
)
VALUES (
    999,
    '  pRINCE  ',
    '  mUGISHA  ',
    ' PRINCE@GMAIL.COM ',
    NULL
);
```

Verified the stored record:

```sql
SELECT *
FROM students
WHERE student_id = 999;
```

The purpose was to confirm that the trigger automatically cleans the supplied values and applies the default status.

## 2.2 `trg_enrollments_before_insert`

**Objective:** Validate enrollment records before insertion.

**Requirements:**

When a new enrollment is inserted, the trigger:

1. Fills in a missing enrollment date.
2. Assigns a default enrollment status.
3. Retrieves the student's status and GPA.
4. Retrieves the course code.
5. Rejects students whose status is not Active using error `-20102`.
6. Rejects students with a GPA below 3.0 who attempt to enroll in a 500-level course using error `-20109`.

This ensures that enrollment eligibility is checked directly at the database level.

## 2.3 `trg_enrollments_score`

**Objective:** Maintain consistency between student scores and grades.

**Requirements:**
- Reject changes to a grade without a corresponding score change using error `-20105`.
- Reject scores outside the permitted range of 0–100 using error `-20104`.
- Round scores using `reg_util_pkg.round_score`.
- Automatically calculate the corresponding grade using `reg_util_pkg.letter_grade`.

This trigger ensures that grades are derived from valid scores rather than being independently modified.

## 2.4 `trg_courses_protect`

**Objective:** Protect course records from operations that could compromise enrollment integrity.

The trigger enforces two requirements:

**Requirement 1: Course Deletion Protection**

Prevent the deletion of a course that has existing enrollments using error `-20106`.

**Requirement 2: Course Capacity Protection**

Prevent the reduction of `max_students` below the current number of Active enrollments using error `-20107`.

### Testing

**Invalid Score**

```sql
UPDATE enrollments
SET score = 105
WHERE enrollment_id = 1001;
```

**Independent Grade Modification**

```sql
UPDATE enrollments
SET grade = 'A'
WHERE enrollment_id = 1001;
```

**Course Capacity Protection**

```sql
UPDATE courses
SET max_students = 1
WHERE course_id = 201;
```

**Course Deletion Protection**

```sql
DELETE FROM courses
WHERE course_id = 201;
```

These operations were used to verify that the triggers reject invalid operations according to the defined business rules.

---

# PHASE 3: Audit, Cascade and Statement-Level Triggers

This phase introduced auditing, automatic enrollment updates, capacity enforcement, and maintenance-mode protection.

## 3.1 `trg_enrollments_audit`

**Objective:** Automatically maintain an audit trail of enrollment operations.

The trigger records changes whenever an enrollment is:
- Inserted (I).
- Updated (U).
- Deleted (D).

The audit record captures the affected enrollment, student and course identifiers, old and new values, database user, and timestamp.

This provides traceability and accountability for enrollment modifications.

## 3.2 `trg_students_status_cascade`

**Objective:** Automatically update enrollment records when a student's status changes.

When a student's status changes from Active to another status, the trigger automatically changes all their Active enrollments to Dropped.

**Special implementation detail:**

A `WHEN` clause was used to restrict trigger execution to the relevant student-status transition.

This avoids executing the cascade operation when unrelated student updates occur.

## 3.3 `trg_enrollments_capacity`

**Objective:** Enforce course capacity after enrollment modifications.

After an INSERT or an UPDATE affecting enrollment status, the trigger checks whether any course has more Active enrollments than its configured `max_students`.

If a course exceeds its capacity, the trigger raises error `-20103`, causing the entire SQL statement to be rolled back.

This provides an additional layer of protection against capacity violations.

## 3.4 `trg_enrollments_maintenance`

**Objective:** Prevent enrollment modifications while the database is in maintenance mode.

The trigger prevents INSERT, UPDATE, and DELETE operations on `ENROLLMENTS` whenever maintenance mode is enabled.

It uses the maintenance-mode functionality implemented in `trg_support_pkg`.

This allows the database administrator to temporarily restrict enrollment modifications during maintenance activities.

## 3.5 Understanding the Mutating-Table Restriction

During implementation, I encountered an important Oracle trigger restriction known as the **mutating-table error**.

A mutating table is a table that is currently being modified by an INSERT, UPDATE, or DELETE statement.

When Oracle processes a row-level trigger, it executes the trigger for each affected row. A row-level trigger cannot safely query the same table that is currently being modified. Attempting to do so can cause Oracle error `ORA-04091`.

For example, if a row-level trigger on `ENROLLMENTS` attempts to query `ENROLLMENTS` while an INSERT operation is still being processed, Oracle detects that the table is mutating and raises an error.

**Why does this happen?**

Oracle enforces this restriction to protect data consistency and prevent triggers from reading an inconsistent intermediate state of the table.

**How was this addressed?**

The solution was to use a statement-level trigger for capacity validation.

There is an important difference between the two trigger types:

- A row-level trigger executes once for every affected row.
- A statement-level trigger executes once after the entire SQL statement has completed.

At the statement-level execution point, Oracle allows the trigger to query the modified table because the row modifications for that statement have finished.

### Testing

The following operation was used to test enrollment capacity handling:

```sql
INSERT INTO enrollments (
    enrollment_id,
    student_id,
    course_id,
    enrollment_date,
    status
)
SELECT
    9000 + s.student_id,
    s.student_id,
    201,
    SYSDATE,
    'Active'
FROM students s
WHERE s.status = 'Active'
  AND s.student_id IN (1001, 1002, 1003);
```

This test attempts to insert multiple enrollment records in one SQL statement, allowing the statement-level capacity trigger to validate the final enrollment count.

---

# PHASE 4: Audit Reporting

## 4.1 `report_pkg.audit_report`

The `report_pkg` was extended with an audit-reporting procedure to retrieve and present enrollment audit information.

**Objective:**

Generate an audit report showing enrollment changes, including:
- The affected student.
- The affected course.
- The enrollment identifier.
- The operations performed.
- The old and new values.
- The user who performed the operation.
- The date and time of the operation.

The procedure uses cursors to retrieve and process audit records and produces a summary of INSERT, UPDATE, and DELETE operations.

## 4.2 Testing the Audit Procedure

The procedure was tested using:

```sql
BEGIN
    report_pkg.audit_report;
END;
/
```

The purpose was to verify that the procedure could retrieve audit records and generate the expected report.

---

# PHASE 5: Go-Live Testing and Trigger Management

## 5.1 Go-Live Testing

The Go-Live test script, `06_go_live_test.sql`, was created to verify that database rules are enforced even when users bypass the `registrar_pkg` procedures and execute direct SQL statements.

The tests covered:
- Student data validation.
- Enrollment eligibility.
- GPA restrictions.
- Automatic enrollment status changes.
- Course capacity enforcement.
- Score validation and grade calculation.
- Course deletion protection.
- Maintenance-mode enforcement.
- Audit record generation.

Each test was executed independently, with expected errors handled and checked against the corresponding error codes.

The successful tests and expected-error tests were used to confirm that the database triggers enforced the intended business rules.

The Go-Live test concluded with a ROLLBACK to restore the original database state.

## 5.2 Trigger Management — `07_trigger_management.sql`

A separate DBA script was created to manage and verify the database triggers after Go-Live testing.

The script performs the following operations:

1. Lists triggers from `USER_TRIGGERS`, including their table, trigger type, triggering event, and status.
2. Disables `trg_enrollments_audit`.
3. Updates an enrollment record using:

```sql
UPDATE enrollments
SET score = score
WHERE enrollment_id = 1;
```

4. Uses SQL queries to verify that no new audit record was written while the audit trigger was disabled.
5. Rolls back the test update.
6. Enables `trg_enrollments_audit` again.
7. Verifies that the triggers and packages have valid compilation statuses and that all triggers are enabled.
8. Executes the three Phase 0 baseline queries again to compare the database state.

This confirms that the audit trigger can be temporarily disabled and restored and that the database objects remain valid.

---

# README QUESTIONS

## Question 1: Which checks inside `registrar_pkg` have become redundant now that triggers enforce rules R3, R4 and R11?

The checks that have become redundant in `registrar_pkg` are the three validations inside the private `can_enroll` function that are now also enforced by database triggers:

1. **Student status validation:** Checks whether a student is Active before allowing enrollment.
2. **Course capacity validation:** Checks whether a course has available seats before accepting another enrollment.
3. **Minimum GPA validation:** Checks whether a student's GPA meets the minimum requirement of 3.0 for 500-level courses.

Although these checks are now enforced by triggers, I would keep all three validations inside `registrar_pkg`.

There are two main reasons:

**1. Better user experience**

The package can detect problems before attempting an INSERT and return understandable messages such as `STUDENT NOT ACTIVE`, `COURSE FULL`, and `GPA TOO LOW`.

This allows the application to communicate the reason for a rejected enrollment more clearly.

**2. Data integrity and security**

Database triggers provide another layer of protection by enforcing these rules even when someone inserts or updates records directly without using `registrar_pkg`.

**Conclusion**

The checks are logically redundant because the same business rules are enforced in two places. However, keeping them is beneficial.

The package improves user feedback, while database triggers provide a final layer of protection to guarantee data integrity.

This approach is known as **defence in depth**.

## Question 2: `ALTER TRIGGER` is a DDL statement. Explain what this means for uncommitted changes in your session and why trigger management is kept out of the Go-Live test script.

`ALTER TRIGGER` is a DDL (Data Definition Language) statement because it modifies the definition or state of a database object rather than manipulating ordinary table records.

In Oracle, executing a DDL statement causes an implicit COMMIT. This has two important consequences:

1. Oracle automatically commits all pending, uncommitted transactions in the current session before executing the DDL statement.
2. If the DDL statement executes successfully, Oracle commits it as well.

For example:

```sql
UPDATE enrollments
SET score = 90
WHERE enrollment_id = 1;

ALTER TRIGGER trg_enrollments_audit DISABLE;

ROLLBACK;
```

The UPDATE may already have been committed automatically before Oracle executes `ALTER TRIGGER`. Therefore, the subsequent ROLLBACK cannot undo that update.

**Why is trigger management kept out of the Go-Live test script?**

The Go-Live test script is designed to test database rules within a single transaction and then use ROLLBACK to restore the original database state.

Including `ALTER TRIGGER` would cause an implicit commit, potentially making earlier test changes permanent and preventing the final rollback from restoring the original state.

Therefore, trigger management is placed in a separate DBA script, `07_trigger_management.sql`, to avoid interfering with the Go-Live transaction.

**Conclusion**

DDL statements such as `ALTER TRIGGER` cause implicit commits in Oracle. Keeping them separate protects the integrity of the Go-Live testing process and ensures that its changes can be rolled back safely.

---

# FINAL CONCLUSION

This assignment demonstrates how Oracle PL/SQL packages and database triggers can work together to enforce business rules, maintain data consistency, and improve database reliability.

The implementation introduced centralized error handling, row-level validation, automatic enrollment management, course capacity enforcement, maintenance-mode protection, enrollment auditing, and audit reporting.

The Go-Live tests demonstrated how database rules can be enforced even when application-level procedures are bypassed. The separate trigger-management script also demonstrated how database administrators can inspect, disable, enable, and validate triggers safely.

Overall, the assignment provided practical experience in developing a database system with stronger data integrity, controlled operations, auditing, and transaction management.
