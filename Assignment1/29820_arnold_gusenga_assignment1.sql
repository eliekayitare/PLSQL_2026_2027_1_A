-- A1: Listed the first name, last name, and email of students
-- with a GPA of 3.5 or higher, ordered from highest to lowest GPA.

SELECT first_name, last_name, email
FROM students
WHERE gpa >= 3.5
ORDER BY gpa DESC;


-- A2: List Computer Science courses that have 4 credits.
-- Both conditions must be true.

SELECT course_name, course_code, instructor
FROM courses
WHERE department = 'Computer Science'
AND credits = 4;

-- A3: Label each student's standing based on GPA.
-- CASE checks top to bottom, stops at first match.

SELECT first_name || ' ' || last_name AS student_name,
       CASE
           WHEN gpa >= 3.7 THEN 'Honors'
           WHEN gpa >= 3.0 THEN 'Good'
           ELSE 'Probation'
       END AS standing
FROM STUDENTS;

-- A4: List students with an email.com address enrolled on/after 1-JAN-2024.
-- LOWER() makes the email match case-insensitive; sorted by enrollment date.

SELECT first_name || ' ' || last_name AS student_name,
        enrollment_date
FROM STUDENTS
WHERE LOWER(email) LIKE '%@email.com'
    AND enrollment_date >= DATE '2024-01-01'
ORDER BY enrollment_date;

--SECTION B

-- B1: Show each department and the average salary of its employees.
-- The average salary is rounded to 2 decimal places and ordered
-- from the highest average salary to the lowest.

SELECT department,
        ROUND(AVG(salary), 2) AS average_salary
FROM employees
GROUP BY department
ORDER BY average_salary DESC;

-- B2: Counts how many enrollment rows exist for each course. LEFT JOIN means
--  courses with no enrollments still show up (with a count of 0) instead of disappearing.
--  Sorted most-enrolled first.

select c.course_name,
count (e.student_id) as enrollment_count
from courses c
left join enrollments e
on c.course_id = e.course_id
group by c.course_name
order by  enrollment_count desc

-- B3: Only courses with more than 5 enrollments.
-- HAVING filters after the grouping and counting is done.
-- HAVING throws out any course whose count isn't above 5

SELECT c.course_name,
COUNT(en.enrollment_id) AS enrollment_count
FROM courses c
JOIN enrollments en ON en.course_id = c.course_id
GROUP BY c.course_name
HAVING COUNT(en.enrollment_id) > 5;

-- B4: Average score per student, only students with a non-NULL score.
-- WHERE removes NULL scores before averaging; ROUND to 1 decimal.

SELECT s.first_name || ' ' || s.last_name AS student_name,
ROUND(AVG(en.score), 1) AS avg_score
FROM students s
JOIN enrollments en ON en.student_id = s.student_id
WHERE en.score IS NOT NULL
GROUP BY s.first_name, s.last_name;

-- Joins each student to their enrollments, drops any enrollment with
--  no score recorded, then averages the remaining scores per student.
--  A student with only NULL scores just won't appear in the results at all.

-- B5: Highest, lowest, and average GPA across all students.
-- Three aggregate functions in one query, each its own column.

SELECT MAX(gpa) AS highest_gpa,
MIN(gpa) AS lowest_gpa,
ROUND(AVG(gpa), 2) AS average_gpa
FROM students;

-- C1: List each enrollment as student full name, course name, and grade.
-- Inner join across the three relevant tables using shared IDs.

SELECT s.first_name ||' '|| s.last_name AS student_full_name,
        c.course_name,
        e.grade
FROM students s
INNER JOIN enrollments e
        ON s.student_id = e.student_id
INNER JOIN courses c
        ON e.course_id = c.course_id;

--  Starts from enrollments, then pulls in the matching student and
--  the matching course for each row,so every enrollment shows up as
--  one readable line with a name, a course, and a grade.

-- C2: List every course with its department's budget.
-- LEFT JOIN keeps courses even if no matching department is found.

SELECT c.course_name,
d.budget
FROM courses c
LEFT JOIN departments d 
ON c.department = d.department_name;

-- C3: List each employee together with their manager.
-- A self-join is used because both employees and managers

SELECT e.first_name || ' ' || e.last_name AS employee_name,
        NVL(m.first_name || ' ' || m.last_name, 'No Manager') AS manager_name
FROM employees e
LEFT JOIN employees m
        ON e.manager_id = m.employee_id;

-- C4: List all students who have no enrollments at all, using a JOIN and
-- filtering for the missing side (no subquery).

SELECT s.student_id, s.first_name, s.last_name
FROM students s
LEFT JOIN enrollments e
        ON s.student_id = e.student_id
WHERE e.student_id IS NULL;

-- C5. List every department with its manager's name (DEPARTMENTS.manager_id → 
-- EMPLOYEES.employee_id) and the number of employees in that department
-- (matched by name), one row per department.

SELECT d.department_name,
        NVL(m.first_name || ' ' || m.last_name, 'No Manager') AS manager_name,
        COUNT(e.employee_id) AS employee_count
FROM departments d
LEFT JOIN employees m ON d.manager_id = m.employee_id
LEFT JOIN employees e ON e.department = d.department_name
GROUP BY d.department_name, m.first_name, m.last_name;

-- SECTION D

-- D1: Students enrolled in "PL/SQL Programming" (CS202), using a subquery.
-- The subquery finds matching student_ids first, then the outer query looks them up.

SELECT first_name, last_name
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

-- D2: Courses whose average score beats the overall average score.
-- Correlated subquery: the inner query re-runs once per course,
-- using that course's ID.

SELECT c.course_name
FROM courses c
WHERE (SELECT AVG(en.score)
       FROM enrollments en
       WHERE en.course_id = c.course_id)
      > (SELECT AVG(score)
         FROM enrollments);

-- For every row in COURSES, the first subquery calculates that
--  specific course's average score (it's "correlated" 
-- because it references c.course_id from the outer query
--   it can't run standalone).

-- D3: Employee(s) with the highest salary in their own department.
-- Correlated subquery compares each employee's salary to the max in their department.

SELECT e.first_name, e.last_name, e.salary, e.department
FROM employees e
WHERE e.salary = (
    SELECT MAX(e2.salary)
    FROM employees e2
    WHERE e2.department = e.department
);

--Finds each employee's department max, then keeps only employees whose own
-- salary equals it. Using = instead of ranking means salary ties both show up.

-- D4: Courses that have never had a single enrollment.
-- IN + subquery, using NOT IN against the list of course_ids that do have enrollments.

SELECT course_name
FROM courses
WHERE course_id NOT IN (
SELECT course_id FROM enrollments WHERE course_id IS NOT NULL
);

-- SECTION E:

-- E1: Add advisor_id to STUDENTS, referencing EMPLOYEES.
-- ALTER TABLE adds a new column with a foreign key constraint.

ALTER TABLE students
ADD advisor_id NUMBER REFERENCES employees(employee_id);

-- E2: Give every employee in Engineering a 5% raise.
-- UPDATE modifies existing rows that match the WHERE condition.

UPDATE employees
SET salary = salary * 1.05
WHERE department = 'Engineering';

-- E3: Delete Active enrollments graded C with a score below 73.
-- SELECT first to confirm which rows would be affected, then DELETE.

SELECT * from 
enrollments where status = 'Active'
and grade  = 'C'
and score < 73;

DELETE FROM 
enrollments where status = 'Active'
and grade  = 'C'
and score < 73;

-- The SELECT uses the exact same WHERE condition as the DELETE, so whatever
-- rows it shows you are precisely the rows that will be removed.

-- E4: Create a view of honors students (GPA >= 3.7).
-- CREATE VIEW saves a reusable query; SELECT * checks it.


CREATE OR REPLACE VIEW honor_roll AS
SELECT first_name || ' ' || last_name AS full_name,
gpa,
enrollment_date
FROM students
WHERE gpa >= 3.7
ORDER BY gpa DESC;

SELECT * FROM honor_roll;

-- F1: Rank students by GPA within their enrollment cohort

SELECT
    first_name || ' ' || last_name AS student_name,
    enrollment_date,
    gpa,
    RANK() OVER (
        PARTITION BY enrollment_date
        ORDER BY gpa DESC
    ) AS gpa_rank
FROM students;

-- PARTITION BY enrollment_date groups students by when they enrolled, 
-- so everyone with the same enrollment date is ranked together. 
-- Then ORDER BY gpa DESC ranks them within that group from highest GPA
-- to lowest.And unlike GROUP BY, it doesn't combine the rows, every 
-- student still gets their own row, just with a rank added.
