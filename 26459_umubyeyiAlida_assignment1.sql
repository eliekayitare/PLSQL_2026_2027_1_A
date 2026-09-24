//SECTION A
SELECT first_name,last_name, email FROM students WHERE gpa>=3.5 ORDER BY gpa DESC; //A1
SELECT course_name, course_code, instructor FROM courses WHERE department ='Computer Science' AND credits=4; //A2

SELECT first_name || ' ' || last_name AS full_name,
       CASE
           WHEN gpa >= 3.7 THEN 'Honors'
           WHEN gpa >= 3.0 THEN 'Good'
           ELSE 'Probation'
       END AS standing
FROM students
ORDER BY last_name, first_name; //A3

SELECT first_name || ' ' || last_name AS full_name,   enrollment_date FROM students WHERE LOWER(SUBSTR(EMAIL, INSTR(email,'@') +1)) = 'email.com' 
AND enrollment_date>= DATE '2024-01-01' ORDER BY enrollment_date, last_name, first_name; //A4

//SECTION B

SELECT department, ROUND(AVG(salary),2) AS average_salary FROM employees GROUP BY department ORDER BY average_salary DESC; // B1

SELECT c.course_name, COUNT(e.course_id) AS enrollment_count FROM courses c LEFT JOIN enrollments e ON c.course_id = e.course_id
GROUP BY c.course_id, c.course_name ORDER BY enrollment_count DESC;// B2


SELECT c.course_name, COUNT(e.enrollment_id) AS enrollment_count FROM courses c JOIN enrollments e ON e.course_id = c.course_id
GROUP BY c.course_id, c.course_name HAVING COUNT(e.enrollment_id) > 5 ORDER BY enrollment_count DESC, c.course_name; //B3

SELECT s.first_name || ' ' || s.last_name AS full_name,ROUND(AVG(e.score), 1) AS average_score FROM students s JOIN enrollments e 
ON e.student_id = s.student_id WHERE e.score IS NOT NULL GROUP BY s.student_id, s.first_name, s.last_name ORDER BY full_name; //B4


SELECT MAX(gpa) AS highest_gpa, MIN(gpa) AS lowest_gpa, AVG(gpa) AS average_gpa FROM students; //B5

//SECTION C
SELECT s.first_name || ' ' || s.last_name AS full_name, c.course_name,e.grade FROM enrollments e
INNER JOIN students s ON e.student_id = s.student_id INNER JOIN courses c ON e.course_id = c.course_id;//C1

SELECT c.course_name, d.budget FROM courses c LEFT JOIN departments d ON d.department_name = c.department ORDER BY c.course_name; //C2

SELECT e.first_name || ' ' || e.last_name AS employee_name,COALESCE(m.first_name || ' ' || m.last_name, 'No Manager')AS manager_name
FROM employees e LEFT JOIN employees m ON m.employee_id = e.manager_id ORDER BY e.employee_id; //c3

SELECT s.first_name || ' ' || s.last_name AS full_name FROM students s LEFT JOIN enrollments e ON e.student_id = s.student_id 
WHERE e.enrollment_id IS NULL ORDER BY s.last_name, s.first_name; //c4

SELECT d.department_name,e.first_name || ' ' || e.last_name AS manager_name,COUNT(emp.employee_id) AS employee_count FROM departments d LEFT JOIN employees e
ON e.employee_id = d.manager_id LEFT JOIN employees emp ON emp.department = d.department_name GROUP BY d.department_id, d.department_name, e.first_name, e.last_name
ORDER BY d.department_id; //C5

//SECTION D;

SELECT first_name || ' ' || last_name AS full_name FROM students WHERE student_id IN (SELECT student_id FROM enrollments
WHERE course_id = (SELECT course_id FROM courses WHERE course_code = 'CS202'))ORDER BY full_name; //D1

SELECT c.course_name FROM courses c WHERE (SELECT AVG(e1.score) FROM enrollments e1 WHERE e1.course_id = c.course_id) > 
(SELECT AVG(e2.score) FROM enrollments e2) ORDER BY c.course_name; // D2

SELECT e.first_name || ' ' || e.last_name AS full_name,e.salary FROM employees e WHERE e.salary = (SELECT MAX(e2.salary)
FROM employees e2 WHERE e2.department = e.department)ORDER BY e.department, e.salary DESC, full_name; //D3

SELECT course_name FROM courses WHERE course_id IN (SELECT course_id FROM courses MINUS
SELECT course_id FROM enrollments)ORDER BY course_name;//D4

//SECTION E

ALTER TABLE students
ADD (advisor_id NUMBER REFERENCES employees(employee_id)); //E1

UPDATE employees SET salary = salary * 1.05 WHERE department = 'Engineering'; //E2

SELECT * FROM enrollments WHERE status = 'Active' AND grade ='C' AND score < 73; 
DELETE FROM enrollments WHERE status= 'Active' AND grade ='C' AND score <73; //E3

CREATE OR REPLACE VIEW honor_roll AS SELECT first_name || ' ' || last_name AS full_name, gpa, enrollment_date FROM students
WHERE gpa >= 3.7;

SELECT * FROM honor_roll ORDER BY gpa DESC; //E4

//SECTION F

SELECT first_name || ' ' || last_name AS full_name,enrollment_date,gpa,DENSE_RANK() OVER (PARTITION BY enrollment_date
ORDER BY gpa DESC) AS gpa_rank FROM students ORDER BY enrollment_date, gpa_rank, full_name;






        