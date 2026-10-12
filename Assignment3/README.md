# INSY 8311 - Assignment 3: Cursors and Advanced Data Processing

Group: Klevis and [Partner Name] | IDs: 27974 and 29524
Branch: `27974_29524_assignment3` | Folder: `Assignment3/`
Files: `27974_29524_assignment.sql` (all code), `27974_29524_assignment.docx` / PDF report (code, outputs, approach), `README.md`

Run the .sql file in SQL Developer (F5) or SQL*Plus as `lecturer` on `XEPDB1`. It already runs `SET SERVEROUTPUT ON`. B1, B2 and F1 end with `ROLLBACK`, so the data stays as in the lab setup.

## Steps used to write the .sql file

1. Check the table columns with `DESCRIBE` and look at a few rows.
2. Write each cursor's SELECT on its own and test it.
3. Wrap it in a block using the technique the task asks for (explicit cursor, cursor FOR loop, parameters, SYS_REFCURSOR, implicit cursor attributes, FOR UPDATE).
4. Close every explicit cursor (also in the EXCEPTION section), add `EXIT WHEN %NOTFOUND` to fetch loops and end data-changing tasks with `ROLLBACK`.
5. Add the comment header and comments, run the whole file and capture the outputs.

## Section A: Recap of Previous Chapters

### A1 - Students with an average of 85 or above
A plain SQL query joins students to their enrollments and keeps only graded rows. It groups by student to get the number of graded courses, the average (rounded to 1 decimal) and the highest score. `HAVING` keeps averages of 85 or more, and `RANK()` ranks the students by average. The result is ordered by that rank.
Number of students returned: `N = ____` (fill in after running).

### A2 - Course fill rate with SELECT INTO
A numeric FOR loop goes through course IDs 101 to 115. For each course one `SELECT INTO` reads the code, credits and capacity, and another counts the enrollments. The fill rate is enrolled divided by max students times 100. A `CASE` gives the label (Low, Moderate or High Demand) and `IF` statements add to a counter for each label, which are printed after the loop.
Why it runs one query per course: the loop repeats the same SELECT statements for every course ID, so 15 courses need about 30 separate queries. A cursor (an explicit cursor or a cursor FOR loop over one joined, grouped query) would read all courses in a single pass and be more efficient.

## Section B: Implicit Cursors

### B1 - SQL%FOUND and SQL%ROWCOUNT
One `UPDATE` sets the status to 'Completed' for graded enrollments in Mathematics courses, found with a subquery on `courses.department`. Right after it, `SQL%FOUND` and `SQL%ROWCOUNT` decide which message prints and how many rows were updated. The block ends with `ROLLBACK`.

### B2 - SQL%NOTFOUND
Two variables hold the student ID and course ID, and a `DELETE` removes the matching enrollment. `SQL%NOTFOUND` chooses between 'No enrollment found...' and 'Enrollment removed'. It is run twice (student 1050 with course 999, then student 1050 with course 105) and each run ends with `ROLLBACK`. `SQL%ISOPEN` is always FALSE because Oracle closes the implicit cursor as soon as the statement finishes.

## Section C: Explicit Cursors and Cursor Attributes

### C1 - OPEN, FETCH, CLOSE with %ROWTYPE
An explicit cursor returns the students of the 2024-09-01 cohort ordered by GPA from highest to lowest. A `%ROWTYPE` record receives each row. A basic loop with `FETCH` and `EXIT WHEN %NOTFOUND` prints the numbered list, and the student count and GPA total are accumulated in the loop so the average is calculated without `AVG`. The cursor is closed after the loop and in the exception handler.

### C2 - Cursor attributes
A cursor lists employees by salary, highest first. `%ISOPEN` is printed before OPEN, after OPEN and after CLOSE. The loop uses `%ROWCOUNT` to number each line and to stop after 5 rows. After the loop `%ROWCOUNT` is 5 because it counts the rows fetched so far, not the rows in the table.

## Section D: Cursor FOR Loops and Cursors with Parameters

### D1 - Course roster
One cursor with the parameter `p_course_id` returns name, score and grade for a course, with ungraded students last. For courses 101, 103 and 110 the block prints a heading, then a cursor FOR loop prints one line per student ('Not graded' for a NULL score). It then prints the number of students, the number graded and the average of graded scores, or 'No students enrolled' for an empty course.

### D2 - Staff above their department average
An outer cursor FOR loop goes through the departments. For each one the block calculates the number of staff and the average salary. A second cursor with parameters `p_department` and `p_min_salary` returns the employees earning more than the average, which are printed with how far above the average they are. Departments without staff print 'No staff in this department', and a final line shows the total of employees listed.

## Section E: Cursor Variables

### E1 - One cursor, three reports
A `SYS_REFCURSOR` variable is opened for a different query depending on `v_report`: HONOURS (GPA 3.7 or more), PROBATION (GPA below 3.0) or NEW_INTAKE (enrolled on or after 1 September 2024). Any other value prints 'Unknown report type' and the cursor is not opened. All queries return the same columns, so one loop fetches and prints the rows. The row count comes from the cursor variable's `%ROWCOUNT` before it is closed. The block is run once for each of the four cases.

## Section F: FOR UPDATE and WHERE CURRENT OF

### F1 - Score curve for course 101
A cursor selects the graded enrollments of course 101 with a score below 80 and locks them with `FOR UPDATE OF score, grade`. In a cursor FOR loop each score gets 3 extra points (never above 100), the letter grade is recalculated with a `CASE`, and `UPDATE ... WHERE CURRENT OF` changes the current row. Each change is printed, then the number of curved enrollments, and the block ends with `ROLLBACK`. The locks protect the rows from other sessions and are released at COMMIT or ROLLBACK.

## Section G: Combined Challenge

### G1 - Computer Science course performance report
An explicit outer cursor (OPEN, FETCH, CLOSE) goes through the Computer Science courses in course_code order. For each course an inner cursor with the parameter `p_course_id` is read with a cursor FOR loop to count enrolled and graded students and to find the minimum, maximum and average score. A `CASE` labels the course (Strong, Satisfactory, Needs Attention or No results yet). The inner cursor is read a second time to list the students below the course average. After the last course a summary shows the courses processed, the course with the highest average and the total number of below-average students.
