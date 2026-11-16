# PL/SQL Assignment 4
- **AUCA Registrar Module :**  AUCA_Procedures and Functio
- **Course:**  INSY 8311: Database Development with PL/SQ
- **Institution:**  Adventist University of Central Africa (AUCA)
- **Database:** Oracle XEPDB1 (LECTURER Schema)

## 1. Project Overview

This project implements a Registrar Module that enforces university business rules for student enrollment, score recording, and GPA calculation.

Instead of allowing direct table modifications, database operations are handled through controlled PL/SQL functions and procedures. Significant actions are recorded in the `REGISTRAR_LOG` table to provide an audit trail.

The module implements the following business rules:

- **R1:** Only active students can enroll in courses.
- **R2:** Duplicate enrollments are not allowed.
- **R3:** Course capacity must never be exceeded.
- **R4:** Students enrolling in 500-level courses must have a minimum GPA of 3.0.
- **R5–R6:** Scores are validated, rounded to the nearest 0.5, and converted into letter grades.
- **R7:** Student GPA is recalculated according to the assignment requirements.
- **R8:** Significant database actions are recorded in the audit log.
- **R9:** No `COMMIT` or `ROLLBACK` statements are used inside functions or procedures.

## 2. Project Structure

The project is organized into five phases. The SQL scripts should be executed in numerical order.

| File                           | Phase | Description                                                                         |
| ------------------------------ | ----: | ----------------------------------------------------------------------------------- |
| `01_setup_and_baseline.sql`    |     0 | Creates the `REGISTRAR_LOG` table and sequence, then executes baseline SQL reports. |
| `02_functions.sql`             |     1 | Creates five helper functions for validation and calculations.                      |
| `03_procedures.sql`            |     2 | Creates procedures for logging, enrollment, score recording, and GPA calculation.   |
| `04_batch_and_reports.sql`     |     3 | Implements batch GPA recalculation and course reporting using cursors.              |
| `05_registration_day_test.sql` |     4 | Runs an integration test simulating a registration day and ends with `ROLLBACK`.    |

## 3. Database Objects Created

### Functions: Phase 1

The project creates five helper functions:

- **`fn_letter_grade`** : Converts a numeric score into a letter grade from A to F.
- **`fn_student_name`** : Returns a student's full name or `Unknown student` if the student is not found.
- **`fn_seats_left`** : Calculates the number of remaining seats in a course.
- **`fn_student_average`** : Calculates the average of a student's graded scores.
- **`fn_can_enroll`** 
;Returns `OK` when enrollment is allowed or a message explaining the first failed business rule.

###  Procedures :Phases 2 and 3

The project creates the following procedures:

- **`pr_log_action`** : Central procedure for recording significant actions in the audit log.
- **`pr_round_score`** : Rounds a score to the nearest 0.5 using an `IN OUT` parameter.
- **`pr_enroll_student`** :Enrolls a student after checking the required business rules.
- **`pr_record_score`** : Records a student's score and assigns the corresponding letter grade.
- **`pr_recalculate_gpa`** : Recalculates the GPA of an individual student.
- **`pr_recalculate_all_gpas`** :Recalculates GPAs for multiple students using a cursor.
- **`pr_course_report`** :Generates a course report using nested cursors.

## 4. Design Decisions

###  Why `fn_can_enroll` Returns VARCHAR2 Instead of BOOLEAN

Oracle SQL does not support calling a PL/SQL function that returns `BOOLEAN` directly from a SQL statement in the same way as SQL-compatible return types.

For this reason, `fn_can_enroll` returns a `VARCHAR2` value:

- `OK` when enrollment is allowed.
- A clear rejection message when a business rule is not satisfied.

This design allows the function to be used in PL/SQL conditions and SQL queries. It also provides the calling procedure with a clear reason when enrollment is rejected.

###  Other Design Choices

- **Code reuse:** Shared operations use helper functions and central procedures to reduce code duplication.
- **`%TYPE` anchors:** Parameters and variables that hold database column values use `%TYPE` where appropriate, helping maintain consistency with the table definitions.
- **Standalone objects:** Functions and procedures are created independently because the assignment requires standalone database objects. Packages are not used in this assignment.
- **Explicit cursors:** The course report uses an explicit outer cursor and a parameterized inner cursor to demonstrate nested cursor processing.
- **Transaction management:** The integration test ends with `ROLLBACK` so that test changes are not permanently saved.

## 5. How to Run the Project

###  Database Connection

1. Open Oracle SQL Developer or SQL\*Plus.
2. Connect to the Oracle `XEPDB1` database using the `LECTURER` schema.
3. Ensure that the database is available before executing the scripts.

### 5.2 Script Execution Order

Execute the following scripts in numerical order:

```sql
@01_setup_and_baseline.sql
@02_functions.sql
@03_procedures.sql
@04_batch_and_reports.sql
@05_registration_day_test.sql
```

In SQL Developer, open each script and execute it in the correct order.

Enable the `DBMS_OUTPUT` panel to view messages generated by the procedures and test script.

###  Integration Test

The final script, `05_registration_day_test.sql`, is designed to demonstrate the interaction of the different module components, including:

- Enrollment validation.
- Score recording and grading.
- GPA recalculation.
- Course reporting.
- Audit logging.
- Transaction rollback.

Review the actual execution output in Oracle to confirm the results and verify that the test changes have been rolled back.

## 6. Lessons Learned

Working on this project provided practical experience in the following areas:

- Functions called from SQL should avoid data-changing operations and use return types supported by SQL.
- A central logging procedure helps maintain a consistent audit trail and reduces duplicated code.
- `IN OUT` parameters provide a useful way to modify values within procedures.
- Nested cursors provide control over complex reports but require careful variable declaration and scoping.
- Integration tests that use `ROLLBACK` help verify database operations without permanently saving test data.
- Separating database functionality into phases makes the project easier to organize, execute, and maintain.

## 7. Challenges Encountered

### Order of Business Rule Validation

The enrollment function must check the business rules in the required order: student existence, student status, course existence, duplicate enrollment, available capacity, and GPA eligibility. Maintaining this order required careful implementation and testing.

### Finding the Newly Created Enrollment ID

During the registration-day test, the score for student 1010 in course 103 must be recorded using the newly created enrollment ID rather than a hard-coded value. This requires retrieving the correct enrollment ID from the database.

###  GPA Recalculation Edge Cases

The GPA calculation must handle students who have no graded courses. It must also avoid unnecessary updates and log entries when the calculated GPA has not changed.

### Cursor Report Formatting

Generating a readable course report with grade distributions (A, B, C, D, and F) and department totals requires careful use of cursor variables and `DBMS_OUTPUT`.

## 8. Conclusion

The AUCA Registrar Module demonstrates how Oracle PL/SQL functions and procedures can be used to implement a structured database application.
The project combines SQL, functions, procedures, parameter handling, cursors, business-rule validation, audit logging, and transaction management. The integration test is designed to verify that the different components work together according to the university's business rules while protecting the database from permanent test changes through transaction rollback.

## 9. Student Information

**Name:** Gisele Dushimimana
**Student ID:** 26710
**Branch:** `26710_gisele_dushimimana_assignment4`


.
