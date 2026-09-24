-- SECTION A

-- A1: Students with GPA >= 3.5, sorted highest GPA first.
SELECT first_name, last_name, email
FROM students
WHERE gpa >= 3.5
ORDER BY gpa DESC;

-- A2: Computer Science courses worth 4 credits.
SELECT course_name, course_code, instructor
FROM courses
WHERE department = 'Computer Science'
  AND credits = 4;

-- A3: Every student's name with an Honors/Good/Probation standing column.
SELECT first_name,
       last_name,
       CASE
           WHEN gpa >= 3.7 THEN 'Honors'
           WHEN gpa >= 3.0 THEN 'Good'
           ELSE 'Probation'
       END AS standing
FROM students;

-- A4: Students with an email.com address who enrolled on/after 1-JAN-2024.
SELECT first_name, last_name, enrollment_date
FROM students
WHERE email LIKE '%@email.com'
  AND enrollment_date >= DATE '2024-01-01'
ORDER BY enrollment_date ASC;


-- SECTION B

-- B1: Average salary per department, highest average first.
SELECT department, ROUND(AVG(salary), 2) AS avg_salary
FROM employees
GROUP BY department
ORDER BY avg_salary DESC;

-- B2: Course names with enrollment counts, including zero-enrollment courses.
SELECT c.course_name, COUNT(e.enrollment_id) AS enrollment_count
FROM courses c
LEFT JOIN enrollments e ON c.course_id = e.course_id
GROUP BY c.course_id, c.course_name
ORDER BY enrollment_count DESC;

-- B3: Courses with more than 5 enrollments, using HAVING.
SELECT c.course_name, COUNT(e.enrollment_id) AS enrollment_count
FROM courses c
JOIN enrollments e ON c.course_id = e.course_id
GROUP BY c.course_id, c.course_name
HAVING COUNT(e.enrollment_id) > 5
ORDER BY enrollment_count DESC;

-- B4: Each student's full name and average score (only students with a non-NULL score).
SELECT s.first_name || ' ' || s.last_name AS full_name,
       ROUND(AVG(e.score), 1) AS avg_score
FROM students s
JOIN enrollments e ON s.student_id = e.student_id
WHERE e.score IS NOT NULL
GROUP BY s.student_id, s.first_name, s.last_name
HAVING COUNT(e.score) >= 1;

-- B5: Highest, lowest, and average GPA across all students in one row.
SELECT MAX(gpa) AS highest_gpa,
       MIN(gpa) AS lowest_gpa,
       ROUND(AVG(gpa), 2) AS average_gpa
FROM students;


-- SECTION C

-- C1: Every enrollment showing student name, course name, and grade (inner joins).
SELECT s.first_name || ' ' || s.last_name AS full_name,
       c.course_name,
       e.grade
FROM enrollments e
JOIN students s ON e.student_id = s.student_id
JOIN courses c  ON e.course_id  = c.course_id;

-- C2: Every course with its department's budget (LEFT JOIN keeps unmatched courses).
SELECT c.course_name, d.budget
FROM courses c
LEFT JOIN departments d ON c.department = d.department_name;

-- C3: Employee name next to manager name, showing 'No Manager' when NULL.
SELECT e.first_name || ' ' || e.last_name AS employee_name,
       NVL(m.first_name || ' ' || m.last_name, 'No Manager') AS manager_name
FROM employees e
LEFT JOIN employees m ON e.manager_id = m.employee_id;

-- C4: Students with no enrollments (LEFT JOIN + filter for the missing side).
SELECT s.first_name, s.last_name
FROM students s
LEFT JOIN enrollments e ON s.student_id = e.student_id
WHERE e.enrollment_id IS NULL;

-- C5: Each department with its manager's name and employee count.
SELECT d.department_name,
       m.first_name || ' ' || m.last_name AS manager_name,
       COUNT(e.employee_id) AS employee_count
FROM departments d
LEFT JOIN employees m ON d.manager_id = m.employee_id
LEFT JOIN employees e ON e.department = d.department_name
GROUP BY d.department_id, d.department_name,
         m.first_name, m.last_name
ORDER BY d.department_name;


-- SECTION D

-- D1: Names of students enrolled in "PL/SQL Programming" (CS202) using a subquery.
SELECT first_name, last_name
FROM students
WHERE student_id IN (
    SELECT e.student_id
    FROM enrollments e
    JOIN courses c ON e.course_id = c.course_id
    WHERE c.course_code = 'CS202'
);

-- D2: Courses whose average score is above the overall average score (correlated subquery).
SELECT c.course_name
FROM courses c
WHERE (SELECT AVG(e.score)
       FROM enrollments e
       WHERE e.course_id = c.course_id) >
      (SELECT AVG(score) FROM enrollments);

-- D3: Employee(s) with the highest salary in their own department (correlated subquery).
SELECT e.first_name, e.last_name, e.department, e.salary
FROM employees e
WHERE e.salary = (
    SELECT MAX(e2.salary)
    FROM employees e2
    WHERE e2.department = e.department
);

-- D4: Courses that have never had a single enrollment (NOT IN subquery).
SELECT course_name
FROM courses
WHERE course_id NOT IN (
    SELECT course_id FROM enrollments
);


-- SECTION E

-- E1: Add advisor_id column to students, referencing employees.
ALTER TABLE students
ADD advisor_id NUMBER REFERENCES employees(employee_id);

-- E2: Give Engineering employees a 5% raise.
UPDATE employees
SET salary = salary * 1.05
WHERE department = 'Engineering';

-- E3a: Preview the rows that will be deleted.
SELECT *
FROM enrollments
WHERE status = 'Active'
  AND grade = 'C'
  AND score < 73;

-- E3b: Delete those rows.
DELETE FROM enrollments
WHERE status = 'Active'
  AND grade = 'C'
  AND score < 73;

-- E4a: Create the honor_roll view (GPA >= 3.7, ordered by GPA).
CREATE VIEW honor_roll AS
SELECT first_name || ' ' || last_name AS full_name,
       gpa,
       enrollment_date
FROM students
WHERE gpa >= 3.7
ORDER BY gpa DESC;

-- E4b: Check the view.
SELECT * FROM honor_roll;


-- SECTION F (BONUS)

-- F1: Rank students by GPA within each enrollment-date cohort.
SELECT first_name || ' ' || last_name AS student_name,
       enrollment_date,
       gpa,
       RANK() OVER (PARTITION BY enrollment_date ORDER BY gpa DESC) AS gpa_rank
FROM students
ORDER BY enrollment_date, gpa_rank;