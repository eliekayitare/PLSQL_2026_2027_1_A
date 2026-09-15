-- ============================================================
-- SECTION A: FILTERING, SORTING, AND EXPRESSIONS
-- ============================================================


-- A1. List the first name, last name, and email of all students
-- with a GPA of 3.5 or higher.
-- The results are ordered from the highest GPA to the lowest GPA.

SELECT first_name,
       last_name,
       email
FROM students
WHERE gpa >= 3.5
ORDER BY gpa DESC;


-- A2. List all courses in the Computer Science department
-- that carry 4 credits.
-- Display the course name, course code, and instructor.

SELECT course_name,
       course_code,
       instructor
FROM courses
WHERE department = 'Computer Science'
  AND credits = 4;


-- A3. Use CASE to assign a standing to every student based on GPA.
-- GPA of 3.7 or higher = Honors.
-- GPA from 3.0 to 3.69 = Good.
-- GPA below 3.0 = Probation.

SELECT first_name || ' ' || last_name AS student_name,
       CASE
           WHEN gpa >= 3.7 THEN 'Honors'
           WHEN gpa >= 3.0 THEN 'Good'
           ELSE 'Probation'
       END AS standing
FROM students;


-- A4. List all students whose email domain is email.com
-- and whose enrollment date is on or after 1-JAN-2024.
-- The enrollment_date must come from the STUDENTS table.
-- Results are sorted by enrollment date.

SELECT first_name || ' ' || last_name AS student_name,
       enrollment_date
FROM students
WHERE LOWER(email) LIKE '%@email.com'
  AND enrollment_date >= DATE '2024-01-01'
ORDER BY enrollment_date;
