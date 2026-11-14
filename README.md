

### AUCA Registrar Module -- Assignment 4
### Course: INSY 8311 -- Database Development with PL/SQL
### Student: IRAKOZE Nicole Promesse
### Student ID: 29185


### 1. Project Overview

This project is about developing a Registrar Module for AUCA using
Oracle PL/SQL. The module is designed to support some of the main
activities of the Registrar's Office, including student enrollment,
score recording, GPA calculation, and activity logging.

The module uses stored functions and procedures to apply the
university's business rules. These rules help prevent invalid
operations, such as enrolling a student more than once in the same
course or registering more students than a course can accommodate.

### 2. Project Objectives

The main objectives of this project are:

- Create a log table to record important registrar activities.
- Develop helper functions for student information, course capacity,
  grades, and enrollment validation.
- Create procedures for student enrollment, score recording, and GPA
  recalculation.
- Use cursors to process records and generate course reports.
- Test the module using the Registration Day scenario provided in the
  assignment.

### 3. Technologies and Tools

- Database: Oracle Database
- Database service: XEPDB1
- Language: SQL and PL/SQL
- Database tool:  Oracle SQL
- Version control: Git and GitHub

### 4. Project Structure

The assignment is organized into separate SQL scripts. Each script
represents a phase of the project and should be executed in numerical
order.

Assignment4/
├── 01_setup_and_baseline.sql
├── 02_functions.sql
├── 03_procedures.sql
├── 04_batch_and_reports.sql
├── 05_registration_day_test.sql
├── README.md
└── 29185_Irakoze_Nicole_promesse_assignment4.pdf

### 5. Implementation Overview

Phase 0 -- Setup and SQL Baseline
This phase prepares the database for the Registrar Module. It includes
the creation of the REGISTRAR_LOG table and its sequence. The log
table is used to record actions such as enrollment requests, score
changes, and GPA updates.
It also includes three SQL queries:

- Capacity overview: shows course capacity, active enrollments,
  available seats, and the course fill rate.
- GPA check: compares students' stored GPAs with GPAs calculated
  from their graded scores.
- Students waiting for grades: identifies students who have at
  least one enrollment without a score. This query uses EXISTS.

`Phase 1 -- Helper Functions`

This phase contains reusable functions that support the Registrar
Module:

- fn_letter_grade -- converts a score into a letter grade.
- fn_student_name -- returns a student's first and last name, or
  Unknown student when the student ID does not exist.
- fn_seats_left -- calculates the number of seats remaining in a
  course based on its maximum capacity and Active enrollments.
- fn_student_average -- calculates the average of a student's graded
  scores, rounded to two decimal places.
- fn_can_enroll -- checks whether a student can enroll in a course
  and returns OK or the first rule that prevents enrollment.
  
`Phase 2 -- Core Procedures`

This phase contains procedures that perform the main Registrar Module
operations:

- pr_log_action -- records an action in REGISTRAR_LOG.
- pr_round_score -- rounds a score to the nearest 0.5.
- pr_enroll_student -- checks an enrollment request, inserts an
  accepted enrollment, and records the result.
- pr_record_score -- validates and rounds a score, updates the score
  and letter grade, and records the result.
- pr_recalculate_gpa -- recalculates a student's GPA when the
  student has at least one graded course.

`Phase 3 -- Batch Processing and Reports with Cursors`

This phase contains two procedures that process many rows in one call
using cursors, instead of working on one student or one enrollment at
a time:

- pr_recalculate_all_gpas -- uses a cursor FOR loop over all Active
  students and calls pr_recalculate_gpa for each student who has at
  least p_min_graded graded courses (default 1). It returns, through
  two OUT parameters, how many GPAs changed and how many stayed the
  same. Students with fewer graded courses than p_min_graded are
  skipped and are not counted. This procedure changes data, but it
  does not COMMIT or ROLLBACK.
- pr_course_report -- prints a report for the courses of one
  department, or for all departments when p_department is NULL. It
  uses an explicit outer cursor (OPEN, FETCH, CLOSE) over the courses
  and an inner cursor with a parameter over each course's
  enrollments. For each course it prints the course code and name,
  the instructor, the seats left (using fn_seats_left), the number of
  graded scores, the average score, and the A to F grade distribution
  (using fn_letter_grade). It ends with a total line for the
  department. This procedure only reads data and prints output.

The Phase 3 procedures were tested in the following way:

- pr_recalculate_all_gpas was called once with the default value and
  once with named notation (p_min_graded => 3). The default call
  changed 47 GPAs and the named call changed 5 GPAs, and each result
  matched the number of GPA_UPDATE rows written to REGISTRAR_LOG.
  A ROLLBACK was run after each call, so the data was left unchanged.
- pr_course_report was called with positional notation for
  'Computer Science', with named notation for 'English', and with no
  argument for all departments. The report for CS101 was checked by
  hand against direct queries and matched.
- The row counts before and after the tests were the same
  (70 enrollments, 0 log rows and 50 Active students).

`Phase 4 -- Registration Day Integration Test`

This phase tests the whole Registrar Module together in the script
05_registration_day_test.sql. The script runs as one transaction with
no COMMIT and ends with a ROLLBACK, so all the changes are undone and
the database is left as it was.

The script works in the following steps:

- Step 0: records the baseline (row counts, the status and GPA of
  students 1001, 1010 and 1049, and max_students and active
  enrollments of course 115).
- Step 1: creates the test conditions by setting student 1049 to
  Suspended and max_students of course 115 to 3.
- Step 2: sends seven enrollment requests (T1 to T7) to
  pr_enroll_student through a cursor FOR loop.
- Step 3: records scores with pr_record_score (T8 to T11). The
  enrollment_id of student 1010 in course 103 is found with a query
  instead of being typed.
- Step 4: recalculates the GPAs of students 1001 and 1010 with
  pr_recalculate_gpa (T12 and T13).
- Step 5: prints the Computer Science report with pr_course_report.
- Step 6: checks the REGISTRAR_LOG rows per action and the status of
  all functions and procedures before the ROLLBACK.
- Step 7: runs ROLLBACK and checks that everything was undone.

Results of the test:

- T1 to T12 matched the expected results. T1 enrolled student 1010 in
  CS202 (course 103). T2 to T7 were rejected with ALREADY ENROLLED,
  GPA TOO LOW, STUDENT NOT ACTIVE, COURSE FULL, STUDENT NOT FOUND and
  COURSE NOT FOUND. T8 and T9 were saved as 87.5 (B) and 91 (A), and
  T10 and T11 were rejected.
- T13 gave 2.8 -> 3.5 instead of the expected 3.05, because student
  1010 had no graded course before the test and the only score is
  87.5. The expected value comes from the assignment's own data.
- T14: the log contained ENROLL 1, ENROLL_REJECTED 6, GPA_UPDATE 2,
  SCORE 2 and SCORE_REJECTED 2, which matches the expected values.
  All 16 functions and procedures were VALID.
- T15: after the ROLLBACK there were 70 enrollments and 0 log rows.
  The expected 75 enrollments in the assignment differs because my
  ENROLLMENTS table started with 70 rows. The students, GPAs and
  max_students of course 115 returned to their original values.