-- Assignment 1:
-- Name: Gashemeza James
-- Student ID: 20252SEN062
-- Course: Database Development with PL/SQL

-- Each section should be tested in Oracle SQL Developer before submission.

-- A2
-- List courses in the Computer Science department with 4 credits.
select course_name,course_code,instructor from courses where credits=4 and department='Computer Science';

-- A3
-- Assign each student a standing using GPA ranges: Honors, Good, or Probation.
select first_name,last_name,case when gpa>=3.7 then 'honors'when gpa between 3.0 and 3.69 then 'good' when gpa<3.0 then 'probation' end as gpa_category from students

-- A4
-- List students with an email.com address and enrollment date on/after 1 January 2024, ordered by enrollment date.
select first_name, last_name, enrollment_date FROM students WHERE email LIKE '%email.com' AND enrollment_date >= DATE '2024-01-01' order by enrollment_date asc;
SECTION B: AGGRGATION AND GROUPING
select department,round(avg(salary),2)as avg_salary from employees group by department order by avg_salary desc;

-- B2
-- Count enrollments for every course, including courses with zero enrollments.
SELECT c.course_name, COUNT(e.course_id) AS enrollment_count
FROM courses c
LEFT JOIN enrollments e
ON c.course_id = e.course_id
GROUP BY c.course_name
ORDER BY enrollment_count DESC;

-- B3
-- List courses having more than 5 enrollments using HAVING.
select s.first_name ||' '|| s.last_name as full_name,round(avg(e.score),1)
as avg_score ,count(e.student_id) as
enrollment_count
from students s join enrollments e on s.student_id=e.student_id group by s.first_name,
s.last_name
having count(e.score)>=1;

-- B5
-- Find the highest, lowest, and average GPA in one query.
ON c.department = d.department_name;
Answer
SELECT e.first_name || ' ' || e.last_name AS employee_name,
NVL(m.first_name || ' ' || m.last_name, 'No Manager') AS manager_name
FROM employees e LEFT JOIN employees m ON e.manager_id = m.employee_id;

-- C4
-- Find students with no enrollments using a join and missing-side filter.
SELECT s.first_name || ' ' || s.last_name AS full_name
FROM students s LEFT JOIN enrollments e
ON s.student_id = e.student_id WHERE e.student_id IS NULL;
Answer
m.first_name || ' ' || m.last_name AS manager_name,
COUNT(e.employee_id) AS employee_count
FROM departments d
LEFT JOIN employees m
ON d.manager_id = m.employee_id
LEFT JOIN employees e
ON d.department_name = e.department
GROUP BY d.department_name, m.first_name,m.last_name;
Section D:subqueries

-- D1
--Using subqueries rather than joins, find students enrolled in PL/SQL Programming (course code CS202).
SELECT student_id FROM enrollments WHERE course_id = (SELECT course_id FROM courses
WHERE ourse_code = 'CS202'
);

-- D2
-- Using a correlated subquery, find courses whose average score is above the overall enrollment-score average.
SELECT c.course_name
FROM courses c
WHERE ( SELECT AVG(e1.score)FROM enrollments e1
WHERE e1.course_id = c.course_id
) > (SELECT AVG(e2.score) FROM enrollments e2
);

-- D3
-- Using a correlated subquery, find employee(s) with the highest salary in their department.
SELECT e.first_name,e.last_name,e.salary, e.department FROM employees e
WHERE e.salary = (SELECT MAX(e2.salary)
FROM employees e2 WHERE e2.department = e.department
SELECT course_name FROM courses
WHERE course_id NOT IN ( SELECT course_id FROM enrollments
);
SectionE:Manipulation
Answer
alter table students add advisor_id number;
alter table Students ADD CONSTRAINT fk_students_employees foreign key(advisor_id) references employees(employee_id);

-- E2
-- Increase Engineering employee salaries by 5%.
update employees set salary = salary*1.05 where Department='Engineering';

-- E3
-- First select matching enrollments, then delete Active enrollments with grade C and score below 73.
SELECT *
FROM enrollments
WHERE status = 'Active' AND grade = 'C' AND score < 73;

delete FROM enrollments where status='active' and grade='c' and score<73;
E4
--create view called honor_id
create view honor_id as SELECT first_name || ' ' || last_name AS full_name,
gpa,enrollment_date FROM students WHERE gpa >= 3.7
ORDER BY gpa DESC;

