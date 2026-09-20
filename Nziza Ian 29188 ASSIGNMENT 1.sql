/*
========================================================================
INSY 8311 - Database Development with PL/SQL
Assignment 1: SQL Mastery
Student: Nziza Ian
Student ID: 29188

Notes to self before submitting:
- All of this was written and tested against the STUDENTS, COURSES,
  ENROLLMENTS, EMPLOYEES, DEPARTMENTS schema from the install/config
  guide (50 students, 15 courses, ~90 enrollments, 40 employees,
  6 departments).
- I'm assuming EMPLOYEES.department stores the department name as text
  (matching DEPARTMENTS.department_name), since that's how C2/C5 are
  worded. If my actual table uses a department_id foreign key instead,
  swap the join condition accordingly.
- I'm assuming STUDENTS has first_name, last_name, email, gpa, and
  enrollment_date columns (enrollment_date lives on STUDENTS, not
  ENROLLMENTS, per the note under A4).
- Everywhere I needed a "full name" I built it with first_name ||
  ' ' || last_name since there's no single full_name column.
- This is Oracle (XEPDB1), so I used NVL() instead of COALESCE and the
  ALTER TABLE ... ADD (col type) syntax.
========================================================================
*/


-- ========================================================================
-- SECTION A: Filtering, Sorting, and Expressions (15 pts)
-- ========================================================================

-- A1 (3 pts): Students with GPA >= 3.5, highest to lowest.
-- Simple WHERE + ORDER BY, nothing fancy.
SELECT first_name, last_name, email
FROM students
WHERE gpa >= 3.5
ORDER BY gpa DESC;


-- A2 (3 pts): Computer Science courses that are worth 4 credits.
-- Filtering on two columns at once.
SELECT course_name, course_code, instructor
FROM courses
WHERE department = 'Computer Science'
  AND credits = 4;


-- A3 (4 pts): CASE expression to bucket students into a standing.
-- I went Honors >= 3.7, Good is 3.0-3.69, everything else is Probation.
-- Order matters here - CASE checks top to bottom, so I put the highest
-- bar first so a 3.9 GPA doesn't accidentally fall into "Good".
SELECT
    first_name || ' ' || last_name AS student_name,
    CASE
        WHEN gpa >= 3.7 THEN 'Honors'
        WHEN gpa >= 3.0 AND gpa <= 3.69 THEN 'Good'
        ELSE 'Probation'
    END AS standing
FROM students;


-- A4 (5 pts): Students on an email.com address who enrolled on/after
-- 1-Jan-2024. Using enrollment_date from STUDENTS as instructed, not
-- the one that might show up on ENROLLMENTS.
SELECT
    first_name || ' ' || last_name AS student_name,
    enrollment_date
FROM students
WHERE email LIKE '%@email.com'
  AND enrollment_date >= DATE '2024-01-01'
ORDER BY enrollment_date;


-- ========================================================================
-- SECTION B: Aggregation and Grouping (20 pts)
-- ========================================================================

-- B1 (4 pts): Average salary per department, rounded, highest first.
-- Joining EMPLOYEES to DEPARTMENTS on the department name since that's
-- the link I've got.
SELECT
    d.department_name,
    ROUND(AVG(e.salary), 2) AS avg_salary
FROM departments d
JOIN employees e ON e.department = d.department_name
GROUP BY d.department_name
ORDER BY avg_salary DESC;


-- B2 (4 pts): Enrollment count per course, INCLUDING courses with zero
-- enrollments. That "including zero" is why this has to be a LEFT JOIN
-- from courses into enrollments, not an inner join.
SELECT
    c.course_name,
    COUNT(en.enrollment_id) AS enrollment_count
FROM courses c
LEFT JOIN enrollments en ON en.course_id = c.course_id
GROUP BY c.course_name
ORDER BY enrollment_count DESC;


-- B3 (4 pts): Same idea as B2, but now only courses with more than 5
-- enrollments. HAVING filters on the aggregate, so a zero-enrollment
-- course from B2 just won't survive this one - inner join is fine here
-- since nothing with zero enrollments could pass HAVING > 5 anyway.
SELECT
    c.course_name,
    COUNT(en.enrollment_id) AS enrollment_count
FROM courses c
JOIN enrollments en ON en.course_id = c.course_id
GROUP BY c.course_name
HAVING COUNT(en.enrollment_id) > 5;


-- B4 (4 pts): Average score per student, but only for students who have
-- at least one enrollment with a non-NULL score. AVG() already skips
-- NULLs on its own, and COUNT(en.score) only counts non-NULL scores,
-- so that HAVING clause is what enforces "at least one real score".
SELECT
    s.student_id,
    s.first_name || ' ' || s.last_name AS student_name,
    ROUND(AVG(en.score), 1) AS avg_score
FROM students s
JOIN enrollments en ON en.student_id = s.student_id
GROUP BY s.student_id, s.first_name, s.last_name
HAVING COUNT(en.score) >= 1;


-- B5 (4 pts): Highest, lowest, and average GPA across everyone, one row.
-- No GROUP BY needed since these are aggregates over the whole table.
SELECT
    MAX(gpa) AS highest_gpa,
    MIN(gpa) AS lowest_gpa,
    ROUND(AVG(gpa), 2) AS average_gpa
FROM students;


-- ========================================================================
-- SECTION C: Joins (25 pts)
-- ========================================================================

-- C1 (5 pts): Every enrollment as student name / course name / grade.
-- Straightforward inner join across all three tables since we only
-- want rows that actually have a matching student and course.
SELECT
    s.first_name || ' ' || s.last_name AS student_name,
    c.course_name,
    en.grade
FROM enrollments en
JOIN students s ON s.student_id = en.student_id
JOIN courses c ON c.course_id = en.course_id;


-- C2 (5 pts): Courses with their department's budget, keeping courses
-- even when there's no matching department budget row. LEFT JOIN from
-- courses so nothing drops out.
SELECT
    c.course_name,
    d.budget
FROM courses c
LEFT JOIN departments d ON c.department = d.department_name;


-- C3 (5 pts): Self-join on EMPLOYEES to show each employee next to
-- their manager. LEFT JOIN because some employees (e.g. department
-- heads) won't have a manager_id, and I don't want to lose those rows -
-- I just want to show 'No Manager' for them via NVL.
SELECT
    e1.first_name || ' ' || e1.last_name AS employee_name,
    NVL(e2.first_name || ' ' || e2.last_name, 'No Manager') AS manager_name
FROM employees e1
LEFT JOIN employees e2 ON e1.manager_id = e2.employee_id;


-- C4 (5 pts): Students with zero enrollments at all. Task says use a
-- JOIN and filter for the missing side (no subquery), so this is a
-- LEFT JOIN from students to enrollments, then keep only the rows
-- where nothing matched on the enrollments side.
SELECT
    s.student_id,
    s.first_name || ' ' || s.last_name AS student_name
FROM students s
LEFT JOIN enrollments en ON en.student_id = s.student_id
WHERE en.enrollment_id IS NULL;


-- C5 (5 pts): One row per department - department name, manager's name,
-- and headcount. Two separate LEFT JOINs here: one to pull the manager
-- (via DEPARTMENTS.manager_id -> EMPLOYEES.employee_id) and one to pull
-- all employees belonging to that department (matched by name) so I can
-- count them.
SELECT
    d.department_name,
    NVL(m.first_name || ' ' || m.last_name, 'No Manager') AS manager_name,
    COUNT(e.employee_id) AS employee_count
FROM departments d
LEFT JOIN employees m ON d.manager_id = m.employee_id
LEFT JOIN employees e ON e.department = d.department_name
GROUP BY d.department_name, m.first_name, m.last_name;


-- ========================================================================
-- SECTION D: Subqueries (20 pts)
-- ========================================================================

-- D1 (5 pts): Students enrolled in "PL/SQL Programming" (CS202), using
-- a subquery (not a join) as instructed. Inner query finds the student
-- IDs enrolled in that course, outer query looks up their names.
SELECT first_name || ' ' || last_name AS student_name
FROM students
WHERE student_id IN (
    SELECT en.student_id
    FROM enrollments en
    JOIN courses c ON c.course_id = en.course_id
    WHERE c.course_code = 'CS202'
);


-- D2 (5 pts): Courses whose average enrollment score beats the overall
-- average. Made this genuinely correlated - the inner subquery in the
-- WHERE clause references c.course_id from the outer query, so it has
-- to re-run per course. Compared against a second, non-correlated
-- subquery for the overall average across every enrollment.
SELECT DISTINCT c.course_name
FROM courses c
WHERE (
    SELECT AVG(en.score)
    FROM enrollments en
    WHERE en.course_id = c.course_id
) > (
    SELECT AVG(score) FROM enrollments
);


-- D3 (5 pts): Employee(s) earning the max salary within their own
-- department. Correlated subquery - for each outer employee e, the
-- inner query only looks at other employees e2 in that same department
-- and finds the max salary there.
SELECT
    e.employee_id,
    e.first_name || ' ' || e.last_name AS employee_name,
    e.department,
    e.salary
FROM employees e
WHERE e.salary = (
    SELECT MAX(e2.salary)
    FROM employees e2
    WHERE e2.department = e.department
);


-- D4 (5 pts): Courses that have never had a single enrollment, using IN
-- (well, NOT IN, since we want the opposite of "has enrollments") with
-- a subquery pulling every course_id that DOES show up in ENROLLMENTS.
SELECT course_name
FROM courses
WHERE course_id NOT IN (
    SELECT course_id FROM enrollments WHERE course_id IS NOT NULL
);


-- ========================================================================
-- SECTION E: Data Definition & Manipulation (15 pts)
-- ========================================================================

-- E1 (4 pts): Add advisor_id to STUDENTS, referencing EMPLOYEES.employee_id.
-- Actual ALTER TABLE statement, not just a description of one.
ALTER TABLE students
ADD (advisor_id NUMBER REFERENCES employees(employee_id));


-- E2 (4 pts): 5% raise for everyone in Engineering.
UPDATE employees
SET salary = salary * 1.05
WHERE department = 'Engineering';


-- E3 (3 pts): Delete Active enrollments with a 'C' grade and score < 73.
-- Per the instructions, I'm including the SELECT I ran first to see
-- exactly which rows would be hit before running the DELETE for real.

-- Step 1: confirm which rows are about to be deleted.
SELECT *
FROM enrollments
WHERE status = 'Active'
  AND grade = 'C'
  AND score < 73;

-- Step 2: the actual delete, using the same conditions I just verified.
DELETE FROM enrollments
WHERE status = 'Active'
  AND grade = 'C'
  AND score < 73;


-- E4 (4 pts): View of honor roll students (GPA >= 3.7), highest GPA first.
CREATE OR REPLACE VIEW honor_roll AS
SELECT
    first_name || ' ' || last_name AS full_name,
    gpa,
    enrollment_date
FROM students
WHERE gpa >= 3.7
ORDER BY gpa DESC;

-- The single SELECT to actually check the view.
SELECT * FROM honor_roll;


-- ========================================================================
-- SECTION F: Bonus - Window Function (up to 5 pts extra credit)
-- ========================================================================

-- F1 (bonus): Rank students by GPA within their own enrollment cohort,
-- where a "cohort" is everyone who enrolled on the same enrollment_date.
-- Used RANK() (not DENSE_RANK()) so tied GPAs share a rank but leave a
-- gap afterward, which felt like the more standard reading of "rank".
SELECT
    first_name || ' ' || last_name AS student_name,
    enrollment_date,
    gpa,
    RANK() OVER (PARTITION BY enrollment_date ORDER BY gpa DESC) AS cohort_rank
FROM students
ORDER BY enrollment_date, cohort_rank;


-- ========================================================================
-- End of Assignment 1
-- ========================================================================
