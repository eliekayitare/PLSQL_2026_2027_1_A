-- Author: Shumbusho Benjamin B
-- ID: 28841

---Section A
--A1: I used simple SELECT statements and WHERE to get the required condition, and since we have no GPA column 
/*we can't see the descending order so I had to add a temporary gpa column to see it and the ORDER BY gives Descending order 
of the GPA for students*/
SELECT first_name,last_name,email 
FROM students 
WHERE gpa>=3.5 
ORDER BY gpa DESC;

/* A2: Still on SELECT but now two conditions on department and credits and conditions must match exactly Computer Science 
and 4 credits */
SELECT course_name, course_code, instructor 
FROM courses  
WHERE department='Computer Science' AND credits=4;

/*A3: CASE functions as ELSE IF ELSE loop but to be sure I didn't use ELSE. Case is introduced as a column so that's why 
FROM students comes after all CASE WHEN statements. I also used ||''|| to combine the names as student names */
SELECT first_name||' '||last_name as student_name, 
CASE WHEN gpa >=3.7 THEN 'Honors' WHEN gpa BETWEEN 3.0 AND 3.69 THEN 'Good' WHEN gpa <3.0 THEN 'Probation' END AS standing
FROM students;

/* A4: The only new part used the keyword DATE for date comparison. Also string concantenation was used to combine the 
names. The % used in WHERE like was used as prefix to mean that the it gives values where it ends with email.com not any 
part. ORDER BY loads students as they enrolled.*/
SELECT first_name||' '||last_name as student_name, enrollment_date
FROM students WHERE email like '%email.com'AND enrollment_date>= DATE '2024-01-01' 
ORDER BY enrollment_date;


---Section B:
/* B1: In select here we used ROUND with two arguments i.e the number and decimal place which is 2 as required. The reason 
we chose LEFT JOIN is that an employee may not have a department but since we want every department, we want all departments 
regardless if they have corresponding rows in the employees table and with the result in can be seen. Since we used a 
function we have to use GROUP BY that brings every other column not using the functions. It is ideal to have a department_id 
column in employees but it didn't have it so I matched the names instead */
SELECT d.department_name, ROUND(avg(e.salary),2) as average_salary 
FROM departments d  LEFT JOIN employees e ON d.department_name=e.department 
GROUP BY d.department_name ORDER BY average_salary DESC;


/* B2: Using COUNT function we have to use GROUP BY for each course name and the number of enrollments and with LEFT JOIN we 
can even get courses that have ZERO enrollments and we order by number of students enrolled in descending order.*/
SELECT c.course_name,COUNT(en.enrollment_id) as students_enrolled 
FROM courses c LEFT JOIN enrollments en ON c.course_id=en.course_id 
GROUP BY c.course_name ORDER BY students_enrolled DESC;

/* B3: This query is similar to the above because the only difference is we want courses with more than 5 enrollments hence 
the HAVING that acts as a WHERE for FUNCTIONS like MAX,MIN, COUNT,DISTINCT*/
SELECT c.course_name,COUNT(en.enrollment_id) as students_enrolled FROM courses c 
LEFT JOIN enrollments en ON c.course_id=en.course_id GROUP BY c.course_name 
HAVING COUNT(en.enrollment_id)>5
ORDER BY students_enrolled DESC;

/*B4: This query introduces keyword IS NOT NULL to remove students who have no average in the enrollments
and from testing we saw that we have some null values
*/
SELECT s.first_name||' '||s.last_name as full_name,
ROUND(avg(en.score),1) as average_score 
FROM students s 
JOIN enrollments en ON s.student_id=en.student_id
GROUP BY s.first_name||' '||s.last_name
HAVING ROUND(avg(en.score),1) IS NOT NULL;

/*B5: We used MIN to find lowest score in each student enrollments then MAX for the highest score and LEFT JOIN was used
so that every student is listed even with the students that have no enrollments records*/
SELECT s.first_name||' '||s.last_name as full_name,
MIN(en.score) as lowest,
MAX(en.score) as highest,
ROUND(avg(en.score),1) as average_score 
FROM students s 
LEFT JOIN enrollments en ON s.student_id=en.student_id
GROUP BY s.first_name||' '||s.last_name;

---SECTION C:

/*C1:The query results in full name, course name and grade for each enrollment by inner joining the two tables to enrollments
since it will be the exact enrollments table with the course name and grade added*/
SELECT s.first_name||' '||s.last_name as full_name, c.course_name, en.grade 
FROM enrollments en
JOIN courses c ON c.course_id=en.course_id
JOIN students s ON s.student_id=en.student_id;

/*C2: Query for displaying each course next to the corresponding department budget so we join the two tables and I used 
left join so that every course is displayed even if its department has no budget but all our departments have budgets*/
SELECT c.course_name, d.budget as department_budget
FROM courses c 
LEFT JOIN departments d ON c.department=d.department_name;

/*C3: We introduced a NVL function that takes first argument as the expression then the second as the replacement in case 
we find that it has a NULL value. The first table will join with the second on manager_id so it is a result of each 
employee with the details of his manager. This NVL becomes a problem if the manager is spaces instead of NULL values. 
I had to add the NULLIF inside NVL because the concantenation of two NULLs gives a space instead of NULL value but this below
makes it work*/
SELECT e1.first_name || ' ' || e1.last_name AS employee_name,
NVL(NULLIF(e2.first_name || ' ' || e2.last_name, ' '), 'No Manager') AS manager_name
FROM employees e1
LEFT JOIN employees e2 ON e1.manager_id = e2.employee_id;

/*C4: Without using a subquery we have to use IS NULL and LEFT JOIN so that students with no enrollments can be shown 
otherwise we would have 0 results and assume that each student has no enrollment.*/
SELECT s.first_name||' '||s.last_name as full_name
FROM students s
LEFT JOIN enrollments en ON s.student_id=en.student_id
WHERE en.enrollment_id IS NULL;

/*C5: This query is meant to return each department (6) and its manager's name and the number of employees in each 
department. Left Join was used both times to makes sure that each department is covered even if it has no employees
*/
SELECT d.department_name,
e.first_name||' '||e.last_name as manager_name, 
COUNT(e1.employee_id) as nbr_of_employees
FROM departments d 
LEFT JOIN employees e ON d.manager_id=e.employee_id
LEFT JOIN employees e1 ON d.department_name=e1.department
GROUP BY d.department_name, e.first_name||' '||e.last_name;

--SECTION D:
/*D1: I had the option of manually using the course_id=CS202 in the first subquery but I didn't want to hardcode the results
when the question explicitly says to check for course named PL/SQL so I added a second subquery that is nested. CS202 doesn't 
match my course_id so it's better to ignore it*/
SELECT first_name||' '||last_name as full_name
FROM students
WHERE student_id IN (
    SELECT student_id 
    FROM enrollments 
    WHERE course_id IN(
        SELECT course_id 
        FROM courses 
        WHERE course_name like '%PL/SQL Programming%'));

/*D2: A correlated subquery like this compares to subqueries. Everything else is self explanatory*/
SELECT c.course_name 
FROM courses c
WHERE (
    SELECT avg(e.score)
    FROM enrollments e
    WHERE e.course_id=c.course_id
)>(
    SELECT avg(score)
    FROM enrollments
    );

/*D3: This subquery check first for the maximum salary in the department of the employee above  and then if the salary
equals to the maximum salary then keeps that name as the employee with the highest salary*/
SELECT first_name||' '||last_name as employee_name, department
FROM employees e1
WHERE salary =(
    SELECT MAX(salary) 
    FROM employees e2
    WHERE e2.department = e1.department
);

/*D4: Instead of using IN we used NOT IN for courses that have no enrollments, luckily every course has an enrollment*/
SELECT course_name
FROM courses
WHERE course_id NOT IN (
    SELECT course_id
    FROM enrollments
    );

--SECTION E:
/* E1: In students table, I added another column called advisor_id that has to match constraints in the employee_id*/
ALTER TABLE students 
ADD advisor_id NUMBER REFERENCES employees(employee_id);

/*E2: This query checks every employee under Engineering and increases their salary by 5% */
UPDATE employees
SET salary = salary * 1.05
WHERE department = 'Engineering';

/*E3: The first query shows the results that are about to be deleted and the second is the query to delete the rows that 
match all*/ 
SELECT *
FROM enrollments
WHERE status = 'Active'
  AND grade = 'C'
  AND score < 73;
  
DELETE FROM enrollments
WHERE status = 'Active'
  AND grade = 'C'
  AND score < 73;

/*E4: A view acts as a table itself so that's why we create it. we create it so that we can easily manipulate and 
it is a query result turned into a table. That is why the second query works yet honor_roll is not a table.*/
CREATE VIEW honor_roll AS
SELECT first_name || ' ' || last_name AS full_name, gpa, enrollment_date
FROM students
WHERE gpa >= 3.7
ORDER BY gpa DESC;


SELECT * 
FROM honor_roll;

---SECTION F:
/* F1: The Rank() works like GROUP BY where you group students by enrollment date as one cohort, but then they also have to 
be order by GPA in descending order. So then everyone will get a rank after matching the criteria. */

SELECT first_name || ' ' || last_name AS full_name, enrollment_date,gpa,
RANK() OVER (PARTITION BY enrollment_date ORDER BY gpa DESC) AS student_rank
FROM students;
