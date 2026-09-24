

-- A1: Students with GPA of 3.5 or higher
SELECT
    first_name,
    last_name,
    email,
    gpa
FROM students
WHERE gpa >= 3.5
ORDER BY gpa DESC;


-- A2: Computer Science courses with 4 credits
SELECT course_name,
       course_code,
       instructor
FROM courses
WHERE department = 'Computer Science'
  AND credits = 4;
  
  
  -- A3: Classify every student's academic standing
SELECT first_name,
       last_name,
       gpa,
       CASE
           WHEN gpa >= 3.7 THEN 'Honors'
           WHEN gpa >= 3.0 THEN 'Good'
           ELSE 'Probation'
       END AS standing
FROM students;


-- A4: Students using email.com enrolled from 1-Jan-2024
SELECT first_name,
       last_name,
       enrollment_date
FROM students
WHERE email LIKE '%@email.com'
  AND enrollment_date >= DATE '2024-01-01'
ORDER BY enrollment_date;




-- B1: Average employee salary by department
SELECT department,
       ROUND(AVG(salary), 2) AS average_salary
FROM employees
GROUP BY department
ORDER BY average_salary DESC;

-- B2: Enrollment count for every course
SELECT c.course_name,
       COUNT(e.enrollment_id) AS enrollment_count
FROM courses c
LEFT JOIN enrollments e
       ON c.course_id = e.course_id
GROUP BY c.course_id, c.course_name
ORDER BY enrollment_count DESC;

-- B3: Courses with more than 5 enrollments
SELECT c.course_name,
       COUNT(e.enrollment_id) AS enrollment_count
FROM courses c
JOIN enrollments e
     ON c.course_id = e.course_id
GROUP BY c.course_id, c.course_name
HAVING COUNT(e.enrollment_id) > 5;

-- B4: Average score for students with at least one scored enrollment
SELECT s.first_name || ' ' || s.last_name AS full_name,
       ROUND(AVG(e.score), 1) AS average_score
FROM students s
JOIN enrollments e
     ON s.student_id = e.student_id
WHERE e.score IS NOT NULL
GROUP BY s.student_id, s.first_name, s.last_name;

-- B5: Highest, lowest and average GPA
SELECT MAX(gpa) AS highest_gpa,
       MIN(gpa) AS lowest_gpa,
       ROUND(AVG(gpa), 2) AS average_gpa
FROM students;




-- C1: Enrollment details using three-table inner join
SELECT s.first_name || ' ' || s.last_name AS student_name,
       c.course_name,
       e.grade
FROM enrollments e
JOIN students s
     ON e.student_id = s.student_id
JOIN courses c
     ON e.course_id = c.course_id;
     
     -- C2: Every course with its department budget
SELECT c.course_name,
       c.department,
       d.budget
FROM courses c
LEFT JOIN departments d
     ON c.department = d.department_name;
     
     -- C3: Employees and their managers using a self-join
SELECT e.first_name || ' ' || e.last_name AS employee_name,
       NVL(m.first_name || ' ' || m.last_name, 'No Manager') AS manager_name
FROM employees e
LEFT JOIN employees m
     ON e.manager_id = m.employee_id;
     
     -- C4: Students with no enrollments
SELECT s.first_name,
       s.last_name
FROM students s
LEFT JOIN enrollments e
     ON s.student_id = e.student_id
WHERE e.student_id IS NULL;

-- C5: Departments, managers and employee counts
SELECT d.department_name,
       e_manager.first_name || ' ' || e_manager.last_name AS manager_name,
       COUNT(e.employee_id) AS employee_count
FROM departments d
LEFT JOIN employees e_manager
       ON d.manager_id = e_manager.employee_id
LEFT JOIN employees e
       ON d.department_name = e.department
GROUP BY d.department_id,
         d.department_name,
         e_manager.first_name,
         e_manager.last_name;
         
         
         
         
         
-- D1: Students enrolled in PL/SQL Programming (CS202)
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

-- D2: Courses whose average score is above the overall average score

SELECT c.course_name,
       (
           SELECT AVG(e1.score)
           FROM enrollments e1
           WHERE e1.course_id = c.course_id
       ) AS average_score
FROM courses c
WHERE (
          SELECT AVG(e2.score)
          FROM enrollments e2
          WHERE e2.course_id = c.course_id
      ) > (
          SELECT AVG(e3.score)
          FROM enrollments e3
      );
      
      -- D3: Employee(s) with the highest salary in their own department

SELECT e.employee_id,
       e.first_name,
       e.last_name,
       e.department,
       e.salary
FROM employees e
WHERE e.salary = (
    SELECT MAX(e2.salary)
    FROM employees e2
    WHERE e2.department = e.department
);

-- D4: Courses that have never had a single enrollment

SELECT course_name,
       course_code
FROM courses
WHERE course_id NOT IN (
    SELECT course_id
    FROM enrollments
);





-- E1: Add advisor_id foreign key to students
ALTER TABLE students
ADD advisor_id NUMBER;

ALTER TABLE students
ADD CONSTRAINT fk_students_advisor
FOREIGN KEY (advisor_id)
REFERENCES employees(employee_id);

-- E2: Increase Engineering salaries by 5%
UPDATE employees
SET salary = salary * 1.05
WHERE department = 'Engineering';

COMMIT;

-- E3: First verify the enrollments that will be deleted
SELECT *
FROM enrollments
WHERE status = 'Active'
  AND grade = 'C'
  AND score < 73;
  
  -- E3: Delete the confirmed enrollments
DELETE FROM enrollments
WHERE status = 'Active'
  AND grade = 'C'
  AND score < 73;

COMMIT;

-- E4: Create the honor_roll view
CREATE VIEW honor_roll AS
SELECT first_name || ' ' || last_name AS full_name,
       gpa,
       enrollment_date
FROM students
WHERE gpa >= 3.7
ORDER BY gpa DESC;

-- E4: Check the honor_roll view
SELECT *
FROM honor_roll;




-- F1: Rank students by GPA within their enrollment cohort
SELECT first_name || ' ' || last_name AS student_name,
       enrollment_date,
       gpa,
       RANK() OVER (
           PARTITION BY enrollment_date
           ORDER BY gpa DESC
       ) AS gpa_rank
FROM students;
