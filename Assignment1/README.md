Name: Merveille Kabisuba Sekya
ID: 27849
README File

 || README File ||

Section A: Filtering, Sorting, and Expressions (15 pts)

A1 (3 pts). List the first name, last name, and email of all students with a GPA of 3.5 or higher, ordered from highest to lowest GPA.

Query: 
SELECT first_name, last_name, email 
FROM students 
WHERE gpa >=3.5 
ORDER BY gpa DESC;

Result:
This query filtered the STUDENTS table for records with a GPA of 3.5 or higher and it sorted them from the highest to the lowest. It returned 5 students: Emma, Alice, Grace, Ivy, and Carol. It started with the highest GPA. 

A2 (3 pts). List all courses in the "Computer Science" department that carry 4 credits, showing course name, course code, and instructor.

Query: 
SELECT course_name, course_code, instructor 
FROM courses 
WHERE department = 'Computer Science' 
  AND credits = 4;

Result: 
The query filters the COURSES table for 4-credit classes in the 'Computer Science' department. It returns 2 qualifying courses (Database Management Systems and Data Structures) along with their course codes and instructors.

A3 (4 pts). Using CASE, produce a report of every student's name and a new column standing that shows 'Honors' for GPA ≥ 3.7, 'Good' for GPA between 3.0 and 3.69, and 'Probation' for anything below 3.0.

Query: 
SELECT first_name, last_name,
CASE 
WHEN gpa >= 3.7 THEN 'Honors'
WHEN gpa >= 3.0 THEN 'Good'
ELSE 'Probation'
END AS standing
FROM students;

Result: 
10 rows were returned. This query looked at all each student’s gpa and placed them into an academic bracket. Plus, it returned each student’s first name and last name and placed it next to their status, and it labeled them as honors, good, or probation based on the performance of each student. 

A4 (5 pts). List all students whose email domain is email.com and who enrolled on or after 1-JAN-2024, showing name and enrollment date, sorted by enrollment date. (Use enrollment_date from STUDENTS, not ENROLLMENTS.)

Query: 
SELECT first_name, last_name, enrollment_date
FROM students
WHERE email LIKE '%@email.com'
AND enrollment_date >= DATE '2024-01-01'
ORDER BY enrollment_date ASC;

Result: 
For Task A4, a query was executed to identify students with an email.com address who enrolled after January 1, 2024. Five records were found: Henry Moore, David Green, and Carol White (registered on January 15, 2024), along with Ivy Taylor and Emma Davis (registered on September 1, 2024), confirming the successful functioning of the email domain filtering and enrollment date sorting.


Section B: Aggregation and Grouping (20 pts)

B1 (4 pts). For each department, show the department name and the average salary of its employees, rounded to 2 decimal places. Order by average salary descending.

Query: 
SELECT department, ROUND(AVG(salary), 2) AS avg_salary
FROM employees 
GROUP BY department
ORDER BY avg_salary DESC;

Result: 
The query was successfully executed, and it returned 3 departments. Computer science had the highest average salary, then business then engineering. 


B2 (4 pts). Show each course's course name and how many students are enrolled in it (count of rows in ENROLLMENTS per course_id), including courses with zero enrollments. Order by enrollment count descending.

Query: 
SELECT c.course_name, COUNT(e.enrollment_id) AS enrollment_count
FROM courses c
LEFT JOIN enrollments e ON c.course_id = e.course_id
GROUP BY c.course_id, c.course_name
ORDER BY enrollment_count DESC;
Result: 
This query was executed and it returned 15 courses in total. Using the LEFT JOIN, the query ensured that the courses without registration properly give a count of 0, etc…

B3 (4 pts). Using HAVING, list only the courses that have more than 5 enrollments.

Query: 
SELECT c.course_name, COUNT(e.enrollment_id) AS enrollment_count
FROM courses c
LEFT JOIN enrollments e ON c.course_id = e.course_id
GROUP BY c.course_id, c.course_name
HAVING COUNT(e.enrollment_id) > 5
ORDER BY enrollment_count DESC;

Result:
Only 1 row was returned. The HAVING clause filtered the counts correctly, and it displayed only “Introduction to Programming” which has 6 enrollments. 

B4 (4 pts). For each student, show their full name and their average score across all their enrollments, but only include students who have at least one enrollment with a non-NULL score. Round the average to 1 decimal place.

Query: 
SELECT s.first_name || ' ' || s.last_name AS full_name, 
ROUND(AVG(e.score), 1) AS avg_score
FROM students s
JOIN enrollments e ON s.student_id = e.student_id
WHERE e.score IS NOT NULL
GROUP BY s.student_id, s.first_name, s.last_name;


Result:
The query executed successfully and it returned 7 students. Joining students with enrollments and filtering with WHERE e.score IS NOT NULL  isolated correctly the valid scores, and ROUND(AVG(e.score), 1) calculated the accurate averages rounded to 1 decimal place.

B5 (4 pts). Find the highest, lowest, and average GPA across all students in a single query, each in its own labeled column.

Query: 
SELECT MAX(gpa) AS highest_gpa, 
MIN(gpa) AS lowest_gpa, 
ROUND(AVG(gpa), 2) AS average_gpa
FROM students;

Result:
The query was executed and it returned 1 row containing the summary statistics from all the students. The aggregate functions such as MAX, etc… Calculated the highest GPA (3.9), lowest GPA (2.8), and overall average GPA (3.39) precisely. 

Section C: Joins (25 pts)

C1 (5 pts). List each enrollment as: student full name, course name, and grade. For all enrollments, using an inner join across the three relevant tables.

Query: 
SELECT s.first_name || ' ' || s.last_name AS student_name, c.course_name, e.grade
FROM enrollments e
JOIN students s ON e.student_id = s.student_id
JOIN courses c ON e.course_id = c.course_id;

Result: 
This query returned 11 rows, and correctly classified each student's full name to their enrolled course and corresponding grade.

C2 (5 pts). List every course together with the department's budget for the department that offers it (match on courses.department to departments.department_name). Include courses even if no matching department budget is found.


Query: 
SELECT  c.course_name, c.department, d.budget
FROM courses c
LEFT JOIN departments d ON c.department = d.department_name;

Result: 
The query was executed successfully and it used LEFT JOIN successfully. 

C3 (5 pts). Using a self-join on EMPLOYEES, list every employee's name next to their manager's name. For employees with no manager, show 'No Manager' instead of NULL.

Query: 
SELECT  e.first_name || ' ' || e.last_name AS employee_name,
NVL2(m.first_name, m.first_name || ' ' || m.last_name, 'No Manager') AS manager_name
FROM employees e
LEFT JOIN employees m ON e.manager_id = m.employee_id;
Result: 
This query used  a LEFT JOIN on m.employee_id = e.manager_id along with NVL2(m.first_name, m.first_name || ' ' || m.last_name, 'No Manager') to preserve all employee records and to display No Manager whenever a manager ID is absent.

C4 (5 pts). List all students who have no enrollments at all (use a JOIN and filter for the missing side; do not use a subquery here).

Query:
SELECT  s.first_name, s.last_name
FROM students s
LEFT JOIN enrollments e ON s.student_id = e.student_id
WHERE e.enrollment_id IS NULL;

Result:
The query used a LEFT JOIN in order to combine the STUDENTS and ENROLLMENTS tables, keeping every student in the list.

C5 (5pts). List every department along with the name of its manager (join DEPARTMENTS.manager_id to EMPLOYEES.employee_id), and the number of employees in that department (from EMPLOYEES.department matching by name). One row per department. 

Query: 
SELECT  d.department_name, m.first_name || ' ' || m.last_name AS manager_name,
COUNT(e.employee_id) AS total_employees
FROM departments d
LEFT JOIN employees m ON d.manager_id = m.employee_id
LEFT JOIN employees e ON d.department_name = e.department
GROUP BY d.department_name, m.first_name, m.last_name;

Result:
This query used two LEFT JOIN clauses in order to connect departments with their managers and staff. They were also grouped by department. 

Section D: Subqueries (20 pts) 

D1 (5 pts). Using a subquery (not a join), list the names of students who are enrolled in "PL/SQL Programming" (course code CS202). 

Query: 
SELECT first_name, last_name
FROM students
WHERE student_id IN (
    SELECT student_id 
    FROM enrollments 
    WHERE course_id = (SELECT course_id FROM courses WHERE course_code = 'CS202')
);
Result: 
A nested query was used (WHERE IN)  to find course_id for 'CS202' in COURSES, it filtered corresponding student_ids in ENROLLMENTS, and retrieveed student names from STUDENTS without using a JOIN

D2 (5 pts). Using a correlated subquery, list every course whose average enrollment score is above the overall average score across all enrollments. 

Query: 
SELECT c.course_name
FROM courses c
WHERE (
    SELECT AVG(e.score) 
    FROM enrollments e 
    WHERE e.course_id = c.course_id
) > ( SELECT AVG(score) 
FROM enrollments
);

Result: 
Using a WHERE query, it evaluated each row, which compared each course’s average score from the enrollments table and more.

D3 (5 pts). Find the employee(s) with the highest salary in their own department, using a correlated subquery (i.e., the employee's salary equals the max salary among employees in the same department). 

Query: 
SELECT e.first_name, e.last_name, e.department, e.salary
FROM employees e
WHERE e.salary = (
    SELECT MAX(emp.salary)
    FROM employees emp
    WHERE emp.department = e.department
);

Result: 
This query linked emp.department = e.department to find and compute MAX(salary) per group, etc…
 
D4 (5 pts). Using IN with a subquery, list the names of courses that have never had a single
enrollment.

Query: 
SELECT course_name
FROM courses
WHERE course_id NOT IN (
    SELECT DISTINCT course_id 
    FROM enrollments 
    WHERE course_id IS NOT NULL
);

Result: 
This query used a NOT IN subquery in order to select DISTINCT course_id values from ENROLLMENTS to find courses absent from enrollment records and list those with zero student registrations. 

Section E: Data Definition & Manipulation (15 pts)

E1 (4 pts). Add a new column advisor_id NUMBER to the STUDENTS table, referencing
employees(employee_id). Write the ALTER TABLE statement (do not just describe it).


Query: 
ALTER TABLE students 
ADD advisor_id NUMBER REFERENCES employees(employee_id);

Result: 
Table STUDENTS  altered.

E2 (4 pts). Write an UPDATE statement that raises the salary of every employee in the
"Engineering" department by 5%. 


Query: 
UPDATE employees
SET salary = salary * 1.05
WHERE department = 'Engineering';

Result: 
1 row updated.

E3 (3 pts). Write a DELETE statement that removes all enrollments with status = 'Active' and a grade of 'C' and a score below 73. Before writing the DELETE, write the equivalent SELECT you used to confirm which rows would be affected (include both in your submission).

Query: 
Step 1: Check affected rows first
SELECT * 
FROM enrollments 
WHERE status = 'Active' 
 AND grade = 'C' 
 AND score < 73;

 Step 2: Delete those rows
DELETE FROM enrollments
WHERE status = 'Active' 
  AND grade = 'C' 
  AND score < 73;

Result: 
For Task E3, a pre-check SELECT query identified Enrollment ID 5 as the single record matching the criteria (Active, grade 'C', score < 73). The DELETE statement removed this row, and running COMMIT which permanently saved the change, causing subsequent delete attempts and queries to return 0 rows.


E4 (4 pts). Create a view called honor_roll that shows the full name, GPA, and enrollment date of every student with a GPA of 3.7 or above, ordered by GPA descending. Then write the single SELECT * FROM honor_roll query that would be used to check it.

Query: 
 Create View
CREATE VIEW honor_roll AS
SELECT 
    first_name || ' ' || last_name AS full_name,
    gpa,
    enrollment_date
FROM students
WHERE gpa >= 3.7
ORDER BY gpa DESC;
Verification Query
SELECT * FROM honor_roll;

Result: 
This query filtered correctly for students with a GPA of 3.7 or higher, and The view honor_roll was created and verified successfully.

Section F: Bonus (up to 5 pts extra credit)

F1 (bonus pts). Using a window function (RANK() or DENSE_RANK()), rank students by GPA within their own enrollment cohort (group by enrollment_date, treating each distinct date as a cohort). Show student name, enrollment date, GPA, and rank.

Query: 
SELECT 
first_name || ' ' || last_name AS student_name, enrollment_date, gpa,
DENSE_RANK() OVER (PARTITION BY enrollment_date ORDER BY gpa DESC) AS cohort_rank
FROM students;

Result: 
The DENSE_RANK() window function partitioned by enrollment_date successfully ranked students by highest GPA.
