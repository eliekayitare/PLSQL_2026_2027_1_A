-- A1: Select only the requested columns from STUDENTS, keep students with
-- GPA >= 3.5, and sort by GPA from highest to lowest.

SELECT first_name, last_name, email
FROM   students
WHERE  gpa >= 3.5
ORDER BY gpa DESC;

-- A2: Filter COURSES by department name and credits = 4, and show only
-- course name, course code and instructor.
SELECT course_name, course_code, instructor
FROM   courses
WHERE  department = 'Computer Science'
AND    credits = 4;

-- A3: CASE evaluates top to bottom, so the first true branch wins:
-- >= 3.7 Honors, else >= 3.0 Good, everything else Probation.
-- || concatenates first and last name into one column.
SELECT first_name || ' ' || last_name AS student_name,
       CASE
           WHEN gpa >= 3.7 THEN 'Honors'
           WHEN gpa >= 3.0 THEN 'Good'
           ELSE 'Probation'
       END AS standing
FROM   students;

-- A4: LIKE '%@email.com' matches the email domain (LOWER makes it
-- case-insensitive). enrollment_date comes from STUDENTS, not ENROLLMENTS.
-- DATE '2024-01-01' is an ANSI date literal; >= gives "on or after".
SELECT first_name || ' ' || last_name AS student_name,
       enrollment_date
FROM   students
WHERE  LOWER(email) LIKE '%@email.com'
AND    enrollment_date >= DATE '2024-01-01'
ORDER BY enrollment_date;

-- B1: LEFT JOIN from DEPARTMENTS so every department appears (English has no
-- employees). Match on the department name, group per department, round the
-- average to 2 decimals. NULLS LAST stops departments with no employees from
-- appearing first (Oracle puts NULLs first in DESC order by default).
SELECT d.department_name,
       ROUND(AVG(e.salary), 2) AS avg_salary
FROM   departments d
LEFT JOIN employees e ON e.department = d.department_name
GROUP BY d.department_name
ORDER BY avg_salary DESC NULLS LAST;

-- B2: LEFT JOIN keeps courses with zero enrollments. COUNT(e.enrollment_id)
-- counts only matched rows (COUNT(*) would wrongly give 1 for empty courses).
SELECT c.course_name,
       COUNT(e.enrollment_id) AS enrollment_count
FROM   courses c
LEFT JOIN enrollments e ON e.course_id = c.course_id
GROUP BY c.course_id, c.course_name
ORDER BY enrollment_count DESC;

-- B3: HAVING filters after grouping (WHERE cannot filter on aggregates).
SELECT c.course_name,
       COUNT(e.enrollment_id) AS enrollment_count
FROM   courses c
JOIN   enrollments e ON e.course_id = c.course_id
GROUP BY c.course_id, c.course_name
HAVING COUNT(e.enrollment_id) > 5;

-- B4: WHERE score IS NOT NULL keeps only scored enrollments, so students with
-- no scored enrollment drop out. Group per student, round average to 1 decimal.
SELECT s.first_name || ' ' || s.last_name AS full_name,
       ROUND(AVG(e.score), 1)             AS avg_score
FROM   students s
JOIN   enrollments e ON e.student_id = s.student_id
WHERE  e.score IS NOT NULL
GROUP BY s.student_id, s.first_name, s.last_name;

-- B5: Three aggregate functions over the whole table, each with its own alias.
SELECT MAX(gpa)           AS highest_gpa,
       MIN(gpa)           AS lowest_gpa,
       ROUND(AVG(gpa), 2) AS average_gpa
FROM   students;


-- C1: Inner join across STUDENTS -> ENROLLMENTS -> COURSES; only enrollments
-- with matching rows in all three tables are returned.
SELECT s.first_name || ' ' || s.last_name AS student_name,
       c.course_name,
       e.grade
FROM   enrollments e
JOIN   students s ON s.student_id = e.student_id
JOIN   courses  c ON c.course_id  = e.course_id;


-- C2: LEFT JOIN so courses appear even if their department is missing from
-- DEPARTMENTS. Match on course.department = department_name.
SELECT c.course_name,
       c.department,
       d.budget AS department_budget
FROM   courses c
LEFT JOIN departments d ON d.department_name = c.department;

-- C3: Self-join: employees joined to employees (as manager) via manager_id.
-- LEFT JOIN keeps employees with no manager; NVL replaces the NULL name.
SELECT emp.first_name || ' ' || emp.last_name AS employee_name,
       NVL(mgr.first_name || ' ' || mgr.last_name, 'No Manager') AS manager_name
FROM   employees emp
LEFT JOIN employees mgr ON mgr.employee_id = emp.manager_id;

-- C4: LEFT JOIN students to enrollments; students with no match have NULL in
-- the enrollments side, so filter on that NULL (anti-join, no subquery).
SELECT s.student_id,
       s.first_name || ' ' || s.last_name AS student_name
FROM   students s
LEFT JOIN enrollments e ON e.student_id = s.student_id
WHERE  e.enrollment_id IS NULL;


-- C5: One row per department. Join to EMPLOYEES once as the manager (by id)
-- and once as members (by department name). COUNT(m.employee_id) counts
-- members; English has no manager and no employees, so it shows 'No Manager'
-- and 0.
SELECT d.department_name,
       NVL(mgr.first_name || ' ' || mgr.last_name, 'No Manager') AS manager_name,
       COUNT(m.employee_id) AS employee_count
FROM   departments d
LEFT JOIN employees mgr ON mgr.employee_id = d.manager_id
LEFT JOIN employees m   ON m.department    = d.department_name
GROUP BY d.department_id, d.department_name,
         mgr.first_name, mgr.last_name;



-- D1: Inner subquery finds the course_id for CS202 (by code, not hardcoded);
-- middle subquery finds students enrolled in it; outer query returns names.
SELECT first_name || ' ' || last_name AS student_name
FROM   students
WHERE  student_id IN (SELECT student_id
                      FROM   enrollments
                      WHERE  course_id = (SELECT course_id
                                          FROM   courses
                                          WHERE  course_code = 'CS202'));


-- D2: Correlated subquery: for each course c, compute its own average score
-- (linked by c.course_id) and compare it with the overall average score.
SELECT c.course_name
FROM   courses c
WHERE  (SELECT AVG(e.score)
        FROM   enrollments e
        WHERE  e.course_id = c.course_id)
       > (SELECT AVG(score) FROM enrollments);



-- D3: Correlated subquery: for each employee, find the max salary in that
-- employee's own department and keep the employee if the salary matches.
SELECT e.first_name || ' ' || e.last_name AS employee_name,
       e.department,
       e.salary
FROM   employees e
WHERE  e.salary = (SELECT MAX(x.salary)
                   FROM   employees x
                   WHERE  x.department = e.department);


-- D4: NOT IN with a subquery listing every course_id that has enrollments.
-- The IS NOT NULL filter guards against a NULL making NOT IN return no rows.
SELECT course_name
FROM   courses
WHERE  course_id NOT IN (SELECT course_id
                         FROM   enrollments
                         WHERE  course_id IS NOT NULL);


-- E1: Add advisor_id to STUDENTS with a named foreign key to
-- EMPLOYEES(employee_id).
ALTER TABLE students
ADD advisor_id NUMBER
CONSTRAINT fk_students_advisor REFERENCES employees(employee_id);

-- E2: Raise Engineering salaries by 5%. Run this ONCE only; running it twice
-- compounds the raise. Check with a SELECT first, then COMMIT or ROLLBACK.
UPDATE employees
SET    salary = salary * 1.05
WHERE  department = 'Engineering';

-- E3 (step 1): SELECT to preview the rows the DELETE will affect.
SELECT *
FROM   enrollments
WHERE  status = 'Active'
AND    grade  = 'C'
AND    score  < 73;

-- E3 (step 2): DELETE with exactly the same WHERE clause as the SELECT above.
DELETE FROM enrollments
WHERE  status = 'Active'
AND    grade  = 'C'
AND    score  < 73;


-- E4 (step 1): View exposing full name, GPA and enrollment date for students
-- with GPA >= 3.7. CREATE OR REPLACE lets you re-run the script safely.
CREATE OR REPLACE VIEW honor_roll AS
SELECT first_name || ' ' || last_name AS full_name,
       gpa,
       enrollment_date
FROM   students
WHERE  gpa >= 3.7
ORDER BY gpa DESC;

-- E4 (step 2): Query used to check the view.
SELECT * FROM honor_roll;


-- F1: RANK() OVER (PARTITION BY enrollment_date ORDER BY gpa DESC) restarts
-- the ranking inside each enrollment_date cohort; ties share a rank.
SELECT first_name || ' ' || last_name AS student_name,
       enrollment_date,
       gpa,
       RANK() OVER (PARTITION BY enrollment_date ORDER BY gpa DESC) AS gpa_rank
FROM   students
ORDER BY enrollment_date, gpa_rank;