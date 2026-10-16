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

## Section C: 

### C1 
We used the explicit cursor on this question. The cursor followed the DECLARE,OPEN,FETCH,CLOSE inside the LOOP. 

### C2 - 
We declared the cursor but before opening the cursor we used an implicit cursor to check if it is open. We used %ROWCOUNT to list the top 5 earners and to exit the loop

## Section D: 

### D1 
We used parameterised cursor that accepts a course ID and returns the full name, score and grade of each enrolled student and also ORDER BY DESC NULLS LAST sorts scores from highest to lowest, placing ungraded students last.The average is calculated using graded scores only, and division by zero is avoided by checking whether any students have been graded.


### D2
We use an outer cursor FOR loop to process every department. A parameterized cursor accepts the department name and
minimum salary, returning employees earning more than their department's average salary. We calculate the average salary
for each department and pass it to the parameterized cursor. The cursor FOR loop automatically opens, fetches and closes
the cursor. Departments without staff display the required message. Finally, we print the total number of employees listed.

## Section E: Cursor Variables

### E1 
We use SYS_REFCURSOR because one cursor variable can be opened for different queries depending on the value of v_report. IF/ELSIF selects the correct query, and all queries return the same four columns so they can be fetched using one common loop. We use FETCH to retrieve each row into variables and EXIT WHEN v_cursor%NOTFOUND to stop when there are no more rows. The %ROWCOUNT attribute gives the number of rows fetched. The cursor is closed after printing the results. If the report type is invalid, the program prints 'Unknown report type' without opening or fetching from the cursor.

## Section F: 

### F1
We declare a cursor for graded enrollments in course 101 with scores below 80 and use FOR UPDATE OF score, grade to lock 
the selected rows so other transactions cannot modify them while we apply the curve. In the cursor FOR loop, we add 3 
points without allowing the score to exceed 100, recalculate the letter grade using the given scale, and use WHERE 
CURRENT OF to update the exact row currently  fetched by the cursor. SQL%ROWCOUNT counts the enrollments updated. 
ROLLBACK undoes the changes and releases the row locks; otherwise, the locks remain until the transaction is committed 
or rolled back.

## Section G: 

### G1 
We used an explicit outer cursor with OPEN, FETCH and CLOSE to process Computer Science courses in course_code order, 
and a  parameterized inner cursor FOR loop to retrieve each course's enrollments. Inside the loops, we count enrolled and 
graded students, calculate the minimum, maximum and average of graded scores, and identify students scoring below the course
average. CASE assigns a performance label based on the average, or 'No results yet' if no scores are graded. We also track 
the number of courses processed, the course with the highest average, and the total number of below-average students for the 
final summary. All statistics are calculated inside the loops without a separate aggregate query
