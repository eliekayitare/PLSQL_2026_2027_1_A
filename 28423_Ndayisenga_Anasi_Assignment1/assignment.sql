-- SECTION A: Filtering, Sorting, and Expressions
-- A1 (3 pts)
-- List first name, last name, email of students with GPA >= 3.5,
-- ordered from highest to lowest GPA.
SELECT first_name, last_name, email
FROM students
WHERE gpa >= 3.5
ORDER BY gpa DESC;


-- A2 (3 pts)
-- Courses in the "Computer Science" department with 4 credits.
-- Filters on department and credits, returns only the requested columns.
SELECT course_name, course_code, instructor
FROM courses
WHERE department = 'Computer Science'
  AND credits = 4;


-- A3 (4 pts)
-- CASE expression to bucket every student's GPA into a standing label.
SELECT
    first_name || ' ' || last_name AS student_name,
    gpa,
    CASE
        WHEN gpa >= 3.7 THEN 'A'
        WHEN gpa >= 3.0 THEN 'B'
        ELSE 'Probation'
    END AS standing
FROM students;


-- A4 (5 pts)
-- Students whose email domain is email.com and who enrolled on/after 1-JAN-2024.
-- Uses STUDENTS.enrollment_date (not ENROLLMENTS) as instructed.
SELECT
    first_name || ' ' || last_name AS student_name,
    enrollment_date
FROM students
WHERE LOWER(email) LIKE '%@email.com'
  AND enrollment_date >= DATE '2024-01-01'
ORDER BY enrollment_date;


-- ============================================================
-- SECTION B: Aggregation and Grouping
-- ============================================================

-- B1 (4 pts)
-- Average employee salary per department, rounded to 2 decimals.
SELECT
    d.department_name,
    ROUND(AVG(e.salary), 2) AS avg_salary
FROM departments d
JOIN employees e ON e.department = d.department_name
GROUP BY d.department_name
ORDER BY avg_salary DESC;


-- B2 (4 pts)
-- Enrollment count per course, including courses with zero enrollments.
-- LEFT JOIN keeps courses that have no matching ENROLLMENTS rows.
SELECT
    c.course_name,
    COUNT(en.enrollment_id) AS enrollment_count
FROM courses c
LEFT JOIN enrollments en ON en.course_id = c.course_id
GROUP BY c.course_name
ORDER BY enrollment_count DESC;


-- B3 (4 pts)
-- Courses with more than 5 enrollments, filtered post-aggregation with HAVING.
SELECT
    c.course_name,
    COUNT(en.enrollment_id) AS enrollment_count
FROM courses c
JOIN enrollments en ON en.course_id = c.course_id
GROUP BY c.course_name
HAVING COUNT(en.enrollment_id) > 5;


-- B4 (4 pts)
-- Average score per student, only for students with >=1 non-NULL score.
-- WHERE excludes NULL scores before grouping/averaging.
SELECT
    s.first_name || ' ' || s.last_name AS student_name,
    ROUND(AVG(en.score), 1) AS avg_score
FROM students s
JOIN enrollments en ON en.student_id = s.student_id
WHERE en.score IS NOT NULL
GROUP BY s.first_name, s.last_name;


-- B5 (4 pts)
-- Highest, lowest, and average GPA across all students, one row, labeled columns.
SELECT
    MAX(gpa) AS highest_gpa,
    MIN(gpa) AS lowest_gpa,
    ROUND(AVG(gpa), 2) AS average_gpa
FROM students;


-- ============================================================
-- SECTION C: Joins
-- ============================================================

-- C1 (5 pts)
-- Each enrollment: student name, course name, grade. Inner join across 3 tables.
SELECT
    s.first_name || ' ' || s.last_name AS student_name,
    c.course_name,
    en.grade
FROM enrollments en
JOIN students s ON s.student_id = en.student_id
JOIN courses c ON c.course_id = en.course_id;


-- C2 (5 pts)
-- Every course with its department's budget. LEFT JOIN so courses survive
-- even if no matching department name is found in DEPARTMENTS.
SELECT
    c.course_name,
    d.budget
FROM courses c
LEFT JOIN departments d ON d.department_name = c.department;


-- C3 (5 pts)
-- Self-join on EMPLOYEES: employee name next to manager's name.
-- LEFT JOIN + NVL so employees with no manager show 'No Manager' instead of NULL.
SELECT
    e.first_name || ' ' || e.last_name AS employee_name,
    NVL(m.first_name || ' ' || m.last_name, 'No Manager') AS manager_name
FROM employees e
LEFT JOIN employees m ON e.manager_id = m.employee_id;


-- C4 (5 pts)
-- Students with no enrollments at all: LEFT JOIN + filter for the missing side.
SELECT
    s.first_name,
    s.last_name
FROM students s
LEFT JOIN enrollments en ON en.student_id = s.student_id
WHERE en.enrollment_id IS NULL;


-- C5 (5 pts)
-- Each department: manager's name, and employee headcount.
-- Two LEFT JOINs: one to EMPLOYEES for the manager, one to EMPLOYEES for headcount.
SELECT
    d.department_name,
    NVL(m.first_name || ' ' || m.last_name, 'No Manager') AS manager_name,
    COUNT(e.employee_id) AS employee_count
FROM departments d
LEFT JOIN employees m ON d.manager_id = m.employee_id
LEFT JOIN employees e ON e.department = d.department_name
GROUP BY d.department_name, m.first_name, m.last_name;


-- ============================================================
-- SECTION D: Subqueries
-- ============================================================

-- D1 (5 pts)
-- Students enrolled in "PL/SQL Programming" (CS202), via subquery (not a join).
SELECT first_name || ' ' || last_name AS student_name
FROM students
WHERE student_id IN (
    SELECT en.student_id
    FROM enrollments en
    WHERE en.course_id = (
        SELECT course_id FROM courses WHERE course_code = 'CS202'
    )
);


-- D2 (5 pts)
-- Courses whose average enrollment score beats the overall average score.
-- Correlated subquery: inner AVG is recomputed per outer course row.
SELECT c.course_name
FROM courses c
WHERE (
    SELECT AVG(en.score)
    FROM enrollments en
    WHERE en.course_id = c.course_id
) > (
    SELECT AVG(score) FROM enrollments
);


-- D3 (5 pts)
-- Employee(s) earning the max salary within their own department.
-- Correlated subquery: MAX(salary) recomputed per department of the outer row.
SELECT
    e.first_name || ' ' || e.last_name AS employee_name,
    e.department,
    e.salary
FROM employees e
WHERE e.salary = (
    SELECT MAX(e2.salary)
    FROM employees e2
    WHERE e2.department = e.department
);


-- D4 (5 pts)
-- Courses that have never had a single enrollment, using IN with a subquery.
SELECT course_name
FROM courses
WHERE course_id NOT IN (
    SELECT course_id FROM enrollments WHERE course_id IS NOT NULL
);


-- ============================================================
-- SECTION E: Data Definition & Manipulation
-- ============================================================

-- E1 (4 pts)
-- Add advisor_id column to STUDENTS, referencing EMPLOYEES(employee_id).
ALTER TABLE students
ADD (advisor_id NUMBER REFERENCES employees(employee_id));


-- E2 (4 pts)
-- Raise salary of every employee in "Engineering" by 5%.
UPDATE employees
SET salary = salary * 1.05
WHERE department = 'Engineering';


-- E3 (3 pts)
-- SELECT to preview rows before deleting (run and check this first).
SELECT *
FROM enrollments
WHERE status = 'Active'
  AND grade = 'C'
  AND score < 73;

-- DELETE: removes Active enrollments graded 'C' with score below 73.
DELETE FROM enrollments
WHERE status = 'Active'
  AND grade = 'C'
  AND score < 73;


-- E4 (4 pts)
-- View of students with GPA >= 3.7, ordered by GPA descending.
CREATE OR REPLACE VIEW honor_roll AS
SELECT
    first_name || ' ' || last_name AS full_name,
    gpa,
    enrollment_date
FROM students
WHERE gpa >= 3.7
ORDER BY gpa DESC;

-- Check query for the view.
SELECT * FROM honor_roll;


-- ============================================================
-- SECTION F: Bonus
-- ============================================================

-- F1 (bonus)
-- Rank students by GPA within their enrollment-date cohort using RANK().
-- PARTITION BY groups rows per distinct enrollment_date; ORDER BY gpa DESC ranks within it.
SELECT
    first_name || ' ' || last_name AS student_name,
    enrollment_date,
    gpa,
    RANK() OVER (PARTITION BY enrollment_date ORDER BY gpa DESC) AS gpa_rank
FROM students;
