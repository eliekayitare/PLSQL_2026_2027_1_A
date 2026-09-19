--===============================
--SECTION A: Filtering, Sorting, and Expressions
--================================

-- A1: Selects students with a GPA of 3.5 or higher and displays their names and email addresses from highest to lowest GPA.

SELECT first_name, last_name, email
FROM students
WHERE gpa >= 3.5
ORDER BY gpa DESC;

-- A2: select the courses name and code with computer science department and with 4 credit 

SELECT course_name, course_code, instructor
FROM courses
WHERE department = 'Computer Science'
  AND credits = 4;

  -- A3: Uses CASE to classify each student according to their GPA.

SELECT first_name,
       last_name,
       CASE
           WHEN gpa >= 3.7 THEN 'Honors'
           WHEN gpa >= 3.0 THEN 'Good'
           ELSE 'Probation'
       END AS standing
FROM students;


-- A4: Selects students using the email.com domain who enrolled on or after January 1, 2024, ordered by enrollment date.

SELECT first_name,
       last_name,
       enrollment_date
FROM students
WHERE email LIKE '%@email.com'
  AND enrollment_date >= DATE '2024-01-01'
ORDER BY enrollment_date;

--===============================
-- SECTION B: Aggregation and Grouping
--===============================

-- B1: Shows each department and the average salary of its employees, rounded to two decimal places and ordered from highest to lowest.

SELECT department,
       ROUND(AVG(salary), 2) AS average_salary
FROM employees
GROUP BY department
ORDER BY average_salary DESC;


-- B2: Shows each course and the number of students enrolled, including courses that have no enrollments.

SELECT c.course_name,
       COUNT(e.student_id) AS enrollment_count
FROM courses c
LEFT JOIN enrollments e
    ON c.course_id = e.course_id
GROUP BY c.course_name
ORDER BY enrollment_count DESC;


-- B3: Shows courses that have more than five enrollments.

SELECT c.course_name,
       COUNT(e.student_id) AS enrollment_count
FROM courses c
JOIN enrollments e
    ON c.course_id = e.course_id
GROUP BY c.course_name
HAVING COUNT(e.student_id) > 5;


-- B4: Shows each student's full name and average score,including only students with at least one non-NULL score.

SELECT s.first_name || ' ' || s.last_name AS full_name,
       ROUND(AVG(e.score), 1) AS average_score
FROM students s
JOIN enrollments e
    ON s.student_id = e.student_id
GROUP BY s.first_name, s.last_name
HAVING COUNT(e.score) > 0;


-- B5: Shows the highest, lowest, and average GPA of all students.

SELECT MAX(gpa) AS highest_gpa,
       MIN(gpa) AS lowest_gpa,
       AVG(gpa) AS average_gpa
FROM students;