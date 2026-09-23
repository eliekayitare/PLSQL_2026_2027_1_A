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

