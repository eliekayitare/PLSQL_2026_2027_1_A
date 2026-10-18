# INSY 8311 - Assignment 3: Cursors and Advanced Data Processing

Students: Desiree Monconjay Jacobs (25902) and Ineza Hope (20252SEN107)
Branch: 25902_20252SEN107_assignment3

## How to run the .sql file

1. Open Oracle SQL Developer.
2. Connect to XEPDB1 as LECTURER in SQL Developer with the correct credentials.
3. Open 25902_20252SEN107_assignment3.sql on the Worksheet tab (not Query Builder).
4. Run SET SERVEROUTPUT ON (it is the first line of the file).
5. Run one block at a time: select the block from its "-- TASK" header down to the closing "/" and press F5, or select all and run the script.
6. Run every task in order: A1 - G1.

## A1: how many students did the query return?

28 students were returned.

## A2: why one query per course, and which cursor is better?

The block sends 30 queries in total: two per course (one SELECT INTO for the course data and one COUNT(*) for the enrollment), for each of the 15 courses. That is wasteful because every SELECT INTO is a separate trip from the PL/SQL engine to the SQL engine and back. A cursor FOR loop from Section D would do the same work in one query.

## B2

The two blocks are identical except for the course ID (999 and 105) and the comments. Both end with Rollback, so the data stays unchanged.

## E1

In this task, you only change one word: the value of v_report in the DECLARE section, which starts as 'HONOURS'. Run the block again after each change. You do this four times: 'HONOURS', 'PROBATION', 'NEW_INTAKE' and 'TEST'.

## How the codes were tested

- **B1:** `SELECT COUNT(*) FROM enrollments WHERE status = 'Completed';` The result came back 0, which shows that the rollback worked.
- **B2:** `SELECT * FROM enrollments WHERE student_id = 1050 AND course_id = 105;` This returned 1 row, which was previously deleted.
- **F1:** `SELECT student_id, score, grade FROM enrollments WHERE course_id = 101 AND student_id IN (1008, 1040, 1046);` This returned the original 3 rows with the student_id, score and grade.
