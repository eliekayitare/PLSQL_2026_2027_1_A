--A1
SELECT first_name,last_name ,email,gpa from students where gpa >= 3.5 order BY GPA desc ;
--A2
SELECT course_name, course_code, instructor from courses where department ='Computer Science' and credits = 4;
--A3
SELECT first_name,last_name,
CASE 
when gpa>= 3.7 then 'HONORS'
when gpa >=3.0 and gpa<= 3.69 then 'GOOD'
when gpa< 3.0 then 'Probation'
else 'INVALID'
end as gpa_category
from students;
--A4
select first_name,enrollment_date from students where email  like '%email.com'and  enrollment_date>=DATE '2024-01-01'  ORDER BY enrollment_date;
--B1
select department ,
round (avg(salary),2)as avg_salary
from employees
GROUP by department
ORDER by avg_salary DESC;
--B2
SELECT
    c.course_name,
    COUNT(e.course_id) AS enrollment_count
FROM courses c
LEFT JOIN enrollments e
    ON c.course_id = e.course_id
GROUP BY c.course_id, c.course_name
ORDER BY enrollment_count DESC;
--B3
SELECT
    c.course_name,
    COUNT(e.course_id) AS enrollment_count
FROM courses c
LEFT JOIN enrollments e
    ON c.course_id = e.course_id
GROUP BY c.course_id, c.course_name
having count (e.course_id)>5;
--B4
SELECT
    s.first_name || ' ' || s.last_name AS full_name,
    ROUND(AVG(e.score), 1) AS average_score
FROM students s
JOIN enrollments e
    ON s.student_id = e.student_id
GROUP BY s.student_id, s.first_name, s.last_name
HAVING COUNT(e.score) > 0;
--B5
select 
max(gpa) as highest_gpa,
min(gpa) as lowest_gpa,
avg(gpa) as avg_gpa
from students 
group by gpa;
--C1
SELECT
    s.first_name || ' ' || s.last_name AS student_full_name,
    c.course_name,
    e.grade
FROM students s
INNER JOIN enrollments e
    ON s.student_id = e.student_id
INNER JOIN courses c
    ON e.course_id = c.course_id;
--C2
SELECT
    c.course_name,
    d.budget
FROM courses c
LEFT JOIN departments d
    ON c.department = d.department_name;
        --C3
        SELECT
    e.first_name AS employee_name,
    NVL(m.first_name, 'No Manager') AS manager_name
FROM employees e
LEFT JOIN employees m
    ON e.manager_id = m.employee_id;
    --C4
    SELECT
    s.first_name || ' ' || s.last_name AS student_full_name
FROM students s
LEFT JOIN enrollments e
    ON s.student_id = e.student_id
WHERE e.student_id IS NULL;
--C5
SELECT
    d.department_name,
    e_manager.first_name AS manager_name,
    COUNT(e.employee_id) AS employee_count
FROM departments d
LEFT JOIN employees e_manager
    ON d.manager_id = e_manager.employee_id
LEFT JOIN employees e
    ON d.department_name = e.department
GROUP BY
    d.department_name,
    e_manager.first_name;
    -- D1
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
--D2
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
-- D3
SELECT employee_id, first_name, last_name, department, salary
FROM employees e
WHERE salary = (
    SELECT MAX(salary)
    FROM employees
    WHERE department = e.department
);
-- D4
SELECT course_name
FROM courses
WHERE course_id IN (
    SELECT course_id FROM courses
    MINUS
    SELECT course_id FROM enrollments
);
-- E1
ALTER TABLE students
ADD (
    advisor_id NUMBER,
    CONSTRAINT fk_students_advisor
        FOREIGN KEY (advisor_id)
        REFERENCES employees(employee_id)
);
-- E2
UPDATE employees
SET salary = salary * 1.05
WHERE department IN (
    SELECT department
    FROM departments
    WHERE department_name = 'Engineering'
);
-- E3: check affected records first
SELECT *
FROM enrollments
WHERE status = 'Active'
  AND grade = 'C'
  AND score < 73;

-- Delete the confirmed records
DELETE FROM enrollments
WHERE status = 'Active'
  AND grade = 'C'
  AND score < 73;
  
  -- E4
CREATE VIEW honor_roll AS
SELECT
    first_name || ' ' || last_name AS full_name,
    gpa,
    enrollment_date
FROM students
WHERE gpa >= 3.7
ORDER BY gpa DESC;

SELECT * FROM honor_roll;
-- F1 Bonus: rank students within each enrollment-date cohort
SELECT
    first_name || ' ' || last_name AS student_name,
    enrollment_date,
    gpa,
    RANK() OVER (
        PARTITION BY enrollment_date
        ORDER BY gpa DESC
    ) AS gpa_rank
FROM students;