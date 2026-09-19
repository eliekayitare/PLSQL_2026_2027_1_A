-- INSY 8311 - Database Development with PL/SQL
-- Assignment 1: SQL Mastery
-- Student: 26835 Familoni Isaac
-- Branch: 26835_familoni_isaac_assignment1

-- ============================================================
-- SECTION A: BASIC SQL
-- ============================================================

-- A1. Display students with GPA >= 3.5, ordered by GPA descending.
SELECT first_name || ' ' || last_name AS full_name,
       email,
       gpa
FROM students
WHERE gpa >= 3.5
ORDER BY gpa DESC;

-- A2. Display Computer Science courses worth 4 credits.
SELECT course_name,
       course_code,
       instructor
FROM courses
WHERE department = 'Computer Science'
  AND credits = 4;

-- A3. Display every student's name, GPA, and academic standing.
SELECT first_name || ' ' || last_name AS full_name,
       gpa,
       CASE
           WHEN gpa >= 3.7 THEN 'Honors'
           WHEN gpa >= 3.0 THEN 'Good'
           ELSE 'Probation'
       END AS standing
FROM students;

-- A4. Display students using the email.com domain who enrolled on or after 2024-01-01.
SELECT first_name || ' ' || last_name AS full_name,
       enrollment_date
FROM students
WHERE LOWER(email) LIKE '%@email.com'
  AND enrollment_date >= DATE '2024-01-01'
ORDER BY enrollment_date;


-- ============================================================
-- SECTION B: AGGREGATION AND GROUPING
-- ============================================================

-- B1. Calculate the average salary for each department, rounded to 2 decimals.
SELECT department AS department_name,
       ROUND(AVG(salary), 2) AS average_salary
FROM employees
GROUP BY department
ORDER BY average_salary DESC;

-- B2. Count enrollments for every course, including courses with zero enrollments.
SELECT c.course_name,
       COUNT(e.course_id) AS enrollment_count
FROM courses c
LEFT JOIN enrollments e
       ON c.course_id = e.course_id
GROUP BY c.course_id, c.course_name
ORDER BY enrollment_count DESC, c.course_name;

-- B3. Display courses with more than 5 enrollments.
SELECT c.course_name,
       COUNT(e.course_id) AS enrollment_count
FROM courses c
JOIN enrollments e
     ON c.course_id = e.course_id
GROUP BY c.course_id, c.course_name
HAVING COUNT(e.course_id) > 5
ORDER BY enrollment_count DESC;

-- B4. Calculate each student's average non-null score, rounded to 1 decimal.
SELECT s.first_name || ' ' || s.last_name AS full_name,
       ROUND(AVG(e.score), 1) AS average_score
FROM students s
JOIN enrollments e
     ON s.student_id = e.student_id
WHERE e.score IS NOT NULL
GROUP BY s.student_id, s.first_name, s.last_name
ORDER BY average_score DESC;

-- B5. Display the maximum, minimum, and average GPA in one query.
SELECT MAX(gpa) AS maximum_gpa,
       MIN(gpa) AS minimum_gpa,
       ROUND(AVG(gpa), 2) AS average_gpa
FROM students;


-- ============================================================
-- SECTION C: JOINS
-- ============================================================

-- C1. Display each student's full name, course name, and grade.
SELECT s.first_name || ' ' || s.last_name AS full_name,
       c.course_name,
       e.grade
FROM students s
JOIN enrollments e
     ON s.student_id = e.student_id
JOIN courses c
     ON e.course_id = c.course_id
ORDER BY full_name, c.course_name;

-- C2. Display each course and the budget of its department.
SELECT c.course_name,
       d.budget
FROM courses c
LEFT JOIN departments d
       ON c.department = d.department_name
ORDER BY c.course_name;

-- C3. Display each employee and their manager's name.
SELECT e.first_name || ' ' || e.last_name AS employee_name,
       NVL(m.first_name || ' ' || m.last_name, 'No Manager') AS manager_name
FROM employees e
LEFT JOIN employees m
       ON e.manager_id = m.employee_id
ORDER BY employee_name;

-- C4. Display students who have never enrolled in a course.
SELECT s.first_name || ' ' || s.last_name AS full_name
FROM students s
LEFT JOIN enrollments e
       ON s.student_id = e.student_id
WHERE e.student_id IS NULL
ORDER BY full_name;

-- C5. Display each department, its manager, and the number of employees.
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
         m.last_name
ORDER BY d.department_name;


-- ============================================================
-- SECTION D: SUBQUERIES
-- ============================================================

-- D1. Display students enrolled in the course with course code CS202.
SELECT first_name || ' ' || last_name AS full_name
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
ORDER BY full_name;

-- D2. Display courses whose average score is above the overall average score.
SELECT c.course_name,
       AVG(e.score) AS average_score
FROM courses c
JOIN enrollments e
     ON c.course_id = e.course_id
GROUP BY c.course_id, c.course_name
HAVING AVG(e.score) > (
    SELECT AVG(e2.score)
    FROM enrollments e2
)
ORDER BY average_score DESC;

-- D3. Display employees whose salary is the highest within their own department.
SELECT e.first_name || ' ' || e.last_name AS employee_name,
       e.department,
       e.salary
FROM employees e
WHERE e.salary = (
    SELECT MAX(e2.salary)
    FROM employees e2
    WHERE e2.department = e.department
)
ORDER BY e.department, employee_name;

-- D4. Display courses that have never been enrolled in.
SELECT c.course_name
FROM courses c
WHERE c.course_id NOT IN (
    SELECT e.course_id
    FROM enrollments e
)
ORDER BY c.course_name;


-- ============================================================
-- SECTION E: DATA MANIPULATION AND VIEWS
-- ============================================================

-- E1. Add an advisor_id column to students and create a foreign key to employees.
ALTER TABLE students
ADD advisor_id NUMBER;

ALTER TABLE students
ADD CONSTRAINT fk_students_advisor
FOREIGN KEY (advisor_id)
REFERENCES employees(employee_id);

-- E2. Increase salaries of employees in the Engineering department by 5%.
UPDATE employees
SET salary = salary * 1.05
WHERE department = 'Engineering';

-- Verify the Engineering salary update.
SELECT first_name,
       last_name,
       department,
       salary
FROM employees
WHERE department = 'Engineering'
ORDER BY last_name, first_name;

-- E3. Delete enrollments where status is Active, grade is C, and score is below 73.
DELETE FROM enrollments
WHERE status = 'Active'
  AND grade = 'C'
  AND score < 73;

-- Verify that no matching enrollments remain.
SELECT *
FROM enrollments
WHERE status = 'Active'
  AND grade = 'C'
  AND score < 73;

-- E4. Create a view containing students with GPA >= 3.7.
CREATE OR REPLACE VIEW honor_roll AS
SELECT first_name || ' ' || last_name AS full_name,
       gpa,
       enrollment_date
FROM students
WHERE gpa >= 3.7
ORDER BY gpa DESC;

-- Display the honor roll.
SELECT *
FROM honor_roll;


-- ============================================================
-- SECTION F: BONUS
-- ============================================================

-- F1. Rank students by GPA within each enrollment date.
SELECT first_name || ' ' || last_name AS student_name,
       enrollment_date,
       gpa,
       RANK() OVER (
           PARTITION BY enrollment_date
           ORDER BY gpa DESC
       ) AS gpa_rank
FROM students
ORDER BY enrollment_date, gpa_rank;

-- End of Assignment 1
