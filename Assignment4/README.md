Student: Gusenga Arnold
Student ID: 29820
Course: INSY 8311 – Database Development with PL/SQL
University: Adventist University of Central Africa (AUCA)
Database: Oracle XEPDB1 (User: LECTURER)

This repository contains the complete PL/SQL implementation for the AUCA Registrar Module,
built as the final project for INSY 8311. The goal of this project was to build a robust,
transaction-safe system to handle student enrollments, score recording, GPA calculations, and 
department reporting, all while maintaining a strict audit trail.
Instead of just writing a bunch of isolated scripts, I structured this project to mimic a 
real-world application, breaking the logic down into reusable functions, core procedures, and 
batch processes.
Here is a breakdown of how I organized the code, the design choices I made, the testing 
process, and some of the real-world challenges I ran into along the way.


I organized the project into five distinct phases to keep the code modular and easy to debug.

## Phase 0: Setup & Baseline

Before writing any PL/SQL, I needed a place to store audit logs. I created the REGISTRAR_LOG 
table and the REGISTRAR_LOG_SEQ sequence. I also wrote three baseline SQL queries to get a 
feel for the existing data (checking course capacity, GPA discrepancies, and ungraded 
courses).

## Phase 1: Helper Functions 

I created five standalone functions to handle pure calculations and validations. Because they 
don't modify data, they are safe to call from standard SQL SELECT statements.
1. fn_letter_grade: Converts numerical scores to A-F.
2. fn_student_name: Fetches full names (handles missing IDs gracefully).
3. fn_seats_left: Calculates remaining capacity for a course.
4. fn_student_average: Calculates a student's average score.
5. fn_can_enroll: The master validation function for enrollment rules.

## Phase 2: Core Procedures 

These procedures actually change data. They rely heavily on the Phase 1 functions so I 
wouldn't have to repeat myself.

1. pr_log_action: The central logging mechanism.
2. pr_round_score: Rounds scores to the nearest 0.5 (using an IN OUT parameter).
3. pr_enroll_student: Handles the enrollment logic and rejections.
4. pr_record_score: Validates and updates exam scores.
5. pr_recalculate_gpa: Updates a student's GPA based on Rule R7.

## Phase 3: Batch Processing & Reports

1. pr_recalculate_all_gpas: Loops through active students to batch-update GPAs.
2. pr_course_report: Generates a formatted text report for courses, using nested
cursors to calculate grade distributions on the fly.

## Phase 4: Registration-Day Testing

A massive simulation script that tests the entire system in one go, followed by a ROLLBACK 
to leave the database exactly as I found it.

Here are a few specific architectural choices I made and why I made them:

1. Why fn_can_enroll returns VARCHAR2 instead of BOOLEAN

It felt natural to make an enrollment check function return a BOOLEAN (True/False). However, I changed it to return a VARCHAR2 for two major reasons:

* SQL Compatibility: Oracle SQL doesn't support PL/SQL BOOLEAN types in standard SELECT queries. By returning a string, I can easily call fn_can_enroll directly in a SQL query to check eligibility for multiple students at once.

*  Better Error Messaging: A simple FALSE doesn't tell the user why they were rejected. By returning strings like 'COURSE FULL', 'GPA TOO LOW', or 'STUDENT NOT ACTIVE', the calling procedure (pr_enroll_student) can pass that exact reason directly to the audit log and the end-user.

2. Strict Transaction Control (No Commits inside Procedures)

You'll notice that none of my procedures contain a COMMIT or ROLLBACK. I made a strict design 
rule to leave transaction control to the caller.
If pr_enroll_student commits its own transaction, it makes it impossible to bundle an 
enrollment and a score update into a single atomic transaction later on. The caller should 
decide when the work is actually "done."

3. Using IN OUT for pr_round_score

Instead of having the rounding function return a new value, I used an IN OUT parameter. This allows the procedure to modify the original variable directly in memory, which felt a bit more intuitive when chaining it inside pr_record_score.


## Testing Process


Testing PL/SQL can be tricky, so I didn't just test functions in isolation. I built a 
comprehensive "Registration Day" simulation (Phase 4) to test the system end-to-end.

* Baseline Tracking: I used a SQL*Plus bind variable (v_base) to capture the highest log_id 
before the test started. This way, I could easily filter the audit log to only show the 
actions generated during my test.

* State Manipulation: I temporarily suspended a student (1049) and capped a course's capacity 
(115) to force specific business rule rejections.

* End-to-End Flow: I ran 7 enrollment requests (mixing valid and invalid ones), recorded 
scores (including out-of-bounds scores to test rejections), recalculated GPAs, and generated 
a department report.

* The Cleanup: At the very end of the script, I ran a ROLLBACK. This is crucial because it undoes all the test enrollments, score updates, and log inserts, ensuring the grader's database isn't cluttered with my test data.

## Challenges Faced & Lessons Learned

* The Issue: During Phase 4, the assignment instructions stated that after the rollback, the 
enrollment count should be 75. However, when I checked my database, the count was 70. At 
first, I panicked and thought my ROLLBACK was failing or my procedures were accidentally 
deleting records.

* The Fix: I took a step back and queried the baseline data before running any tests. I 
realized my starting database simply had 70 enrollments (68 Active, 2 Completed), not 75. The 
rollback was working perfectly; it was just restoring the DB to its actual starting state of 70.

* Lesson Learned: Always verify your starting baseline before debugging your code.

challenge 2:

* The Issue: When calculating averages in fn_student_average, if a student had no graded 
courses, Oracle's AVG() function returns NULL. If I didn't handle this, the GPA calculation 
in pr_recalculate_gpa would break or result in NULL math errors.

* The Fix: I added explicit IS NULL checks. If the average is NULL, the procedure simply 
returns the old GPA without updating the table.

* Lesson Learned: In database development, NULL isn't just "zero" it's the absence of a 
value, and it will break your math if you don't explicitly handle it.

Challenge 3:

* The Issue: Generating the course report required an outer cursor for courses and an inner 
parameterized cursor for enrollments. Initially, I struggled with the loop exits and 
accidentally left the inner cursor open, which caused memory leaks and weird looping behavior.

* The Fix: I made sure to explicitly OPEN, FETCH, and CLOSE the inner cursor inside the loop 
of the outer cursor.

* Lesson Learned: Explicit cursors give you great control over formatting, but you have to be 
incredibly disciplined about closing them.

## How to Run This Project

1. Connect to your Oracle database as the LECTURER user on XEPDB1.
2. Run the scripts in order (Phase 0 through Phase 4).
3. Note: Phase 4 includes a ROLLBACK at the very end. If you want to inspect the test data in 
the REGISTRAR_LOG or ENROLLMENTS tables, comment out the ROLLBACK; statement at the bottom of 
the Phase 4 script before running it.

