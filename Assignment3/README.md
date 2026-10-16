# Assignment 3: Cursors and Advanced Data Processing

Course: Database Development with PL/SQL  
Group members: Cedrick Rukundo (27946) and Muhirwa Evase (27957)  
Schema: lecturer user

## Files

- `27946_27957_assignment3.sql` contains our SQL query and PL/SQL blocks for Tasks A1 to G1.
- `27946_27957_assignment3.pdf` contains our assignment report, including our approach, observations, lessons learned, challenges, and output screenshots.

## Requirements

Before running the assignment, we need:

- Oracle Database XE running.
- Oracle SQL Developer installed.
- The assignment tables created in the lecturer schema.
- A connection to the correct database, normally `XEPDB1`.
- Access to the `STUDENTS`, `COURSES`, `ENROLLMENTS`, `EMPLOYEES`, and `DEPARTMENTS` tables.

## How to Run the SQL Script

1. Open Oracle SQL Developer.
2. Connect to the lecturer schema containing the assignment tables.
3. Open `27946_27957_assignment3.sql` in a SQL Worksheet.
4. Confirm that the correct database connection is selected.
5. Open the DBMS Output panel by selecting View, then DBMS Output. Enable output for the active connection using the plus sign.
6. Run the script using Run Script (F5) so that SQL*Plus commands and the Task E1 substitution-variable prompt can be handled.
7. When prompted for `report_type` in Task E1, enter `HONOURS`.
8. Run the Task E1 block again with `PROBATION`, `NEW_INTAKE`, and an unsupported value such as `TEST`.
9. Review the query results and DBMS Output for each task. If an error occurs, check the error message and confirm that the correct schema is selected.

## Summary of Our Tasks and Results

- **A1 – SQL Recap:** We listed students with graded enrollments and average scores of at least 85, showing their graded course count, average, highest score, and rank. The query returned **28 students**.
- **A2 – Course Demand:** We processed course IDs 101 to 115 using a numeric `FOR` loop, `SELECT INTO`, calculations, `CASE`, and `IF` statements. We did not use a cursor in this task. The results showed 11 low-demand courses, 4 moderate-demand courses, and 0 high-demand courses.
- **B1 – Implicit Cursor Attributes:** We used `SQL%FOUND` and `SQL%ROWCOUNT` to check an update to graded enrollments in Mathematics courses. Eight enrollments were affected before the changes were rolled back.
- **B2 – SQL%NOTFOUND:** We tested deleting a nonexistent student-course enrollment and an existing one. We checked the result of each delete and used `ROLLBACK` to preserve the original data.
- **C1 – Explicit Cursor:** We used `OPEN`, `FETCH`, and `CLOSE` with `%ROWTYPE` to list students enrolled on 1 September 2024 and calculate their average GPA.
- **C2 – Cursor Attributes:** We demonstrated `%ISOPEN` and `%ROWCOUNT` while displaying the five highest-paid employees.
- **D1 – Parameterized Cursor:** We used a cursor with a course ID parameter to display student rosters for courses 101, 103, and 110, including graded and ungraded students.
- **D2 – Department Salary Report:** We used cursors to list employees earning above their department's average salary.
- **E1 – Cursor Variables:** We used `SYS_REFCURSOR` to produce HONOURS, PROBATION, and NEW_INTAKE reports, as well as handle an unsupported report type.
- **F1 – FOR UPDATE and WHERE CURRENT OF:** We adjusted eligible scores in Introduction to Programming and recalculated grades. We then rolled back the changes.
- **G1 – Combined Challenge:** We combined cursor techniques to report Computer Science course performance, identify students below each course's average, and summarize the results.

## Important Notes

- We used `SET SERVEROUTPUT ON` to display messages printed by our PL/SQL blocks.
- In Task E1, `report_type` is a substitution variable. We test the block with each supported report type and an unsupported value.
- We used `ROLLBACK` in Tasks B1, B2, and F1 so that our test changes would not remain in the database.
- Task A2 uses a numeric `FOR` loop rather than a cursor because it processes the specified course IDs one by one.
- We should run the script against the correct schema and review the outputs before making any final corrections.
- We keep our assignment files in the `Assignment3` folder on our dedicated assignment branch, rather than pushing our work directly to `main`.

## Conclusion

Through this assignment, we practised SQL queries, PL/SQL loops and conditions, implicit and explicit cursors, cursor attributes, parameterized cursors, cursor variables, and controlled row updates. We also learned to check results carefully, handle ungraded records, and use `ROLLBACK` to keep our test changes from being saved.