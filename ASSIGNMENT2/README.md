 Assignment 2 – PL/SQL

Student Name: INEZA Hope  
Student ID:20252SEN107

 1. Introduction

This assignment demonstrates the use of SQL and PL/SQL in Oracle Database. It covers basic SQL queries, variable declarations, conditional statements, CASE expressions, loops, cursors, and combined PL/SQL programming challenges.

The solutions are organized into seven sections (A–G), following the assignment requirements.

 2. Assignment Contents

The SQL script contains the following sections:

| Section | Topic | Description |
|---|---|---|
| A | SQL Queries | Retrieves department information, employee salary details, and budget comparisons. |
| B | Variables and Data Types | Demonstrates variable declarations, `%TYPE`, `%ROWTYPE`, and `DBMS_OUTPUT.PUT_LINE`. |
| C | Conditional Statements | Uses IF, ELSIF, and ELSE to evaluate employee, course, and student information. |
| D | CASE Statements | Uses simple and searched CASE expressions for grade calculation, department classification, and employee ranking. |
| E | Loops | Demonstrates basic LOOP, WHILE LOOP, FOR LOOP, cursors, and BULK COLLECT to process database records. |
| F | Combined Challenge | Generates an employee profile report using conditions, calculations, pay grades, and departmental comparisons. |
| G | SQL Aggregation | Produces a salary report for the Computer Science department using aggregate functions. |
 3. Database Tables Used

The script uses the following Oracle database tables:

- DEPARTMENTS – Stores department names, locations, and budgets.
- EMPLOYEES – Stores employee information, including salaries, hire dates, and job titles.
- COURSES – Stores course information, including instructors, credits, and maximum student capacity.
- STUDENTS – Stores student information, including names, dates of birth, enrollment dates, and GPA.
- ENROLLMENTS – Stores student course enrollment information, scores, and grades.

-- 4. Concepts Demonstrated

The assignment provides practical examples of:

- SQL SELECT statements and JOIN operations.
- Aggregate functions such as COUNT, SUM, AVG, and MAX.
- Oracle functions such as NVL, ROUND, TRUNC, and TO_CHAR.
- PL/SQL variable declarations and constants.
- Anchored declarations using `%TYPE` and `%ROWTYPE`.
- Conditional logic using IF and CASE.
- Iterative processing using different loop structures.
- Explicit cursors and BULK COLLECT.
- Calculations involving salaries, tuition, GPA, and years of service.
- Displaying results using `DBMS_OUTPUT.PUT_LINE`.

5. How to Execute the Script

1. Open Oracle SQL Developer or SQL*Plus.
2. Connect to the appropriate Oracle database schema.
3. Open the assignment SQL script.
4. Enable server output:

SET SERVEROUTPUT ON;