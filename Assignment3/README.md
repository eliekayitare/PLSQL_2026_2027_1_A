# INSY 8311 - Database Development with PL/SQL
## Assignment 3: Cursors and Advanced Data Processing

**Group:** 20252SEN042 and 20252SEN412
**Branch:** `20252SEN042_20252SEN412_assignment3`
**Schema:** LECTURER (STUDENTS, COURSES, ENROLLMENTS, EMPLOYEES, DEPARTMENTS) in XEPDB1

## Folder contents
Assignment3/
- `20252SEN042_20252SEN412_assignment3.sql`: all blocks
- `20252SEN042_20252SEN412_assignment3.pdf`: report with screenshots
- `README.md`: this file

## How to run the .sql file
1. Connect to XEPDB1 as the `lecturer` user in SQL Developer.
2. Open the .sql file and run `SET SERVEROUTPUT ON SIZE UNLIMITED`.
3. Run each block with "Run Script" (F5), one at a time, in task order.
4. Clear the Dbms Output panel between blocks.
5. B1, B2 and F1 end with ROLLBACK, so the data stays unchanged.
6. E1: change `v_report` and re-run for each of the four cases.

## Task notes
**A1:** My query returned 28 students. It returned FULL_NAME, GRADED_COURSES, AVG_SCORES, HIGHEST_SCORES and AVG_RANK.

**A2:** SELECT INTO retrieves information for one course at a time. The loop runs one SELECT INTO per course (15 separate statements). Each
   one is a context switch between the PL/SQL engine and the SQL engine, and each is parsed/executed on its own.
  * A single cursor over one joined, grouped query
   (courses LEFT JOIN enrollments GROUP BY course) fetches all 15 rows in one statement. A cursor FOR loop (or BULK COLLECT ... LIMIT) would do the
   same work with one query execution.
**B1:**The UPDATE statement executed successfully and updated exactly 8 enrollments belonging to Mathematics department courses to status Completed. SQL%FOUND evaluated to TRUE and SQL%ROWCOUNT returned 8. The block concluded with ROLLBACK, printing "8 enrollment(s) marked as Completed" followed by "Changes rolled back".
**/B2:** It returned "No enrollment found for student 1050 in course 999".
**C1:** Explicit cursor listed 12 students from the 2024-09-01 cohort and calculated an average GPA of 3.71.
**C2:** Tracked top 5 earners using %ISOPEN and %ROWCOUNT attributes.

**D1:** Parameterized cursor generated rosters and averages for courses 101, 103, and 110.
**D2:**  Departmental loop calculated average salaries and listed staff earning above average.
**E1:** SYS_REFCURSOR dynamically processed 'HONOURS', 'PROBATION', 'NEW_INTAKE', and 'BOGUS' reports.
**F1:**  Curved course 101 scores below 80 using FOR UPDATE and WHERE CURRENT OF, then rolled back.
**G1:** omputer Science performance report used dual cursors and two passes across G1a and G1b to classify courses and flag 26 total below-average students.

## Testing and challenges
- **Cursor Lifecycles:** Prevented invalid cursor errors by checking '%ISOPEN' and adding cleanup in exception blocks
- **Null & Zero Safety:** Handled potential division-by-zero exceptions using 'NVL' guards and 'IF v_graded > 0' checks.
- **State Verification:** Confirmed that data-modifying tasks (B1, B2, F1) successfully restored baseline data via 'ROLLBACK'.

