- ASSIGNMENT 1: SQL MASTERY
-- Course: INSY 8311 - Database Development with PL/SQL
-- Name: CADEAU FABRICE Kelly
-- ID: 20252SEN042

--SECTION A:FILTERING, SORTING, AND EXPRESSIONS

-- A1: List students with a GPA of 3.5 or higher.
-- The WHERE clause filters students based on GPA.
-- ORDER BY sorts the results from the highest GPA to the lowest.

Select first_name,last_name,email from students
where gpa>=3.5 order by gpa DESC;

-- A2: List Computer Science courses that carry exactly 4 credits.
-- The WHERE clause applies two conditions: the course must belong
-- to Computer Science and must have exactly 4 credits.

Select course_name,course_code,instructor from courses
where department = 'Computer Science' AND credits =4;

-- A3: Classify every student according to GPA.
-- CASE creates the standing column and assigns Honors, Good,
-- or Probation according to the student's GPA.

SELECT first_name,last_name, CASE  WHEN gpa >= 3.7 THEN 'Honors'
WHEN gpa >= 3.0 THEN 'Good'  ELSE 'Probation'  END AS standing FROM students;

-- A4: List students whose email domain is email.com and whose
-- enrollment date is on or after 1-JAN-2024.
-- LIKE checks the email domain, while the DATE literal compares
-- the enrollment_date stored in the STUDENTS table.
-- ORDER BY displays the students chronologically.

SELECT first_name, last_name, enrollment_date From students 
WHERE email LIKE '%@email.com' AND enrollment_date>= DATE '2024-01-01'
ORDER BY enrollment_date;

--SECTION B: AGGREGATION AND GROUPING

-- B1: Calculate the average salary for each department.
-- GROUP BY creates one group for each department.
-- AVG calculates the average salary and ROUND displays it
-- to two decimal places.
-- The results are ordered from the highest average salary
-- to the lowest.

select department, ROUND(AVG(salary),2) AS average_salary from employees 
group by department order by average_salary DESC;

-- B2: Count the number of students enrolled in each course.
-- LEFT JOIN ensures that courses with zero enrollments are
-- also included. COUNT counts the enrollment rows for each course.
-- GROUP BY creates one result for each course.

select c.course_name, COUNT(e.enrollment_id) AS enrollment_count from courses c
Left Join enrollments e on c.course_id = e.course_id group by c.course_id,
c.course_name order by enrollment_count DESC;

-- B3: List only courses that have more than 5 enrollments.
-- GROUP BY groups enrollment records by course.
-- HAVING filters the groups after COUNT is calculated.

select c.course_name, COUNT(e.enrollment_id) AS enrollment_count
from courses c Join enrollments e on c.course_id = e.course_id group by
c.course_id, c.course_name Having Count(e.enrollment_id) > 5 order by 
enrollment_count DESC;

-- B4: Calculate each student's average score across enrollments.
-- The INNER JOIN connects students to their enrollment records.
-- AVG calculates the average score while ignoring NULL scores.
-- HAVING COUNT(e.score) > 0 ensures that only students with
-- at least one non-NULL score are included.
-- ROUND displays the average to one decimal place.

select s.first_name ||''|| s.last_name AS full_name, ROUND(AVG(e.score),1) AS 
average_score from students s Join enrollments e on s.student_id = e.student_id
group by s.student_id, s.first_name, s.last_name having count(e.score) > 0
order by full_name;

-- B5: Find the highest, lowest, and average GPA across all students.
-- MAX returns the highest GPA, MIN returns the lowest GPA,
-- and AVG returns the overall average GPA.
-- ROUND is used to display the average GPA to two decimal places.

select MAX(gpa) AS highest_gpa, MIN(gpa) AS lowest_gpa, ROUND(AVG(gpa),2) AS 
average_gpa from students;

--SECTION C: JOINS

-- C1: List every enrollment with the student's full name,
-- course name, and grade.
-- INNER JOIN connects STUDENTS to ENROLLMENTS using student_id,
-- then connects ENROLLMENTS to COURSES using course_id.

select s.first_name ||''|| s.last_name AS student_name, c.course_name, e.grade
from students s Join enrollments e on s.student_id = e.student_id Join courses c
on e.course_id = c.course_id order by student_name, c.course_name;

-- C2: List every course together with its department budget.
-- LEFT JOIN keeps every course in the result even when there
-- is no matching department budget.
-- The join matches COURSES.department with
-- DEPARTMENTS.department_name.

select c.course_name, c.department, d.budget from courses c left Join 
departments d on c.department=d.department_name order by c.course_name;

-- C3: Display every employee together with their manager.
-- This is a self-join because EMPLOYEES is joined to itself.
-- NVL replaces NULL manager names with 'No Manager'.

select e.first_name ||''|| e.last_name AS employee_name,
NVL(m.first_name ||''|| m.last_name,'No Manager') AS manager_name
from employees e left Join employees m on e.manager_id=m.employee_id order by 
e.employee_id;

-- C4: Find students who have no enrollments.
-- LEFT JOIN keeps every student, including students without
-- matching enrollment records.
-- The WHERE condition identifies the missing enrollment side.
-- No subquery is used, as required by the assignment.

select s.first_name, s.last_name from students s left join enrollments e on 
s.student_id=e.student_id where e.enrollment_id is null order by s.last_name,
s.first_name;

-- C5: List every department with its manager's name and
-- the number of employees in that department.
-- The first LEFT JOIN finds the department manager.
-- The second LEFT JOIN counts employees whose department name
-- matches the department name in DEPARTMENTS.
-- GROUP BY produces one row per department.

select d.department_name, NVL(e.first_name ||''|| e.last_name, 'No Manager') 
AS manager_name,
count(emp.employee_id) AS employee_count from departments d left Join 
employees e on d.manager_id=e.employee_id left Join employees emp on 
d.department_name=emp.department group by d.department_id, d.department_name,
e.first_name, e.last_name order by d.department_id;

--SECTION D: SUBQUERIES

-- D1: List students enrolled in PL/SQL Programming.
-- The innermost subquery finds the course_id for CS202.
-- The next subquery finds students enrolled in that course.
-- The outer query returns the students' names.
-- This uses subqueries rather than a join, as required.

SELECT first_name, last_name FROM students WHERE student_id IN (
 SELECT student_id FROM enrollments  WHERE course_id = (  SELECT course_id
 FROM courses  WHERE course_code = 'CS202' ))
ORDER BY last_name, first_name;

-- D2: Find courses whose average enrollment score is above
-- the overall average score across all enrollments.
-- The correlated subquery calculates the average score for
-- each individual course, while the second subquery calculates
-- the overall average score.


select c.course_name from courses c where ( SELECT 
avg(e1.score) from enrollments e1 where e1.course_id=c.course_id) > ( SELECT
avg(score) from enrollments) order by c.course_name;

-- D3: Find employees with the highest salary in their department.
-- The correlated subquery finds the maximum salary for the
-- employee's own department. The outer query returns employees
-- whose salary equals that departmental maximum.

select first_name,last_name,department,salary from employees e where salary=(
SELECT MAX(e2.salary) from employees e2 where e2.department=e.department) 
order by department,last_name,first_name;

-- D4: List courses that have never had an enrollment.
-- The subquery returns course IDs that appear in ENROLLMENTS.
-- NOT IN then selects courses whose IDs do not appear in that
-- list.


select course_name from courses where course_id not in ( SELECT course_id from
enrollments) order by course_name;

--SECTION E: DATA DEFINITION AND MANIPULATION

-- E1: Add an advisor_id column to STUDENTS.
-- The first ALTER TABLE adds the NUMBER column.
-- The second ALTER TABLE creates a foreign key so that advisor_id
-- must refer to an existing employee_id in EMPLOYEES.

Alter Table students ADD advisor_id NUMBER;

Alter Table students Add constraint fk_students_advisor
Foreign Key (advisor_id) References employees(employee_id);

-- E2: Increase the salary of every Engineering employee by 5%.
-- The UPDATE multiplies the existing salary by 1.05 and applies
-- the change only to employees in the Engineering department.

UPDATE employees SET salary = salary * 1.05 WHERE department = 'Engineering';

-- E3: First identify the enrollments that will be deleted.
-- This SELECT checks for Active enrollments with grade C
-- and a score below 73 before the DELETE is performed.

Select enrollment_id, student_id, course_id, enrollment_date, grade, score, 
status from enrollments where status = 'Active' AND grade = 'C' AND score < 73
order by enrollment_id;

-- E3: Delete Active enrollments with grade C and a score below 73.
-- The DELETE uses the same conditions as the verification SELECT
-- so that only the confirmed rows are removed.

Delete from enrollments where status = 'Active' AND grade = 'C' AND score < 73;

-- E4: Create the honor_roll view.
-- The view combines first_name and last_name into full_name
-- and includes students whose GPA is at least 3.7.
-- ORDER BY sorts the students from highest GPA to lowest.


Create View honor_roll AS SELECT first_name ||''|| last_name AS full_name, gpa,
enrollment_date from students where gpa >=3.7 order by gpa DESC;

-- E4: Check the contents of the honor_roll view.
-- SELECT * retrieves all columns defined in the view.


SELECT * FROM honor_roll;

--SECTION F: BONUS

-- F1: Rank students by GPA within their enrollment cohort.
-- Each distinct enrollment_date is treated as a separate cohort.
-- PARTITION BY creates a separate ranking for each cohort.
-- DENSE_RANK assigns rank 1 to the highest GPA in each cohort
-- and gives students with equal GPAs the same rank.

Select first_name ||''|| last_name AS student_name, enrollment_date, gpa,
DENSE_RANK() OVER ( PARTITION BY enrollment_date Order by gpa DESC) AS gpa_rank
from students order by enrollment_date, gpa_rank, student_name;

-- SECTION E: VERIFICATION

-- E1 Verification: Confirm advisor_id and the foreign key.
DESC students;

SELECT  constraint_name, constraint_type FROM user_constraints
WHERE table_name = 'STUDENTS'
  AND constraint_name = 'FK_STUDENTS_ADVISOR';
  
 -- E2 Verification: Confirm Engineering salaries after the 5% increase.
SELECT first_name, last_name,department, salary FROM employees
WHERE department = 'Engineering' ORDER BY employee_id; 
 
-- E3 Verification: Confirm no matching Active C records remain.
SELECT enrollment_id, student_id,course_id,  grade, score, status
FROM enrollments WHERE status = 'Active'  AND grade = 'C'  AND score < 73;

-- E4 Verification: Display the honor_roll view.
SELECT * FROM honor_roll;

