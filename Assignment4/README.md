# AUCA Register Module – Assignment 4

**Course:** INSY 8311 – Database Development with PL/SQL  
**Student:** Alaa Faheem Saeed Balhusn  
**Student ID:** 28530  
**Group:** A  
**Database:** Oracle Database  
**Tool:** Oracle SQL Developer  
**Schema:** ALAA  

## 1. Module Organisation

The assignment is organised into four phases:

- **Phase 0 – Setup and SQL Baseline:** Creates `REGISTRAR_LOG` and `REGISTRAR_LOG_SEQ`, then runs baseline queries for course capacity, GPA differences, and students waiting for grades.
- **Phase 1 – Helper Functions:** Provides reusable functions for letter grades, student names, available seats, student score averages, and enrollment validation.
- **Phase 2 – Core Procedures:** Records registrar actions, rounds scores, enrolls students, records scores, and recalculates an individual student's GPA.
- **Phase 3 – Batch Processing and Reports:** Recalculates GPAs for qualifying active students and produces course reports using cursors.
- **Phase 4 – Registration-Day Integration Test:** Tests successful and rejected enrollments, score recording, GPA recalculation, reporting, logging, object validity, and rollback.

The module uses standalone functions and procedures. The procedures reuse helper functions and `PR_LOG_ACTION` instead of repeating the same business logic.

## 2. Important Design Decisions

### Why FN_CAN_ENROLL Returns VARCHAR2 Instead of BOOLEAN

`FN_CAN_ENROLL` returns a text result such as `OK`, `STUDENT NOT FOUND`, `STUDENT NOT ACTIVE`, `COURSE NOT FOUND`, `ALREADY ENROLLED`, `COURSE FULL`, or `GPA TOO LOW`.

This makes it easier for `PR_ENROLL_STUDENT` to understand the validation result, display the rejection reason, and record it in the registrar log.

A PL/SQL BOOLEAN function returns only `TRUE`, `FALSE`, or `NULL`. In Oracle versions that do not support using PL/SQL BOOLEAN values directly in SQL statements, a BOOLEAN-returning function cannot be called directly in a SQL statement such as `SELECT`. Attempting this results in a SQL datatype or compatibility error.

Returning `VARCHAR2` is therefore more useful for this function because it provides a clear explanation for accepting or rejecting an enrollment and can be used in SQL statements.

### Other Design Decisions

- `%TYPE` is used for parameters and variables that hold values from table columns so their datatypes remain consistent with the database.
- `FN_LETTER_GRADE` returns a letter grade as `VARCHAR2` and returns `NULL` when the input score is `NULL`.
- `FN_SEATS_LEFT` is reused by enrollment validation and the course report to avoid duplicating capacity calculations.
- `PR_LOG_ACTION` centralises inserts into the registrar log.
- `PR_ROUND_SCORE` uses an `IN OUT` parameter because it receives a score and returns the rounded score through the same variable.
- `PR_RECALCULATE_GPA` reuses `FN_STUDENT_AVERAGE` and updates the student's GPA only when a graded average exists and the GPA changes.
- Functions do not change database data.
- No function or procedure contains `COMMIT` or `ROLLBACK`. Transaction control is left to the calling script.

## 3. Business-Rule and Processing Overview

The enrollment validation checks are performed in sequence: student existence, student active status, course existence, duplicate enrollment, available capacity, and the GPA requirement for 500-level courses.

The procedures then record accepted or rejected actions in `REGISTRAR_LOG`.

Scores are checked to ensure they are between 0 and 100. Valid scores are rounded to the nearest 0.5 and converted into letter grades.

GPA is calculated using the assignment formula:

`LEAST(4.00, ROUND(AVG(score) / 25, 2))`

The GPA is recalculated only when the student has at least one graded course.

## 4. Phase 0 GPA Baseline and Phase 3.1 Comparison

Phase 0 includes a baseline query that compares each student's stored GPA with the calculated GPA:

`LEAST(4.00, ROUND(AVG(score) / 25, 2))`

It selects students whose stored and calculated GPAs differ by more than 0.5.

Phase 3.1 runs `PR_RECALCULATE_ALL_GPAS` for active students with at least one graded course, and then again with a minimum of three graded courses.

### Actual Results

The Phase 0 GPA check returned one student: ID 1050, Xander Morris. His stored GPA was 3.00, while his calculated GPA was 3.62. In Phase 3.1, the first run with the default minimum of one graded course reported 0 changed GPAs and 47 unchanged GPAs. The second run with a minimum of three graded courses reported 0 changed GPAs and 5 unchanged GPAs.

### Brief Comparison

The Phase 0 GPA check identified one student, ID 1050 (Xander Morris), whose stored GPA was 3.00 while the calculated GPA was 3.62.

However, Phase 3.1 reported zero changed GPAs in both tests: 47 unchanged students when using the default minimum of one graded course, and 5 unchanged students when using a minimum of three graded courses.

The results differ because Phase 0 identifies students based on a GPA difference greater than 0.5, while Phase 3.1 processes active students who meet the required minimum number of graded courses. Therefore, the two queries do not necessarily select the same students.

## 5. Lessons Learned

1. I learned how to divide a database task into reusable functions and procedures.
2. I learned how to validate enrollment using multiple business rules before inserting a record.
3. I learned how to use `VARCHAR2` messages to explain why an operation was rejected.
4. I learned how to use `IN`, `OUT`, and `IN OUT` parameters to pass information to and from procedures.
5. I learned how to use explicit and parameterised cursors to process course and enrollment records.
6. I learned how to calculate averages, round scores, assign letter grades, and recalculate GPAs.
7. I learned how to centralise activity logging and use a sequence to generate log IDs.
8. I learned how transaction rollback can undo test data changes while leaving stored program objects in place.

## 6. Challenges Faced

1. Applying the enrollment business rules in the correct order was challenging because different invalid conditions needed different rejection messages.
2. Resolving PL/SQL compilation issues required checking syntax, parameter declarations, and whether the referenced table columns existed.
3. Managing explicit and parameterised cursors required care when opening, fetching, exiting loops, and closing cursors.
4. Testing invalid cases such as an unknown student, unknown course, inactive student, full course, and invalid score required separate test scenarios.
5. Checking that GPA recalculation followed the required formula and only updated records when appropriate required careful comparison of old and new values.
6. Integrating all functions and procedures in the registration-day test required checking that the objects worked together and that logging matched the operations.
7. Comparing baseline and batch results required collecting output from different phases and explaining that the phases use different selection conditions.

## 7. Phase 4 Testing and Verification

### T13 – GPA Recalculation Test

The expected result was a GPA change from 2.80 to 3.05. However, the actual result from my test was 2.80 to 3.50.

This difference between the expected and actual results was observed during testing and should be noted for verification.

### T14 – Verify Registrar Log Counts

The test confirmed the following actual log counts in `REGISTRAR_LOG`:

The T14 test confirmed that the registrar log recorded 1 ENROLL action, 6 ENROLL_REJECTED actions, 2 SCORE actions, 2 SCORE_REJECTED actions, and 2 GPA_UPDATE actions. All expected log counts matched the actual results, so the test passed.


### Database Object Validation

The database object verification query confirmed that all functions and procedures developed for Phase 4 are `VALID`.

All seven registrar procedures (`PR_COURSE_REPORT`, `PR_ENROLL_STUDENT`, `PR_LOG_ACTION`, `PR_RECALCULATE_ALL_GPAS`, `PR_RECALCULATE_GPA`, `PR_RECORD_SCORE`, and `PR_ROUND_SCORE`) compiled successfully.

All five registrar functions (`FN_CAN_ENROLL`, `FN_LETTER_GRADE`, `FN_SEATS_LEFT`, `FN_STUDENT_AVERAGE`, and `FN_STUDENT_NAME`) also showed `VALID` status.

Some unrelated procedures from earlier exercises showed `INVALID` status. These do not belong to the Phase 4 registrar module.

### T15 – Rollback Verification

After executing `ROLLBACK`, the verification queries returned:

After executing ROLLBACK, the total number of enrollments was 70, while the total number of registrar log rows was 0. This confirmed that the test log records were removed by the rollback. However, the enrollment count was 70 instead of the expected 75, indicating that the database contained five fewer enrollment records than the expected baseline.

The rollback removed the test changes from the registrar log, leaving zero log rows. The enrollment count after rollback was 70 instead of the expected 75. This indicates that the database contained five fewer enrollment records than the expected baseline.

All functions and procedures developed for this assignment have comment headers containing their purpose, parameters and modes, return values where applicable, business rules, author, and student ID.

## 8. Conclusion

This assignment provided practice in designing a registration module using PL/SQL functions, procedures, cursors, validation, logging, GPA calculations, and transaction testing.

The main lesson was the importance of reusable database logic and testing both successful and rejected operations. The assignment also improved my understanding of transaction management, cursor processing, and the use of functions and procedures to organise database operations.