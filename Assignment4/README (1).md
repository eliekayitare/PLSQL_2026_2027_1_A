=========== ADVENTIST UNIVERSITY OF CENTRAL AFRICA===========

# Assignment 4: The AUCA Registrar Module

**Names:** Gashemeza James
**ID:** 20252SEN062
**Course Name:** INSY 8311 – Database Development with PL/SQL

---=====================

# PHASE 0: SETUP AND BASELINE(recap);


## 2. The Registrar Log Table Setup;

- **REGISTRAR_LOG:** A table used to keep records of activities performed in the Registrar Module;
- **REGISTRAR_LOG_SEQ:** A sequence used to insert the id of the table REGISTRAR_LOG using sequence increment by one;

IN table contain contstraints for defualt null when we use check to do this;

## 3. Course Capacity Overview;

A query was created to show the capacity of each course.

It displays the maximum number of students, active enrollments, remaining seats, and fill rate.

A `LEFT JOIN` was used to include courses even when they have no enrollments.

## 4. Student GPA Check;

A query was created to compare students' stored GPAs with newly calculated GPAs.

The calculation uses graded scores, divides their average by 25, rounds the result to two decimal places, and limits the GPA to 4.00.

`ABS()` was used to find the difference between the two GPAs, regardless of which one is higher.

---==========

# PHASE 1: FUNCTIONS;


## 2. Functions Created

The following functions are part of this phase:

- **fn_letter_grade:** Converts a student's score into a letter grade using the grading scale (R6).
- **fn_student_name:** Retrieves a student's full name using their student ID.
- **fn_seats_left:** Calculates the number of seats remaining in a course using active enrollments (R3).
- **fn_student_average:** Calculates the average of a student's graded scores to support GPA calculations (R7).
- **fn_can_enroll:** Checks whether a student is allowed to enroll in a course by checking student status, duplicate enrollment, course capacity, and GPA requirements (R1, R2, R3, R4).

## 3. Design Decisions;

The functions were created separately so that each one handles a specific task.

Some functions can also be reused by other functions. For example, `fn_can_enroll` uses `fn_seats_left` to check whether a course has available seats.

The functions use input parameters to receive the required student or course information.

`%TYPE` is also used where appropriate to match variables with existing table column data types.

The `fn_can_enroll` function returns `VARCHAR2` messages instead of a BOOLEAN value. This allows it to provide different messages depending on the reason a student cannot enroll, such as an inactive student, a full course, or a low GPA. It also returns `OK` when all enrollment checks pass.


## 4. Challenges and Lessons Learned;

This Phase teaching how create and call procedures and functions

--==The other Important thing is:========

- Handling NULL values.
- Handling `NO_DATA_FOUND` exceptions.
- Using `SUBSTR()` to extract part of a course code.
- Reusing one function inside another function.


---===========

# PHASE 2: PROCEDURES;


This phase focuses on creating standalone PL/SQL procedures to perform operations in the Registrar Module.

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

## 4. Challenges and Lessons Learned;
here this phase teach how to use differrent operation in procedures:
I also learned the importance of:

- Using `IN`, `OUT`, and `IN OUT` parameters correctly.
- Reusing functions inside procedures.
- Using sequences with `NEXTVAL` to generate IDs.
- Using `SQL%ROWCOUNT` to check how many rows were affected by an SQL statement.

--================================

# PHASE 3: BATCH PROCESSING AND REPORTS;

The following procedures were created in this phase:

- **pr_recalculate_all_gpas:** Recalculates GPAs for Active students who have at least the required number of graded courses. It also counts how many GPAs changed and how many remained the same (R7, R8, R9).
- **pr_course_report:** Displays course reports by department. It shows course information, instructor, seats left, number graded, average score, and grade distribution.

## 3. Design Decisions;

The `pr_recalculate_all_gpas` procedure uses a cursor FOR loop to go through Active students who meet the minimum number of graded courses.

The procedure calls `pr_recalculate_gpa` to calculate and update each student's GPA instead of repeating the same logic.

For `pr_course_report`, an explicit outer cursor is used to get courses from a selected department. An inner cursor is used to get enrollments for each course.

A CASE statement is used inside the inner cursor to count the number of A, B, C, D, and F grades.

## 4. Testing and Comparison with Phase 0

The `pr_recalculate_all_gpas` procedure was called twice.

The first call used the default minimum of one graded course. The second call used named notation with a minimum of three graded courses.


These results were compared with the GPA check from Phase 0.

In Phase 0, the query found one student, Xander Morris (Student ID: 1050), whose stored GPA was 3.00 while the recalculated GPA was 3.62. The difference was 0.62.

The first call in Phase 3 changed 50 GPAs. This is because the batch procedure updates all eligible students whose GPAs need to change, while the Phase 0 query only displayed students whose GPA difference was greater than 0.5.

During the second call, six students met the minimum requirement of three graded courses, but their GPAs did not need to change again.

## 5. Challenges and Lessons Learned;

During this phase, I learned how to use cursors to process multiple records and how to call one procedure inside another.
--another thing is that--

- Using cursor FOR loops to process records.
- Using parameterized cursors to get enrollments for each course.
- Using `COUNT(grade)` to count only graded courses.
- Using CASE statements to count letter grades.
- Comparing new results with the queries created in Phase 0.


---===========================================

# PHASE 4: REGISTRATION DAY INTEGRATION TEST;

<!-- TODO (write in your own words, then delete this comment):
1. Short description of what the test does (7 steps, one transaction, ends with ROLLBACK).
2. Your T1 to T15 table with the Actual column from your own output.
3. For every row that differs from Expected: why, and how you fixed it.
4. Challenges: the bugs you found while testing and how you solved them. -->

---

# OVERALL LESSONS LEARNED AND CHALLENGES

<!-- TODO (your own words): 3 to 5 lessons from the whole project and the hardest
problems you met. -->
