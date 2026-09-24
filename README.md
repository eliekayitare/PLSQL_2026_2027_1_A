# Oracle SQL Assignment

## Overview

This project contains the Oracle SQL assignment solution for PL/SQL

The SQL is organized into:

- A1–A4: filtering, sorting, CASE expressions, and string/date conditions
- B1–B5: aggregation, GROUP BY, HAVING, and statistics
- C1–C5: inner joins, left joins, self-joins, and missing-side filtering
- D1–D4: subqueries and correlated subqueries
- E1–E4: ALTER TABLE, UPDATE, DELETE verification, and a view
- F1: DENSE_RANK() by enrollment-date cohort

## Files

- `Oracle_SQL-Assignment-Submission.sql` - assignment SQL statements.
- `Oracle_SQL_Assignment_Report.pdf` - short report.
- `README.md` - project documentation.



## How to run

1. Connect to the Oracle 21c XE schema containing the supplied tables and data.
2. Run the assignment SQL by section and inspect each result.
3. Run the E3 SELECT before executing the E3 DELETE.
4. Record the results actually observed in SQL Developer.



## Important testing notes

- C1 is a three-table inner join between ENROLLMENTS, STUDENTS and COURSES. If it is empty, check the row counts and matching student_id/course_id values.
- E1 changes the STUDENTS table by adding `advisor_id`.
- E2 increases Engineering salaries by 5%; do not rerun it unintentionally.
- E3 deletes qualifying enrollments, so verify the SELECT first.
- E4 creates or replaces the `honor_roll` view.
- F1 is the optional  task.



## Verification record

- Students count: 50
- Courses count: 15
- Enrollments count: 57
- C1 result: fetched 50 rows
- E3 verification result: 5 rows deleted
- E4 result: All rows Fetched: 17 
- F1 result: 50 rows selected





