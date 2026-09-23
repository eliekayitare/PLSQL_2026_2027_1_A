-- INSY 8311 – Database Development with PL/SQL
-- Assignment 1: SQL Mastery
-- Student: Mutangana Benoni
-- Student ID: 20252SEN412

-- 
-- SECTION A: FILTERING, SORTING, AND EXPRESSIONS
-- ~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~

-- A1. List first name, last name, and email for students with GPA >= 3.5,
-- ordered from highest GPA to lowest GPA.
SELECT first_name,
       last_name,
       email
FROM students
WHERE gpa >= 3.5
ORDER BY gpa DESC;

-- A2. List Computer Science courses carrying 4 credits, showing
-- course name, course code, and instructor.
SELECT course_name,
       course_code,
       instructor
FROM courses
WHERE department = 'Computer Science'
  AND credits = 4;

-- A3. Use CASE to classify every student according to GPA.
SELECT first_name || ' ' || last_name AS student_name,
       CASE
           WHEN gpa >= 3.7 THEN 'Honors'
           WHEN gpa >= 3.0 THEN 'Good'
           ELSE 'Probation'
       END AS standing
FROM students;

-- A4. List students whose email domain is email.com and whose STUDENTS
-- enrollment_date is on or after 1-Jan-2024.
SELECT first_name || ' ' || last_name AS student_name,
       enrollment_date
FROM students
WHERE LOWER(email) LIKE '%@email.com'
  AND enrollment_date >= DATE '2024-01-01'
ORDER BY enrollment_date;


-- SECTION B: AGGREGATION AND GROUPING


-- B1. Showing each department and the average salary of its employees,
-- rounded to two decimal places, ordered by average salary descending.
SELECT d.department_name,
       ROUND(AVG(e.salary), 2) AS average_salary
FROM departments d
LEFT JOIN employees e
       ON e.department = d.department_name
GROUP BY d.department_name
ORDER BY average_salary DESC;

-- B2. Showing every course and the number of enrollments, including
-- courses with zero enrollments.
SELECT c.course_name,
       COUNT(e.course_id) AS enrollment_count
FROM courses c
LEFT JOIN enrollments e
       ON e.course_id = c.course_id
GROUP BY c.course_id, c.course_name
ORDER BY enrollment_count DESC;

-- B3. Use of HAVING to list courses with more than five enrollments.
SELECT c.course_name,
       COUNT(e.course_id) AS enrollment_count
FROM courses c
JOIN enrollments e
     ON e.course_id = c.course_id
GROUP BY c.course_id, c.course_name
HAVING COUNT(e.course_id) > 5;

-- B4. Showing each student's full name and average score across enrollments,
-- including only students having at least one non-NULL score.
SELECT s.first_name || ' ' || s.last_name AS student_name,
       ROUND(AVG(e.score), 1) AS average_score
FROM students s
JOIN enrollments e
     ON e.student_id = s.student_id
WHERE e.score IS NOT NULL
GROUP BY s.student_id, s.first_name, s.last_name;

-- B5. Find highest, lowest, and average GPA in one query.
SELECT MAX(gpa) AS highest_gpa,
       MIN(gpa) AS lowest_gpa,
       ROUND(AVG(gpa), 2) AS average_gpa
FROM students;


-- SECTION C: JOINS


-- C1. Listing every enrollment with student full name, course name, and grade
-- using an inner join across STUDENTS, ENROLLMENTS, and COURSES.
SELECT s.first_name || ' ' || s.last_name AS student_name,
       c.course_name,
       e.grade
FROM students s
INNER JOIN enrollments e
        ON e.student_id = s.student_id
INNER JOIN courses c
        ON c.course_id = e.course_id;

-- C2. Listing every course with the budget of its matching department.
-- LEFT JOIN keeps courses even when no matching department exists.
SELECT c.course_name,
       d.budget
FROM courses c
LEFT JOIN departments d
       ON d.department_name = c.department;

-- C3. Self-join EMPLOYEES to show employee name beside manager name.
-- Employees without managers are shown as 'No Manager'.
SELECT e.first_name || ' ' || e.last_name AS employee_name,
       NVL(m.first_name || ' ' || m.last_name, 'No Manager') AS manager_name
FROM employees e
LEFT JOIN employees m
       ON m.employee_id = e.manager_id;

-- C4. Finding students with no enrollments using a JOIN and missing-side filter.
SELECT s.first_name || ' ' || s.last_name AS student_name
FROM students s
LEFT JOIN enrollments e
       ON e.student_id = s.student_id
WHERE e.student_id IS NULL;

-- C5. Showing every department, its manager's name, and employee count.
SELECT d.department_name,
       NVL(m.first_name || ' ' || m.last_name, 'No Manager') AS manager_name,
       COUNT(e.employee_id) AS employee_count
FROM departments d
LEFT JOIN employees m
       ON m.employee_id = d.manager_id
LEFT JOIN employees e
       ON e.department = d.department_name
GROUP BY d.department_name,
         m.first_name,
         m.last_name
ORDER BY d.department_name;


-- SECTION D: SUBQUERIES


-- D1. Using a subquery (not a join) to list students enrolled in
-- PL/SQL Programming (course code CS202).
SELECT s.first_name || ' ' || s.last_name AS student_name
FROM students s
WHERE s.student_id IN (
    SELECT e.student_id
    FROM enrollments e
    WHERE e.course_id = (
        SELECT c.course_id
        FROM courses c
        WHERE c.course_code = 'CS202'
    )
);

-- D2. Use a correlated subquery to list courses whose average score is
-- above the overall average score across all enrollments.
SELECT c.course_name
FROM courses c
WHERE (
    SELECT AVG(e1.score)
    FROM enrollments e1
    WHERE e1.course_id = c.course_id
) > (
    SELECT AVG(e2.score)
    FROM enrollments e2
    WHERE e2.score IS NOT NULL
);

-- D3. Correlated subquery: employee salary equals the maximum salary
-- among employees in the same department.
SELECT e.first_name || ' ' || e.last_name AS employee_name,
       e.department,
       e.salary
FROM employees e
WHERE e.salary = (
    SELECT MAX(e2.salary)
    FROM employees e2
    WHERE e2.department = e.department
);

-- D4. Use IN with a subquery to list courses that have never had
-- an enrollment.
SELECT c.course_name
FROM courses c
WHERE c.course_id IN (
    SELECT c2.course_id
    FROM courses c2
    MINUS
    SELECT e.course_id
    FROM enrollments e
);


-- SECTION E: DATA DEFINITION AND MANIPULATION


-- E1. Adding advisor_id to STUDENTS and create a foreign-key reference
-- to EMPLOYEES(employee_id).
ALTER TABLE students
ADD advisor_id NUMBER;

ALTER TABLE students
ADD CONSTRAINT fk_students_advisor
FOREIGN KEY (advisor_id)
REFERENCES employees(employee_id);

-- E2. Increase salaries by 5% for employees in Engineering.
UPDATE employees
SET salary = salary * 1.05
WHERE department = 'Engineering';

-- E3. First preview the rows that the DELETE will affect.
SELECT *
FROM enrollments
WHERE status = 'Active'
  AND grade = 'C'
  AND score < 73;

-- E3. Delete exactly the rows confirmed by the SELECT above.
DELETE FROM enrollments
WHERE status = 'Active'
  AND grade = 'C'
  AND score < 73;

-- E4. Creating the honor_roll view for students with GPA >= 3.7.
-- Note: Oracle view definitions do not reliably preserve ORDER BY for a
-- plain view, so the required ordering is applied in the checking SELECT.
CREATE OR REPLACE VIEW honor_roll AS
SELECT first_name || ' ' || last_name AS full_name,
       gpa,
       enrollment_date
FROM students
WHERE gpa >= 3.7;

-- E4. Check the honor_roll view ordered by GPA descending.
SELECT *
FROM honor_roll
ORDER BY gpa DESC;


-- SECTION F: BONUS

-- F1. Rank students by GPA within each distinct enrollment_date cohort.
SELECT first_name || ' ' || last_name AS student_name,
       enrollment_date,
       gpa,
       RANK() OVER (
           PARTITION BY enrollment_date
           ORDER BY gpa DESC
       ) AS gpa_rank
FROM students
ORDER BY enrollment_date, gpa_rank, student_name;

-- ++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++
-- END OF ASSIGNMENT 1
-- ~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~
