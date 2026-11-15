# AUCA Registrar Module – PL/SQL Assignment 4

## Student Information

- **Student Name:** Desiree Monconjay Jacobs
- **Student ID:** 25902
- **Course:** INSY 8311
- **Assignment:** Assignment 4 – AUCA Registrar Module
- **Branch:** `25902_desiree_jacob_assignment4`

## 1. Project Overview

This project implements an AUCA Registrar Module using Oracle PL/SQL. The module manages student enrolments, course capacity, score recording, letter-grade calculation, GPA recalculation, audit logging, batch processing, and course performance reporting.

The implementation uses PL/SQL functions, procedures, cursors, exception handling, and SQL queries to enforce the registrar's business rules and maintain data consistency.

## 2. Project Structure

The `Assignment4` folder contains the following files:

| File | Description |
|---|---|
| `01_setup_and_baseline.sql` | Creates the audit log table and sequence and displays baseline information. |
| `02_functions.sql` | Creates helper functions for grades, student names, available seats, averages, and enrolment eligibility. |
| `03_procedures.sql` | Creates procedures for logging, score rounding, enrolment, score recording, and GPA recalculation. |
| `04_batch_and_reports.sql` | Implements batch GPA processing and course performance reports. |
| `05_registration_day_test.sql` | Runs the complete registration-day integration test and rollback verification. |
| `README.md` | Provides project documentation and implementation details. |
| `25902_desiree_jacob_assignment4.pdf` | Contains the SQL code, test evidence, and completed test results. |

## 3. Execution Order

Run the SQL scripts in the following order:

1. `01_setup_and_baseline.sql`
2. `02_functions.sql`
3. `03_procedures.sql`
4. `04_batch_and_reports.sql`
5. `05_registration_day_test.sql`

The scripts should be executed in order because later scripts depend on the tables, functions, and procedures created by earlier scripts.

The implementation was tested in Oracle SQL Developer.

## 4. Business Rules Implemented

The module implements the following business rules:

- **R1 – Student eligibility:** Only active students can enrol in courses.
- **R2 – Duplicate enrolment:** A student cannot enrol in the same course more than once.
- **R3 – Course capacity:** Active enrolments cannot exceed the maximum course capacity.
- **R4 – GPA requirement:** Students enrolling in 500-level courses must have a GPA of at least 3.00.
- **R5 – Score validation:** Scores must be between 0 and 100 and are rounded to the nearest 0.5.
- **R6 – Letter grades:** Scores are converted into grades using the following scale:
  - A: 90 and above
  - B: 80–89.99
  - C: 70–79.99
  - D: 60–69.99
  - F: Below 60
- **R7 – GPA calculation:** GPA is calculated using the average of graded scores divided by 25, rounded to two decimal places, with a maximum of 4.00. GPA is only recalculated when at least one graded course is available.
- **R8 – Audit logging:** Enrolments, rejected enrolments, score changes, rejected score attempts, and GPA updates are logged with the database user and date.
- **R9 – Transaction control:** Functions and procedures do not issue COMMIT or ROLLBACK statements. Transaction control remains with the calling script or user.

## 5. Module Organisation

### Phase 0 – Setup and Baseline

The first script creates the `REGISTRAR_LOG` table and its supporting sequence. It also runs baseline queries to inspect course capacity, student GPA differences, and students waiting for grades.

### Phase 1 – Helper Functions

Five functions were implemented:

- `fn_letter_grade` – Converts a numeric score into a letter grade.
- `fn_student_name` – Returns a student's full name.
- `fn_seats_left` – Calculates the number of available seats in a course.
- `fn_student_average` – Calculates a student's average graded score.
- `fn_can_enroll` – Checks whether a student meets the requirements to enrol in a course.

The `fn_can_enroll` function returns descriptive VARCHAR2 results, including `STUDENT NOT FOUND`, `STUDENT NOT ACTIVE`, `COURSE NOT FOUND`, `ALREADY ENROLLED`, `COURSE FULL`, `GPA TOO LOW`, and `OK`.

### Phase 2 – Transaction Procedures

Five procedures were implemented:

- `pr_log_action` – Records registrar activities in the audit log.
- `pr_round_score` – Rounds scores to the nearest 0.5.
- `pr_enroll_student` – Processes and validates student enrolment requests.
- `pr_record_score` – Validates scores, records them, and assigns letter grades.
- `pr_recalculate_gpa` – Recalculates a student's GPA and records GPA changes.

### Phase 3 – Batch Processing and Reports

Two additional procedures were implemented:

- `pr_recalculate_all_gpas` – Uses a cursor FOR loop to recalculate GPAs for eligible students. It supports a default minimum number of graded courses and a named parameter for custom requirements.
- `pr_course_report` – Uses an explicit outer cursor and a parameterized inner cursor to produce course-level and department-level performance reports.

The procedures were tested using default parameters, named notation, and department-specific reports.

### Phase 4 – Registration-Day Integration Test

The final script simulates a registration day by temporarily changing student and course conditions, processing enrolment requests, recording scores, recalculating GPAs, generating a Computer Science report, and verifying audit-log activity.

The script ends with a rollback to restore the original database state.

## 6. Verified Test Results

### 6.1 Database Object Validation

The final object validation returned:

| Status | Number of objects |
|---|---:|
| VALID | 12 |
| INVALID | 0 |

All five functions and seven procedures compiled successfully.

### 6.2 GPA Batch Processing

The default GPA recalculation test returned:

| Result | Actual |
|---|---:|
| GPAs changed | 50 |
| GPAs unchanged | 0 |

The named-parameter test using `p_min_graded => 3` returned:

| Result | Actual |
|---|---:|
| GPAs changed | 6 |
| GPAs unchanged | 0 |

Both tests completed successfully, and their temporary changes were rolled back.

### 6.3 Computer Science Course Report

The standalone Computer Science report returned:

| Measure | Actual result |
|---|---:|
| Courses | 10 |
| Graded enrollments | 54 |
| Overall average | 84.79 |
| A grades | 23 |
| B grades | 22 |
| C grades | 9 |
| D grades | 0 |
| F grades | 0 |

During the Phase 4 integration test, the report was executed after two additional scores had temporarily been recorded. Its results were therefore:

| Measure | Actual result |
|---|---:|
| Courses | 10 |
| Graded enrollments | 56 |
| Overall average | 84.95 |
| A grades | 24 |
| B grades | 23 |
| C grades | 9 |
| D grades | 0 |
| F grades | 0 |

The difference between the two reports is due to the temporary score changes made during the integration test.

### 6.4 Phase 4 Integration Test Results

| Test | Expected behaviour | Actual result |
|---|---|---|
| T1 | Successful enrolment | Enrolled Jack Anderson in CS202 |
| T2 | Reject duplicate enrolment | ALREADY ENROLLED |
| T3 | Reject insufficient GPA | GPA TOO LOW |
| T4 | Reject inactive student | STUDENT NOT ACTIVE |
| T5 | Reject full course | COURSE FULL |
| T6 | Reject missing student | STUDENT NOT FOUND |
| T7 | Reject missing course | COURSE NOT FOUND |
| T8 | Round and record score | 87.5, grade B |
| T9 | Round and record score | 91, grade A |
| T10 | Reject invalid score | Score 105 rejected; existing score remained 80 |
| T11 | Reject missing enrolment | Enrollment not found |
| T12 | Recalculate student GPA | 1001: 3.80 to 3.57 |
| T13 | Recalculate student GPA | 1010: 2.80 to 3.05 |
| T14 | Verify audit log | Correct action counts recorded |
| T15 | Roll back test changes | Original database state restored |

### 6.5 Audit Log Verification

The integration test produced the following temporary audit-log counts before rollback:

| Action | Actual count |
|---|---:|
| ENROLL | 1 |
| ENROLL_REJECTED | 6 |
| SCORE | 2 |
| SCORE_REJECTED | 2 |
| GPA_UPDATE | 2 |

### 6.6 Rollback Verification

After the integration test completed, the following results were confirmed:

| Verification | Actual result |
|---|---:|
| Total enrolments | 75 |
| Remaining test log rows | 0 |
| Student 1049 status | Active |
| Course 115 maximum capacity | 35 |

These results confirm that the temporary test changes were rolled back successfully and the original database state was restored.

## 7. Design Decisions

### Use of VARCHAR2 Instead of BOOLEAN

The `fn_can_enroll` function returns a `VARCHAR2` value instead of a BOOLEAN because the function provides descriptive eligibility results rather than only true or false.

The descriptive return values make it easier to identify why an enrolment request was rejected. They can also be displayed directly in SQL query results and used by calling procedures.

### Use of Cursors

Cursors were used to process multiple records systematically. The batch GPA procedure uses a cursor FOR loop, while the course report uses an explicit outer cursor and a parameterized inner cursor.

### Transaction Management

COMMIT and ROLLBACK are controlled outside the business procedures. This allows the calling script to manage transactions and ensures that the registration-day test can be rolled back without permanently changing the original data.

### Audit Logging

The audit log records important registrar activities, including successful operations and rejected requests. This provides a way to review system activity and verify that business rules are being enforced.

## 8. Challenges and Lessons Learned

During implementation, several challenges were encountered:

- Handling existing database objects and resolving object-name conflicts.
- Understanding Oracle PL/SQL data types, especially the difference between BOOLEAN and SQL-compatible return values.
- Implementing nested cursors and parameterized cursors for reporting.
- Handling exceptions such as missing students, missing courses, and invalid enrolments.
- Managing savepoints, rollback operations, and transaction consistency.
- Using SQL%ROWCOUNT and output parameters to track changes during batch processing.

The assignment improved my understanding of PL/SQL functions, procedures, cursors, exception handling, parameter passing, transaction management, and audit logging.

## 9. Conclusion

The AUCA Registrar Module was implemented using Oracle PL/SQL and tested through the four assignment phases.

All 12 assignment functions and procedures were valid. The batch GPA processing, course performance reports, enrolment validation, score recording, GPA recalculation, and audit logging tests completed successfully.

The final integration test confirmed that the expected audit activities were recorded and that rollback restored the original database state.

**Author:** Desiree Monconjay Jacobs  
**Student ID:** 25902