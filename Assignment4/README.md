# Assignment 4: The AUCA Registrar Module

# Course: INSY 8311 - Database Development with PL/SQL
# Name: Cedrick Rukundo
# ID: 27946
# Branch: 27946_cedrick_rukundo_assignment4

## What this project is about

The Registrar's Office was changing enrollments and grades by hand with UPDATE and INSERT statements. This caused mistakes: a student enrolled twice in the same course, a course with more students than seats, and a score of 105 saved in the table.

In this project I built a small module inside the Oracle database. Staff do not touch the tables anymore. They call my functions and procedures, which check the rules every time and write every change to a log table.

## Files in the Assignment4 folder

| File | What is inside |
|---|---|
| 01_setup_and_baseline.sql | The log table, its sequence, and 3 SQL queries that show the data before the module runs |
| 02_functions.sql | The 5 helper functions |
| 03_procedures.sql | The 5 core procedures |
| 04_batch_and_reports.sql | The GPA batch procedure and the course report (cursors) |
| 05_registration_day_test.sql | The final test with 15 checks |
| README.md | This file |
| 27946_cedrick_rukundo_assignment4.pdf | The report with all the code and the test screenshots |

To run everything, connect as the `lecturer` user in XEPDB1 and run the scripts in the order of their numbers. Script 01 can be run again because it drops the log table and sequence first if they already exist. Scripts 03 and 04 have small test blocks at the end, and each block that changes data ends with a ROLLBACK.

## How the module is organised

**Phase 0 - Setup.** The table `REGISTRAR_LOG` with the sequence `REGISTRAR_LOG_SEQ`. The log only accepts 5 action names (ENROLL, ENROLL_REJECTED, SCORE, SCORE_REJECTED, GPA_UPDATE) because of a CHECK constraint. I also wrote 3 queries to see the data before I built anything: the capacity of each course, the students whose GPA is wrong, and the students who are waiting for grades.

**Phase 1 - Functions.** They only read data, so they can be used inside a SELECT.
- `fn_letter_grade` turns a score into A, B, C, D or F.
- `fn_student_name` gives the first and last name of a student.
- `fn_seats_left` gives the number of free seats in a course.
- `fn_student_average` gives the average of the graded scores of a student.
- `fn_can_enroll` says 'OK' or gives the first rule that fails.

**Phase 2 - Procedures.** They change data and report back through OUT parameters.
- `pr_log_action` writes one row in the log.
- `pr_round_score` rounds a score to the nearest 0.5.
- `pr_enroll_student` enrolls a student if the rules allow it.
- `pr_record_score` saves a score and its letter grade.
- `pr_recalculate_gpa` recalculates the GPA of one student.

**Phase 3 - Cursors.**
- `pr_recalculate_all_gpas` goes through all Active students and calls `pr_recalculate_gpa` for each one.
- `pr_course_report` prints a report for one department, or for all departments when no department is given.

**Phase 4 - Registration Day.** One test script that simulates a busy day and ends with ROLLBACK.

The objects call each other, so each piece of logic is written only once:

```
pr_enroll_student      -> fn_can_enroll -> fn_seats_left
                       -> fn_student_name
                       -> pr_log_action
pr_record_score        -> pr_round_score, fn_letter_grade, pr_log_action
pr_recalculate_gpa     -> fn_student_average, pr_log_action
pr_recalculate_all_gpas -> pr_recalculate_gpa
pr_course_report       -> fn_seats_left, fn_letter_grade
```

## Where each business rule is enforced

| Rule | Where |
|---|---|
| R1 Only Active students can enroll | fn_can_enroll |
| R2 No double enrollment | fn_can_enroll |
| R3 Seats limit | fn_seats_left, used by fn_can_enroll |
| R4 500-level courses need GPA 3.0 | fn_can_enroll |
| R5 Score from 0 to 100, rounded to 0.5 | pr_record_score and pr_round_score |
| R6 Letter grades | fn_letter_grade |
| R7 GPA = average / 25 | fn_student_average and pr_recalculate_gpa |
| R8 Everything is logged | pr_log_action, used by all the procedures |
| R9 No COMMIT or ROLLBACK | None of the 12 objects has one. Only the test scripts use ROLLBACK. |

I used the exact names, parameters, modes and order from the assignment, so the Phase 4 script of another student can run on my objects.

## Design decisions

**Why fn_can_enroll returns VARCHAR2 and not BOOLEAN.**
A BOOLEAN would only say yes or no. I wanted to know the reason, so the function returns 'OK' or the first rule that failed, for example 'COURSE FULL'. `pr_enroll_student` uses this text directly in its message and in the log.

There is a second reason. SQL in Oracle 21c has no BOOLEAN type. PL/SQL has it, but SQL does not. If a function returns BOOLEAN and I call it inside a SELECT, Oracle refuses with an error like `ORA-06553: PLS-382: expression is of wrong type`. A VARCHAR2 function works in a SELECT, and I do that in `02_functions.sql`, where one SELECT calls all five functions.

**The order of the checks.** I followed the order of the assignment. This matters: student 1049 is suspended and is also already in course 104, but the answer must be 'STUDENT NOT ACTIVE' because that check comes first.

**ALREADY ENROLLED looks at every status.** The ENROLLMENTS table has a UNIQUE rule on student and course. If I only looked at Active rows, a student with an old Dropped enrollment would pass my check and then fail with an error on INSERT.

**COURSE FULL uses "seats left <= 0".** This way a course is still full if its maximum is lowered below the number of students it has.

**500-level courses.** I take the first digit found in the course code. CS501 gives 5, MATH101 gives 1.

**pr_record_score uses a plain NUMBER variable for the score.** A variable with the exact size of the column would crash on a big wrong value (like 12345) before my 0 to 100 check could reject it. I also read the student, the course and the old score with `MAX(...)`, which gives NULL instead of an error when the enrollment does not exist. This way I can still write a log row for a wrong enrollment ID.

**The grade counts in the report come from fn_letter_grade.** Some old rows have a stored grade that does not follow rule R6 (for example 88.0 is stored as an A, but by R6 it is a B). So I calculate the letter from the score and I do not trust the stored column.

**Functions never change data and procedures never commit.** The program that calls them decides to save or undo. That is why all my tests end with ROLLBACK.

## How I tested

I tested every phase before I started the next one.

- Phase 1: one SELECT calls all five functions on real rows, and I tested the edge cases (the boundaries 90, 80, 70, 60, a NULL score, a student that does not exist, a course that does not exist).
- Phase 2 and 3: small test blocks print what each procedure returns and show the log. Each block ends with ROLLBACK, and a query after it proves that the tables are back to 75 enrollments and 0 log rows.
- Phase 4: one script, one transaction, 15 tests, then ROLLBACK. I can run it again and again and get the same result.

### Registration Day results

| Test | Request | Expected | Actual |
|---|---|---|---|
| T1 | Enroll 1010 in 103 | Enrolled | Enrolled: Jack Anderson in CS202 |
| T2 | Enroll 1001 in 101 | Rejected: ALREADY ENROLLED | Rejected: ALREADY ENROLLED |
| T3 | Enroll 1016 in 110 | Rejected: GPA TOO LOW | Rejected: GPA TOO LOW |
| T4 | Enroll 1049 in 104 | Rejected: STUDENT NOT ACTIVE | Rejected: STUDENT NOT ACTIVE |
| T5 | Enroll 1020 in 115 | Rejected: COURSE FULL | Rejected: COURSE FULL |
| T6 | Enroll 9999 in 101 | Rejected: STUDENT NOT FOUND | Rejected: STUDENT NOT FOUND |
| T7 | Enroll 1030 in 999 | Rejected: COURSE NOT FOUND | Rejected: COURSE NOT FOUND |
| T8 | Score 87.3 for 1010 in 103 | Score saved: 87.5 (B) | Score saved: 87.5 (B) |
| T9 | Score 91.2 for enrollment 3 | Score saved: 91 (A) | Score saved: 91 (A) |
| T10 | Score 105 for enrollment 5 | Rejected, score unchanged | Rejected: score must be between 0 and 100 (stored score was 80 before and 80 after) |
| T11 | Score 80 for enrollment 9999 | Rejected, enrollment not found | Rejected: enrollment not found |
| T12 | Recalculate GPA of 1001 | 3.80 -> 3.57 | 3.80 -> 3.57 |
| T13 | Recalculate GPA of 1010 | 2.80 -> 3.05 | 2.80 -> 3.05 |
| T14 | Log rows for this run | ENROLL 1, ENROLL_REJECTED 6, SCORE 2, SCORE_REJECTED 2, GPA_UPDATE 2 | ENROLL 1, ENROLL_REJECTED 6, SCORE 2, SCORE_REJECTED 2, GPA_UPDATE 2 |
| T15 | After ROLLBACK | 75 enrollments, no test rows in the log | 75 enrollments, 0 log rows. Student 1049 is Active again and course 115 has 35 seats again. |

All 15 results are the same as the expected results. All 12 functions and procedures are VALID.

### Batch GPA compared with the Phase 0 GPA check

In Phase 0 I looked for students whose stored GPA is more than 0.5 away from the GPA of rule R7. Only one student appeared: 1050 Xander Morris, stored GPA 3.00 and R7 GPA 3.62.

Then I ran `pr_recalculate_all_gpas` two times (each time followed by a ROLLBACK):

| Call | Changed | Unchanged |
|---|---|---|
| Default (`p_min_graded` = 1) | 50 | 0 |
| Named notation (`p_min_graded => 3`) | 6 | 0 |

I checked these numbers with a plain SQL query, and it also gave 50 and 6. At first it looks strange that 50 GPAs changed when Phase 0 found only 1 student. The reason is that the stored GPAs are rounded to one decimal (like 3.8), while rule R7 gives two decimals (like 3.57). So almost every GPA changes a little. Phase 0 only showed the students who were far away, and student 1050 is one of the 50.

## Challenges I faced

`One of the challenges I faced was working with some concepts and technologies used in the project that we had not discussed much about or not well understood in class. I had to spend extra time researching trying to understand them and learning how they work and how to properly apply them in the project.`


## What I learned

- A function that returns a value and does not change data can be used inside a SELECT. A procedure is for actions, and it reports back with OUT parameters.
- It is better to write each piece of logic once and call it from the other objects, like `fn_seats_left` or `pr_log_action`. If a rule changes, I change one place.
- The code that calls a procedure should decide to COMMIT or ROLLBACK. This is what made it possible to run my tests many times.
- In a cursor loop the `EXIT WHEN %NOTFOUND` must be right after the FETCH, if not the last row is printed two times. A FOR loop on a cursor avoids this problem.
- NULL needs attention: `AVG` ignores it, `IS NULL` is needed to compare it, and a function should say what it returns when the data is missing.
- Testing each phase before starting the next one helped me find problems early, and the ROLLBACK at the end let me repeat the tests until they were right.