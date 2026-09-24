WHAT I OBSERVED DURING ASSIGNMENT

Section A – Filtering, Sorting, and Expressions

A1- Listed students with a GPA of 3.5 or higher and ordered them by GPA.

QUERY I USED:
SELECT first\_name, last\_name,email FROM students WHERE gpa > 3.5 ORDER BY gpa DESC;

A2- – Listed Computer Science courses carrying 4 credits.

QUERY USED:
SELECT course\_name,course\_code,instructor FROM courses WHERE department = 'Computer Science' AND credits = 4;

A3– Used a CASE expression to classify students as Honors, Good, or Probation.

QUERY USED:
SELECT first\_name, last\_name, CASE
WHEN gpa >= 3.7 THEN 'honors' WHEN gpa >= 3.0 THEN  'good'
ELSE 'probation' END AS standing FROM students;

A4- – Listed students whose email domain is email.com and whose enrollment date
QUERY USED:

select first\_name,last\_name,enrollment\_date from students where email like'%@email.com' and
enrollment\_date >=date '2024-01-01' order by enrollment\_date;



SECTION B:Aggregation and Grouping

B1--Calculating the average salary for each department.

QUERY USED:
Select department,round(avg(salary), 2)as average\_salary from employees
group by department order by average\_salary desc;

B2--Counting enrollments for each course, including courses with zero enrollments.

QUERY USED:
SELECT c.course\_name,
COUNT(e.student\_id) AS enrollment\_count
FROM courses c
LEFT JOIN enrollments e
ON c.course\_id = e.course\_id
GROUP BY c.course\_id, c.course\_name
ORDER BY enrollment\_count DESC;

B3-- Using HAVING to find courses with more than 5 enrollments.
QUERY USED:
SELECT c.course\_name,
COUNT(e.student\_id) AS enrollment\_count
FROM courses c
JOIN enrollments e
ON c.course\_id = e.course\_id
GROUP BY c.course\_id, c.course\_name
HAVING COUNT(e.student\_id) > 5;

B4--Calculating the average score for students with non-NULL scores.

QUERY USED:
SELECT s.first\_name || ' ' || s.last\_name AS full\_name,
ROUND(AVG(e.score), 1) AS average\_score
FROM students s
JOIN enrollments e
ON s.student\_id = e.student\_id
WHERE e.score IS NOT NULL
GROUP BY s.student\_id, s.first\_name, s.last\_name;

B5-- Finding the highest, lowest, and average GPA.
QUERY USED:
SELECT MAX(gpa) AS highest\_gpa,
MIN(gpa) AS lowest\_gpa,
ROUND(AVG(gpa), 2) AS average\_gpa
FROM students;

SECTION C:Joins

C1--INNER JOIN to connect students, enrollments, and courses.
QUERY USED:
SELECT s.first\_name || ' ' || s.last\_name AS student\_name,
c.course\_name,
e.grade
FROM enrollments e
INNER JOIN students s
ON e.student\_id = s.student\_id
INNER JOIN courses c
ON e.course\_id = c.course\_id;

C2-- LEFT JOIN to display courses together with department budgets.
QUERY USED:
SELECT c.course\_name,
d.budget
FROM courses c
LEFT JOIN departments d
ON c.department = d.department\_name;

C--3 SELF JOIN to display employees and their managers.
QUERY USED:
SELECT e.first\_name || ' ' || e.last\_name AS employee\_name,
NVL(m.first\_name || ' ' || m.last\_name, 'No Manager') AS manager\_name
FROM employees e
LEFT JOIN employees m
ON e.manager\_id = m.employee\_id;

C4--LEFT JOIN to find students who have no enrollments.
QUERY USED:

SELECT s.first\_name,
s.last\_name
FROM students s
LEFT JOIN enrollments e
ON s.student\_id = e.student\_id
WHERE e.student\_id IS NULL;

C5--LEFT JOINs to display departments, managers, and employee counts.

QUERY USED:
SELECT d.department\_name,
NVL(m.first\_name || ' ' || m.last\_name, 'No Manager') AS manager\_name,
COUNT(e.employee\_id) AS employee\_count
FROM departments d
LEFT JOIN employees m
ON d.manager\_id = m.employee\_id
LEFT JOIN employees e
ON e.department = d.department\_name
GROUP BY d.department\_name,
m.first\_name,
m.last\_name
ORDER BY d.department\_name;

SECTION D:Subqueries

D1--Find students enrolled in PL/SQL Programming.

QUERY USED:
SELECT first\_name,
last\_name
FROM students
WHERE student\_id IN (
SELECT student\_id
FROM enrollments
WHERE course\_id = (
SELECT course\_id
FROM courses
WHERE course\_code = 'CS202'
)
);

D2--Find courses whose average score is above the overall average score.
QUERY USED:
SELECT c.course\_name
FROM courses c
WHERE (
SELECT AVG(e1.score)
FROM enrollments e1
WHERE e1.course\_id = c.course\_id
) > (
SELECT AVG(e2.score)
FROM enrollments e2
);

D3--Find employees with the highest salary in their department.
QUERY USED:
SELECT e.first\_name,
e.last\_name,
e.department,
e.salary
FROM employees e
WHERE e.salary = (
SELECT MAX(e2.salary)
FROM employees e2
WHERE e2.department = e.department
);

D4--Find courses that have never had an enrollment.
QUERY USED:

SELECT course\_name
FROM courses
WHERE course\_id NOT IN (
SELECT course\_id
FROM enrollments
);

SECTION E:Data Definition and Manipulation

E1--Added the advisor\_id column to the STUDENTS table.
QUERY USED:
ALTER TABLE students
ADD advisor\_id NUMBER;

ALTER TABLE students
ADD CONSTRAINT fk\_students\_advisor
FOREIGN KEY (advisor\_id)
REFERENCES employees(employee\_id);

E2--Created a foreign key referencing EMPLOYEES(employee\_id).
QUERY USED:
UPDATE employees
SET salary = salary \* 1.05
WHERE department = 'Engineering';

SELECT first\_name,
last\_name,
department,
salary
FROM employees
WHERE department = 'Engineering';

E3--Increased Engineering department salaries by 5%.
QUERY USED:
SELECT \*
FROM enrollments
WHERE status = 'Active'
AND grade = 'C'
AND score < 73;
E3:Deleted enrollments that matched the required conditions.
DELETE FROM enrollments
WHERE status = 'Active'
AND grade = 'C'
AND score < 73;
E4-- Created the honor\_roll view.

QUERY USED:
CREATE OR REPLACE VIEW honor\_roll AS
SELECT first\_name || ' ' || last\_name AS full\_name,
gpa,
enrollment\_date
FROM students
WHERE gpa >= 3.7
ORDER BY gpa DESC;

SELECT \*
FROM honor\_roll;

SECTION F:BONUS
The query ranks students according to their GPA within their enrollment-date cohort
SELECT first\_name || ' ' || last\_name AS student\_name,
enrollment\_date,
gpa,
RANK() OVER (
PARTITION BY enrollment\_date
ORDER BY gpa DESC
) AS gpa\_rank
FROM students
ORDER BY enrollment\_date,
gpa\_rank;

