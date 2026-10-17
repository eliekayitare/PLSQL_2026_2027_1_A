===
SECTION A
A1.
===
In this task we had to Write one plain SQL query that lists every student who has at least one graded enrollment, showing full name, number of graded courses, average score and highest score. Keep only students whose average score is 85 or above, add a column that ranks them by average score using RANK(), and order the result by that rank.
To achieve this we joinned the enrollment table and the students table and we grouped by the students names and id to avoid ambiguity, the code returned 28 studentsthat met the conditions

===
A2.
===
In this task we had to use a numeric FOR loop over course_id 101 to 115, and SELECT INTO and variables declared with %TYPE, print one line per course showing the course code, credits, number of enrolled students and a fill rate, rounded to 1 decimal place. And we had to use a CASE to label each course by fill rate
Using the for loop we managed to loop over those ids and there was no challeng at all since all deails needed were already discursed in class. this query runs one row at atime because the ids are in sync with the for loop counter,  therefor as it shifts to the next number the next id is selected untile the table is finished.

SECTION B

===
B1
===
In this task we had to write a block that sets the status of every graded enrollment in the Mathematics department's courses to 'Completed' with a single UPDATE. Immediately after the UPDATE, use SQL%FOUND and SQL%ROWCOUNT to print either 'X' enrollment(s) marked as Completed' or 'No enrollments updated'.
There was no challenge and we rolled back keep our table in agood condition.

===
B2
===
For this one we had to declare two variables, v_student_id and v_course_id, and write 
a DELETE that removes the enrollment matching both. Using SQL%NOTFOUND we had to print 'No 
enrollment found for student X in course Y' when nothing was deleted, and 'Enrollment removed' 
otherwise. SQL%ISOPEN always returns FALSE because Oracle manages the entire lifecycle of an implicit cursor automatically within a single atomic operation.

The first input with student_id 1050 and course id 999 nothing was deleted but for the second were the course was 105 one enrollment was deleted.

SECTION C

===
C1
===
For this task we had to Declare an explicit cursor that returns the student_id, full name, email and GPA of every student in the 2024-09-01 cohort, ordered by GPA from highest to lowest. we had to declare one record variable with cursor_name%ROWTYPE. Using OPEN, a basic LOOP with 
FETCH and EXIT WHEN %NOTFOUND, and CLOSE, we printed a numbered list, then the total number of students and the cohort's average GPA.
There was no challenge and the code is runnig fine.

===
C2
===
For this task we had to use an explicit cursor over EMPLOYEES. Before opening it, we used %ISOPEN to print the cursor state, then after opening it we printed the state again. we used %ROWCOUNT to number the employees. The %rowcount after the loop is not the number of employees in the table because the %rowcount returns the number of affected rows only.

===
D1
===
