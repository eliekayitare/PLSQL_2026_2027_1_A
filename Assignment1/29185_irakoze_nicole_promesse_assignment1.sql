--===============================
--SECTION A: Filtering, Sorting, and Expressions
--================================

-- A1: Selects students with a GPA of 3.5 or higher and displays their names and email addresses from highest to lowest GPA.

SELECT first_name, last_name, email
FROM students
WHERE gpa >= 3.5
ORDER BY gpa DESC;

-- A2: select the courses name and code with computer science department and with 4 credit 

SELECT course_name, course_code, instructor
FROM courses
WHERE department = 'Computer Science'
  AND credits = 4;

  -- A3: Uses CASE to classify each student according to their GPA.

SELECT first_name,
       last_name,
       CASE
           WHEN gpa >= 3.7 THEN 'Honors'
           WHEN gpa >= 3.0 THEN 'Good'
           ELSE 'Probation'
       END AS standing
FROM students;


-- A4: Selects students using the email.com domain who enrolled on or after January 1, 2024, ordered by enrollment date.

SELECT first_name,
       last_name,
       enrollment_date
FROM students
WHERE email LIKE '%@email.com'
  AND enrollment_date >= DATE '2024-01-01'
ORDER BY enrollment_date;

--===============================
-- SECTION B: Aggregation and Grouping
--===============================

-- B1: Shows each department and the average salary of its employees, rounded to two decimal places and ordered from highest to lowest.

SELECT department,
       ROUND(AVG(salary), 2) AS average_salary
FROM employees
GROUP BY department
ORDER BY average_salary DESC;


-- B2: Shows each course and the number of students enrolled, including courses that have no enrollments.

SELECT c.course_name,
       COUNT(e.student_id) AS enrollment_count
FROM courses c
LEFT JOIN enrollments e
    ON c.course_id = e.course_id
GROUP BY c.course_name
ORDER BY enrollment_count DESC;


-- B3: Shows courses that have more than five enrollments.

SELECT c.course_name,
       COUNT(e.student_id) AS enrollment_count
FROM courses c
JOIN enrollments e
    ON c.course_id = e.course_id
GROUP BY c.course_name
HAVING COUNT(e.student_id) > 5;


-- B4: Shows each student's full name and average score,including only students with at least one non-NULL score.

SELECT s.first_name || ' ' || s.last_name AS full_name,
       ROUND(AVG(e.score), 1) AS average_score
FROM students s
JOIN enrollments e
    ON s.student_id = e.student_id
GROUP BY s.first_name, s.last_name
HAVING COUNT(e.score) > 0;


-- B5: Shows the highest, lowest, and average GPA of all students.

SELECT MAX(gpa) AS highest_gpa,
       MIN(gpa) AS lowest_gpa,
       AVG(gpa) AS average_gpa
FROM students;



--=================
-- SECTION C: Joins
--=================

-- C1: Shows the student's full name, course name, and grade for each enrollment.

SELECT s.first_name || ' ' || s.last_name AS full_name,
       c.course_name,
       e.grade
FROM enrollments e
JOIN students s
    ON e.student_id = s.student_id
JOIN courses c
    ON e.course_id = c.course_id;


-- C2: Shows each course and the budget of its department Includes courses even if there is no matching department.

SELECT c.course_name,
       d.budget
FROM courses c
LEFT JOIN departments d
    ON c.department = d.department_name;


-- C3: Shows each employee and their manager Shows 'No Manager' for employees without a manager.

SELECT e.first_name || ' ' || e.last_name AS employee_name,
       COALESCE(m.first_name || ' ' || m.last_name, 'No Manager') AS manager_name
FROM employees e
LEFT JOIN employees m
    ON e.manager_id = m.employee_id;


-- C4: Shows students who do not have any enrollments.

SELECT s.first_name || ' ' || s.last_name AS full_name
FROM students s
LEFT JOIN enrollments e
    ON s.student_id = e.student_id
WHERE e.student_id IS NULL;


-- C5: Shows each department, its manager, and the number of employees in the department.

SELECT d.department_name,
       e.first_name || ' ' || e.last_name AS manager_name,
       COUNT(emp.employee_id) AS employee_count
FROM departments d
LEFT JOIN employees e
    ON d.manager_id = e.employee_id
LEFT JOIN employees emp
    ON d.department_name = emp.department
GROUP BY d.department_name,
         e.first_name,
         e.last_name;



 --=====================
-- SECTION D: Subqueries
--======================

-- D1: Shows the names of students who are enrolled in PL/SQL Programming (CS202).

SELECT first_name || ' ' || last_name AS full_name
FROM students
WHERE student_id IN (
    SELECT student_id
    FROM enrollments
    WHERE course_id = 'CS202'
);


-- D2: Shows courses whose average enrollment score is above the overall average score.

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


-- D3: Shows employees who have the highest salary in their own department.

SELECT first_name || ' ' || last_name AS full_name,
       salary,
       department
FROM employees e
WHERE salary = (
    SELECT MAX(salary)
    FROM employees
    WHERE department = e.department
);


-- D4: Shows courses that have never had an enrollment.

SELECT course_name
FROM courses
WHERE course_id NOT IN (
    SELECT course_id
    FROM enrollments
);


--===============================
-- SECTION E: Data Definition & Manipulation
--===============================

-- E1: Adds advisor_id to the students table and connects it to the employee_id in employees.

ALTER TABLE students
ADD advisor_id NUMBER;

ALTER TABLE students
ADD CONSTRAINT fk_student_advisor
FOREIGN KEY (advisor_id)
REFERENCES employees(employee_id);


-- E2: Increases the salary of employees in the Engineering department by 5%.

UPDATE employees
SET salary = salary * 1.05
WHERE department = 'Engineering';


-- E3: Shows the enrollments that will be deleted. These are active enrollments with a C grad and a score below 73.

SELECT *
FROM enrollments
WHERE status = 'Active'
  AND grade = 'C'
  AND score < 73;


-- E3: Deletes the active enrollments with a C grade and a score below 73.

DELETE FROM enrollments
WHERE status = 'Active'
  AND grade = 'C'
  AND score < 73;


-- E4: Creates a view showing students with a GPA of 3.7 or above, ordered from highest GPA to lowest.

CREATE VIEW honor_roll AS
SELECT first_name || ' ' || last_name AS full_name,
       gpa,
       enrollment_date
FROM students
WHERE gpa >= 3.7
ORDER BY gpa DESC;


-- E4: Checks the honor_roll view.

SELECT *
FROM honor_roll;


--===============================
-- SECTION F: Bonus 
--===============================

-- F1: Ranks students by GPA within their own enrollment cohort (each distinct enrollment_date is treated as a cohort).
--I used RANK() because it reflects how ties are typically handled in ranking systems
SELECT first_name || ' ' || last_name AS full_name,
       enrollment_date,
       gpa,
       RANK() OVER (PARTITION BY enrollment_date ORDER BY gpa DESC) AS cohort_rank
FROM students
ORDER BY enrollment_date, cohort_rank;