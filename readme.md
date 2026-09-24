ASSIGNMENT1.readme.md


SECTION A

1. List students with GPA of 3.5 or higher.
 
SELECT first_name,
       last_name,
       email
FROM students
WHERE gpa >= 3.5
ORDER BY gpa DESC;


2: List Computer Science courses that carry 4 credits.

SELECT course_name,
       course_code,
       instructor
FROM courses
WHERE department = 'Computer Science'
  AND credits = 4;


3: Assign each student a standing based on GPA.

SELECT first_name,
       last_name,
       CASE
           WHEN gpa >= 3.7 THEN 'Honors'
           WHEN gpa >= 3.0 THEN 'Good'
           ELSE 'Probation'
       END AS standing
FROM students;



4: List students whose email domain is email.com

SELECT first_name,
       last_name,
       enrollment_date
FROM students
WHERE LOWER(email) LIKE '%@email.com'
  AND enrollment_date >= DATE '2024-01-01'
ORDER BY enrollment_date;

…………………………………………………………………………………………………………………………….

SECTION B




1: Show each department and the average salary

SELECT department,
       ROUND(AVG(salary), 2) AS average_salary
FROM employees
GROUP BY department
ORDER BY average_salary DESC;



2: Show every course and the number of students enrolled.

SELECT c.course_name,
       COUNT(e.enrollment_id) AS enrollment_count
FROM courses c
LEFT JOIN enrollments e
       ON c.course_id = e.course_id
GROUP BY c.course_id, c.course_name
ORDER BY enrollment_count DESC;


WHY/////
Why COUNT(e.enrollment_id)?

Do not use COUNT(*) here.

For a course with no enrollment, the LEFT JOIN still produces one row, but e.enrollment_id is NULL.

Therefore:

COUNT(e.enrollment_id)

returns 0 for that course.


3: Show only courses with more than 5 enrollments.

SELECT c.course_name,
       COUNT(e.enrollment_id) AS enrollment_count
FROM courses c
JOIN enrollments e
     ON c.course_id = e.course_id
GROUP BY c.course_id, c.course_name
HAVING COUNT(e.enrollment_id) > 5
ORDER BY enrollment_count DESC;



4: Show each student's full name and average score.

SELECT s.first_name || ' ' || s.last_name AS full_name,
       ROUND(AVG(e.score), 1) AS average_score
FROM students s
JOIN enrollments e
     ON s.student_id = e.student_id
GROUP BY s.student_id, s.first_name, s.last_name
HAVING COUNT(e.score) > 0
ORDER BY full_name;

5: Find the highest, lowest, and average GPA

SELECT MAX(gpa) AS highest_gpa,
       MIN(gpa) AS lowest_gpa,
       ROUND(AVG(gpa), 2) AS average_gpa
FROM students;

-----------------------------------------------

SECTION.C

1: List every enrollment with the student's full name,

SELECT s.first_name || ' ' || s.last_name AS student_name,
       c.course_name,
       e.grade
FROM enrollments e
INNER JOIN students s
        ON e.student_id = s.student_id
INNER JOIN courses c
        ON e.course_id = c.course_id
ORDER BY student_name, c.course_name;


2: Show every course and the budget of the department

SELECT c.course_name,
       c.department,
       d.budget AS department_budget
FROM courses c
LEFT JOIN departments d
       ON c.department = d.department_name
ORDER BY c.course_name;


3: List every employee and their manager.

SELECT e.first_name || ' ' || e.last_name AS employee_name,
       CASE
           WHEN m.employee_id IS NULL THEN 'No Manager'
           ELSE m.first_name || ' ' || m.last_name
       END AS manager_name
FROM employees e
LEFT JOIN employees m
       ON e.manager_id = m.employee_id
ORDER BY employee_name;


4: Find students who have no enrollments.

SELECT s.first_name,
       s.last_name,
       s.email
FROM students s
LEFT JOIN enrollments e
       ON s.student_id = e.student_id
WHERE e.enrollment_id IS NULL
ORDER BY s.last_name, s.first_name;


5: Show every department, its manager's name,and the number of employees in that department.

SELECT d.department_name,
       CASE
           WHEN m.employee_id IS NULL THEN 'No Manager'
           ELSE m.first_name || ' ' || m.last_name
       END AS manager_name,
       COUNT(e.employee_id) AS employee_count
FROM departments d
LEFT JOIN employees m
       ON d.manager_id = m.employee_id
LEFT JOIN employees e
       ON d.department_name = e.department
GROUP BY d.department_id,
         d.department_name,
         m.employee_id,
         m.first_name,
         m.last_name
ORDER BY d.department_name;

-------------------------------------------------------

SECTION.D

1: List students enrolled in PL/SQL Programming (CS202).
SELECT first_name,
       last_name
FROM students
WHERE student_id IN (
    SELECT student_id
    FROM enrollments
    WHERE course_id = (
        SELECT course_id
        FROM courses
        WHERE course_code = 'CS202'
    )
)
ORDER BY last_name, first_name;



2: Find courses whose average enrollment score


SELECT c.course_name,
       (
           SELECT AVG(e1.score)
           FROM enrollments e1
           WHERE e1.course_id = c.course_id
       ) AS course_average_score
FROM courses c
WHERE (
    SELECT AVG(e2.score)
    FROM enrollments e2
    WHERE e2.course_id = c.course_id
) > (
    SELECT AVG(e3.score)
    FROM enrollments e3
)
ORDER BY course_average_score DESC;


3: Find employees whose salary is the highest

SELECT e.first_name,
       e.last_name,
       e.department,
       e.salary
FROM employees e
WHERE e.salary = (
    SELECT MAX(e2.salary)
    FROM employees e2
    WHERE e2.department = e.department
)
ORDER BY e.department, e.last_name, e.first_name;


4. List courses that have never had an enrollment.

SELECT course_name
FROM courses
WHERE course_id NOT IN (
    SELECT course_id
    FROM enrollments
)
ORDER BY course_name;

--------------------------------------------------------

SECTION.E

1. Add advisor_id to STUDENTS.

ALTER TABLE students
ADD advisor_id NUMBER;

ALTER TABLE students
ADD CONSTRAINT fk_students_advisor
FOREIGN KEY (advisor_id)
REFERENCES employees(employee_id);


2. Increase salaries of all Engineering employees by 5%.

UPDATE employees
SET salary = salary * 1.05
WHERE department = 'Engineering';

COMMIT;


3.

SELECT enrollment_id,
       student_id,
       course_id,
       enrollment_date,
       grade,
       score,
       status
FROM enrollments
WHERE status = 'Active'
  AND grade = 'C'
  AND score < 73;


4.

CREATE OR REPLACE VIEW honor_roll AS
SELECT first_name || ' ' || last_name AS full_name,
       gpa,
       enrollment_date
FROM students
WHERE gpa >= 3.7
ORDER BY gpa DESC;

………………………………………………………………………………………………………..
SECTION.F


SELECT first_name,
       last_name,
       enrollment_date,
       gpa,
       RANK() OVER (
           PARTITION BY enrollment_date
           ORDER BY gpa DESC
       ) AS gpa_rank
FROM students
ORDER BY enrollment_date,
         gpa_rank,
         last_name,
         first_name;



