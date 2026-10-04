SET SERVEROUTPUT ON;

-- QUESTION 1 SECTION A
SELECT 
    d.department_name,
    d.location,
    COUNT(e.employee_id) AS number_of_employees,
    NVL(SUM(e.salary), 0) AS total_salary_bill,
    ROUND(NVL(AVG(e.salary), 0), 2) AS average_salary,
    (SELECT COUNT(*) FROM courses c WHERE c.department = d.department_name) AS number_of_courses
    FROM departments d
    LEFT JOIN employees e ON e.department = d.department_name
    GROUP BY
    d.department_name,
    d.location
    ORDER BY
    total_salary_bill DESC;
    
    
-- QUESTION 2 SECTION A

SELECT d.department_name, d.budget, SUM(e.salary) AS total_salary_bill, SUM(e.salary) - d.budget AS over_budget
FROM departments d
JOIN employees e ON e.department = d.department_name
GROUP BY d.department_id, d.department_name, d.budget
HAVING SUM(e.salary) > d.budget
ORDER BY over_budget DESC;

-- QUESTION 1 SECTION B

DECLARE

course_name_var VARCHAR2(100);
credit_number NUMBER(1);
date_var DATE := DATE '2024-09-01';
heavy_course BOOLEAN;
heavy_course_decision VARCHAR2(50);

BEGIN

SELECT course_name, credits INTO course_name_var, credit_number FROM courses WHERE ROWNUM = 1;

if (credit_number >= 3) THEN
    heavy_course := TRUE;
    heavy_course_decision := 'TRUE';

else
    heavy_course := False;
    heavy_course_decision := 'FALSE';

END IF;


DBMS_OUTPUT.put_line('Course: ' || course_name_var);
DBMS_OUTPUT.put_line('Credits: ' || credit_number);
DBMS_OUTPUT.put_line('Date: ' || date_var);
DBMS_OUTPUT.put_line('is it a heavy course: ' || heavy_course_decision);

EXCEPTION
WHEN NO_DATA_FOUND THEN 
DBMS_OUTPUT.PUT_LINE('No data found matching the row number 100');


END;
/


-- QUESTION 2 SECTION B

DECLARE

v_course_name courses.course_name%TYPE;
v_instructor courses.instructor%TYPE;
v_credits courses.credits%TYPE;
v_max_students courses.max_students%TYPE;

BEGIN 

SELECT course_name, instructor, credits, max_students 
INTO v_course_name, v_instructor, v_credits, v_max_students FROM courses
WHERE course_id = 110;

DBMS_OUTPUT.put_line ('Course: ' || v_course_name);
DBMS_OUTPUT.put_line ('Course Instructor: ' || v_course_name);
DBMS_OUTPUT.put_line ('Course Credits: ' || v_course_name);
DBMS_OUTPUT.put_line ('Max Students: ' || v_max_students);

IF 
    v_max_students <= 25 THEN DBMS_OUTPUT.put_line('Limited Seats Available');
END IF;

END;
/
