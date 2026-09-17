/* ============================================================================
   ASSIGNMENT 1: CORE SQL MASTERY
   Student ID: 26591
   Student Name: RUTARO NGABONZIZA Didace
   Database Schema: STUDENTS, COURSES, ENROLLMENTS, EMPLOYEES, DEPARTMENTS
   Target Database: Oracle Database (XEPDB1)
   ============================================================================ */


-- ============================================================================
-- SECTION A: FILTERING, SORTING, AND EXPRESSIONS (15 pts)
-- ============================================================================

-- A1: List first name, last name, and email of students with GPA >= 3.5 ordered by GPA descending.
-- Filters students with GPA >= 3.5 and sorts results in descending order.
SELECT first_name, last_name, email
FROM students
WHERE gpa >= 3.5
ORDER BY gpa DESC;

-- A2: List Computer Science courses carrying 4 credits.
-- Filters courses where department is 'Computer Science' and credits equal 4.
SELECT course_name, course_code, instructor
FROM courses
WHERE department = 'Computer Science' 
  AND credits = 4;

-- A3: Categorize student standing based on GPA using a CASE expression.
-- Applies conditional logic to group GPA into 'Honors', 'Good', and 'Probation'.
SELECT 
    first_name || ' ' || last_name AS full_name,
    gpa,
    CASE 
        WHEN gpa >= 3.7 THEN 'Honors'
        WHEN gpa >= 3.0 AND gpa <= 3.69 THEN 'Good'
        ELSE 'Probation'
    END AS standing
FROM students;

-- A4: Students with email domain 'email.com' enrolled on or after 1-JAN-2024.
-- Uses LIKE for domain matching and date filtering on students.enrollment_date.
SELECT 
    first_name || ' ' || last_name AS full_name,
    enrollment_date
FROM students
WHERE email LIKE '%@email.com'
  AND enrollment_date >= TO_DATE('2024-01-01', 'YYYY-MM-DD')
ORDER BY enrollment_date ASC;


-- ============================================================================
-- SECTION B: AGGREGATION AND GROUPING (20 pts)
-- ============================================================================

-- B1: Average salary per department rounded to 2 decimal places.
-- Aggregates average salary per department.
SELECT 
    d.department_name,
    ROUND(AVG(e.salary), 2) AS avg_salary
FROM departments d
JOIN employees e ON d.department_name = e.department
GROUP BY d.department_name
ORDER BY avg_salary DESC;

-- B2: Course name and total enrollment count (including zero enrollments).
-- Uses a LEFT JOIN to ensure courses with no enrollments are included.
SELECT 
    c.course_name,
    COUNT(e.enrollment_id) AS total_enrolled
FROM courses c
LEFT JOIN enrollments e ON c.course_id = e.course_id
GROUP BY c.course_id, c.course_name
ORDER BY total_enrolled DESC;

-- B3: Courses with more than 5 enrollments using HAVING.
-- Groups by course and filters aggregated enrollment counts > 5.
SELECT 
    c.course_name,
    COUNT(e.enrollment_id) AS total_enrolled
FROM courses c
JOIN enrollments e ON c.course_id = e.course_id
GROUP BY c.course_id, c.course_name
HAVING COUNT(e.enrollment_id) > 5;

-- B4: Average enrollment score per student for non-null scores.
-- Filters out NULL scores before aggregating and rounds average score to 1 decimal place.
SELECT 
    s.first_name || ' ' || s.last_name AS full_name,
    ROUND(AVG(e.score), 1) AS avg_score
FROM students s
JOIN enrollments e ON s.student_id = e.student_id
WHERE e.score IS NOT NULL
GROUP BY s.student_id, s.first_name, s.last_name;

-- B5: Highest, lowest, and average GPA across all students.
-- Uses MAX, MIN, and AVG aggregate functions in a single query.
SELECT 
    MAX(gpa) AS highest_gpa,
    MIN(gpa) AS lowest_gpa,
    ROUND(AVG(gpa), 2) AS average_gpa
FROM students;


-- ============================================================================
-- SECTION C: JOINS (25 pts)
-- ============================================================================

-- C1: Student name, course name, and grade using INNER JOINs.
-- Connects STUDENTS, ENROLLMENTS, and COURSES tables.
SELECT 
    s.first_name || ' ' || s.last_name AS student_name,
    c.course_name,
    e.grade
FROM enrollments e
JOIN students s ON e.student_id = s.student_id
JOIN courses c ON e.course_id = c.course_id;

-- C2: Courses with matching department budget using LEFT JOIN.
-- Retains all courses even if no matching department budget exists.
SELECT 
    c.course_name,
    c.course_code,
    c.department,
    d.budget
FROM courses c
LEFT JOIN departments d ON c.department = d.department_name;

-- C3: Employee name with manager name using a SELF JOIN.
-- Uses NVL to substitute 'No Manager' for employees with no manager.
SELECT 
    e.first_name || ' ' || e.last_name AS employee_name,
    NVL(m.first_name || ' ' || m.last_name, 'No Manager') AS manager_name
FROM employees e
LEFT JOIN employees m ON e.manager_id = m.employee_id;

-- C4: Students with no enrollments using LEFT JOIN and NULL filter.
-- Identifies un-enrolled students without using a subquery.
SELECT 
    s.student_id,
    s.first_name || ' ' || s.last_name AS full_name,
    s.email
FROM students s
LEFT JOIN enrollments e ON s.student_id = e.student_id
WHERE e.enrollment_id IS NULL;

-- C5: Department overview: manager name and total employee count.
-- Joins DEPARTMENTS with EMPLOYEES for managers and aggregates department employees.
SELECT 
    d.department_name,
    NVL(m.first_name || ' ' || m.last_name, 'No Manager') AS manager_name,
    COUNT(e.employee_id) AS employee_count
FROM departments d
LEFT JOIN employees m ON d.manager_id = m.employee_id
LEFT JOIN employees e ON d.department_name = e.department
GROUP BY d.department_id, d.department_name, m.first_name, m.last_name;


-- ============================================================================
-- SECTION D: SUBQUERIES (20 pts)
-- ============================================================================

-- D1: Students enrolled in "PL/SQL Programming" (CS202) using subqueries.
-- Avoids JOINs in the main query by using nested IN subqueries.
SELECT first_name || ' ' || last_name AS full_name
FROM students
WHERE student_id IN (
    SELECT student_id 
    FROM enrollments 
    WHERE course_id IN (
        SELECT course_id 
        FROM courses 
        WHERE course_code = 'CS202'
    )
);

-- D2: Courses with average score above overall average score across all enrollments.
-- Correlated subquery calculates course average score and compares to global average.
SELECT c.course_id, c.course_name
FROM courses c
WHERE (
    SELECT AVG(score) 
    FROM enrollments e 
    WHERE e.course_id = c.course_id
) > (
    SELECT AVG(score) 
    FROM enrollments
);

-- D3: Highest paid employee(s) within their own department.
-- Uses a correlated subquery to match salary to the department maximum.
SELECT e.employee_id, e.first_name || ' ' || e.last_name AS full_name, e.department, e.salary
FROM employees e
WHERE e.salary = (
    SELECT MAX(salary)
    FROM employees emp
    WHERE emp.department = e.department
);

-- D4: Courses with zero enrollments using NOT IN with a subquery.
-- Selects courses whose IDs do not appear in the enrollments table.
SELECT course_code, course_name
FROM courses
WHERE course_id NOT IN (
    SELECT DISTINCT course_id 
    FROM enrollments 
    WHERE course_id IS NOT NULL
);


-- ============================================================================
-- SECTION E: DATA DEFINITION & MANIPULATION (15 pts)
-- ============================================================================

-- E1: Add foreign key column advisor_id to STUDENTS referencing EMPLOYEES.
ALTER TABLE students 
ADD advisor_id NUMBER CONSTRAINT fk_students_advisor REFERENCES employees(employee_id);

-- E2: Raise salary by 5% for Engineering department employees.
UPDATE employees
SET salary = salary * 1.05
WHERE department = 'Engineering';

-- E3 Verification: Preview rows before deletion.
SELECT * 
FROM enrollments
WHERE status = 'Active' 
  AND grade = 'C' 
  AND score < 73;

-- E3 Execution: Delete target enrollment records.
DELETE FROM enrollments
WHERE status = 'Active' 
  AND grade = 'C' 
  AND score < 73;

-- E4: Create view honor_roll for students with GPA >= 3.7.
-- Oracle does not allow ORDER BY inside a view definition, so the sort
-- is applied to the verification query instead.
CREATE OR REPLACE VIEW honor_roll AS
SELECT 
    first_name || ' ' || last_name AS full_name,
    gpa,
    enrollment_date
FROM students
WHERE gpa >= 3.7;

-- E4 Verification Query:
SELECT * FROM honor_roll ORDER BY gpa DESC;


-- ============================================================================
-- SECTION F: BONUS (5 pts Extra Credit)
-- ============================================================================

-- F1: Rank students by GPA within their enrollment cohort using DENSE_RANK().
-- Cohorts are defined by distinct enrollment_date values.
SELECT 
    first_name || ' ' || last_name AS student_name,
    enrollment_date,
    gpa,
    DENSE_RANK() OVER (PARTITION BY enrollment_date ORDER BY gpa DESC) AS cohort_rank
FROM students
ORDER BY enrollment_date, cohort_rank;