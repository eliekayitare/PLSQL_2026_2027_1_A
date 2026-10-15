# Assignment 3: Cursors and Advanced Data Processing

Branch / file naming: `29059_20251SEN002_assignment3`

## Group members

- Shema Remy, ID: 29059
- Mugisha Freddy, ID: 20251SEN002

## Files

| File                                | Description                                                                                           |
| ----------------------------------- | ----------------------------------------------------------------------------------------------------- |
| `README.md`                         | Assignment overview, testing notes, and instructions for running the SQL file                         |
| `29059_20251SEN002_assignment3.sql` | SQL and PL/SQL code for tasks A1–G1                                                                   |
| `29059_20251SEN002_assignment3.pdf` | Assignment report with code, output screenshots, testing notes, lessons learned, and challenges faced |

## How to run the .sql file

1. Enable output so that `DBMS_OUTPUT.PUT_LINE` messages are displayed: SET SERVEROUTPUT ON
2. The file contains the tasks in sequence, from A1 through G1. Run the complete file to execute each task in order. A1 is a standalone SQL query; the other tasks are PL/SQL blocks or cursor-based reports.

3. For E1, change the value assigned to `v_report` and run the E1 block four times:
   - `'HONOURS'`
   - `'PROBATION'`
   - `'NEW_INTAKE'`
   - An invalid value such as `'TEST'`

4. B2 contains two separate blocks. Run both blocks separately to test student 1050 with course 999 and then course 105.

5. B1, both B2 blocks, and F1 end with `ROLLBACK`, so their test changes are undone rather than permanently saved.

## How I tested each task

- A1: I ran the query on its own. It returned 28 students, starting with Opal Turner (95) and ending with Leo Jackson (85), tied with Amy King at rank 27. Sara Robinson and Maya Perez both have an average of 93, so they share rank 5 and the next rank is 7.

- A2: The block prints 15 lines (CS101 to ENG101) and then the counts: 11 Low Demand, 4 Moderate Demand, 0 High Demand. I checked CS301 by hand because its fill rate is exactly 20.0%, which is not below 20, so it counts as Moderate.

  The FOR loop processes course IDs 101 to 115 and runs two queries per course: one SELECT INTO for course details and another COUNT(\*) query for enrollments, making approximately 30 queries in total. A single cursor FOR loop using a LEFT JOIN between COURSES and ENROLLMENTS, together with GROUP BY and COUNT, could calculate the same results more efficiently while retaining courses with no enrollments. The loop could then calculate each fill rate, demand label, and summary count from the returned rows.

- B1: The output is `8 enrollment(s) marked as Completed` followed by `Changes rolled back`. The 8 matches the Mathematics courses (111 and 112), which have 4 graded enrollments each.

- B2: Run 1 (student 1050, course 999) prints `No enrollment found for student 1050 in course 999`. Run 2 (student 1050, course 105) prints `Enrollment removed`, because student 1050 really is enrolled in 105 (score 90.5). Both runs end with `ROLLBACK`, so the row is back afterwards. The explanation of why `SQL%ISOPEN` is always FALSE is in the comment inside the block.

- C1: It lists 12 students from the 2024-09-01 cohort, from GPA 3.9 down to 3.5, then `Total students: 12` and `Average GPA: 3.71`. Students with the same GPA can come in a different order, because the `ORDER BY` only uses GPA.

- C2: The cursor state prints CLOSED, then OPEN, then the top 5 earners from Amy Professor (RWF 102,000) down to Kyle Researcher (RWF 89,250), then `Rows fetched: 5`, and CLOSED at the end. The 5 is only the number of rows fetched before the loop stopped, not the number of employees in the table.

- D1: I checked the three rosters one by one:
  - Introduction to Programming: 10 students, 10 graded, average 82.5
  - PL/SQL Programming: 10 students, 8 graded, average 86.1, and the two ungraded students (Alice Johnson and Carol White) show `Not graded` at the bottom
  - Machine Learning: 2 students, 2 graded, average 93.8

- D2: It prints one section for each of the 6 departments with the average salary and the people above it. English has no employees, so it prints `No staff in this department`. The final line is `Total employees listed: 22`.

- E1: I ran the block four times:
  - `HONOURS`: 17 rows (GPA 3.7 and above)
  - `PROBATION`: 8 rows (GPA below 3.0)
  - `NEW_INTAKE`: 12 rows (the same students as in C1)
  - Any other value: only `Unknown report type`, with no rows and no error

- F1: Three enrollments in course 101 are curved (students 1008, 1040 and 1046), each by 3 points, and the block prints `Enrollments curved: 3`. No letter grade changes (for example 78.5 (B) becomes 81.5 (B)). The block then rolls back, so the scores are back to the original values. The order of the lines can differ because the cursor has no `ORDER BY`.

- G1: The report covers all 10 Computer Science courses (CS101 to CS501) in course-code order. The summary at the end says 10 courses processed, highest average CS501 - Machine Learning (93.75), and 26 below-average students. CS202 (10 enrolled, 8 graded), CS402, and CS404 have fewer graded students than enrolled students because some scores are empty.

## Notes

- Every explicit cursor that is opened (C1, C2, E1, G1) is closed in the normal flow and also in the `EXCEPTION` section if it is still open.
- Every `FETCH` loop has an `EXIT WHEN ...%NOTFOUND`.
- Nothing is hardcoded that could be calculated, so averages and counts all come from the loops. Only the IDs and names given in the task statement are typed in.
- Submission was done by pushing the branch only. Nothing was pushed to `main`.
