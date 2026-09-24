-- SECTION A: Filtering, Sorting, and Expressions

-- A1: Students with GPA 3.5 or higher, highest GPA first.
SELECT first_name, last_name, email
FROM students
WHERE gpa >= 3.5
ORDER BY gpa DESC;

-- A2: Four-credit courses in Computer Science.
SELECT course_name, course_code, instructor
FROM courses
WHERE department = 'Computer Science'
  AND credits = 4;

-- A3: Classify each student's standing from the GPA.
SELECT first_name,
       last_name,
       CASE
           WHEN gpa >= 3.7 THEN 'Honors'
           WHEN gpa >= 3.0 THEN 'Good'
           ELSE 'Probation'
       END AS standing
FROM students;

-- A4: Students using email.com who enrolled from 1 January 2024.
SELECT first_name, last_name, enrollment_date
FROM students
WHERE email LIKE '%@email.com'
  AND enrollment_date >= DATE '2024-01-01'
ORDER BY enrollment_date;

-- SECTION B: Aggregation and Grouping

-- B1: Average salary for each department.
SELECT d.department_name,
       ROUND(AVG(e.salary), 2) AS average_salary
FROM departments d
JOIN employees e ON e.department = d.department_name
GROUP BY d.department_name
ORDER BY average_salary DESC;

-- B2: Count enrollments for every course, including courses with none.
SELECT c.course_name,
       COUNT(e.student_id) AS enrollment_count
FROM courses c
LEFT JOIN enrollments e ON e.course_id = c.course_id
GROUP BY c.course_id, c.course_name
ORDER BY enrollment_count DESC;

-- B3: Courses with more than five enrollments.
SELECT c.course_name,
       COUNT(e.student_id) AS enrollment_count
FROM courses c
JOIN enrollments e ON e.course_id = c.course_id
GROUP BY c.course_id, c.course_name
HAVING COUNT(e.student_id) > 5
ORDER BY enrollment_count DESC;

-- B4: Average score for students with at least one score.
SELECT s.first_name || ' ' || s.last_name AS full_name,
       ROUND(AVG(e.score), 1) AS average_score
FROM students s
JOIN enrollments e ON e.student_id = s.student_id
GROUP BY s.student_id, s.first_name, s.last_name
HAVING COUNT(e.score) > 0;

-- B5: Highest, lowest, and average GPA.
SELECT MAX(gpa) AS highest_gpa,
       MIN(gpa) AS lowest_gpa,
       ROUND(AVG(gpa), 2) AS average_gpa
FROM students;

-- SECTION C: Joins

-- C1: Show each enrollment with the student name, course, and grade.
SELECT s.first_name || ' ' || s.last_name AS student_name,
       c.course_name,
       e.grade
FROM enrollments e
JOIN students s ON s.student_id = e.student_id
JOIN courses c ON c.course_id = e.course_id;

-- C2: Show every course and its department budget.
SELECT c.course_name,
       d.budget
FROM courses c
LEFT JOIN departments d ON d.department_name = c.department;

-- C3: Show each employee and manager using a self-join.
SELECT e.first_name || ' ' || e.last_name AS employee_name,
       NVL(m.first_name || ' ' || m.last_name, 'No Manager') AS manager_name
FROM employees e
LEFT JOIN employees m ON m.employee_id = e.manager_id;

-- C4: Students without any enrollment.
SELECT s.first_name || ' ' || s.last_name AS student_name
FROM students s
LEFT JOIN enrollments e ON e.student_id = s.student_id
WHERE e.student_id IS NULL;

-- C5: Department manager and employee count.
SELECT d.department_name,
       m.first_name || ' ' || m.last_name AS manager_name,
       COUNT(e.employee_id) AS employee_count
FROM departments d
LEFT JOIN employees m ON m.employee_id = d.manager_id
LEFT JOIN employees e ON e.department = d.department_name
GROUP BY d.department_name, m.first_name, m.last_name;

-- SECTION D: Subqueries

-- D1: Students enrolled in PL/SQL Programming (CS202).
SELECT first_name || ' ' || last_name AS student_name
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

-- D2: Courses above the overall enrollment-score average.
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

-- D3: Highest-paid employee or employees in each department.
SELECT e.first_name || ' ' || e.last_name AS employee_name,
       e.department,
       e.salary
FROM employees e
WHERE e.salary = (
    SELECT MAX(peer.salary)
    FROM employees peer
    WHERE peer.department = e.department
);

-- D4: Courses with no enrollment records.
SELECT course_name
FROM courses
WHERE course_id NOT IN (
    SELECT e.course_id
    FROM enrollments e
);

-- SECTION E: Data Definition and Manipulation

-- E1: Add advisor_id and link it to EMPLOYEES.
ALTER TABLE students
ADD advisor_id NUMBER REFERENCES employees(employee_id);

-- E2: Increase Engineering salaries by 5%.
UPDATE employees
SET salary = salary * 1.05
WHERE department = 'Engineering';

-- E3: Check the rows before deleting them.
SELECT *
FROM enrollments
WHERE status = 'Active'
  AND grade = 'C'
  AND score < 73;

-- E3: Delete active C grades below 73.
DELETE FROM enrollments
WHERE status = 'Active'
  AND grade = 'C'
  AND score < 73;

-- E4: Create the honor roll view.
CREATE OR REPLACE VIEW honor_roll AS
SELECT full_name,
     gpa,
     enrollment_date
FROM (
  SELECT first_name || ' ' || last_name AS full_name,
       gpa,
       enrollment_date
  FROM students
  WHERE gpa >= 3.7
  ORDER BY gpa DESC
);

-- E4: Check the view.
SELECT *
FROM honor_roll;

-- Save the changes after reviewing the results.
COMMIT;

-- SECTION F: Bonus

-- F1: Rank students within each enrollment-date cohort.
SELECT first_name || ' ' || last_name AS student_name,
       enrollment_date,
       gpa,
       RANK() OVER (
           PARTITION BY enrollment_date
           ORDER BY gpa DESC
       ) AS gpa_rank
FROM students;