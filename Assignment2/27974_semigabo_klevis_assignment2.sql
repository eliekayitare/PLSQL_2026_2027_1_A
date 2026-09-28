--===================================
-- ASSIGNMENT 2 PL/SQL
-- SEMIGABO IRAKOZE KLEVIS ID 27974
--==================================


--=================================
--SECTION A:
--================================
--TASK A1a:
--================================
/* I used a normal  sql query and COUNT function as usual but we then used NVL which handles NULL values and takes two 
arguments: the value then the placeholder in case the values becomes a NULL value. The best correlated query had 
to be used in select instead of JOining courses with departments table */
SELECT 
d.department_name,
d.location,
COUNT(e.employee_id)                 AS num_employees,
NVL(SUM(e.salary), 0)                AS total_salary_bill,
NVL(ROUND(AVG(e.salary), 2), 0)      AS avg_salary,
(SELECT COUNT(*) FROM courses c WHERE c.department = d.department_name) AS number_of_courses
FROM   departments d
LEFT JOIN employees e ON e.department = d.department_name
GROUP  BY d.department_name, d.location
ORDER  BY total_salary_bill DESC;

--==============================
--TASK A1b:
--=============================
/* This is a simple GROUP BY and HAVING query where we display info about departments where the salary bill is greater 
than the budget. No new query from the first one and the output confimrs that it is correct.*/
SELECT 
d.department_name,
d.budget,
SUM(e.salary)            AS total_salary_bill,
SUM(e.salary) - d.budget AS over_budget
FROM   departments d
JOIN   employees e ON e.department = d.department_name
GROUP  BY d.department_name, d.budget
HAVING SUM(e.salary) > d.budget;

--==========================
--SECTION B:
--==========================
--B1:
--==========================
/*I used IF statement to set TRUE for credits where credits are more than 3. then because boolean cannot be 
concantenated I used case when inside the output itself.*/
SET SERVEROUTPUT ON;

DECLARE
v_course  VARCHAR2(100):= 'Database Management Systems';
v_credits NUMBER(1):= 4;
v_start   DATE:= DATE '2024-09-01';
v_heavy   BOOLEAN;
BEGIN
IF v_credits>=3 THEN 
    v_heavy:= TRUE;
ELSE 
    v_heavy:=FALSE;
END IF;
DBMS_OUTPUT.PUT_LINE('Course: '|| v_course);
DBMS_OUTPUT.PUT_LINE('Credits: '|| v_credits);
DBMS_OUTPUT.PUT_LINE('Semester Start: '|| v_start);
DBMS_OUTPUT.PUT_LINE('Heavy Course: '|| CASE WHEN v_heavy THEN 'TRUE' ELSE 'FALSE' END);
END;
/
