
--SQL FILE for assignment 1
---Section A
--A1: I used simple SELECT statements and WHERE to get the required condition, and since we have no GPA column 
--we can't see the descending order so I had to add a temporary gpa column to see it
SELECT first_name,last_name,email FROM students WHERE gpa>=3.5 ORDER BY gpa DESC;

--A2: Still on SELECT but now two conditions on department and credits
SELECT course_name, course_code, instructor FROM courses  WHERE department='Computer Science' AND credits=4;

--A3: 
