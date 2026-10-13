
## Section A:Recap of Previous Chapters
# Task A1

`28 rows returned`

# Task A2

This `approach` runs a query per course to check if the `course_id` on current `ROW` equals to current one from the `LOOP`.
And the `EXPLICIT CURSOR` would do the work more efficiently .

## Section B:Implicit Cursors
# Task B1

in this task I used an `UPDATE` statement with a subquery to change the status of enrollments for Mathematics courses to `Completed`. I used `SQL%FOUND` to check if any rows were affected, `SQL%ROWCOUNT` to display the number of affected rows, and `ROLLBACK` to undo the changes.

# Task B2
here in this task I declared `v_student_id` and `v_course_id` variables and used a DELETE statement to remove an enrollment matching both IDs. I used `SQL%NOTFOUND` to check whether any enrollment was deleted and display the appropriate message. I ran the block with course IDs 999 and 105, then used `ROLLBACK` to undo the changes. `SQL%ISOPEN` always returns FALSE for an implicit cursor because Oracle automatically closes it after the SQL statement finishes.

## Section C: Explicit Cursors and Cursor Attributes

### Task C1

In this task, I declared an explicit cursor to retrieve students enrolled on September 1, 2024, ordered by GPA from highest to lowest. I used `%ROWTYPE` to store each student's information and `OPEN`, `FETCH`, and `CLOSE` to process the records, while calculating the total number of students and their average GPA.

### Task C2

In this task, I declared an explicit cursor to retrieve employees ordered by salary from highest to lowest. I used `%ISOPEN` to check the cursor state and `%ROWCOUNT` to number the employees and stop after displaying the top five earners. I also learned that `%ROWCOUNT` shows the number of rows fetched, not the total number of employees in the table.

## Section D: Cursor FOR Loops and Cursors with Parameters

### Task D1

In this task, I declared a parameterized cursor that retrieves students enrolled in a specific course, including their full names, scores, and grades. I used a cursor FOR loop to display the roster for courses 101, 103, and 110, calculate the number of students and graded students, and find the average score of graded students. I also handled students with NULL scores and courses without enrolled students.

### Task D2

In this task, I used an outer cursor FOR loop to process each department and calculate its average salary. I then used a second parameterized cursor to retrieve employees earning more than their department's average salary and display how much their salaries exceeded the average. I also handled departments without staff and calculated the total number of employees listed across all departments.
