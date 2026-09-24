-- =========================================================
-- INSY 8311 - Assignment 1: SQL Mastery
-- Schema: XEPDB1, user LECTURER
-- Tables: STUDENTS, COURSES, ENROLLMENTS, EMPLOYEES, DEPARTMENTS
-- Author: Karengera Fred
-- =========================================================


-- =========================================================
-- SECTION A: Filtering, Sorting, and Expressions
-- =========================================================

-- A1: Only the three requested columns are returned. WHERE restricts the
-- result set to students with gpa >= 3.5, and ORDER BY gpa DESC puts the
-- highest GPA first. Note gpa itself isn't in the SELECT list, even though
-- it drives the sort.
SELECT first_name,
       last_name,
       email
FROM   students
WHERE  gpa >= 3.5
ORDER  BY gpa DESC;

-- A2: Two conditions joined with AND narrow COURSES down to rows where
-- department = 'Computer Science' AND credits = 4.
SELECT course_name,
       course_code,
       instructor
FROM   courses
WHERE  department = 'Computer Science'
AND    credits = 4;

-- A3: CASE checks its WHEN branches in order and stops at the first true
-- one. gpa >= 3.7 is tested first -> 'Honors'; anything left that is still
-- >= 3.0 -> 'Good' (so this branch effectively only catches 3.0-3.69);
-- everything remaining falls to ELSE -> 'Probation'.
-- The || operator concatenates first and last name into one column.
SELECT first_name || ' ' || last_name AS student_name,
       CASE
         WHEN gpa >= 3.7 THEN 'Honors'
         WHEN gpa >= 3.0 THEN 'Good'
         ELSE 'Probation'
       END AS standing
FROM   students;

-- A4: LOWER(email) makes the domain check case-insensitive, and
-- LIKE '%@email.com' anchors on the '@' so a similar-looking address like
-- x@notemail.com is correctly excluded. DATE '2024-01-01' is an ANSI
-- literal, so the comparison doesn't depend on the session's NLS date
-- format. Filters on STUDENTS.enrollment_date.
SELECT first_name || ' ' || last_name AS student_name,
       enrollment_date
FROM   students
WHERE  LOWER(email) LIKE '%@email.com'
AND    enrollment_date >= DATE '2024-01-01'
ORDER  BY enrollment_date;


-- =========================================================
-- SECTION B: Aggregation and Grouping
-- =========================================================

-- B1: Starting the LEFT JOIN from DEPARTMENTS guarantees every department
-- shows up, even English, which has no employees and therefore an average
-- of NULL. AVG is rounded to 2 decimal places. Because Oracle puts NULLs
-- first by default in a DESC sort, NULLS LAST is added so English lands
-- at the bottom instead of the top.
SELECT d.department_name,
       ROUND(AVG(e.salary), 2) AS avg_salary
FROM   departments d
LEFT JOIN employees e
       ON e.department = d.department_name
GROUP  BY d.department_name
ORDER  BY avg_salary DESC NULLS LAST;

-- B2: The LEFT JOIN preserves courses that have no enrollments.
-- COUNT(e.enrollment_id) only counts actual (non-NULL) matches, so an
-- unmatched course correctly reports 0 — COUNT(*) would have wrongly
-- returned 1 for that same row.
SELECT c.course_name,
       COUNT(e.enrollment_id) AS enrollment_count
FROM   courses c
LEFT JOIN enrollments e
       ON e.course_id = c.course_id
GROUP  BY c.course_id, c.course_name
ORDER  BY enrollment_count DESC;

-- B3: HAVING applies its filter after the grouping step, which is required
-- here since WHERE cannot reference an aggregate. Only courses with more
-- than 5 enrollments make it through.
SELECT c.course_name,
       COUNT(e.enrollment_id) AS enrollment_count
FROM   courses c
JOIN   enrollments e
       ON e.course_id = c.course_id
GROUP  BY c.course_id, c.course_name
HAVING COUNT(e.enrollment_id) > 5
ORDER  BY enrollment_count DESC;

-- B4: Enrollments with a NULL score are excluded in the WHERE clause
-- before averaging, so a student's average only reflects scored work.
-- Result is rounded to 1 decimal place.
SELECT s.first_name || ' ' || s.last_name AS full_name,
       ROUND(AVG(e.score), 1)             AS avg_score
FROM   students s
JOIN   enrollments e
       ON e.student_id = s.student_id
WHERE  e.score IS NOT NULL
GROUP  BY s.student_id, s.first_name, s.last_name;

-- B5: One SELECT returning three separate aggregates — MAX, MIN, and a
-- rounded AVG — each labeled with its own alias.
SELECT MAX(gpa)           AS highest_gpa,
       MIN(gpa)           AS lowest_gpa,
       ROUND(AVG(gpa), 2) AS average_gpa
FROM   students;


-- =========================================================
-- SECTION C: Joins
-- =========================================================

-- C1: Standard three-table INNER JOIN. ENROLLMENTS is the linking table,
-- tying to STUDENTS through student_id and to COURSES through course_id.
-- Only rows with a valid match on both sides come back.
SELECT s.first_name || ' ' || s.last_name AS student_name,
       c.course_name,
       e.grade
FROM   enrollments e
JOIN   students s ON s.student_id = e.student_id
JOIN   courses  c ON c.course_id  = e.course_id;

-- C2: A LEFT JOIN from COURSES means a course survives even if its
-- department doesn't match anything in DEPARTMENTS — budget just shows
-- NULL in that case. The join condition compares department names.
SELECT c.course_name,
       c.department,
       d.budget AS department_budget
FROM   courses c
LEFT JOIN departments d
       ON c.department = d.department_name;

-- C3: A self-join on EMPLOYEES — alias e is the employee, alias m is their
-- manager. LEFT JOIN keeps employees who have no manager on record.
-- CASE (rather than NVL) produces 'No Manager', because concatenating
-- NULL || ' ' || NULL in Oracle yields a single space, not NULL, so NVL
-- would never actually trigger.
SELECT e.first_name || ' ' || e.last_name AS employee_name,
       CASE
         WHEN m.employee_id IS NULL THEN 'No Manager'
         ELSE m.first_name || ' ' || m.last_name
       END AS manager_name
FROM   employees e
LEFT JOIN employees m
       ON e.manager_id = m.employee_id;

-- C4: The classic anti-join pattern — LEFT JOIN students out to
-- enrollments, then keep only the rows where the enrollment side didn't
-- match (its key comes back NULL). No subquery needed for this one.
SELECT s.student_id,
       s.first_name || ' ' || s.last_name AS student_name
FROM   students s
LEFT JOIN enrollments e
       ON e.student_id = s.student_id
WHERE  e.enrollment_id IS NULL;

-- C5: EMPLOYEES is LEFT JOINed in twice — alias m resolves the department's
-- manager (via manager_id), while alias e picks up every employee tied to
-- that department (via department name). COUNT(e.employee_id) tallies the
-- headcount, and GROUP BY collapses everything to one row per department.
-- English has no manager on file, so the CASE expression falls back to
-- 'No Manager'.
SELECT d.department_name,
       CASE
         WHEN m.employee_id IS NULL THEN 'No Manager'
         ELSE m.first_name || ' ' || m.last_name
       END AS manager_name,
       COUNT(e.employee_id) AS employee_count
FROM   departments d
LEFT JOIN employees m ON d.manager_id = m.employee_id
LEFT JOIN employees e ON e.department = d.department_name
GROUP  BY d.department_id, d.department_name,
          m.employee_id, m.first_name, m.last_name;


-- =========================================================
-- SECTION D: Subqueries
-- =========================================================

-- D1: Three levels deep. The innermost query resolves course code 'CS202'
-- to its course_id (nothing is hardcoded). The middle layer collects the
-- student_ids enrolled in that course. The outer query turns those ids
-- into readable student names.
SELECT s.first_name || ' ' || s.last_name AS student_name
FROM   students s
WHERE  s.student_id IN (SELECT e.student_id
                        FROM   enrollments e
                        WHERE  e.course_id = (SELECT c.course_id
                                              FROM   courses c
                                              WHERE  c.course_code = 'CS202'));

-- D2: A correlated subquery — for every course c, the inner query
-- recalculates that specific course's average score (it references
-- c.course_id, so it reruns per outer row). That per-course average is
-- then compared against a single, uncorrelated overall average.
SELECT c.course_name
FROM   courses c
WHERE  (SELECT AVG(e.score)
        FROM   enrollments e
        WHERE  e.course_id = c.course_id)
       > (SELECT AVG(score) FROM enrollments);

-- D3: Another correlated subquery — for each employee e, the inner query
-- looks up the highest salary within that same employee's department.
-- Comparing with = rather than picking a single row means every tied
-- top earner is included, not just one.
SELECT e.first_name,
       e.last_name,
       e.department,
       e.salary
FROM   employees e
WHERE  e.salary = (SELECT MAX(e2.salary)
                   FROM   employees e2
                   WHERE  e2.department = e.department);

-- D4: NOT IN against a subquery of enrolled course ids. The IS NOT NULL
-- filter is essential here — without it, a single NULL sneaking into that
-- subquery's results would make the whole NOT IN comparison evaluate to
-- UNKNOWN and silently return zero rows.
SELECT c.course_name
FROM   courses c
WHERE  c.course_id NOT IN (SELECT e.course_id
                           FROM   enrollments e
                           WHERE  e.course_id IS NOT NULL);


-- =========================================================
-- SECTION E: Data Definition & Manipulation
-- =========================================================

-- E1: A single ALTER TABLE ADD both creates the new column and attaches a
-- named foreign key constraint pointing at employees(employee_id).
ALTER TABLE students
  ADD advisor_id NUMBER
  CONSTRAINT fk_students_advisor REFERENCES employees(employee_id);

-- E2: Salaries are multiplied by 1.05 (a 5% raise), but only for rows
-- belonging to the Engineering department.
UPDATE employees
SET    salary = salary * 1.05
WHERE  department = 'Engineering';

-- E3 (step 1): Before deleting anything, run this SELECT — it uses the
-- identical WHERE conditions as the DELETE right below it — so the rows
-- about to be removed can be reviewed first.
SELECT *
FROM   enrollments
WHERE  status = 'Active'
AND    grade = 'C'
AND    score < 73;

-- E3 (step 2): The actual DELETE, using the same filter conditions as the
-- preview SELECT above.
DELETE FROM enrollments
WHERE  status = 'Active'
AND    grade = 'C'
AND    score < 73;

-- E4 (step 1): Saves the honor-roll query as a reusable view. full_name is
-- built with ||, and only students with gpa >= 3.7 qualify, ordered by
-- gpa descending.
CREATE OR REPLACE VIEW honor_roll AS
SELECT first_name || ' ' || last_name AS full_name,
       gpa,
       enrollment_date
FROM   students
WHERE  gpa >= 3.7
ORDER  BY gpa DESC;

-- E4 (step 2): Queries the view directly to confirm it returns the
-- expected rows.
SELECT * FROM honor_roll;


-- =========================================================
-- SECTION F: Bonus
-- =========================================================

-- F1: RANK() OVER (PARTITION BY enrollment_date ORDER BY gpa DESC) resets
-- the ranking separately for each enrollment_date group (i.e., each
-- cohort), giving the top GPA in that cohort a rank of 1. Students who
-- tie on gpa within the same cohort share the same rank.
SELECT first_name || ' ' || last_name AS student_name,
       enrollment_date,
       gpa,
       RANK() OVER (PARTITION BY enrollment_date
                    ORDER BY gpa DESC) AS gpa_rank
FROM   students
ORDER  BY enrollment_date, gpa_rank;