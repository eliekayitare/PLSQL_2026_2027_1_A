# ADVENTIST UNIVERSITY OF CENTRAL AFRICA (AUCA)

## ASSIGNMENT 4 – REGISTRAR MODULE

**Course Name:** INSY 8311 – Database Development with PL/SQL  
**Student ID:** 29061  
**Student Name:** Mutangana Joseph

---

# PHASE 0: SETUP AND BASELINE

## 1. Introduction

This phase prepares the database for the Registrar Module. It also uses SQL queries to check the existing courses, student GPAs, and enrollments.

## 2. The Registrar Log Table Setup

Two database objects were created:

- **REGISTRAR_LOG:** A table used to keep records of activities performed in the Registrar Module.
- **REGISTRAR_LOG_SEQ:** A sequence used to generate unique IDs for the log records.

The log table includes constraints to make sure that only allowed action types are recorded.

## 3. Course Capacity Overview

A query was created to show the capacity of each course.

It displays the maximum number of students, active enrollments, remaining seats, and fill rate.

A `LEFT JOIN` was used to include courses even when they have no enrollments.

## 4. Student GPA Check

A query was created to compare students' stored GPAs with newly calculated GPAs.

The calculation uses graded scores, divides their average by 25, rounds the result to two decimal places, and limits the GPA to 4.00.

`ABS()` was used to find the difference between the two GPAs, regardless of which one is higher.

Only students with a difference greater than 0.5 are displayed.

## 5. Students Waiting for Grades

A query was created to find students who have enrollments without recorded scores.

It uses a subquery to find the student IDs and displays their names and IDs.

## 6. Conclusion

Phase 0 prepared the logging structure and helped us understand the existing database records. The queries will provide useful information for the next phases of the Registrar Module.

---

# PHASE 1: FUNCTIONS

## 1. Introduction

This phase focuses on creating standalone PL/SQL functions to handle different tasks in the Registrar Module.

Each function handles a specific task and can be reused by other database objects.

## 2. Functions Created

The following functions are part of this phase:

- **fn_letter_grade:** Converts a student's score into a letter grade using the grading scale (R6).
- **fn_student_name:** Retrieves a student's full name using their student ID.
- **fn_seats_left:** Calculates the number of seats remaining in a course using active enrollments (R3).
- **fn_student_average:** Calculates the average of a student's graded scores to support GPA calculations (R7).
- **fn_can_enroll:** Checks whether a student is allowed to enroll in a course by checking student status, duplicate enrollment, course capacity, and GPA requirements (R1, R2, R3, R4).

## 3. Design Decisions

The functions were created separately so that each one handles a specific task.

Some functions can also be reused by other functions. For example, `fn_can_enroll` uses `fn_seats_left` to check whether a course has available seats.

The functions use input parameters to receive the required student or course information.

`%TYPE` is also used where appropriate to match variables with existing table column data types.

The `fn_can_enroll` function returns `VARCHAR2` messages instead of a BOOLEAN value. This allows it to provide different messages depending on the reason a student cannot enroll, such as an inactive student, a full course, or a low GPA. It also returns `OK` when all enrollment checks pass.

## 4. Challenges and Lessons Learned

During this phase, I learned how to use SQL statements inside PL/SQL functions and how to return values from functions.

I also learned the importance of:

- Using the correct return data type.
- Handling NULL values.
- Handling `NO_DATA_FOUND` exceptions.
- Using `SUBSTR()` to extract part of a course code.
- Reusing one function inside another function.

## 5. Conclusion

Phase 1 focuses on building reusable functions that will support the registration process. These functions provide the checks and calculations needed by the procedures in the next phase.

---

# PHASE 2: PROCEDURES

## 1. Introduction

This phase focuses on creating standalone PL/SQL procedures to perform operations in the Registrar Module.

Unlike functions, which return values, procedures are used to perform actions such as recording enrollments, updating scores, and recalculating student GPAs.

## 2. Procedures Created

The following procedures are part of this phase:

- **pr_log_action:** Inserts activity records into `REGISTRAR_LOG` using `REGISTRAR_LOG_SEQ` (R8).
- **pr_round_score:** Rounds a score to the nearest 0.5 using an `IN OUT` parameter (R5).
- **pr_enroll_student:** Checks enrollment eligibility using `fn_can_enroll`, enrolls eligible students, and logs successful or rejected enrollment attempts (R1, R2, R3, R4, R8).
- **pr_record_score:** Validates and rounds scores, updates the score and letter grade, and logs successful or rejected score operations (R5, R8).
- **pr_recalculate_gpa:** Calculates a student's new GPA using `fn_student_average`, updates it when necessary, and records GPA changes (R7, R8).

## 3. Design Decisions

The procedures were created to perform specific database operations while reusing the functions developed in Phase 1.

The `pr_log_action` procedure was created as a central logging procedure. Other procedures use it whenever an activity needs to be recorded. This avoids repeating the same logging INSERT statement in different procedures.

Different parameter modes were used depending on the purpose of each procedure:

- `IN` parameters receive values from the caller.
- `OUT` parameters return messages or calculated values to the caller.
- `IN OUT` parameters allow a procedure to receive and modify a value.

For example, `pr_round_score` uses an `IN OUT` parameter to return the rounded score.

The procedures also reuse existing functions. For example, `pr_enroll_student` calls `fn_can_enroll` to check eligibility, while `pr_record_score` uses `fn_letter_grade` to determine the letter grade.

No `COMMIT` or `ROLLBACK` statements are included in the procedures because transaction control is left to the caller, as required by R9.

## 4. Challenges and Lessons Learned

During this phase, I learned how to use procedures to perform database operations and how to work with different parameter modes.

I also learned the importance of:

- Using `IN`, `OUT`, and `IN OUT` parameters correctly.
- Reusing functions inside procedures.
- Using sequences with `NEXTVAL` to generate IDs.
- Using `SQL%ROWCOUNT` to check how many rows were affected by an SQL statement.
- Retrieving old values before updating records so they can be included in log details.
- Centralizing logging through one reusable procedure.
- Leaving transaction control to the caller.

## 5. Conclusion

Phase 2 builds on the functions created in Phase 1 by introducing procedures that perform the main operations of the Registrar Module. These procedures handle enrollment, score recording, GPA recalculation, and activity logging.

# PHASE 3: BATCH PROCESSING AND REPORTS

## 1. Introduction

This phase focuses on recalculating GPAs for multiple students and displaying course reports by department.

## 2. Procedures Created

The following procedures were created in this phase:

- **pr_recalculate_all_gpas:** Recalculates GPAs for Active students who have at least the required number of graded courses. It also counts how many GPAs changed and how many remained the same (R7, R8, R9).
- **pr_course_report:** Displays course reports by department. It shows course information, instructor, seats left, number graded, average score, and grade distribution.

## 3. Design Decisions

The `pr_recalculate_all_gpas` procedure uses a cursor FOR loop to go through Active students who meet the minimum number of graded courses.

`COUNT(grade)` is used because it counts only grades that are not NULL.

The procedure calls `pr_recalculate_gpa` to calculate and update each student's GPA instead of repeating the same logic.

For `pr_course_report`, an explicit outer cursor is used to get courses from a selected department. An inner cursor is used to get enrollments for each course.

A CASE statement is used inside the inner cursor to count the number of A, B, C, D, and F grades.

Separate variables are used to calculate statistics for each course and the department total.

The department parameter has a default value of NULL. This allows the procedure to display reports for all departments when no argument is provided.

## 4. Testing and Comparison with Phase 0

The `pr_recalculate_all_gpas` procedure was called twice.

The first call used the default minimum of one graded course. The second call used named notation with a minimum of three graded courses.

The results were:

| Test | Minimum graded courses | GPAs changed | GPAs unchanged |
|---|---:|---:|---:|
| First call (default) | 1 | 50 | 0 |
| Second call (named notation) | 3 | 0 | 6 |

These results were compared with the GPA check from Phase 0.

In Phase 0, the query found one student, Xander Morris (Student ID: 1050), whose stored GPA was 3.00 while the recalculated GPA was 3.62. The difference was 0.62.

The first call in Phase 3 changed 50 GPAs. This is because the batch procedure updates all eligible students whose GPAs need to change, while the Phase 0 query only displayed students whose GPA difference was greater than 0.5.

During the second call, six students met the minimum requirement of three graded courses, but their GPAs did not need to change again.

## 5. Challenges and Lessons Learned

During this phase, I learned how to use cursors to process multiple records and how to call one procedure inside another.

I also learned the importance of:

- Using cursor FOR loops to process records.
- Using parameterized cursors to get enrollments for each course.
- Using `COUNT(grade)` to count only graded courses.
- Using CASE statements to count letter grades.
- Keeping course statistics separate from department totals.
- Using named notation when calling procedures.
- Comparing new results with the queries created in Phase 0.

## 6. Conclusion

In this phase, I created procedures to recalculate GPAs for multiple students and display course reports by department. The GPA results also helped me compare the batch processing with the GPA check from Phase 0.

# PHASE 4: REGISTRATION DAY INTEGRATION TEST

## 1. Introduction

This phase focuses on testing the Registrar Module by running different operations together in one test.

The test checks student enrollment, score recording, GPA recalculation, course reports, and activity logging.

## 2. Tests Performed

The following operations were tested:

- Enrolling students in different courses, including cases where enrollment should be rejected.
- Recording scores and checking score validation and rounding.
- Recalculating GPAs for students 1001 and 1010.
- Displaying the Computer Science department report.
- Checking the activity records in `REGISTRAR_LOG`.
- Checking that the created functions and procedures have VALID status.

## 3. Testing Results

The enrollment test successfully handled all seven requests. One student was enrolled, while the other six requests were rejected for different reasons.

The score recording test also worked as expected:

- Score 87.3 was rounded to 87.5 and received grade B.
- Score 91.2 was rounded to 91 and received grade A.
- Score 105 was rejected because it was outside the allowed range.
- Enrollment ID 9999 was rejected because it did not exist.

The GPA recalculation produced the following results:

| Student ID | Old GPA | New GPA |
|---|---:|---:|
| 1001 | 3.54 | 3.57 |
| 1010 | 2.82 | 3.05 |

The Computer Science report displayed 10 courses, with 229 seats left and 56 graded enrollments. The department average score was 84.95.

The grade distribution was:

- A: 24
- B: 23
- C: 9
- D: 0
- F: 0

The activity log also showed the expected number of records for each action:

| Action | Total |
|---|---:|
| ENROLL | 1 |
| ENROLL_REJECTED | 6 |
| SCORE | 2 |
| SCORE_REJECTED | 2 |
| GPA_UPDATE | 2 |

All 12 functions and procedures created for the Registrar Module had VALID status.

## 4. Transaction Rollback

At the end of the test, `ROLLBACK` was executed to undo the changes made during the integration test.

After the rollback, the enrollment count returned to 75.

The log table still contained 51 older records from previous testing. No new records from the integration test remained.

This confirmed that the test changes were rolled back successfully.

## 5. Challenges and Lessons Learned

During this phase, I learned how to test different procedures together in one transaction.

I also learned the importance of:

- Testing both successful and rejected operations.
- Checking the actual results against the expected results.
- Using `ROLLBACK` to undo test changes.
- Checking activity records after performing operations.
- Checking the status of database objects.
- Understanding how previous transactions affect later tests.

## 6. Conclusion

In this phase, I tested the main operations of the Registrar Module together. The tests showed that the functions and procedures were working, and the rollback restored the database to its previous state.