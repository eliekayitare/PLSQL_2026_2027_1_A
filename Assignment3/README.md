
## Course Code and Name: INSY 8311 – Database Development with PL/SQL 
## Assignment 3 Report: Cursors and Advanced Data Processing 
## Student-1: IRAKOZE Nicole Promesse | ID: 29185
## Student-2: MUTANGANA Joseph | ID: 29061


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


## Section E:  Cursor Variables

### Task E

In this task we used the variables as specfied, such as variable of sys_ref_cursor to create the reference cursor
, and v_report to holr what kind of report cursor will hold. 
then we used if/else condion to check for valid report and open cursor to hold the query that performs the logic 
to display the report.

We used the %rowcount to show the total number of rows fetched.

And we used the loop to iterate through the cursor so that it displays the result based on report selected
We also used the dbms_output.put_line() function to display the outout to the screen.

and finaly we closed the cursor.

## Challenges we faced 

At first we were not understanding that the v_report will be the variable to hold the report type like
HONOURS, then later in condition we check using the v_report.

## Section F: FOR UPDATE and WHERE CURRENT OF

### Task F

In this task, based what we were asked, we created `cursor` to get student ID , score and grade 
from enrollments table where those rows matches the given course id of 101.

We declare cursod for upodate score, grade, so that we get notified when somene else is updating same rows as our cursor.

To be able to keep track of orginal values before update,we used different variables to old old values, and other variables
to hold new values.

FOR `UPDATE` locks the selected rows to prevent others from changing them
while we work on them. Locks are released after COMMIT or `ROLLBACK`.


## Section G: Combined Challenge

### Task G

We used the two `cursors` in this task, one to get thedepartment name and other with parameter
to help us make reposrt of each course under the department name
We also used loops to help us calculate the statistics without using 
aggreagte functions, such as `avg()`, `count()`,... to update number of enrolled students, 
Totalscore score or total below.
We rested the values at the top of each course before it is processed, so the statisctic remain 
consistency on each course.


### Steps You can use to run 

1. Open Oracle SQL Developer.
2. make sure you have  same schema you already set up in your XEPDB1 database as the lecturer user: STUDENTS, COURSES, ENROLLMENTS, EMPLOYEES, and DEPARTMENTS. 
3. open this sql file `29185_29061_IrakozeNicole_MutanganaJoseph.sql` 
4. Check that the connection at the top right of the worksheet is `lecturer`.
5. Select one block at a time, from its `-- TASK` header down to the closing `/`.
6. in oracle sql Developer make sure u `SET SERVEROUTPUT ON`
7. then after paste the code there click run and get the output .