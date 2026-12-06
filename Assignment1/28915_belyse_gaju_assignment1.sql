-- Author: GAJU Belyse
-- ID: 28915

--- Section A ---
-- A1: Pulls students with a GPA of 3.5 or higher, sorted from highest to lowest GPA.
-- (During testing, I temporarily included gpa in the output to confirm the descending order.)
SELECT first_name, last_name, email
FROM students
WHERE gpa >= 3.5
ORDER BY gpa DESC;

-- A2: Filters courses belonging to Computer Science that carry exactly 4 credits.
SELECT course_name, course_code, instructor
FROM courses
WHERE department = 'Computer Science' AND credits = 4;

-- A3: Combines first and last names and assigns an academic standing based on GPA thresholds.
SELECT first_name || ' ' || last_name AS student_name,
       CASE
           WHEN gpa >= 3.7 THEN 'Honors'
           WHEN gpa BETWEEN 3.0 AND 3.69 THEN 'Good'
           WHEN gpa < 3.0 THEN 'Probation'
       END AS standing
FROM students;

-- A4: Finds students whose email ends with email.com and who enrolled from January 1, 2024 onward, ordered by enrollment date.
SELECT first_name || ' ' || last_name AS student_name, enrollment_date
FROM students
WHERE email LIKE '%email.com'
  AND enrollment_date >= DATE '2024-01-01'
ORDER BY enrollment_date;


--- Section B ---
-- B1: Calculates average salary per department rounded to 2 decimal places.
-- Uses LEFT JOIN so every department still shows up even if it currently has no employees.
SELECT d.department_name, ROUND(AVG(e.salary), 2) AS average_salary
FROM departments d
LEFT JOIN employees e ON d.department_name = e.department
GROUP BY d.department_name
ORDER BY average_salary DESC;

-- B2: Counts enrollments per course, including courses with zero enrollments via LEFT JOIN.
SELECT c.course_name, COUNT(en.enrollment_id) AS students_enrolled
FROM courses c
LEFT JOIN enrollments en ON c.course_id = en.course_id
GROUP BY c.course_name
ORDER BY students_enrolled DESC;

-- B3: Same enrollment count as B2, filtered with HAVING to keep only courses with more than 5 enrollments.
SELECT c.course_name, COUNT(en.enrollment_id) AS students_enrolled
FROM courses c
LEFT JOIN enrollments en ON c.course_id = en.course_id
GROUP BY c.course_name
HAVING COUNT(en.enrollment_id) > 5
ORDER BY students_enrolled DESC;

-- B4: Computes each student's average score rounded to 1 decimal place, excluding null averages.
SELECT s.first_name || ' ' || s.last_name AS full_name,
       ROUND(AVG(en.score), 1) AS average_score
FROM students s
JOIN enrollments en ON s.student_id = en.student_id
GROUP BY s.first_name || ' ' || s.last_name
HAVING ROUND(AVG(en.score), 1) IS NOT NULL;

-- B5: Shows lowest, highest, and average scores per student using LEFT JOIN so students without enrollments aren't dropped.
SELECT s.first_name || ' ' || s.last_name AS full_name,
       MIN(en.score) AS lowest,
       MAX(en.score) AS highest,
       ROUND(AVG(en.score), 1) AS average_score
FROM students s
LEFT JOIN enrollments en ON s.student_id = en.student_id
GROUP BY s.first_name || ' ' || s.last_name;


--- Section C ---
-- C1: Joins enrollments, courses, and students to display each student's full name, course name, and grade.
SELECT s.first_name || ' ' || s.last_name AS full_name, c.course_name, en.grade
FROM enrollments en
JOIN courses c ON c.course_id = en.course_id
JOIN students s ON s.student_id = en.student_id;

-- C2: Lists each course alongside its department budget using a LEFT JOIN.
SELECT c.course_name, d.budget AS department_budget
FROM courses c
LEFT JOIN departments d ON c.department = d.department_name;

-- C3: Self-joins employees to pair each employee with their manager's name.
-- NULLIF turns a single space (from concatenating two NULL names) into NULL so NVL cleanly returns 'No Manager'.
SELECT e1.first_name || ' ' || e1.last_name AS employee_name,
       NVL(NULLIF(e2.first_name || ' ' || e2.last_name, ' '), 'No Manager') AS manager_name
FROM employees e1
LEFT JOIN employees e2 ON e1.manager_id = e2.employee_id;

-- C4: Finds students who do not have any enrollment records using a LEFT JOIN and IS NULL check.
SELECT s.first_name || ' ' || s.last_name AS full_name
FROM students s
LEFT JOIN enrollments en ON s.student_id = en.student_id
WHERE en.enrollment_id IS NULL;

-- C5: Shows each department, its manager's name, and the count of employees in that department.
SELECT d.department_name,
       e.first_name || ' ' || e.last_name AS manager_name,
       COUNT(e1.employee_id) AS nbr_of_employees
FROM departments d
LEFT JOIN employees e ON d.manager_id = e.employee_id
LEFT JOIN employees e1 ON d.department_name = e1.department
GROUP BY d.department_name, e.first_name || ' ' || e.last_name;


--- Section D ---
-- D1: Finds students enrolled in PL/SQL Programming using nested subqueries rather than hardcoding a course ID.
SELECT first_name || ' ' || last_name AS full_name
FROM students
WHERE student_id IN (
    SELECT student_id
    FROM enrollments
    WHERE course_id IN (
        SELECT course_id
        FROM courses
        WHERE course_name LIKE '%PL/SQL Programming%'
    )
);

-- D2: Correlated subquery returning courses whose average score is above the overall enrollment average.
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

-- D3: Returns the highest-paid employee(s) within each department by comparing salary to the department's max salary.
SELECT first_name || ' ' || last_name AS employee_name, department
FROM employees e1
WHERE salary = (
    SELECT MAX(salary)
    FROM employees e2
    WHERE e2.department = e1.department
);

-- D4: Finds courses that have no enrollments using NOT IN.
SELECT course_name
FROM courses
WHERE course_id NOT IN (
    SELECT course_id
    FROM enrollments
);


--- Section E ---
-- E1: Adds an advisor_id foreign key column to students referencing employees(employee_id).
ALTER TABLE students
ADD advisor_id NUMBER REFERENCES employees(employee_id);

-- E2: Gives employees in the Engineering department a 5% salary increase.
UPDATE employees
SET salary = salary * 1.05
WHERE department = 'Engineering';

-- E3: Preview matching active grade 'C' enrollments with score < 73 first, then delete them.
SELECT *
FROM enrollments
WHERE status = 'Active'
  AND grade = 'C'
  AND score < 73;

DELETE FROM enrollments
WHERE status = 'Active'
  AND grade = 'C'
  AND score < 73;

-- E4: Creates an honor_roll view for students with GPA >= 3.7 and queries it.
CREATE VIEW honor_roll AS
SELECT first_name || ' ' || last_name AS full_name, gpa, enrollment_date
FROM students
WHERE gpa >= 3.7
ORDER BY gpa DESC;

SELECT *
FROM honor_roll;


--- Section F ---
-- F1: Ranks students by GPA within each enrollment_date cohort (highest GPA gets rank 1).
SELECT first_name || ' ' || last_name AS full_name, enrollment_date, gpa,
       RANK() OVER (PARTITION BY enrollment_date ORDER BY gpa DESC) AS student_rank
FROM students;