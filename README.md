===
SECTION A
A1.
===
In this task we had to write one plain SQL query that lists every student who has at least one graded enrollment, showing full name, number of graded courses, average score and highest score. Keep only students whose average score is 85 or above, add a column that ranks them by average score using RANK(), and order the result by that rank.
To achieve this we joined the enrollments table and the students table, and we grouped by the student's id and names to avoid ambiguity. We used WHERE SCORE IS NOT NULL so that only graded enrollments are counted, and HAVING AVG(SCORE) >= 85 to keep the qualifying students. The code returned 28 students that met the conditions. Students with the same average share a rank (for example Sara Robinson and Maya Perez are both rank 5 and the next student is rank 7), which is how RANK() works.

===
A2.
===
In this task we had to use a numeric FOR loop over course_id 101 to 115, and SELECT INTO and variables declared with %TYPE, print one line per course showing the course code, credits, number of enrolled students and a fill rate rounded to 1 decimal place. And we had to use a CASE to label each course by fill rate (below 20 is Low Demand, 20 to 50 is Moderate Demand, above 50 is High Demand).
Using the FOR loop we managed to loop over those ids and there was no challenge at all since all the details needed were already discussed in class. The query runs one row at a time because the ids are in sync with the FOR loop counter, therefore as it shifts to the next number the next id is selected until the table is finished. The fill rate is stored in a NUMBER(5,1) variable, which rounds it to 1 decimal place (for example CS101 has 10 students and a fill rate of 28.6%).

SECTION B

===
B1
===
In this task we had to write a block that sets the status of every graded enrollment in the Mathematics department's courses to 'Completed' with a single UPDATE. Immediately after the UPDATE, use SQL%FOUND and SQL%ROWCOUNT to print either 'X enrollment(s) marked as Completed' or 'No enrollments updated'.
To achieve this we used a sub-query to find the Mathematics courses, and the output was 8 enrollments marked as Completed. There was no challenge and we rolled back to keep our table in a good condition.

===
B2
===
For this one we had to declare two variables, v_student_id and v_course_id, and write a DELETE that removes the enrollment matching both. Using SQL%NOTFOUND we had to print 'No enrollment found for student X in course Y' when nothing was deleted, and 'Enrollment removed' otherwise. SQL%ISOPEN always returns FALSE because Oracle manages the entire lifecycle of an implicit cursor automatically within a single atomic operation, so the cursor is already closed when we try to check it.
The first input was student_id 1050 and course_id 999, nothing was deleted, but for the second one, where the course was 105, one enrollment was deleted. We rolled back after the DELETE so the test can be repeated.

SECTION C

===
C1
===
For this task we had to declare an explicit cursor that returns the student_id, full name, email and GPA of every student in the 2024-09-01 cohort, ordered by GPA from highest to lowest. We had to declare one record variable with cursor_name%ROWTYPE. Using OPEN, a basic LOOP with FETCH and EXIT WHEN %NOTFOUND, and CLOSE, we printed a numbered list, then the total number of students and the cohort's average GPA.
The cohort has 12 students. In our output the last student (Quinn Garcia) appears twice and the average shows 3.4, because EXIT WHEN %NOTFOUND is placed after the print line, so the last row is processed again and the counter is one too high. Placing EXIT WHEN %NOTFOUND directly after the FETCH fixes this, and the average then becomes about 3.7.

===
C2
===
For this task we had to use an explicit cursor over EMPLOYEES. Before opening it, we used %ISOPEN to print the cursor state (CLOSED), then after opening it we printed the state again (OPEN). We used %ROWCOUNT to number the employees. The %ROWCOUNT after the loop is 5 and not the number of employees in the table, because for an explicit cursor %ROWCOUNT returns the number of rows fetched so far, and our loop only fetched 5 rows.

SECTION D

===
D1
===
For this task we had to process courses 101, 103 and 110, print a header for each course and list its students with score and grade (graded students first from highest to lowest, ungraded students last), then print the number of students, the number graded and the average of the graded scores.
To achieve this we used an outer cursor FOR loop over the three courses and an inner cursor FOR loop that calls a cursor with a parameter (the course id). The ORDER BY uses a CASE so that NULL scores go to the bottom. Ungraded students are shown as 'Not graded' with grade 'N/A' and are left out of the average. For course 103 there are 10 students, 8 graded, and the average graded score is 86.06. For course 110 there are 2 students (Chloe Lopez and Maya Perez).

===
D2
===
For this task we had to go through every department, print its average salary, and list the employees who earn more than that average and by how much, handle departments with no staff, and print the total number of employees listed.
To achieve this we used an outer cursor FOR loop over the departments and an inner cursor with two parameters (department and minimum salary), where the minimum salary is the department's average. English has no staff so 'No staff in this department' is printed, Mathematics has an average of RWF 82,500 with 3 employees above it, and Psychology has an average of RWF 67,000 with 2 employees above it. The total number of employees listed is 19.

SECTION E

===
E1
===
For this task we had to use one cursor variable (SYS_REFCURSOR) to produce a student report chosen at run time: HONOURS (GPA of 3.7 or more), PROBATION (GPA below 3.0) or NEW_INTAKE (enrolled on or after 2024-09-01).
To achieve this we used IF / ELSIF to open the cursor variable with a different query for each report, and an ELSE that prints 'Unknown report type'. All three queries return the same four columns so that one FETCH and one loop can be used for all of them. The HONOURS report returned 17 students, and to get another report we only change the value of v_report.

SECTION F

===
F1
===
For this task we had to curve the scores of the students in course 101 who have a score below 80 by adding 3 points (maximum 100), recalculate the grade, and update each row using FOR UPDATE and WHERE CURRENT OF.
To achieve this we declared the cursor with FOR UPDATE OF SCORE, GRADE, used LEAST(score + 3, 100) for the new score and a CASE for the new grade, and updated each row with WHERE CURRENT OF. Three enrollments were curved (students 1008, 1040 and 1046) and we rolled back at the end. FOR UPDATE locks the selected rows against conflicting updates by other transactions while this transaction holds the locks. The locks are released by COMMIT or ROLLBACK, or when the session ends and the transaction is terminated.

SECTION G

===
G1
===
For this task we had to combine everything into one performance report for the Computer Science courses, using an explicit outer cursor, a parameterised inner cursor and a CASE.
To achieve this, for each course we looped through its enrollments once to count the students and calculate the minimum, maximum and average score, classified the course as Strong (85 or more), Satisfactory (75 or more) or Needs Attention, and then looped a second time to list the students below the course average (the second pass is needed because the average is only known after all scores are read). At the end we printed a summary: 10 courses were processed, the highest average is CS501 - Machine Learning with 93.75, and 26 students in total were below their course average.