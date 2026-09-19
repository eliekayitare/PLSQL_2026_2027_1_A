-- A1: Select students whose GPA is 3.5 or higher
-- and order them from the highest GPA to the lowest GPA.
SELECT first_name,
       last_name,
       email
FROM students
WHERE gpa >= 3.5
ORDER BY gpa DESC;

-- A2: Select 4-credit courses offered by the Computer Science department.
SELECT course_name,
       course_code,
       instructor
FROM courses
WHERE department = 'Computer Science'
  AND credits = 4;
  
-- A3: Use CASE to classify each student's academic standing
-- according to the GPA requirements in the assignment.
SELECT first_name || ' ' || last_name AS name,
       CASE
           WHEN gpa >= 3.7 THEN 'Honors'
           WHEN gpa >= 3.0 THEN 'Good'
           WHEN gpa < 3.0 THEN 'Probation'
       END AS standing
FROM students;

-- A4: Select students whose email ends with @email.com
-- and whose student enrollment date is on or after 1-JAN-2024.
SELECT first_name || ' ' || last_name AS name,
       enrollment_date
FROM students
WHERE email LIKE '%@email.com'
  AND enrollment_date >= DATE '2024-01-01'
ORDER BY enrollment_date;

-- B1: Calculate the average employee salary for each department
-- and round the result to two decimal places.
SELECT department,
       ROUND(AVG(salary), 2) AS average_salary
FROM employees
GROUP BY department
ORDER BY average_salary DESC;

-- B2: Count the number of enrollment records for every course.
-- LEFT JOIN ensures courses with zero enrollments are also displayed.
SELECT c.course_name,
       COUNT(e.student_id) AS enrollment_count
FROM courses c
LEFT JOIN enrollments e
       ON c.course_id = e.course_id
GROUP BY c.course_id, c.course_name
ORDER BY enrollment_count DESC;

-- B3: Group enrollments by course and use HAVING
-- to keep only courses with more than five enrollments.
SELECT c.course_name,
       COUNT(e.student_id) AS enrollment_count
FROM courses c
JOIN enrollments e
     ON c.course_id = e.course_id
GROUP BY c.course_id, c.course_name
HAVING COUNT(e.student_id) > 5;

-- B4: Calculate each student's average enrollment score.
-- Students without any non-NULL score are excluded.
SELECT s.first_name || ' ' || s.last_name AS name,
       ROUND(AVG(e.score), 1) AS average_score
FROM students s
JOIN enrollments e
     ON s.student_id = e.student_id
GROUP BY s.student_id, s.first_name, s.last_name
HAVING COUNT(e.score) > 0;

-- B5: Calculate the highest, lowest, and average GPA
-- for all students in one query.
SELECT MAX(gpa) AS highest_gpa,
       MIN(gpa) AS lowest_gpa,
       AVG(gpa) AS average_gpa
FROM students;


-- C1: Join STUDENTS, ENROLLMENTS, and COURSES
-- to show every student's full name, course name, and grade.
SELECT s.first_name || ' ' || s.last_name AS student_name,
       c.course_name,
       e.grade
FROM students s
INNER JOIN enrollments e
        ON s.student_id = e.student_id
INNER JOIN courses c
        ON e.course_id = c.course_id;
        

-- C2: Join COURSES to DEPARTMENTS using the department name.
-- LEFT JOIN keeps courses even when no matching department exists.
SELECT c.course_name,
       c.course_code,
       d.budget
FROM courses c
LEFT JOIN departments d
       ON c.department = d.department_name;

-- C3: Use a self-join on EMPLOYEES to display
-- each employee beside their manager.
SELECT e.first_name || ' ' || e.last_name AS employee_name,
       NVL(m.first_name || ' ' || m.last_name, 'No Manager') AS manager_name
FROM employees e
LEFT JOIN employees m
       ON e.manager_id = m.employee_id;
       
       
-- C4: Use a LEFT JOIN to find students who have
-- no matching enrollment record.
SELECT s.first_name || ' ' || s.last_name AS student_name
FROM students s
LEFT JOIN enrollments e
       ON s.student_id = e.student_id
WHERE e.student_id IS NULL;



-- C5: Show every department, its manager, and the number
-- of employees belonging to that department.
SELECT d.department_name,
       NVL(m.first_name || ' ' || m.last_name, 'No Manager') AS manager_name,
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
ORDER BY d.department_id;


-- D1: Find students enrolled in PL/SQL Programming.
-- The course is identified using its course code CS202.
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

-- D2: Find courses whose average enrollment score
-- is greater than the overall average score.
SELECT c.course_name
FROM courses c
WHERE (
    SELECT AVG(e1.score)
    FROM enrollments e1
    WHERE e1.course_id = c.course_id
) > (
    SELECT AVG(e2.score)
    FROM enrollments e2
);

-- D3: Find employees whose salary equals the maximum salary
-- within their own department.
SELECT first_name || ' ' || last_name AS employee_name,
       department,
       salary
FROM employees e
WHERE salary = (
    SELECT MAX(e2.salary)
    FROM employees e2
    WHERE e2.department = e.department
);


-- D4: Find courses whose course_id does not appear
-- among the course IDs in ENROLLMENTS.
SELECT course_name
FROM courses
WHERE course_id NOT IN (
    SELECT course_id
    FROM enrollments
);



-- E1: Add advisor_id to STUDENTS and create a foreign-key
-- relationship to EMPLOYEES.employee_id.
ALTER TABLE students
ADD advisor_id NUMBER;

ALTER TABLE students
ADD CONSTRAINT fk_students_advisor
FOREIGN KEY (advisor_id)
REFERENCES employees(employee_id);

-- E3: First identify active enrollments with grade C
-- and a score below 73 before deleting them.
SELECT enrollment_id,
       student_id,
       course_id,
       grade,
       score,
       status
FROM enrollments
WHERE status = 'Active'
  AND grade = 'C'
  AND score < 73;
  
  -- E3: Delete active enrollments with grade C
-- and a score below 73.
DELETE FROM enrollments
WHERE status = 'Active'
  AND grade = 'C'
  AND score < 73;
  
  
-- E4: Create a view containing students with GPA 3.7 or above.
CREATE OR REPLACE VIEW honor_roll AS
SELECT first_name || ' ' || last_name AS name,
       gpa,
       enrollment_date
FROM students
WHERE gpa >= 3.7;


-- E4: Display the honor roll ordered by GPA from highest to lowest.
SELECT *
FROM honor_roll
ORDER BY gpa DESC;


-- F1: Rank students by GPA within each enrollment-date cohort.
-- Students with the same GPA receive the same rank.
SELECT first_name || ' ' || last_name AS student_name,
       enrollment_date,
       gpa,
       RANK() OVER (
           PARTITION BY enrollment_date
           ORDER BY gpa DESC
       ) AS gpa_rank
FROM students
ORDER BY enrollment_date,
         gpa_rank;