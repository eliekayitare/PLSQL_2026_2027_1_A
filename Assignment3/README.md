# INSY 8311 – Assignment 3: Cursors and Advanced Data Processing

## 1. Project Information

- **Institution:** Adventist University of Central Africa (AUCA)
- **Department:** Information Technology
- **Course:** INSY 8311 – Database Development with PL/SQL
- **Assignment:** Assignment 3 – Cursors and Advanced Data Processing
- **Student 1:** Keza NTIRIVAMUNDA Belyse (28953)
- **Student 2:** MUTAMU Keza Belinda (28774)

## 2. Assignment Overview

This assignment applies SQL and PL/SQL techniques to retrieve, process, analyse, and report student, course, enrollment, and employee data. It focuses on cursor handling, cursor attributes, conditional logic, loops, and controlled row-by-row updates in an Oracle database.

The tasks are organised into Sections A–G. Each task contains a SQL query or PL/SQL block and its output.

## 3. Tasks Completed

### Section A – SQL Queries and Numeric FOR Loop
- **A1: Students with an average score of 85 or above, ranked.** Joins students and enrollments, excludes ungraded enrollments, calculates student averages and highest scores, filters high-performing students, and ranks them.
- **A2: Course demand report.** Uses a numeric `FOR` loop, `SELECT INTO`, a `CASE` expression, and `IF` conditions to calculate course fill rates and classify demand as Low, Moderate, or High.

### Section B – Implicit Cursor Attributes
- **B1: `SQL%FOUND` and `SQL%ROWCOUNT`.** Updates qualifying graded enrollments in Mathematics courses, reports whether rows were affected and how many, then rolls back the change.
- **B2: `SQL%NOTFOUND`.** Runs a `DELETE` test for two student/course combinations to demonstrate the difference between a matching and a non-matching row. Each run ends with `ROLLBACK` so the lab data is restored.

### Section C – Explicit Cursor Handling
- **C1: `OPEN`, `FETCH`, `CLOSE`, and `%ROWTYPE`.** Processes a cohort of students enrolled on 1 September 2024, prints student details, and calculates the cohort's average GPA.
- **C2: `%ISOPEN` and `%ROWCOUNT`.** Displays the cursor state before opening, after opening, and after closing, and fetches the five highest-paid employees.

### Section D – Parameterised Cursors
- **D1: Course roster.** Uses a parameterised cursor and cursor `FOR` loop to report students, scores, grades, enrollment totals, graded totals, and average scores for courses 101, 103, and 110.
- **D2: Staff above their department average.** Uses nested cursors and a two-parameter cursor to list employees whose salaries exceed their department's average salary.

### Section E – Cursor Variables
- **E1: One cursor, three reports.** Uses `SYS_REFCURSOR` to produce the `HONOURS`, `PROBATION`, and `NEW_INTAKE` reports. An additional run demonstrates how an unsupported report value is handled.

### Section F – Updating Rows Through a Cursor
- **F1: Score curve for Introduction to Programming (course 101).** Uses `FOR UPDATE OF` and `WHERE CURRENT OF` to increase qualifying scores by three points, capped at 100, and recalculate letter grades. The block rolls back the changes after displaying the results.

### Section G – Combined Course Performance Report
- **G1: Computer Science course performance report.** Uses an explicit course cursor and a parameterised enrollment cursor to calculate enrollment and grading totals, minimum, maximum and average scores, course performance labels, below-average students, and a final summary.

## 4. Main Concepts Demonstrated

- Implicit cursor attributes: `SQL%FOUND`, `SQL%NOTFOUND`, and `SQL%ROWCOUNT`.
- Explicit cursor lifecycle: `OPEN`, `FETCH`, and `CLOSE`.
- Explicit cursor attributes: `%ISOPEN`, `%ROWCOUNT`, and `%NOTFOUND`.
- Cursor records using `%ROWTYPE` and variable declarations using `%TYPE`.
- Numeric `FOR` loops, cursor `FOR` loops, and nested loops.
- Parameterised cursors and cursor variables using `SYS_REFCURSOR`.
- Conditional processing with `IF`, `ELSIF`, and `CASE`.
- Row-by-row updates using `FOR UPDATE` and `WHERE CURRENT OF`.
- Aggregation, ranking, NULL handling, exception handling, and formatted output with `DBMS_OUTPUT`.

## 5. Requirements

- Access to an Oracle Database environment.
- An Oracle SQL tool that supports PL/SQL blocks, such as Oracle SQL Developer.
- The assignment database tables and data required by the queries, including `STUDENTS`, `ENROLLMENTS`, `COURSES`, `EMPLOYEES`, and `DEPARTMENTS`.
- Permission to query the tables and, where required, update or delete rows within a transaction.

> **Note:** This README describes the work in the submitted assignment. It does not include the database schema or setup scripts.

## 6. How to Run

1. Open Oracle SQL Developer and connect to the database containing the assignment tables.
2. Open the SQL worksheet for the task you want to run.
3. Copy the relevant SQL query or PL/SQL block from the assignment.
4. Enable `DBMS_OUTPUT` in SQL Developer so that output from `DBMS_OUTPUT.PUT_LINE` can be viewed.
5. Execute the statement or PL/SQL block and inspect the output.
6. For Task E1, change the value of `v_report` to `HONOURS`, `PROBATION`, `NEW_INTAKE`, or an unsupported value to reproduce the four demonstrated runs.
7. For Task B2, run both student/course combinations shown in the assignment.
8. Compare the results with the output screenshots included in the assignment.

Run each block in the appropriate database environment. Tasks B1, B2, and F1 contain `ROLLBACK` statements to restore the affected lab data after their demonstrations. Do not remove these statements unless you intentionally want to keep the changes and understand the consequences.

## 7. Expected Results

When the required tables and data are available, the scripts produce results such as:

- Ranked students whose average score is at least 85.
- Course enrollment fill rates and demand classifications.
- Messages showing whether DML statements affected rows and how many.
- Student cohort and employee reports.
- Course rosters and department salary comparisons.
- Student reports selected through a `SYS_REFCURSOR`.
- Course 101 score-curve details, with changes rolled back afterward.
- A Computer Science course performance summary.

Exact output depends on the data in the database.

## 8. Lessons Learned

- Cursors allow PL/SQL to process query results one row at a time.
- Different cursor techniques suit different tasks: implicit cursors for individual DML statements, explicit cursors for controlled fetching, cursor `FOR` loops for simpler iteration, parameterised cursors for reusable queries, and `SYS_REFCURSOR` for choosing a query at runtime.
- Cursor attributes help determine whether rows were affected, how many rows have been fetched, and whether an explicit cursor is open.
- NULL scores, empty departments, and courses without graded results must be handled deliberately.
- Open cursors should be closed appropriately, including when an exception occurs.
- `ROLLBACK` helps preserve the original lab data when testing changes.
- Clear comments and well-organised output make PL/SQL code easier to understand and verify.

## 9. Challenges Addressed

- Using the cursor technique required by each task.
- Ensuring each PL/SQL block can be executed independently.
- Handling missing or NULL values correctly.
- Performing calculations inside loops for the combined course report.
- Capturing output for the required test cases, including multiple runs for Tasks B2 and E1.

## 10. Conclusion

Assignment 3 demonstrates practical use of SQL and PL/SQL for database reporting, cursor-based processing, conditional logic, and controlled data modification. Completing the tasks strengthens understanding of cursor lifecycle management, cursor attributes, reusable cursor queries, and row-by-row processing in Oracle Database.
