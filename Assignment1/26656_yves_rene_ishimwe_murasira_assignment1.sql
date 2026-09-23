-- A1: Select only the requested columns from STUDENTS, keep students with
-- GPA >= 3.5, and sort by GPA from highest to lowest.

SELECT first_name, last_name, email
FROM   students
WHERE  gpa >= 3.5
ORDER BY gpa DESC;

-- A2: Filter COURSES by department name and credits = 4, and show only
-- course name, course code and instructor.
SELECT course_name, course_code, instructor
FROM   courses
WHERE  department = 'Computer Science'
AND    credits = 4;

-- A3: CASE evaluates top to bottom, so the first true branch wins:
-- >= 3.7 Honors, else >= 3.0 Good, everything else Probation.
-- || concatenates first and last name into one column.
SELECT first_name || ' ' || last_name AS student_name,
       CASE
           WHEN gpa >= 3.7 THEN 'Honors'
           WHEN gpa >= 3.0 THEN 'Good'
           ELSE 'Probation'
       END AS standing
FROM   students;

-- A4: LIKE '%@email.com' matches the email domain (LOWER makes it
-- case-insensitive). enrollment_date comes from STUDENTS, not ENROLLMENTS.
-- DATE '2024-01-01' is an ANSI date literal; >= gives "on or after".
SELECT first_name || ' ' || last_name AS student_name,
       enrollment_date
FROM   students
WHERE  LOWER(email) LIKE '%@email.com'
AND    enrollment_date >= DATE '2024-01-01'
ORDER BY enrollment_date;