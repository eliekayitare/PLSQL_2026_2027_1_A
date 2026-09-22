-- A1: List students with GPA 3.5 or higher, ordered by GPA from highest to lowest.
SELECT first_name,
       last_name,
       email
FROM students
WHERE gpa >= 3.5
ORDER BY gpa DESC;


-- A2: List Computer Science courses with 4 credits.
SELECT course_name,
       course_code,
       instructor
FROM courses
WHERE department = 'Computer Science'
  AND credits = 4;


-- A3: Classify every student using CASE according to GPA.
SELECT first_name || ' ' || last_name AS student_name,
       CASE
           WHEN gpa >= 3.7 THEN 'Honors'
           WHEN gpa >= 3.0 THEN 'Good'
           ELSE 'Probation'
       END AS standing
FROM students;


-- A4: List students using the email.com domain who enrolled on or after 1-JAN-2024.
SELECT first_name || ' ' || last_name AS student_name,
       enrollment_date
FROM students
WHERE email LIKE '%@email.com'
  AND enrollment_date >= DATE '2024-01-01'
ORDER BY enrollment_date;


-- B1: Show each department and its employees' average salary.
SELECT d.department_name,
       ROUND(AVG(e.salary), 2) AS average_salary
FROM departments d
LEFT JOIN employees e
    ON e.department = d.department_name
GROUP BY d.department_name
ORDER BY average_salary DESC;


-- B2: Count enrollments for every course, including courses with zero enrollments.
SELECT c.course_name,
       COUNT(e.enrollment_id) AS enrollment_count
FROM courses c
LEFT JOIN enrollments e
    ON c.course_id = e.course_id
GROUP BY c.course_id, c.course_name
ORDER BY enrollment_count DESC;


-- B3: List courses that have more than 5 enrollments.
SELECT c.course_name,
       COUNT(e.enrollment_id) AS enrollment_count
FROM courses c
JOIN enrollments e
    ON c.course_id = e.course_id
GROUP BY c.course_id, c.course_name
HAVING COUNT(e.enrollment_id) > 5;


-- B4: Show each student's full name and average score, ignoring NULL scores.
SELECT s.first_name || ' ' || s.last_name AS student_name,
       ROUND(AVG(e.score), 1) AS average_score
FROM students s
JOIN enrollments e
    ON s.student_id = e.student_id
WHERE e.score IS NOT NULL
GROUP BY s.student_id, s.first_name, s.last_name;


-- B5: Find the highest, lowest, and average GPA.
SELECT MAX(gpa) AS highest_gpa,
       MIN(gpa) AS lowest_gpa,
       AVG(gpa) AS average_gpa
FROM students;


-- C1: List every enrollment with the student's full name, course name, and grade.
SELECT s.first_name || ' ' || s.last_name AS student_name,
       c.course_name,
       e.grade
FROM enrollments e
INNER JOIN students s
    ON e.student_id = s.student_id
INNER JOIN courses c
    ON e.course_id = c.course_id;


-- C2: List every course with its department budget, including courses without a match.
SELECT c.course_name,
       d.budget
FROM courses c
LEFT JOIN departments d
    ON c.department = d.department_name;


-- C3: Use a self-join to show every employee and their manager.
SELECT e.first_name || ' ' || e.last_name AS employee_name,
       NVL(m.first_name || ' ' || m.last_name, 'No Manager') AS manager_name
FROM employees e
LEFT JOIN employees m
    ON e.manager_id = m.employee_id;


-- C4: List students who have no enrollments using a JOIN and missing-side filter.
SELECT s.first_name || ' ' || s.last_name AS student_name
FROM students s
LEFT JOIN enrollments e
    ON s.student_id = e.student_id
WHERE e.student_id IS NULL;


-- C5: List every department, its manager, and the number of employees in that department.
SELECT d.department_name,
       m.first_name || ' ' || m.last_name AS manager_name,
       COUNT(e.employee_id) AS employee_count
FROM departments d
LEFT JOIN employees m
    ON d.manager_id = m.employee_id
LEFT JOIN employees e
    ON e.department = d.department_name
GROUP BY d.department_id,
         d.department_name,
         m.first_name,
         m.last_name;


-- D1: Using a subquery, list students enrolled in PL/SQL Programming (CS202).
SELECT first_name || ' ' || last_name AS student_name
FROM students
WHERE student_id IN (
    SELECT student_id
    FROM enrollments
    WHERE course_id = (
        SELECT course_id
        FROM courses
        WHERE course_code = 'CS202'
    )
);


-- D2: Using a correlated subquery, list courses whose average score is above the overall average.
SELECT c.course_name
FROM courses c
WHERE (
    SELECT AVG(e.score)
    FROM enrollments e
    WHERE e.course_id = c.course_id
      AND e.score IS NOT NULL
) > (
    SELECT AVG(score)
    FROM enrollments
    WHERE score IS NOT NULL
);


-- D3: Find employees with the highest salary in their own department.
SELECT e.employee_id,
       e.first_name,
       e.last_name,
       e.salary
FROM employees e
WHERE e.salary = (
    SELECT MAX(e2.salary)
    FROM employees e2
    WHERE e2.department = e.department
);


-- D4: List course names that have never had an enrollment.
SELECT course_name
FROM courses
WHERE course_id NOT IN (
    SELECT course_id
    FROM enrollments
);


-- E1: Add advisor_id to STUDENTS and reference EMPLOYEES(employee_id).
ALTER TABLE students
ADD advisor_id NUMBER;

ALTER TABLE students
ADD CONSTRAINT fk_students_advisor
FOREIGN KEY (advisor_id)
REFERENCES employees(employee_id);


-- E2: Increase the salary of every Engineering employee by 5%.
UPDATE employees
SET salary = salary * 1.05
WHERE department = 'Engineering';


-- E3: First verify the enrollments that will be deleted.
SELECT *
FROM enrollments
WHERE status = 'Active'
  AND grade = 'C'
  AND score < 73;

-- E3: Delete the verified enrollments.
DELETE FROM enrollments
WHERE status = 'Active'
  AND grade = 'C'
  AND score < 73;


-- E4: Create the honor_roll view for students with GPA 3.7 or above.
CREATE OR REPLACE VIEW honor_roll AS
SELECT first_name || ' ' || last_name AS full_name,
       gpa,
       enrollment_date
FROM students
WHERE gpa >= 3.7
ORDER BY gpa DESC;

-- E4: Check the honor_roll view.
SELECT *
FROM honor_roll;


-- F1: Rank students by GPA within each enrollment-date cohort.
SELECT first_name || ' ' || last_name AS student_name,
       enrollment_date,
       gpa,
       RANK() OVER (
           PARTITION BY enrollment_date
           ORDER BY gpa DESC
       ) AS gpa_rank
FROM students
ORDER BY enrollment_date,
         gpa DESC;