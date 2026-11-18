
# ADVENTIST UNIVERSITY OF CENTRAL AFRICA (AUCA)

**Department:** Information Technology

**Course:** INSY 8311 – Database Development with PL/SQL

**Assignment:** Assignment 6 – Guarding the Registrar Data: Triggers

**Student Name:** MUTANGANA Joseph

**Student ID:** 29061

---

## Phase 0: Setup and SQL Baseline

### 0.1 Audit Table and Sequence

Created the `ENROLLMENT_AUDIT` table to store the history of changes made to the `ENROLLMENTS` table.

Also created the `ENROLLMENT_AUDIT_SEQ` sequence to generate unique audit IDs.

### 0.2 SQL Baseline Results

Executed three SQL queries to check the existing data before implementing triggers.

| Query | Description | Rows Returned |
|---|---|---:|
| 1 | Grade mismatches | 13 |
| 2 | Capacity violations | 0 |
| 3 | Student formatting issues | 0 |

### Observations

- **Grade mismatches:** 13 rows were returned, showing that some stored letter grades did not match their corresponding scores.
- **Capacity check:** No rows were returned, meaning no course exceeded its maximum number of active enrollments.
- **Formatting check:** No rows were returned, meaning all checked student names and email addresses were correctly formatted.

---
### Phase 3 – Question 1: Course Capacity Validation

When we put the capacity check in a row-level trigger, Oracle can return the error `ORA-04091` when we run an `INSERT ... SELECT`.

This happens because the trigger tries to read the `ENROLLMENTS` table while Oracle is still changing that same table.

A statement-level trigger solves this problem because it runs after the whole SQL statement has finished.

That is why I used an AFTER STATEMENT trigger for `trg_enrollments_capacity`.

## Phase 5: Questions

### Question 2: Why is ALTER TRIGGER considered DDL, and why should trigger management be kept outside the Go-Live test script?

`ALTER TRIGGER` is a DDL statement because it changes a database object.

DDL statements automatically commit pending changes. This means they can make our test changes permanent before we get a chance to roll them back.

For this reason, trigger management should be kept outside the Go-Live test script. This allows all Go-Live tests to run in one transaction and be rolled back together.

### Question 3: Which checks in Assignment 5's registrar_pkg are now redundant because of triggers R3, R4 and R11? Should they be removed or kept? Why?

The following checks are now repeated in the database triggers:

- **R3:** Checking whether a student is Active before enrollment.
- **R4:** Checking whether a course has available capacity.
- **R11:** Checking whether a student's GPA is at least 3.0 before enrolling in a 500-level course.

I would keep these checks in `registrar_pkg` because they give users early feedback before performing an operation.

The triggers provide another layer of protection by enforcing the same rules even when someone uses direct SQL instead of calling the package.

---

## How the Triggers Work Together

The triggers work together to protect the Registrar database and keep its data correct.

- `trg_students_validate` checks student names, email addresses and status before inserting or updating a student.
- `trg_enrollments_before_insert` sets the default enrollment date and status. It also checks whether the student is Active and whether the GPA is enough for a 500-level course.
- `trg_enrollments_score` checks scores, rounds them to the nearest 0.5 and calculates the correct letter grade.
- `trg_courses_protect` prevents deleting courses that have enrollments and prevents reducing course capacity below the number of active enrollments.
- `trg_enrollments_maintenance` prevents enrollment changes when maintenance mode is ON.
- `trg_enrollments_capacity` checks course capacity after enrollment changes.
- `trg_enrollments_audit` records enrollment INSERT, UPDATE and DELETE operations in the `ENROLLMENT_AUDIT` table.
- `trg_students_status_cascade` changes a student's active enrollments to Dropped when the student's status changes from Active to another status.

Together, these triggers protect the database even when users make changes using direct SQL statements instead of calling procedures.

## Order of Triggers When Inserting into ENROLLMENTS

When a new record is inserted into the `ENROLLMENTS` table, the triggers work in the following order:

1. `trg_enrollments_maintenance` fires BEFORE the INSERT statement. It checks whether maintenance mode is ON.
2. `trg_enrollments_before_insert` fires BEFORE EACH ROW. It checks the student status, sets default values and checks the GPA requirement.
3. `trg_enrollments_score` also fires BEFORE EACH ROW. It validates the score and calculates the letter grade.
4. `trg_enrollments_audit` fires AFTER EACH ROW. It records the new enrollment in the audit table.
5. `trg_enrollments_capacity` fires AFTER the INSERT statement. It checks whether the course capacity has been exceeded.

The two BEFORE EACH ROW triggers are both executed before the row is inserted. Oracle does not guarantee their relative order because no explicit trigger ordering was defined.

## Design Decisions

- I used row-level triggers for checks that need to examine or change individual records.
- I used a statement-level trigger for course capacity validation to avoid the mutating-table problem.
- I created `trg_support_pkg` to keep error codes and maintenance mode management in one place.
- I reused `reg_util_pkg` for score rounding and letter grade calculation instead of repeating the same logic.
- I created the `ENROLLMENT_AUDIT` table and sequence to keep a history of enrollment changes.
- I kept the checks in `registrar_pkg` even though some rules are now enforced by triggers. This gives users early feedback while the triggers provide database-level protection.

## Lessons Learned

- I learned how database triggers can protect data automatically.
- I understood the difference between row-level and statement-level triggers.
- I learned why a row-level trigger should not query the same table that is currently being modified.
- I learned how triggers can work together with packages.
- I learned how to use audit triggers to keep a history of database changes.
- I learned that DDL statements can commit pending transactions automatically.
- I also learned how ROLLBACK can restore the original data after testing.

## Challenges Faced

- At the beginning, the baseline query returned 13 grade mismatches. I used the score update test to correct them, and the grade mismatch query returned no rows.
- I had to understand how to use a statement-level trigger for course capacity validation instead of checking capacity inside a row-level trigger.
- I initially had difficulty executing the audit report directly in SQL Developer. I solved this by calling it inside an anonymous PL/SQL block.
- I encountered ORA-00955 when I tried to create the audit table and sequence again. I learned that these objects already existed from Phase 0.
- I had to be careful with transaction management because trigger management uses DDL statements that cause automatic commits.
- During the Go-Live tests, I used ROLLBACK and verification queries to confirm that the original students, enrollments, course capacity and audit records were restored.

---