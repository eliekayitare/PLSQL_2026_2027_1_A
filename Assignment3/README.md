Adventist University of Central Africa (AUCA)


Assignment 3: Cursors and Advanced Data Processing

Group Members
Student IDs:  28222 , 28530



Course:                         INSY 8311 – Database Development with PL/SQL
Database:                     Oracle XEPDB1
Assignment:                Assignment 3 – Cursors and Advanced Data Processing

Project Structure

28222_28530_assignment3/
│
├── 28222_28530_assignment3.sql
├── 28222_28530_assignment3.pdf
└── README.md



This repository contains the solution for INSY 8311 – Database Development with PL/SQL Assignment 3.
 The assignment focuses on Oracle SQL and PL/SQL cursor concepts, cursor attributes, parameterized cursors, cursor variables, transaction control, and advanced data processing techniques.

Assignment Overview

The SQL script is organized into several sections, each demonstrating different Oracle SQL and PL/SQL concepts.

Section A: Recap of Previous Chapters
Task A1: Student Performance Ranking
Uses a Common Table Expression (CTE).
Calculates:
Number of graded courses per student.
Average score.
Highest score.
Ranks students using the RANK() analytic function.
Displays students with an average score of 85 or above.
Task A2: Course Enrollment and Demand Analysis
Uses a PL/SQL block with a FOR loop.
Retrieves course details using SELECT INTO.
Calculates enrollment fill rates.
Categorizes courses into:
Low Demand
Moderate Demand
High Demand
Produces summary counts for each category.
Section B: Implicit Cursors
Task B1: SQL%ROWCOUNT and SQL%FOUND
Updates enrollment records for Mathematics courses.
Demonstrates:
SQL%FOUND
SQL%ROWCOUNT
Uses ROLLBACK to restore original data after testing.
Task B2: SQL%NOTFOUND
Demonstrates the use of SQL%NOTFOUND.
Tests both:
Non-existing enrollment records.
Existing enrollment records.
Uses rollback to preserve database consistency.
Section C: Explicit Cursors
Task C1: OPEN, FETCH, and CLOSE
Creates an explicit cursor for a student cohort.
Demonstrates:
OPEN
FETCH
CLOSE
Calculates the cohort average GPA.
Task C2: Cursor Attributes
Demonstrates:
%ISOPEN
%ROWCOUNT
%NOTFOUND
Retrieves and displays the highest-paid employees.
Section D: Cursor FOR Loops and Parameterized Cursors
Task D1: Course Roster
Uses a parameterized cursor.
Displays students enrolled in selected courses.
Shows grades and scores.
Calculates average course scores.
Task D2: Staff Above Department Average
Uses parameterized cursors with multiple parameters.
Computes average salary by department.
Displays employees earning above departmental averages.
Section E: Cursor Variables
Task E1: SYS_REFCURSOR Reports

A single SYS_REFCURSOR is reused to generate different reports:

HONOURS
PROBATION
NEW_INTAKE
INVALID REPORT TYPE test

This demonstrates dynamic query selection using a cursor variable.

Section F: FOR UPDATE and WHERE CURRENT OF
Task F1: Score Curve Processing
Uses FOR UPDATE.
Updates rows with WHERE CURRENT OF.
Curves eligible student scores.
Recalculates grades automatically.
Uses rollback to reverse all changes after testing.
Section G: Combined Challenge
Task G1: Computer Science Course Performance Report

A comprehensive report that combines:

Explicit cursors
Parameterized cursors
Nested cursor processing
Aggregation and calculations
Conditional logic
Performance classification

The report provides:

Enrollment statistics
Minimum score
Maximum score
Average score
Course performance rating
Below-average students
Final summary statistics
Key Concepts Demonstrated
Common Table Expressions (CTEs)
Analytic Functions (RANK)
Implicit Cursor Attributes
Explicit Cursors
Cursor FOR Loops
Parameterized Cursors
%ROWCOUNT
%FOUND
%NOTFOUND
%ISOPEN
%ROWTYPE
SYS_REFCURSOR
FOR UPDATE
WHERE CURRENT OF
Exception Handling
Transaction Control (ROLLBACK)
Nested Cursor Processing
How to Run
Open Oracle SQL Developer.
Connect to the provided Oracle XEPDB1 database.
Open the file:
SQL
28222_28530_assignment3.sql
Enable script output:
SQL
SET SERVEROUTPUT ON;
Run the script section by section or execute the entire file.
Review results in the Script Output panel.
Lessons Learned

Through this assignment we learned how Oracle PL/SQL cursors work and how they can be used to process query results row by row. We gained practical experience with implicit and explicit cursors, cursor attributes, parameterized cursors, cursor variables, transaction control, and row locking. We also learned how to organize large PL/SQL programs using loops, conditional statements, exception handling, and reusable cursor logic.

Challenges Faced

Some challenges included:

Understanding the differences between implicit and explicit cursors.
Managing cursor attributes correctly.
Working with SYS_REFCURSOR.
Implementing FOR UPDATE and WHERE CURRENT OF.
Ensuring that test updates did not permanently modify the database by using ROLLBACK.
Building complex reports that combined multiple cursor techniques in a single PL/SQL block.
