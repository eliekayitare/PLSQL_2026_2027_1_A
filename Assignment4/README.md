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