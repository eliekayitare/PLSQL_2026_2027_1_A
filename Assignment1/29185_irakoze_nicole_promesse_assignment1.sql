--===============================
--SECTION A: Filtering, Sorting, and Expressions
--================================

-- A1: Selects students with a GPA of 3.5 or higher and
-- displays their names and email addresses from highest to lowest GPA.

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


-- A4: Selects students using the email.com domain who enrolled
-- on or after January 1, 2024, ordered by enrollment date.
