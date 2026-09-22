# Assignment 1: SQL Mastery


-  Name: CADEAU FABRICE Kelly
- ID: 20252SEN042

## 1. Introduction

This assignment was completed and tested using Oracle SQL Developer and 
Oracle Database homepage for testing and the
LECTURER database schema. The main purpose was to practice filtering,
aggregation, joins, subqueries, data manipulation, views, and window
functions.

## 2. Database

The assignment used the following tables:

- STUDENTS
- COURSES
- ENROLLMENTS
- EMPLOYEES
- DEPARTMENTS

The database contained 50 students, 15 courses, 65 enrollments,
40 employees, and 6 departments.

## 3. Testing and Results

### Section A: Filtering and Expressions

I used "WHERE", "ORDER BY", "CASE", and "LIKE" to complete all tasks from A1 to A4 from section A.
All four queries were executed successfully and the results were checked
in Oracle SQL Developer.

### Section B: Aggregation and Grouping

I used aggregate functions such as "AVG()", "COUNT()", "MAX()", and "MIN()",
together with "GROUP BY" and "HAVING". B2 also used a "LEFT JOIN" so that
courses with no enrollments could be included.

All tasks from B1 to B5 queries executed successfully.

### Section C: Joins

I used inner joins, left joins, and a self-join to complete tasks C1 to C5.

C4 returned **0 rows**, which showed that every student in the database had
at least one enrollment.

All other C queries also executed successfully.

### Section D: Subqueries

I used nested and correlated subqueries for task D1 to D4. The queries were executed
individually and verified successfully.

### Section E: Data Definition and Manipulation

I used "ALTER TABLE", "UPDATE", "DELETE", and "CREATE VIEW".

For E3, I first ran the required SELECT statement to check the records that
would be deleted before executing the DELETE statement.

For E4, I created the "honor_roll" view and verified it using
"SELECT * FROM honor_roll".

All Section E tasks were tested successfully.

### Section F: Bonus

For F1, I used "DENSE_RANK()" with "PARTITION BY enrollment_date" to rank
students by GPA within their enrollment cohorts.

The query executed successfully and produced the expected ranking results.

## 4. Conclusion

This assignment helped me practice important Oracle SQL techniques including
filtering, sorting, aggregation, joins, subqueries, data manipulation,
views, and window functions. I tested the queries directly in Oracle SQL
Developer and using oracle Database homepage to be sure and  verified their results before preparing the submission.

## 5. Submission Contents

The "Assignment1" folder contains:

- "Assignment1.sql" – SQL queries for Sections A–F
- "README.md" – assignment testing and observations
- "Assignment1.pdf" – assignment report and supporting evidence