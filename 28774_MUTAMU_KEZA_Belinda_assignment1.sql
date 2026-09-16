
/* ============================================================
   SECTION A: Filtering, Sorting, and Expressions
   ============================================================ */

-- A1: Students with GPA of 3.5 or higher
SELECT first_name, last_name, email 
FROM students 
WHERE gpa >= 3.5 
ORDER BY gpa DESC;

-- A2: Courses that have 4 credits and belong to the Computer Science department
SELECT course_name, course_code, instructor 
FROM courses 
WHERE credits = 4 AND department = 'Computer Science';

-- A3: Case logic to classify GPA into categories such as Honors, Good, and Probation
SELECT first_name, last_name,
    CASE 
        WHEN gpa >= 3.7 THEN 'Honors'
        WHEN gpa >= 3.0 AND gpa < 3.7 THEN 'Good'
        ELSE 'Probation'
    END AS Category
FROM students;

-- A4: Students whose email domain is email.com
SELECT first_name, last_name, enrollment_date 
FROM students
WHERE email LIKE '%@email.com' 
AND enrollment_date >= DATE '2024-01-01' 
ORDER BY enrollment_date;

/* ============================================================
   SECTION B: Aggregation and Grouping
   ============================================================ */

-- B1: Department name and average salary of its employees, rounded to 2 decimal places, sorted descending
SELECT d.department_name, ROUND(AVG(e.salary), 2) AS Average_salary 
FROM departments d 
JOIN employees e ON e.department = d.department_name 
GROUP BY d.department_name 
ORDER BY AVG(e.salary) DESC;

-- B2: Course name and number of students enrolled, including courses with no enrollment, ordered descending
SELECT c.course_name, COUNT(e.student_id) AS Total_students 
FROM courses c 
LEFT JOIN enrollments e ON c.course_id = e.course_id 
GROUP BY c.course_name 
ORDER BY COUNT(e.student_id) DESC;

-- B3: Courses with more than 5 students enrolled
SELECT c.course_name, COUNT(e.student_id) AS More_than_five 
FROM courses c 
JOIN enrollments e ON e.course_id = c.course_id 
GROUP BY c.course_name 
HAVING COUNT(e.student_id) > 5;

-- B4: Student full name and average score (rounded to 1 decimal) for students with at least one non-null score
SELECT s.first_name || ' ' || s.last_name AS Full_Name, 
    ROUND(AVG(e.score), 1) AS Average_Score
FROM enrollments e 
JOIN students s ON e.student_id = s.student_id 
GROUP BY e.student_id, s.first_name, s.last_name 
HAVING COUNT(e.score) > 0;

-- B5: Highest, lowest, and average GPA across all students
SELECT MAX(gpa) AS Highest_gpa, 
    MIN(gpa) AS Lowest_gpa, 
    AVG(gpa) AS Average_gpa 
FROM students;

/* ============================================================
   SECTION C: Joins
   ============================================================ */

-- C1: All enrollments, students, and the marks they got in their courses
SELECT s.first_name || ' ' || s.last_name AS Full_Name, 
    c.course_name, 
    e.score 
FROM enrollments e 
INNER JOIN students s ON e.student_id = s.student_id 
INNER JOIN courses c ON e.course_id = c.course_id;

-- C2: Courses with the budget of their department
SELECT c.course_name, d.budget 
FROM courses c 
LEFT JOIN departments d ON d.department_name = c.department;

-- C3: Employees with their manager
SELECT e.first_name AS Employee_name, 
    NVL(mngr.first_name, 'No manager') AS Manager_name 
FROM employees e 
LEFT JOIN employees mngr ON e.manager_id = mngr.employee_id;

-- C4: Students with no enrollment at all
SELECT s.first_name || ' ' || s.last_name AS Full_Name 
FROM students s 
LEFT JOIN enrollments e ON s.student_id = e.student_id 
WHERE e.student_id IS NULL;

-- C5: Departments with the number of employees in each
SELECT d.department_name, 
    mngr.first_name || ' ' || mngr.last_name AS Manager_name, 
    COUNT(e.employee_id) AS Total_employees 
FROM departments d 
JOIN employees mngr ON d.manager_id = mngr.employee_id 
LEFT JOIN employees e ON d.department_name = e.department_name 
GROUP BY d.department_name, mngr.first_name, mngr.last_name;
