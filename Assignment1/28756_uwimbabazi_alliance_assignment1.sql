        SECTION A
        ----------

Task A1

SELECT first_name, last_name, email
FROM students
WHERE gpa >= 3.5
ORDER BY gpa DESC;

Task A2

SELECT course_name, course_code, instructor
FROM courses
WHERE department = 'Computer Science'
  AND credits = 4;

Task A3

SELECT 
    first_name , last_name AS student_name,
    CASE 
        WHEN gpa >= 3.7 THEN 'Honors'
        WHEN gpa >= 3.0 AND gpa < 3.7 THEN 'Good'
        ELSE 'Probation'
    END AS standing
FROM students;

Task A4

SELECT first_name ,last_name AS student_name, enrollment_date
FROM students
WHERE email LIKE '%@email.com'
  AND enrollment_date >= TO_DATE('2024-01-01', 'YYYY-MM-DD')
ORDER BY enrollment_date ASC;


             SECTION B
             ----------

Task B1

SELECT department_name, ROUND(AVG(salary), 2) AS average_salary
FROM employees
GROUP BY department_name
ORDER BY average_salary DESC;

Task B2

SELECT c.course_name, COUNT(e.course_id) AS enrollment_count
FROM courses c
LEFT JOIN enrollments e ON c.course_id = e.course_id
GROUP BY c.course_id, c.course_name
ORDER BY enrollment_count DESC;

 Task B3

SELECT c.course_name, COUNT(e.course_id) AS enrollment_count
FROM courses c
INNER JOIN enrollments e ON c.course_id = e.course_id
GROUP BY c.course_id, c.course_name
HAVING COUNT(e.course_id) > 5;

Task B4

SELECT s.first_name , s.last_name AS student_name,
       ROUND(AVG(e.score), 1) AS average_score
FROM students s
INNER JOIN enrollments e ON s.student_id = e.student_id
WHERE e.score IS NOT NULL
GROUP BY s.student_id, s.first_name, s.last_name;

Task B5

SELECT MAX(gpa) AS highest_gpa,
       MIN(gpa) AS lowest_gpa,
       ROUND(AVG(gpa), 2) AS average_gpa
FROM students;

         SECTION C
         ---------

Task C1

 SELECT s.first_name , s.last_name AS student_name,
       c.course_name,
       e.grade
FROM enrollments e
INNER JOIN students s ON e.student_id = s.student_id
INNER JOIN courses c   ON e.course_id = c.course_id;

Task C2

SELECT c.course_name, d.budget
FROM courses c
LEFT JOIN departments d ON c.department = d.department_name;

Task C3

SELECT emp.first_name , emp.last_name AS employee_name,
       COALESCE(mgr.first_name , mgr.last_name, 'No Manager') AS manager_name
FROM employees emp
LEFT JOIN employees mgr ON emp.manager_id = mgr.employee_id;


Task C4

SELECT s.first_name , s.last_name AS student_name
FROM students s
LEFT JOIN enrollments e ON s.student_id = e.student_id
WHERE e.enrollment_id IS NULL;

Task C5

SELECT 
    d.department_name,
    e.first_name , e.last_name AS manager_name,
    (SELECT COUNT(*) FROM employees emp WHERE emp.department = d.department_name) AS employee_count
FROM departments d
INNER JOIN employees e ON d.manager_id = e.employee_id;

        SECTION D
        ----------

Task D1

SELECT first_name , last_name AS student_name
FROM students
WHERE student_id IN (
    SELECT student_id 
    FROM enrollments 
    WHERE course_id IN (
        SELECT course_id 
        FROM courses 
        WHERE course_code = 'CS202'
    )
);


Task D2

SELECT c.course_name
FROM courses c
WHERE (
    SELECT AVG(e.score) 
    FROM enrollments e 
    WHERE e.course_id = c.course_id
) > (
    SELECT AVG(score) 
    FROM enrollments
);

Task D3

SELECT e.first_name ,e.last_name AS employee_name, e.department, e.salary
FROM employees e
WHERE e.salary = (
    SELECT MAX(emp.salary) 
    FROM employees emp 
    WHERE emp.department = e.department
);

Task D4

SELECT course_name
FROM courses
WHERE course_id NOT IN (
    SELECT DISTINCT course_id 
    FROM enrollments 
    WHERE course_id IS NOT NULL
);


                SECTION E
                ---------
Task E1

ALTER TABLE students 
ADD advisor_id NUMBER REFERENCES employees(employee_id);

TASK E2

UPDATE employees
SET salary = salary * 1.05
WHERE department = 'Engineering';

TASK E3

SELECT enrollment_id, student_id, course_id, grade, score, status 
FROM enrollments 
WHERE status = 'Active' AND grade = 'C' AND score < 73;

DELETE FROM enrollments
WHERE status = 'Active' AND grade = 'C' AND score < 73;

TASK E4 

CREATE OR REPLACE VIEW honor_roll AS
SELECT first_name ,last_name AS full_name, gpa, enrollment_date
FROM students
WHERE gpa >= 3.7
ORDER BY gpa DESC;

SELECT * FROM honor_roll;

            SECTION F
            ---------

TASK F1

SELECT 
    first_name ,last_name AS student_name,
    enrollment_date,
    gpa,
    DENSE_RANK() OVER (PARTITION BY enrollment_date ORDER BY gpa DESC) AS cohort_rank
FROM students;
COMMIT;















 




