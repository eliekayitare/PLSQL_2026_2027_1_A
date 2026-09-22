ASSIGNMENT1 REPORT

SECTION A
A1. In this Queries we had to retrieve the frist name, last name, email and GPA of students which
equal to 3.5 and above, I used a where clouse to achieve this. The query i wrote is this and it was able to run successfully.

SELECT FIRST_NAME, LAST_NAME, EMAIL, GPA FROM STUDENTS 
WHERE GPA >= 3.5
ORDER BY GPA DESC;

A2. In this query we had to retrieve a list of all courses in the computer science department
that carry 4 credits, I also used a where  cluase to get to this and it was able to run successfully

SELECT COURSE_NAME, COURSE_CODE,INSTRUCTOR FROM COURSES C
WHERE DEPARTMENT = 'Computer Science';

A3. This query was about making a report of students GPA grading using case statement this is how i did it I  compeared a range of GPA and returned the respective outcome on THEN statement where the condition was true.

SELECT 
    FIRST_NAME || ' ' || LAST_NAME AS STUDENT_NAME, 
    CASE
        WHEN GPA >= 3.7 THEN 'Honors'
        WHEN GPA BETWEEN 3.0 AND 3.69 THEN 'Good'
        WHEN GPA < 3.0 THEN 'Probation'
        ELSE 'Unclassified'
    END AS CLASSES  
FROM STUDENTS;

A4. In this query we are returning the students with email that contain 'email.com' in there emails and enrolled after 01-jan-2024. to achieve this goal I used the LIKE statment that checks for similarity in strings, and those are my results. It was able to run successfully.

SELECT FIRST_NAME || ' ' || LAST_NAME AS STUDENT_NAME, ENROLLMENT_DATE FROM STUDENTS
WHERE EMAIL LIKE '%email.com' AND ENROLLMENT_DATE > DATE '2024-01-01'
ORDER BY ENROLLMENT_DATE;

SECTION B

B1. In this query we had to show each department name and the average salaryof it's employees
to achieve that we had to use the group by statement where we grouped the employees accordnig to their departments. The query was able to run successfully.

SELECT DEPARTMENT, ROUND(AVG(SALARY), 2) AS AVG_SALARY FROM EMPLOYEES 
GROUP BY DEPARTMENT
ORDER BY AVG(SALARY) DESC;

B2. In this query we are showing each course name and how many students enrolled in it, since the course_name and the course_id are not in the same table we had to use the JOIN to join the courses table and the enrollments table. the code is below and it was able to run successfully 

SELECT   c.COURSE_NAME,  COUNT(e.COURSE_ID) AS ENROLLMENT_COUNT FROM COURSES c
LEFT JOIN ENROLLMENTS e ON c.COURSE_ID = e.COURSE_ID
GROUP BY c.COURSE_ID, c.COURSE_NAME
ORDER BY ENROLLMENT_COUNT DESC;

B3. Here we had to shows each course name and how many students enrolled in it, but the course must have the enrolled students grater tahn 5. To do this I used the group by statement to group the courses and use having to only show the courses with more than 5 students. The code is below and it was able to run succesfully 

SELECT  c.COURSE_NAME, COUNT(e.COURSE_ID) AS ENROLLMENT_COUNT FROM COURSES c
LEFT JOIN ENROLLMENTS e ON c.COURSE_ID = e.COURSE_ID
GROUP BY c.COURSE_ID, c.COURSE_NAME HAVING COUNT(e.course_id) > 5
ORDER BY ENROLLMENT_COUNT DESC;

B4. For this query we had to show the full student name and the average score across all courses this only include students with at least one enrollement with a non-null score, to get to this we used the join the two tables sudents and enrollments that contained names and the score. the code was able to run successfully, below is the code. 

SELECT   s.FIRST_NAME || ' ' || s.LAST_NAME AS STUDENT_NAME, ROUND(AVG(e.SCORE), 1) AS AVERAGE_SCORE
FROM STUDENTS s
JOIN ENROLLMENTS e ON s.STUDENT_ID = e.STUDENT_ID
WHERE e.SCORE IS NOT NULL
GROUP BY s.STUDENT_ID, s.FIRST_NAME, s.LAST_NAME;

B5. In this query we are showing the lowest, highest and the average GPA across all students using the max, min, and rounded avg to get clean results, the code was able to run successfully and there below it is.

SELECT 
    MAX(GPA) AS HIGHEST_GPA,
    MIN(GPA) AS LOWEST_GPA,
    ROUND(AVG(GPA), 2) AS AVERAGE_GPA
FROM STUDENTS;

SECTION C

C1. For this query we are showing all enrollments as student name and grade using inner join to join the enrollments, students, and the courses tables which contain the informstion we need. The code is clean and was able to run successfully.

SELECT 
    s.FIRST_NAME || ' ' || s.LAST_NAME AS STUDENT_NAME,
    c.COURSE_NAME,
    e.GRADE
FROM ENROLLMENTS e
INNER JOIN STUDENTS s ON e.STUDENT_ID = s.STUDENT_ID
INNER JOIN COURSES c ON e.COURSE_ID = c.COURSE_ID;

C2. In this query we are showing every course together with the department's budget for the department that offers it, to achieve this we had to join the courses and the departments tables since the information belong in different tables, the code was able to return the expected results and it is there below.

SELECT 
    c.COURSE_NAME,
    c.DEPARTMENT,
    d.BUDGET AS DEPARTMENT_BUDGET
FROM COURSES c
LEFT JOIN DEPARTMENTS d ON c.DEPARTMENT = d.DEPARTMENT_NAME;

C3. On this query we ahd to return a list of employees next to there  managers for employees with no manager we are showing 'No manager' instead of null using the nvl function, we also had to make a self join of the employees to get clean results the code was able to run smoothly.

SELECT 
    e.FIRST_NAME || ' ' || e.LAST_NAME AS EMPLOYEE_NAME,
    NVL(m.FIRST_NAME || ' ' || m.LAST_NAME, 'No Manager') AS MANAGER_NAME
FROM EMPLOYEES e
LEFT JOIN EMPLOYEES m ON e.MANAGER_ID = m.EMPLOYEE_ID;

C4. For this query we are listing all students without enrollment, to do this we are using the join statement to join students and enrllments tables, the code is running smoothly and there below it is.

SELECT 
    s.STUDENT_ID,
    s.FIRST_NAME || ' ' || s.LAST_NAME AS STUDENT_NAME
FROM STUDENTS s
LEFT JOIN ENROLLMENTS e ON s.STUDENT_ID = e.STUDENT_ID
WHERE e.STUDENT_ID IS NULL;

C5. In this query we listed all departments along with the name of there manager and the number of employees in the department using the left join and group by statements to achieve the goals as specified in the quation. te code is clean and ir was able to run successfully.

SELECT 
    d.DEPARTMENT_NAME,
    COALESCE(m.FIRST_NAME || ' ' || m.LAST_NAME, 'No Manager') AS MANAGER_NAME,
    COUNT(e.EMPLOYEE_ID) AS EMPLOYEE_COUNT
FROM DEPARTMENTS d
LEFT JOIN EMPLOYEES m ON d.MANAGER_ID = m.EMPLOYEE_ID
LEFT JOIN EMPLOYEES e ON d.DEPARTMENT_NAME = e.DEPARTMENT
GROUP BY d.DEPARTMENT_NAME, m.FIRST_NAME, m.LAST_NAME;

SECTION D

D1. Here we had to lists all students who are enrolled in PL-SQL programming language with course code 'CS202', to do this we had to nest the query that get the cousre with this course code in the query that lists the students enrolled in the course selected, and all of that was to be nested in another query that show the acual names of the students based on the student_ids enrolled in the course. The code is down below and it was able to run succesfully.

SELECT FIRST_NAME||' '||LAST_NAME AS STUDENT_NAME FROM STUDENTS
WHERE STUDENT_ID IN 
(SELECT STUDENT_ID FROM ENROLLMENTS
WHERE COURSE_ID = 
(SELECT COURSE_ID FROM COURSES
WHERE COURSE_CODE = 'CS202'));

D2. For this query we had show every course whose average enrollment score is above the overall average score across all enrollments, to do this we nested the query to find the average score of each course and grouped them by their IDs to create another table from which we got the course names. Below is the clean running code.

SELECT C.COURSE_NAME FROM COURSES C
WHERE ( SELECT AVG(E.SCORE)  FROM ENROLLMENTS E
    WHERE E.COURSE_ID = C.COURSE_ID) > 
    (SELECT AVG(SCORE) FROM ENROLLMENTS);

D3. Here we are showing the employees with the highest salary in their department using a subquery that returns the max salary of each department. below is a clean running code. 

SELECT FIRST_NAME || ' ' || LAST_NAME AS EMPLOYEE_NAME, DEPARTMENT, SALARY
FROM EMPLOYEES E
WHERE SALARY = (
    SELECT MAX(SALARY)
    FROM EMPLOYEES
    WHERE DEPARTMENT = E.DEPARTMENT
);

D4. This query returns the names of courses that have never had a single enrollment usig a subquery select course ids that have never been enrolled in.

SELECT COURSE_NAME FROM COURSES
WHERE COURSE_ID NOT IN (
    SELECT COURSE_ID
    FROM ENROLLMENTS
);

SECTION E

E1. In this statement we are adding an attribute called advisor_id to student table using the ATLER TABLE statement.the code is running smoothly.

ALTER TABLE STUDENTS
ADD (
    ADVISOR_ID NUMBER,
    CONSTRAINT FK_STUDENT_ADVISOR
    FOREIGN KEY (ADVISOR_ID)
    REFERENCES EMPLOYEES(EMPLOYEE_ID)
);

E2. This statement increases the employee salary by 5% in engineering department using the UPDATE statement. the code is clean and running.

UPDATE EMPLOYEES
SET SALARY = SALARY * 1.05
WHERE DEPARTMENT = 'Engineering';

E3. Here we are going to delete enrollents that are active, have grade 'c' and score below 73 this query shows the row that am going to delete.

SELECT * FROM ENROLLMENTS
WHERE STATUS = 'Active'
  AND GRADE = 'C'
  AND SCORE < 73;

This statement deletes all the students with 'active' status and grade = 'c' and score below 73

DELETE FROM ENROLLMENTS
WHERE STATUS = 'Active'
  AND GRADE = 'C'
  AND SCORE < 73;

E4. In this statement we are going to create view called honor_roll with Student names, GPA and their enrollment date, but we will only keep those with GPA 3.7 and above ordered from the highest rank.

CREATE VIEW HONOR_ROLL AS
SELECT FIRST_NAME || ' ' || LAST_NAME AS FULL_NAME,
       GPA,
       ENROLLMENT_DATE
FROM STUDENTS
WHERE GPA >= 3.7
ORDER BY GPA DESC;

This is used to check the veiw honor_roll
SELECT * FROM HONOR_ROLL;

SECTION F

This query ranks the students based on their GPA within their own enrollment cohort

SELECT FIRST_NAME || ' ' || LAST_NAME AS STUDENT_NAME, ENROLLMENT_DATE, GPA,
       RANK() OVER (
           PARTITION BY ENROLLMENT_DATE
           ORDER BY GPA DESC
       ) AS GPA_RANK
FROM STUDENTS;