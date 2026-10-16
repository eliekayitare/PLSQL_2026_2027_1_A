# Assignment 3:

Semigabo Irakoze Klevis IDs: 27974 and Ishimwe Divin 29524

## Section A:

### A1 
We joined STUDENTS to ENROLLMENTS, keeping only where SCORE is not null  in WHERE, then GROUP BY student. We used  85 filter with HAVING because it depends on an aggregate. RANK() OVER (ORDER BY AVG(score) DESC) is evaluated after grouping, so it can rank the grouped rows directly. Students with the same receive the same rank because we used RANK
Number of students returned: N=28 

### A2 
The code uses a FOR loop where it reads details for courses with course_id from 101 to 105. It reads the course ID, credits, and maximum number of students per course for each course and then for each course, we used CASE WHEN to label each course by how many students are enrolled in the course (FROM the enrollments table) compared to the maximum students a course can have. We also added an IF to always add courses according to their label so that the program counts courses in each label category.
Why it runs one query per course: the loop repeats the same SELECT statements for every course ID.  A cursor would read all courses in a single pass and be more efficient for many items. 

## Section B: 

### B1 
As the assignment says, we update the enrollments table and change the status for enrollments for graded enrollments(these are enrollments that have grades that are not null) and the department is Mathematics. So we also used the subquery instead of doing any join or setting the course id numbers. Here we had to use implicit cursors like SQL%FOUND that returns TRUE when the SQL statement has run and SQL%ROWCOUNT returns a number of rows that have been affected by the sql statement. We used a ROLLBACK that reverses what we had done before. The update statement is reversed and it returns the original state of the enrollments.

### B2 
We declare the two variables for each run but with the first the student_id is 1050 and course_id is 999 then the second 
we change the course_id to 105. Using implicit cursors, the first run didn’t find the student with those values so it 
displayed the message as seen in the output but luckily the second run found some values and it made then run and displayed 
as seen in the output. Why SQL%ISOPEN is always FALSE: an implicit cursor is opened, executed and closed automatically so
it will always be false.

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
