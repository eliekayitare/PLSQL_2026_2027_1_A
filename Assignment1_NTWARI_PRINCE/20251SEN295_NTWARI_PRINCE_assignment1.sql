-- 20251SEN295 - NTWARI PRINCE - Assignment 1 SQL
-- INSY 8311: Database Development with PL/SQL
-- Run against the supplied XEPDB1 assignment schema.

-- SECTION A: Filtering, Sorting, and Expressions

-- A1: List students with a GPA of 3.5 or higher, highest GPA first.
-- A1: Select the requested student details and filter by GPA.
SELECT first_name,
       last_name,
       email
FROM students
WHERE gpa >= 3.5
ORDER BY gpa DESC;

-- A2: Find four-credit courses offered by Computer Science.
-- A2: Apply both the department and credit conditions.
SELECT course_name,
       course_code,
       instructor
FROM courses
WHERE department = 'Computer Science'
  AND credits = 4;

-- A3: Classify every student as Honors, Good, or Probation with CASE.
-- A3: Build a standing label from each student's GPA.
SELECT first_name,
       last_name,
       CASE
           WHEN gpa >= 3.7 THEN 'Honors'
           WHEN gpa >= 3.0 THEN 'Good'
           ELSE 'Probation'
       END AS standing
FROM students;

-- A4: Show students using the email.com domain who enrolled from 1-Jan-2024 onward.
-- A4: Filter the email domain and the STUDENTS.enrollment_date column.
SELECT first_name,
       last_name,
       enrollment_date
FROM students
WHERE email LIKE '%@email.com'
  AND enrollment_date >= DATE '2024-01-01'
ORDER BY enrollment_date;

-- SECTION B: Aggregation and Grouping

-- B1: Calculate the average salary for each department and sort from highest to lowest.
-- B1: Join departments to employees, calculate each department average,
-- keep two decimal places, and sort by the calculated value.
SELECT d.department_name,
       ROUND(AVG(e.salary), 2) AS average_salary
FROM departments d
LEFT JOIN employees e
  ON e.department = d.department_name
GROUP BY d.department_name
ORDER BY average_salary DESC;

-- B2: Count students in every course, including courses with no enrollments.
-- B2: Use LEFT JOIN so a course still appears when its enrollment count is zero.
SELECT c.course_name,
       COUNT(e.student_id) AS enrollment_count
FROM courses c
LEFT JOIN enrollments e
  ON e.course_id = c.course_id
GROUP BY c.course_name
ORDER BY enrollment_count DESC;

-- B3: Display only courses that have more than five enrollments.
-- B3: Group enrollments by course and use HAVING to filter the groups.
SELECT c.course_name,
       COUNT(e.student_id) AS enrollment_count
FROM courses c
JOIN enrollments e
  ON e.course_id = c.course_id
GROUP BY c.course_name
HAVING COUNT(e.student_id) > 5;

-- B4: Find each student's average score when at least one non-NULL score exists.
-- B4: Average scores per student and use HAVING to exclude students
-- whose enrollment scores are all NULL.
SELECT s.first_name || ' ' || s.last_name AS full_name,
       ROUND(AVG(e.score), 1) AS average_score
FROM students s
JOIN enrollments e
  ON e.student_id = s.student_id
GROUP BY s.student_id, s.first_name, s.last_name
HAVING COUNT(e.score) > 0;

-- B5: Return highest, lowest, and average GPA in one result.
-- B5: Apply three aggregate functions to the STUDENTS GPA column.
SELECT MAX(gpa) AS highest_gpa,
       MIN(gpa) AS lowest_gpa,
       ROUND(AVG(gpa), 2) AS average_gpa
FROM students;

-- SECTION C: Joins

-- C1: List each enrollment with student full name, course name, and grade.
-- C1: Connect each enrollment to its student and course using INNER JOIN.
SELECT s.first_name || ' ' || s.last_name AS full_name,
       c.course_name,
       e.grade
FROM enrollments e
INNER JOIN students s
  ON e.student_id = s.student_id
INNER JOIN courses c
  ON e.course_id = c.course_id;

-- C2: Show every course together with the budget of its department.
-- C2: LEFT JOIN keeps all courses even when the department budget is missing.
SELECT c.course_name,
       d.budget
FROM courses c
LEFT JOIN departments d
  ON c.department = d.department_name;

-- C3: Display every employee beside the name of the employee who manages them.
-- C3: Join EMPLOYEES to itself through manager_id and employee_id.
SELECT e.first_name || ' ' || e.last_name AS employee_name,
       NVL(m.first_name || ' ' || m.last_name, 'No Manager') AS manager_name
FROM employees e
LEFT JOIN employees m
  ON e.manager_id = m.employee_id;

-- C4: Find students who have no enrollment records.
-- C4: Use a LEFT JOIN and select rows where the enrollment side is missing.
SELECT s.first_name || ' ' || s.last_name AS full_name
FROM students s
LEFT JOIN enrollments e
  ON s.student_id = e.student_id
WHERE e.student_id IS NULL;

-- C5: Show each department, its manager, and the number of employees in it.
-- C5: Join the department to its manager and separately count employees
-- assigned to the same department name.
SELECT d.department_name,
       m.first_name || ' ' || m.last_name AS manager_name,
       COUNT(e.employee_id) AS total_employees
FROM departments d
JOIN employees m
  ON d.manager_id = m.employee_id
LEFT JOIN employees e
  ON d.department_name = e.department
GROUP BY d.department_name, m.first_name, m.last_name;

-- SECTION D: Subqueries

-- D1: Find students who are enrolled in PL/SQL Programming (CS202) without using a join.
-- D1: First identify CS202, then find its enrollment student IDs,
-- and finally return the matching student names.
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
);

-- D2: Find courses whose average enrollment score is above the overall average.
-- D2: The inner AVG for each course is correlated to the current course.
SELECT c.course_id,
       c.course_name
FROM courses c
WHERE (
    SELECT AVG(e.score)
    FROM enrollments e
    WHERE e.course_id = c.course_id
) > (
    SELECT AVG(score)
    FROM enrollments
);

-- D3: Find employees who have the maximum salary in their own department.
-- D3: Compare each employee salary with the maximum salary for that department.
SELECT e.first_name,
       e.last_name
FROM employees e
WHERE e.salary = (
    SELECT MAX(e2.salary)
    FROM employees e2
    WHERE e2.department = e.department
);

-- D4: List courses that do not appear in the enrollments table, using IN with a subquery.
-- D4: Build the set difference of course IDs and place it inside IN.
SELECT c.course_name
FROM courses c
WHERE c.course_id IN (
    SELECT course_id FROM courses
    MINUS
    SELECT course_id FROM enrollments
);

-- SECTION E: Data Definition and Manipulation

-- E1: Add advisor_id to STUDENTS and reference EMPLOYEES(employee_id).
-- E1: Add the advisor foreign-key column required by the assignment.
ALTER TABLE students
ADD advisor_id NUMBER
    CONSTRAINT fk_students_advisor
    REFERENCES employees(employee_id);

-- E2: Increase the salary of Engineering employees by 5 percent.
-- E2: Multiply the current salary by 1.05 for Engineering employees only.
UPDATE employees
SET salary = salary * 1.05
WHERE department = 'Engineering';

COMMIT;

-- E3: Preview and then delete Active/C/score-below-73 enrollments.
-- E3: Preview the rows first so the deletion criteria can be checked.
SELECT *
FROM enrollments
WHERE status = 'Active'
  AND grade = 'C'
  AND score < 73;

-- E3: Delete exactly the rows that matched the preview query.
DELETE FROM enrollments
WHERE status = 'Active'
  AND grade = 'C'
  AND score < 73;

COMMIT;

-- E4: Create the honor_roll view and then query it in GPA order.
-- E4: Create a reusable view for students with GPA 3.7 or above.
CREATE OR REPLACE VIEW honor_roll AS
SELECT first_name || ' ' || last_name AS full_name,
       gpa,
       enrollment_date
FROM students
WHERE gpa >= 3.7;

-- E4: Display the view with the requested descending GPA order.
SELECT *
FROM honor_roll
ORDER BY gpa DESC;

-- SECTION F: Bonus Window Function

-- F1: Rank students by GPA inside each enrollment-date cohort.
-- F1: Partition students by enrollment date and rank GPA from high to low.
SELECT first_name || ' ' || last_name AS student_name,
       enrollment_date,
       gpa,
       RANK() OVER (
           PARTITION BY enrollment_date
           ORDER BY gpa DESC
       ) AS rank
FROM students;

