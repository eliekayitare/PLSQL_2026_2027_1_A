--Assignment

--it's worth noting that: Table aliases were used below as a convention in multi-table queries.

--Section A:
--A1:
SELECT first_name, last_name, email
FROM   students
WHERE  gpa >= 3.5
ORDER  BY gpa DESC;
-- for A1: I Used a "WHERE" filter with a condition also on the numeric gpa column, and ORDER BY DESC so the highest 
--gpa appears first (because the default is ascending order.)

--A2:
SELECT course_name, course_code, instructor
FROM   courses
WHERE  department = 'Computer Science'
  AND  credits    = 4;
  -- for A2: I combined two conditions with AND, one on the department text column and one on the
--numeric credits column, and only selected the columns the question actually asked for.
 
--A3:
SELECT first_name, last_name, gpa,
CASE
    WHEN gpa >= 3.7 THEN 'Honors'
    WHEN gpa BETWEEN 3.0 AND 3.69 THEN 'Good'
    ELSE  'Probation'
END AS standing
FROM   students;
/* for A3: I used a CASE expression instead of PL/SQL because the rule needs to be evaluated
row-by-row for every student, ( CASE  allows to build that standing column directly inside the SELECT).*/
 
--A4:
SELECT first_name, last_name, enrollment_date
FROM   students
WHERE  email LIKE '%@email.com'
  AND  enrollment_date >= TO_DATE('01-JAN-2024','DD-MON-YYYY')
ORDER  BY enrollment_date;
-- for A4: I used LIKE with a leading wildcard to catch any address ending in @email.com, and
--TO_DATE with an explicit format mask so the date comparison doesn't depend on the session's NLS_DATE_FORMAT.
 

-- SECTION B: 

 
--B1:
SELECT d.department_name, ROUND(AVG(e.salary), 2) AS avg_salary
FROM   departments d
JOIN   employees   e ON e.department = d.department_name
GROUP  BY d.department_name
ORDER  BY avg_salary DESC;
/* for B1: I grouped by department and used AVG(salary) rounded to 2 decimal places, then
ordered by the alias so the highest-paying department shows up first.*/
 
--B2:
SELECT c.course_name, COUNT(e.enrollment_id) AS enrollment_count
FROM   courses c
LEFT   JOIN enrollments e ON e.course_id = c.course_id
GROUP  BY c.course_name
ORDER  BY enrollment_count DESC;
-- for B2: I now used a LEFT JOIN so courses with zero enrollments still appear, and counted
--e.enrollment_id specifically (not COUNT(*)) so those courses correctly show 0 instead of 1.
 
--B3:
SELECT c.course_name, COUNT(*) AS enrollment_count
FROM   courses c
JOIN   enrollments e ON e.course_id = c.course_id
GROUP  BY c.course_name
HAVING COUNT(*) > 5
ORDER  BY enrollment_count DESC;
-- for B3: We used HAVING instead of WHERE because the filter is on the aggregated
--COUNT(*), and WHERE runs before grouping so it can't reference an aggregate value.
 
--B4:
SELECT s.first_name || ' ' || s.last_name AS full_name,
       ROUND(AVG(e.score), 1) AS avg_score
FROM   students s
JOIN   enrollments e ON e.student_id = s.student_id
GROUP  BY s.first_name, s.last_name
HAVING COUNT(e.score) > 0
ORDER  BY avg_score DESC;
-- for B4: AVG already ignores NULLs on its own, but I added HAVING COUNT(e.score) > 0
--to exclude students whose scores are all NULL, since otherwise they'd still show up with a NULL average.
 
--B5:
SELECT MAX(gpa)AS highest_gpa, MIN(gpa)AS lowest_gpa, ROUND(AVG(gpa),2) AS average_gpa
FROM   students;
-- for B5: I used three aggregate functions on the same gpa column in one SELECT, and since
--there's no grouping needed, no GROUP BY clause is required.
 

-- SECTION C: 
 
--C1:
SELECT s.first_name || ' ' || s.last_name AS student_name, c.course_name, e.grade      
FROM   students s
JOIN   enrollments e ON e.student_id = s.student_id
JOIN   courses     c ON c.course_id  = e.course_id;
-- for C1: I chained a 3-table INNER JOIN, going from students to
--enrollments to courses, since enrollments is the bridge table that connects the other two.
 
--C2:
SELECT c.course_name, d.budget
FROM   courses c
LEFT   JOIN departments d ON d.department_name = c.department;
-- for C2:  used a LEFT JOIN starting from courses so every course is
--kept in the result even if its department doesn't have a matching row in the departments table.
 
--C3:
SELECT e.first_name || ' ' || e.last_name AS employee_name,
       NVL(m.first_name || ' ' || m.last_name, 'No Manager') AS manager_name
FROM   employees e
LEFT JOIN employees m ON m.employee_id = e.manager_id;
-- for C3: Here I self-joined the employees table using two aliases
--(e for the employee, m for their manager) and used NVL (function) to replace a NULL manager name with 'No Manager'.
 
--C4:
SELECT s.first_name, s.last_name
FROM   students s
LEFT JOIN enrollments e ON e.student_id = s.student_id
WHERE  e.student_id IS NULL;
-- for C4: I used the anti-join pattern, a LEFT JOIN followed by WHERE ... IS NULL on the
--right-hand key, to find students with no matching enrollment row, instead of a subquery.
 
--C5:
SELECT d.department_name, NVL(m.first_name || ' ' || m.last_name, 'No Manager') AS manager_name,
COUNT(e.employee_id) AS employee_count FROM   departments d
LEFT   JOIN employees m ON m.employee_id = d.manager_id
LEFT   JOIN employees e ON e.department  = d.department_name
GROUP  BY d.department_name, m.first_name, m.last_name;
-- for C5: I used one LEFT JOIN to pull in the manager's name and
--a second LEFT JOIN to count employees per department, then grouped by every non-aggregated column in the SELECT.
 

-- SECTION D:
 
--D1:
SELECT s.first_name, s.last_name
FROM   students s
WHERE  s.student_id IN (
         SELECT e.student_id
         FROM   enrollments e
         WHERE  e.course_id = (SELECT course_id FROM courses WHERE course_code = 'CS202')
       );
-- for D1: I used a subquery instead of a join, with an innermost query to look up the
--course_id for CS202, then a middle query to get the enrolled student_ids, then the outer query for the names.
 
--D2:
SELECT c.course_name
FROM   courses c
WHERE  (SELECT AVG(e2.score)
        FROM   enrollments e2
        WHERE  e2.course_id = c.course_id) >
       (SELECT AVG(score) FROM enrollments);
-- for D2: I used a correlated subquery that ties e2.course_id back to the
--outer c.course_id so the AVG is calculated per course, and compared that to a second, uncorrelated subquery for the overall average.
 
--D3:
SELECT e.first_name, e.last_name, e.department, e.salary
FROM   employees e
WHERE  e.salary = (SELECT MAX(e2.salary)
                   FROM   employees e2
                   WHERE  e2.department = e.department);
-- for D3: I used a correlated subquery that recalculates
--MAX(salary) for the same department as the outer row, so only the top earner(s) in each department are returned.
 
--D4:
SELECT course_name
FROM   courses
WHERE  course_id NOT IN (SELECT course_id FROM enrollments);
/* for D4: I used NOT IN with a subquery that lists every
course_id that does appear in enrollments, so the outer query returns only the courses left out of that list.*/
 

-- SECTION E: 

 
--E1:
ALTER TABLE students
  ADD advisor_id NUMBER;
 
ALTER TABLE students
  ADD CONSTRAINT fk_students_advisor
  FOREIGN KEY (advisor_id) REFERENCES employees(employee_id);
 /*for E1: I used one ALTER TABLE to add the advisor_id
column and a second ALTER TABLE to add a foreign key constraint linking it to employees(employee_id).*/
 
--E2:
UPDATE employees
SET    salary = salary * 1.05
WHERE  department = 'Engineering';
-- for E2: I used a single UPDATE statement, multiplying salary by 1.05 to apply a
--5% raise, (with a WHERE clause so only Engineering department rows are affected.)
 
--E3:
SELECT *
FROM   enrollments
WHERE  status = 'Active'
  AND  grade  = 'C'
  AND  score  < 73;
 
DELETE FROM enrollments
WHERE  status = 'Active'
  AND  grade  = 'C'
  AND  score  < 73;
  -- for E3: I first ran a SELECT with the exact same predicate to preview which rows would be
--affected, then ran the DELETE with the identical WHERE conditions once I confirmed those were the right rows.
 
--E4:
CREATE OR REPLACE VIEW honor_roll AS
SELECT s.first_name || ' ' || s.last_name AS full_name,
       s.gpa,
       s.enrollment_date
FROM   students s
WHERE  s.gpa >= 3.7
ORDER  BY s.gpa DESC;
 
SELECT * FROM honor_roll;-- for E4: I created a view called honor_roll that filters students to GPA >= 3.7, and then
--queried the view directly afterward to verify it returns the expected rows.
 

-- SECTION F: 
 
--F1:
SELECT s.first_name || ' ' || s.last_name AS student_name, s.enrollment_date, s.gpa,
RANK() OVER (PARTITION BY s.enrollment_date ORDER BY s.gpa DESC) AS gpa_rank
FROM   students s ORDER  BY s.enrollment_date, gpa_rank;
-- for F1:  Used RANK() OVER with PARTITION BY enrollment_date so each
--enrollment-date cohort gets its own independent ranking, and ORDER BY gpa DESC inside the window 
--(so the highest GPA in each cohort ranks first.)