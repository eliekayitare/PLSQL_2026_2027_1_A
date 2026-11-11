# INSY 8311 – Assignment 4

## The AUCA Registrar Module – Procedures and Functions

**Author:** Familoni Isaac Enioluwa  
**Student ID:** 26835  
**Course:** INSY 8311 – Database Development with PL/SQL  
**Database:** Oracle Database – XEPDB1  
**Schema:** LECTURER

---

## 1. Project Description

This project implements the AUCA Registrar Module using Oracle PL/SQL. The module provides functions and stored procedures for managing student enrollment, checking course capacity, recording scores, calculating grades, recalculating student GPAs, maintaining registrar activity logs and generating course reports.

The project was developed and tested using Oracle SQL Developer with the LECTURER schema.

## 2. Project Structure

The Assignment4 folder contains the following files:

| File | Description |
|---|---|
| `01_setup_and_baseline.sql` | Sets up the registrar log table and sequence when required and executes the baseline queries. |
| `02_functions.sql` | Creates the five required helper functions. |
| `03_procedures.sql` | Creates the seven required stored procedures. |
| `04_batch_and_reports.sql` | Tests batch GPA recalculation and course reporting. |
| `05_registration_day_test.sql` | Performs the registration-day integration tests, checks registrar logs and verifies rollback. |
| `README.md` | Provides project documentation, implementation details and actual testing results. |

## 3. Execution Order

The scripts must be executed in numerical order using Oracle SQL Developer.

1. `01_setup_and_baseline.sql`
2. `02_functions.sql`
3. `03_procedures.sql`
4. `04_batch_and_reports.sql`
5. `05_registration_day_test.sql`

Each script was executed using F5 in SQL Developer with the LECTURER schema connection.

## 4. Implemented Database Objects

### 4.1 Functions

The project implements five functions:

- `FN_LETTER_GRADE` – Determines the appropriate letter grade from a score.
- `FN_STUDENT_NAME` – Retrieves a student's full name.
- `FN_SEATS_LEFT` – Calculates the number of remaining seats in a course.
- `FN_STUDENT_AVERAGE` – Calculates the average of a student's graded courses.
- `FN_CAN_ENROLL` – Checks enrollment eligibility and returns the first applicable rejection reason.

All five functions compiled successfully and were verified as VALID.

### 4.2 Stored Procedures

The project implements seven procedures:

- `PR_LOG_ACTION` – Records registrar activities in the registrar log table.
- `PR_ROUND_SCORE` – Rounds scores to the nearest 0.5.
- `PR_ENROLL_STUDENT` – Validates and processes student enrollment.
- `PR_RECORD_SCORE` – Validates scores, rounds them and updates letter grades.
- `PR_RECALCULATE_GPA` – Recalculates an individual student's GPA.
- `PR_RECALCULATE_ALL_GPAS` – Performs batch GPA recalculation for active students.
- `PR_COURSE_REPORT` – Generates course enrollment and grade distribution reports.

All seven procedures compiled successfully and were verified as VALID.

## 5. Business Rules Implemented

The module implements the assignment's business rules:

1. Only active students are allowed to enroll.
2. Duplicate enrollment in the same course is rejected.
3. Active enrollments cannot exceed the maximum course capacity.
4. Courses at the 500 level require a minimum GPA of 3.0.
5. Scores must be between 0 and 100 and are rounded to the nearest 0.5.
6. Letter grades are assigned using the required score ranges:
   - A: 90 and above
   - B: 80–89.99
   - C: 70–79.99
   - D: 60–69.99
   - F: Below 60
7. GPA is calculated by dividing the average graded score by 25 and rounding to two decimal places.
8. Registrar activities, including successful and rejected operations, are recorded in `REGISTRAR_LOG`.
9. Transaction control is handled by the calling scripts. The procedures do not independently commit or roll back transactions.

## 6. Design Decisions

The `FN_CAN_ENROLL` function returns `VARCHAR2` instead of `BOOLEAN` because it provides meaningful enrollment results and rejection messages, such as `ALREADY ENROLLED`, `COURSE FULL` and `GPA TOO LOW`.

A VARCHAR2 return value can be used in a normal SQL SELECT statement. A PL/SQL BOOLEAN value cannot be selected directly as an ordinary SQL query result in this Oracle environment.

The project also uses reusable functions and procedures to avoid repeating business logic. For example, `FN_CAN_ENROLL` uses `FN_SEATS_LEFT` to check course capacity, while the enrollment and score procedures use the helper functions to maintain consistent validation and calculations.

## 7. Testing and Actual Results

All five SQL scripts were executed using Oracle SQL Developer. The following results were obtained from the database.

### 7.1 Baseline Database Records

| Table | Actual records |
|---|---:|
| STUDENTS | 50 |
| COURSES | 15 |
| ENROLLMENTS | 70 |

The database contained 70 enrollment records before the integration test. Although the assignment expected 75, the existing database contained 70 records. The actual count was retained and documented.

### 7.2 Phase 2 – Stored Procedure Tests

The stored procedures were tested using a combined procedure test.

The following results were obtained:

| Procedure | Actual test result |
|---|---|
| `PR_ROUND_SCORE` | 87.3 rounded to 87.5 |
| `PR_ENROLL_STUDENT` | Successfully enrolled Jack Anderson in CS202 |
| `PR_RECORD_SCORE` | Saved score 87.5 with grade B |
| `PR_RECALCULATE_GPA` | Student 1010 GPA changed from 2.80 to 3.50 |
| `PR_RECALCULATE_ALL_GPAS` | 47 GPAs changed and 3 remained unchanged |

The combined procedure test completed successfully.

A rollback was performed afterward to reverse the temporary test changes.

All seven procedures were also verified as VALID in the Oracle data dictionary.

### 7.3 Phase 3 – Batch GPA Recalculation

The batch GPA recalculation procedure was tested with two different minimum graded-course requirements.

| Test | Changed GPAs | Unchanged GPAs |
|---|---:|---:|
| Default minimum of 1 graded course | 47 | 3 |
| Minimum of 3 graded courses | 0 | 50 |

Both tests completed successfully.

The course reporting procedure was also tested using Computer Science, English and all departments.

Actual report results included:

- Computer Science: 10 courses and 54 active enrollments.
- All departments: 15 courses and 70 active enrollments.

The reports displayed course information, instructor names, available seats, graded enrollment counts, average scores and letter-grade distributions.

### 7.4 Phase 4 – Registration Day Integration Test

The integration test temporarily changed student 1049's status to Suspended and reduced course 115's capacity to 3.

Seven enrollment requests were then tested.

| Student ID | Course ID | Actual result |
|---|---|---|
| 1010 | 103 | Enrolled |
| 1001 | 101 | Rejected – ALREADY ENROLLED |
| 1016 | 110 | Rejected – GPA TOO LOW |
| 1049 | 104 | Rejected – STUDENT NOT ACTIVE |
| 1020 | 115 | Rejected – COURSE FULL |
| 9999 | 101 | Rejected – STUDENT NOT FOUND |
| 1030 | 999 | Rejected – COURSE NOT FOUND |

All seven enrollment requests produced the expected validation results.

### 7.5 Score Recording Tests

Four score-recording requests were tested.

| Enrollment | Submitted score | Actual result |
|---|---:|---|
| New enrollment for student 1010 in course 103 | 87.3 | Saved as 87.5, grade B |
| 3 | 91.2 | Saved as 91, grade A |
| 5 | 105 | Rejected because the score exceeded 100 |
| 9999 | 80 | Rejected because the enrollment was not found |

The results demonstrated score validation, rounding, grade calculation and handling of missing enrollment records.

### 7.6 GPA Recalculation Results

The GPA recalculation procedure was tested for students 1001 and 1010.

| Student ID | Old GPA | Actual new GPA |
|---|---:|---:|
| 1001 | 3.80 | 3.57 |
| 1010 | 2.80 | 3.50 |

Student 1001's result matched the assignment's expected value.

Student 1010's actual GPA was 3.50 instead of the expected 3.05. This occurred because student 1010 had no existing enrollment records before the integration test. The newly created enrollment had a score of 87.5, resulting in an average of 87.5 and a GPA of 3.50 when divided by 25.

The actual database result was documented without modifying the original records to force the expected result.

### 7.7 Registrar Log Results

The integration test produced the following log counts:

| Action | Actual records |
|---|---:|
| ENROLL | 1 |
| ENROLL_REJECTED | 6 |
| SCORE | 2 |
| SCORE_REJECTED | 2 |
| GPA_UPDATE | 2 |

These results matched the expected registrar log counts.

### 7.8 Database Object Verification

The Oracle data dictionary was used to verify the functions and procedures.

The verification confirmed:

- 5 functions were VALID.
- 7 procedures were VALID.
- All 12 required database objects compiled successfully.

### 7.9 Transaction Rollback Verification

After the integration test, the database was checked to confirm that the temporary changes had been reversed.

The verification showed:

- Enrollment records returned to 70.
- Registrar log records returned to 0.
- Student 1010's GPA returned to 2.80.
- Student 1049's status returned to Active.
- Course 115's maximum capacity returned to 35.

This confirmed that the test changes were not retained in the database.

## 8. Lessons Learned and Challenges

This project provided practical experience in developing Oracle PL/SQL functions and procedures and combining them to implement database business rules.

The implementation involved working with explicit and parameterized cursors, sequences, exception handling, SQL cursor attributes, score validation, grade calculations and transaction control.

One of the challenges was ensuring that the SQL scripts were executed in the correct order and that all database objects compiled successfully. Another challenge was working with the correct database connection and schema.

The testing process also demonstrated the importance of checking actual database records before comparing results with expected values. Some starting database values differed from the assignment's expected values, so the actual results were investigated and documented.

## 9. Conclusion

The AUCA Registrar Module was implemented using Oracle PL/SQL. The project demonstrated student enrollment validation, course capacity checking, score recording, grade calculation, individual and batch GPA recalculation, registrar activity logging and course reporting.

All five functions and seven procedures were successfully compiled and verified as VALID. The integration tests demonstrated the expected enrollment validation results, score processing, registrar logging and restoration of temporary changes through rollback.

The project files are organized into five SQL scripts that can be executed in numerical order using Oracle SQL Developer.