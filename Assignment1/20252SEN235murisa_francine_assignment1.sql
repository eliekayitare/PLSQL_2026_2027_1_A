---SECTION A
---A1
SELECT first_name, last_name,email FROM students WHERE gpa > 3.5 ORDER BY gpa DESC;
---A2
SELECT course_name,course_code,instructor FROM courses WHERE department = 'Computer Science' AND credits = 4;
---A3
SELECT first_name, last_name, CASE
 WHEN gpa >= 3.7 THEN 'honors' WHEN gpa >= 3.0 THEN  'good'
 ELSE 'probation' END AS standing FROM students;
---A4 
select first_name,last_name,enrollment_date from students where email like'%@email.com' and
enrollment_date >=date '2024-01-01' order by enrollment_date;


---SECTION B
---B1
Select department,round(avg(salary), 2)as average_salary from employees 
group by department order by average_salary desc;

---B2


SELECT c.course_name,
       COUNT(e.student_id) AS enrollment_count
FROM courses c
LEFT JOIN enrollments e
    ON c.course_id = e.course_id
GROUP BY c.course_id, c.course_name
ORDER BY enrollment_count DESC;

SELECT c.course_name,
       COUNT(e.student_id) AS enrollment_count
FROM courses c
JOIN enrollments e
     ON c.course_id = e.course_id
GROUP BY c.course_id, c.course_name
HAVING COUNT(e.student_id) > 5;


-- B4: Display each student's full name and average score.
-- Students must have at least one enrollment with a non-NULL score.

SELECT s.first_name || ' ' || s.last_name AS full_name,
       ROUND(AVG(e.score), 1) AS average_score
FROM students s
JOIN enrollments e
     ON s.student_id = e.student_id
WHERE e.score IS NOT NULL
GROUP BY s.student_id, s.first_name, s.last_name;

-- B5: Find the highest, lowest, and average GPA
-- across all students.

SELECT MAX(gpa) AS highest_gpa,
       MIN(gpa) AS lowest_gpa,
       ROUND(AVG(gpa), 2) AS average_gpa
FROM students;

-- C1: List each enrollment with the student's full name,
-- course name, and grade using an INNER JOIN.

SELECT s.first_name || ' ' || s.last_name AS student_name,
       c.course_name,
       e.grade
FROM enrollments e
INNER JOIN students s
    ON e.student_id = s.student_id
INNER JOIN courses c
    ON e.course_id = c.course_id;
    
    -- C2: List every course with the budget of its department.
-- LEFT JOIN keeps courses even when no matching department is found.

SELECT c.course_name,
       d.budget
FROM courses c
LEFT JOIN departments d
    ON c.department = d.department_name;
    
    -- C3: Display each employee next to their manager.
-- A self-join is used because both employee and manager
-- information comes from the EMPLOYEES table.

SELECT e.first_name || ' ' || e.last_name AS employee_name,
       NVL(m.first_name || ' ' || m.last_name, 'No Manager') AS manager_name
FROM employees e
LEFT JOIN employees m
    ON e.manager_id = m.employee_id;
    
    -- C4: List students who have no enrollments.
-- LEFT JOIN finds students and keeps those with no matching enrollment.

SELECT s.first_name,
       s.last_name
FROM students s
LEFT JOIN enrollments e
    ON s.student_id = e.student_id
WHERE e.student_id IS NULL;

-- C5: Display each department, its manager,
-- and the number of employees in that department.

SELECT d.department_name,
       NVL(m.first_name || ' ' || m.last_name, 'No Manager') AS manager_name,
       COUNT(e.employee_id) AS employee_count
FROM departments d
LEFT JOIN employees m
    ON d.manager_id = m.employee_id
LEFT JOIN employees e
    ON e.department = d.department_name
GROUP BY d.department_name,
         m.first_name,
         m.last_name
ORDER BY d.department_name;

-- D1: List students enrolled in PL/SQL Programming.
-- A subquery is used to find the course_id for course code CS202.

SELECT first_name,
       last_name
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

-- D2: List courses whose average enrollment score
-- is above the overall average score.
-- The subquery is correlated with the outer course.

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

-- D3: Find employees who have the highest salary
-- in their own department using a correlated subquery.

SELECT e.first_name,
       e.last_name,
       e.department,
       e.salary
FROM employees e
WHERE e.salary = (
    SELECT MAX(e2.salary)
    FROM employees e2
    WHERE e2.department = e.department
);

-- D4: List courses that have never had an enrollment.
-- IN with a subquery is used to identify course IDs that have enrollments.

SELECT course_name
FROM courses
WHERE course_id NOT IN (
    SELECT course_id
    FROM enrollments
);

-- E1: Add advisor_id to STUDENTS and create a foreign key
-- referencing employees(employee_id).

ALTER TABLE students
ADD advisor_id NUMBER;

ALTER TABLE students
ADD CONSTRAINT fk_students_advisor
FOREIGN KEY (advisor_id)
REFERENCES employees(employee_id);

-- E2: Increase the salary of every employee
-- in the Engineering department by 5%.

UPDATE employees
SET salary = salary * 1.05
WHERE department = 'Engineering';

SELECT first_name,
       last_name,
       department,
       salary
FROM employees
WHERE department = 'Engineering';

-- E3: First identify the enrollments that will be deleted.
-- Conditions: status is Active, grade is C, and score is below 73.

SELECT *
FROM enrollments
WHERE status = 'Active'
  AND grade = 'C'
  AND score < 73;
  
  -- E3: Delete the Active enrollments with grade C
-- and score below 73.

DELETE FROM enrollments
WHERE status = 'Active'
  AND grade = 'C'
  AND score < 73;
  
  -- E4: Create a view containing students with GPA of 3.7 or above.
-- The results are ordered from highest GPA to lowest GPA.

CREATE OR REPLACE VIEW honor_roll AS
SELECT first_name || ' ' || last_name AS full_name,
       gpa,
       enrollment_date
FROM students
WHERE gpa >= 3.7
ORDER BY gpa DESC;
-- E4: Check the honor_roll view.

SELECT *
FROM honor_roll;

-- F1 BONUS: Rank students by GPA within their enrollment cohort.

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
         
         
         
         
