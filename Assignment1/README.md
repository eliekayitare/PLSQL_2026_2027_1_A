HOW I OPERATED ON assignment with sql commant and what results i got


SECTION A-- filtering,sorting,expressions

A1 – Students with GPA 3.5 or Higher

query used
SELECT first_name, last_name, email FROM students WHERE gpa >= 3.5 ORDER BY gpa DESC;

results:
The query returned the students whose GPA was 3.5 or higher, ordered from the highest GPA to the lowest GPAwhich were 25 rows selected.

A2 – Computer Science Courses With 4 Credits

query used
SELECT course_name, course_code, instructor FROM courses WHERE department = 'Computer Science' AND credits = 4;

results:
The query returned the Computer Science courses carrying exactly 4 credits.

A3 – Student Standing Based on GPA

query used
SELECT first_name, last_name, CASE WHEN gpa >= 3.7 THEN 'Honors' WHEN gpa >= 3.0 THEN 'Good' ELSE 'Probation' END AS standing FROM students;

results:
The query classified each student as Honors, Good, or Probation according to GPA.

A4 – Students Using email.com

query used
SELECT first_name, last_name, enrollment_date FROM students WHERE email LIKE '%@email.com' AND enrollment_date >= DATE '2024-01-01' ORDER BY enrollment_date;

results:
The query returned students using the email.com domain who enrolled on or after January 1, 2024.

Section B – Aggregation and Grouping

B1 – Average Salary by Department

query used
SELECT department, ROUND(AVG(salary), 2) AS average_salary FROM employees GROUP BY department ORDER BY average_salary DESC;

results:
The query calculated the average salary for each department and ordered the departments from highest to lowest average salary.

B2 – Number of Students in Each Course

query used
SELECT c.course_name, COUNT(e.enrollment_id) AS enrollment_count FROM courses c LEFT JOIN enrollments e ON c.course_id = e.course_id GROUP BY c.course_name ORDER BY enrollment_count DESC;

results:
The query displayed every course and its enrollment count, including courses with zero enrollments.

B3 – Courses With More Than 5 Enrollments

query used
SELECT c.course_name, COUNT(e.enrollment_id) AS enrollment_count FROM courses c JOIN enrollments e ON c.course_id = e.course_id GROUP BY c.course_name HAVING COUNT(e.enrollment_id) > 5 ORDER BY enrollment_count DESC;

results:
The query returned courses having more than 5 enrollments.

B4 – Average Score per Student

query used
SELECT s.first_name || ' ' || s.last_name AS full_name, ROUND(AVG(e.score), 1) AS average_score FROM students s JOIN enrollments e ON s.student_id = e.student_id WHERE e.score IS NOT NULL GROUP BY s.first_name, s.last_name ORDER BY average_score DESC;

results:
The query displayed each student's average enrollment score, excluding students without a non-null score.

B5 – Highest, Lowest, and Average GPA

query used
SELECT MAX(gpa) AS highest_gpa, MIN(gpa) AS lowest_gpa, ROUND(AVG(gpa), 2) AS average_gpa FROM students;

results:
The query returned the highest GPA, lowest GPA, and overall average GPA.

Section C – Joins

C1 – Student, Course, and Grade

query used
SELECT s.first_name || ' ' || s.last_name AS full_name, c.course_name, e.grade FROM students s INNER JOIN enrollments e ON s.student_id = e.student_id INNER JOIN courses c ON e.course_id = c.course_id;

results:
The query displayed each enrolled student's full name, course name, and grade.

C2 – Course and Department Budget

query used
SELECT c.course_name, d.budget FROM courses c LEFT JOIN departments d ON c.department = d.department_name;

results:
The query displayed every course together with its department budget where a matching department was available.

C3 – Employees and Their Managers

query used
SELECT e.first_name || ' ' || e.last_name AS employee_name,
       NVL(m.first_name || ' ' || m.last_name, 'No Manager') AS manager_name
FROM employees e
LEFT JOIN employees m
       ON e.manager_id = m.employee_id;

results:
The query displayed each employee together with their manager. Employees without managers were displayed as No Manager.

C4 – Students With No Enrollments

query used
SELECT s.first_name || ' ' || s.last_name AS full_name FROM students s LEFT JOIN enrollments e ON s.student_id = e.student_id WHERE e.student_id IS NULL;

results:
The query displayed students who had no enrollment records.

C5 – Department Managers and Employee Count

query used
SELECT d.department_name,
       m.first_name || ' ' || m.last_name AS manager_name,
       COUNT(e.employee_id) AS employee_count
FROM departments d
LEFT JOIN employees m
       ON d.manager_id = m.employee_id
LEFT JOIN employees e
       ON d.department_name = e.department
GROUP BY d.department_name,
         m.first_name,
         m.last_name
ORDER BY d.department_name;

results:
The query displayed each department, its manager, and the number of employees in the department.

Section D – Subqueries

D1 – Students Enrolled in PL/SQL Programming

query used
SELECT first_name, last_name FROM students WHERE student_id IN ( SELECT student_id FROM enrollments WHERE course_id = ( SELECT course_id FROM courses WHERE course_code = 'CS202' ) );

results:
The query returned the students enrolled in PL/SQL Programming (CS202).

D2 – Courses Above Overall Average Score

query used
SELECT c.course_name
FROM courses c
WHERE (
    SELECT AVG(e1.score)
    FROM enrollments e1
    WHERE e1.course_id = c.course_id
) > (
    SELECT AVG(e2.score)
    FROM enrollments e2
);

results:
The query returned 9 courses whose average enrollment score was above the overall average score.

D3 – Highest Salary in Each Department

query used
SELECT e.first_name, e.last_name, e.department, e.salary FROM employees e WHERE e.salary = ( SELECT MAX(e2.salary) FROM employees e2 WHERE e2.department = e.department );

results:
The query returned 5 employees:

First Name	Last Name	Department	Salary
Chris	Analyst	Business	68000
Amy	Professor	Computer Science	102000
Kyle	Researcher	Engineering	85000
Laura	Professor	Psychology	91000
Tina	Professor	Mathematics	98000

D4 – Courses With No Enrollments

query used
SELECT c.course_name FROM courses c WHERE c.course_id NOT IN ( SELECT e.course_id FROM enrollments e );

results:
no rows selected

Section E – Data Definition and Manipulation

E1 – Add Advisor ID

query used
ALTER TABLE students ADD advisor_id NUMBER; ALTER TABLE students ADD CONSTRAINT fk_students_advisor FOREIGN KEY (advisor_id) REFERENCES employees(employee_id);

results:
Table altered.
Table altered.

The advisor_id column and foreign key were successfully added.

E2 – Increase Engineering Salaries

query used
UPDATE employees SET salary = salary * 1.05 WHERE department = 'Engineering';

results:
7 rows updated.

The salaries of 7 Engineering employees were increased by 5%.

E3 – Delete Specific Enrollments

query used
SELECT * FROM enrollments WHERE status = 'Active' AND grade = 'C' AND score < 73;

results:
The SELECT returned 5 rows with enrollment IDs

DELETE Used
DELETE FROM enrollments
WHERE status = 'Active'
  AND grade = 'C'
  AND score < 73;

results:
5 rows deleted.

E4 – Honor Roll View

query used
CREATE OR REPLACE VIEW honor_roll AS SELECT first_name || ' ' || last_name AS full_name, gpa, enrollment_date FROM students WHERE gpa >= 3.7 ORDER BY gpa DESC;

results:
View created.

query used to check the view
SELECT * FROM honor_roll;

results:
The view returned students with GPA 3.7 or above 13 rows selected.

Section F – Bonus

query used
SELECT first_name || ' ' || last_name AS full_name,
       enrollment_date,
       gpa,
       RANK() OVER (
           PARTITION BY enrollment_date
           ORDER BY gpa DESC
       ) AS gpa_rank
FROM students
ORDER BY enrollment_date, gpa_rank;

results:
40 rows selected.
restarted for each enrollment-date cohort. Students with the same GPA received the same rank

CONCUSION:
I completed and tested the SQL queries using Oracle SQL*Plus. The assignment helped me practice filtering, sorting, CASE expressions, aggregation, grouping, joins, subqueries, table modification, data manipulation, views, and window functions.

