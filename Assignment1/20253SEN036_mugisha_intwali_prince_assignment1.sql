--Assignment1 Queries.

SECTION A

--A1.
--Queries to retrieve the frist name, last name, email and GPA of students with 
--equal to 3.5 and above

SELECT FIRST_NAME, LAST_NAME, EMAIL, GPA FROM STUDENTS 
WHERE GPA >= 3.5
ORDER BY GPA DESC;

--A2.
--Query to retrieve a list of all courses in the computer science department
--that carry 4 credits

SELECT COURSE_NAME, COURSE_CODE,INSTRUCTOR FROM COURSES C
WHERE DEPARTMENT = 'Computer Science';

--A3.
--This query make a report for students report of GPA grading

SELECT 
    FIRST_NAME || ' ' || LAST_NAME AS STUDENT_NAME, 
    CASE
        WHEN GPA >= 3.7 THEN 'Honors'
        WHEN GPA BETWEEN 3.0 AND 3.69 THEN 'Good'
        WHEN GPA < 3.0 THEN 'Probation'
        ELSE 'Unclassified'
    END AS CLASSES  
FROM STUDENTS;

A4.
--This query is returning the students with email that contain 'email.com' in there emails and 
-- they enrolled after 01-jan-2024

SELECT FIRST_NAME || ' ' || LAST_NAME AS STUDENT_NAME, ENROLLMENT_DATE FROM STUDENTS
WHERE EMAIL LIKE '%email.com' AND ENROLLMENT_DATE > DATE '2024-01-01'
ORDER BY ENROLLMENT_DATE;

SECTION B

B1.
--This query shows each department name and the average salary
--of it's employees

SELECT DEPARTMENT, ROUND(AVG(SALARY), 2) AS AVG_SALARY FROM EMPLOYEES 
GROUP BY DEPARTMENT
ORDER BY AVG(SALARY) DESC;

B2.

--This query shows each course name and how many students enrolled in it

SELECT   c.COURSE_NAME,  COUNT(e.COURSE_ID) AS ENROLLMENT_COUNT FROM COURSES c
LEFT JOIN ENROLLMENTS e ON c.COURSE_ID = e.COURSE_ID
GROUP BY c.COURSE_ID, c.COURSE_NAME
ORDER BY ENROLLMENT_COUNT DESC;

B3.

--This query shows each course name and how many students enrolled in it
--having the enrolled students grater tahn 5

SELECT  c.COURSE_NAME, COUNT(e.COURSE_ID) AS ENROLLMENT_COUNT FROM COURSES c
LEFT JOIN ENROLLMENTS e ON c.COURSE_ID = e.COURSE_ID
GROUP BY c.COURSE_ID, c.COURSE_NAME HAVING COUNT(e.course_id) > 5
ORDER BY ENROLLMENT_COUNT DESC;

B4.

--This query show the full student name and the average score across all courses
--this only include students with at least one enrollement with a non-null score

SELECT   s.FIRST_NAME || ' ' || s.LAST_NAME AS STUDENT_NAME, ROUND(AVG(e.SCORE), 1) AS AVERAGE_SCORE
FROM STUDENTS s
JOIN ENROLLMENTS e ON s.STUDENT_ID = e.STUDENT_ID
WHERE e.SCORE IS NOT NULL
GROUP BY s.STUDENT_ID, s.FIRST_NAME, s.LAST_NAME;

B5.

--This query shows the lowest, highest and the average GPA across all students

SELECT 
    MAX(GPA) AS HIGHEST_GPA,
    MIN(GPA) AS LOWEST_GPA,
    ROUND(AVG(GPA), 2) AS AVERAGE_GPA
FROM STUDENTS;

SECTION C

C1.

--This query shows all enrollments as student name and grade using innerjoin

SELECT 
    s.FIRST_NAME || ' ' || s.LAST_NAME AS STUDENT_NAME,
    c.COURSE_NAME,
    e.GRADE
FROM ENROLLMENTS e
INNER JOIN STUDENTS s ON e.STUDENT_ID = s.STUDENT_ID
INNER JOIN COURSES c ON e.COURSE_ID = c.COURSE_ID;

C2.

--This query show every course together with the department's budget for
--the department that offers it

SELECT 
    c.COURSE_NAME,
    c.DEPARTMENT,
    d.BUDGET AS DEPARTMENT_BUDGET
FROM COURSES c
LEFT JOIN DEPARTMENTS d ON c.DEPARTMENT = d.DEPARTMENT_NAME;

C3.

--This query shows a list of employees next to there  managers
-- for employees with not manager we are showing 'No manager' instead of null
SELECT 
    e.FIRST_NAME || ' ' || e.LAST_NAME AS EMPLOYEE_NAME,
    NVL(m.FIRST_NAME || ' ' || m.LAST_NAME, 'No Manager') AS MANAGER_NAME
FROM EMPLOYEES e
LEFT JOIN EMPLOYEES m ON e.MANAGER_ID = m.EMPLOYEE_ID;

C4.

--THIS query lists all students without enrollment

SELECT 
    s.STUDENT_ID,
    s.FIRST_NAME || ' ' || s.LAST_NAME AS STUDENT_NAME
FROM STUDENTS s
LEFT JOIN ENROLLMENTS e ON s.STUDENT_ID = e.STUDENT_ID
WHERE e.STUDENT_ID IS NULL;

C5.

--This query lista all departments along with the name of there manager
--and the number of employees in the department

SELECT 
    d.DEPARTMENT_NAME,
    COALESCE(m.FIRST_NAME || ' ' || m.LAST_NAME, 'No Manager') AS MANAGER_NAME,
    COUNT(e.EMPLOYEE_ID) AS EMPLOYEE_COUNT
FROM DEPARTMENTS d
LEFT JOIN EMPLOYEES m ON d.MANAGER_ID = m.EMPLOYEE_ID
LEFT JOIN EMPLOYEES e ON d.DEPARTMENT_NAME = e.DEPARTMENT
GROUP BY d.DEPARTMENT_NAME, m.FIRST_NAME, m.LAST_NAME;

SECTION D

D1.

-- this query lists all students who are enrolled in PL-SQL
--programming language

SELECT FIRST_NAME||' '||LAST_NAME AS STUDENT_NAME FROM STUDENTS
WHERE STUDENT_ID IN 
(SELECT STUDENT_ID FROM ENROLLMENTS
WHERE COURSE_ID = 
(SELECT COURSE_ID FROM COURSES
WHERE COURSE_CODE = 'CS202'));

D2.

--This query will show all every course whose average enrollment score is above 
--the overall average score across all enrollments

SELECT C.COURSE_NAME FROM COURSES C
WHERE ( SELECT AVG(E.SCORE)  FROM ENROLLMENTS E
    WHERE E.COURSE_ID = C.COURSE_ID) > 
    (SELECT AVG(SCORE) FROM ENROLLMENTS);

D3.

--This query shows the employees with the highest salaryin their department

SELECT FIRST_NAME || ' ' || LAST_NAME AS EMPLOYEE_NAME, DEPARTMENT, SALARY
FROM EMPLOYEES E
WHERE SALARY = (
    SELECT MAX(SALARY)
    FROM EMPLOYEES
    WHERE DEPARTMENT = E.DEPARTMENT
);

D4.

--This query returns the names of courses that have never had
--a single enrollment

SELECT COURSE_NAME FROM COURSES
WHERE COURSE_ID NOT IN (
    SELECT COURSE_ID
    FROM ENROLLMENTS
);


SECTION E

E1

--This statement adds an attribute called advisor_id to student table

ALTER TABLE STUDENTS
ADD (
    ADVISOR_ID NUMBER,
    CONSTRAINT FK_STUDENT_ADVISOR
    FOREIGN KEY (ADVISOR_ID)
    REFERENCES EMPLOYEES(EMPLOYEE_ID)
);

E2.

--This statement increases the employee salary by 5% in enneering department

UPDATE EMPLOYEES
SET SALARY = SALARY * 1.05
WHERE DEPARTMENT = 'Engineering';

E3.

--This query shiw the row that am going to delete

SELECT * FROM ENROLLMENTS
WHERE STATUS = 'Active'
  AND GRADE = 'C'
  AND SCORE < 73;

--This statement deletes all the students with 'active' status and
--grade = 'c' and score below 73

DELETE FROM ENROLLMENTS
WHERE STATUS = 'Active'
  AND GRADE = 'C'
  AND SCORE < 73;


E4.

--This statement create view called honor_roll

CREATE VIEW HONOR_ROLL AS
SELECT FIRST_NAME || ' ' || LAST_NAME AS FULL_NAME,
       GPA,
       ENROLLMENT_DATE
FROM STUDENTS
WHERE GPA >= 3.7
ORDER BY GPA DESC;

--This is used to check the veiw honor_roll
SELECT * FROM HONOR_ROLL;


SECTION F

--This query ranks the students based on their GPA within their own
--enrollment cohort

SELECT FIRST_NAME || ' ' || LAST_NAME AS STUDENT_NAME, ENROLLMENT_DATE, GPA,
       RANK() OVER (
           PARTITION BY ENROLLMENT_DATE
           ORDER BY GPA DESC
       ) AS GPA_RANK
FROM STUDENTS;
