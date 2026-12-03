 INSY 8311 Database Development with PL/SQL
Assignment 3: Cursors and Advanced Data Processing

 Student Information
 Names: Iragena Liliane
 ID: 28838
 Names:Umwali denyse
 ID: 20252SEN400
Course: INSY 8311 Database Development with PL/SQL
 Group Assignment 3 Cursors and Advanced Data Processing

---

 1. Introduction

This assignment focuses on applying PL/SQL cursors and advanced data processing techniques in Oracle Database. It demonstrates how to retrieve, process, update, and report data using SQL queries, explicit cursors, parameterized cursors, cursor FOR loops, and SYS_REFCURSOR.

The assignment uses the AUCA Registrar database, including the STUDENTS, ENROLLMENTS, COURSES, EMPLOYEES, and DEPARTMENTS tables.

2. Assignment Tasks

 Part A: SQL Queries and Numeric FOR Loops
A1 Student Performance Report: Retrieved graded student results, calculated average and highest scores, and ranked students using the RANK() analytical function.
A2 Course Demand Analysis:Used a numeric FOR loop to process courses from course ID 101 to 115, calculate enrollment fill rates, and classify course demand.

 Part B: Implicit Cursor Attributes
 B1 UPDATE with SQL Attributes:Updated graded Mathematics course enrollments and used SQL%FOUND and SQL%ROWCOUNT to report the result. Changes were rolled back.
 B2 DELETE with SQL Attributes:Tested deletion of enrollments using SQL%NOTFOUND and demonstrated SQL%ISOPEN. Changes were rolled back after testing.

 Part C: Explicit Cursors
 C1 Student Cohort Report: Used an explicit cursor to retrieve student cohort