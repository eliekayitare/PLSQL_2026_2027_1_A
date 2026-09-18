
--SQL FILE for assignment 1
---Section A
--A1: I used simple SELECT statements and WHERE to get the required condition, and since we have no GPA column 
--we can't see the descending order so I had to add a temporary gpa column to see it
SELECT first_name,last_name,email FROM students WHERE gpa>=3.5 ORDER BY gpa DESC;

--A2: Still on SELECT but now two conditions on department and credits
SELECT course_name, course_code, instructor FROM courses  WHERE department='Computer Science' AND credits=4;

--A3: CASE functions as ELSE IF ELSE loop but to be sure I didn't use ELSE. Case is introduced as a column so that's why FROM students comes after all CASE WHEN statements.
SELECT first_name||' '||last_name as student_name,CASE WHEN gpa >=3.7 THEN 'Honors' WHEN gpa BETWEEN 3.0 AND 3.69 THEN 'Good' WHEN gpa <3.0 THEN 'Probation' END AS standing FROM students;
