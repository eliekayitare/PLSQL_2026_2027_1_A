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



-- QUESTION 3 SECTION B - RETRIEVING DATA WITH A %ROWTYPE VARIABLE
DECLARE

v_employees employees%ROWTYPE;

BEGIN

SELECT *
INTO v_employees 
FROM employees WHERE employee_id = 22;

DBMS_OUTPUT.PUT_LINE(v_employees.first_name);
DBMS_OUTPUT.PUT_LINE(v_employees.last_name);
DBMS_OUTPUT.PUT_LINE(v_employees.department);
DBMS_OUTPUT.PUT_LINE(v_employees.salary);
DBMS_OUTPUT.PUT_LINE(EXTRACT(YEAR FROM v_employees.hire_date));

END;
/

/* QUESTION 1 SECTION C - USING IF ELSIF ELSE TO RETRIEVE AN EMPLOYEE WITH EMPLOYEE_ID = 1 
WITH GIVEN INSTRUCTIONS TO USE IN THE IF STATEMENT */

DECLARE

v_employee employees%ROWTYPE;
v_total_potential_earnings NUMBER; 

BEGIN

SELECT * INTO v_employee 
FROM employees 
WHERE ROWNUM = 1;

v_total_potential_earnings := v_employee.salary + (v_employee.salary * NVL(v_employee.commission_pct, 0));

IF v_employee.commission_pct IS NOT NULL AND v_employee.salary > 80000 
    THEN 
        DBMS_OUTPUT.put_line('High-value manager with commission');
        DBMS_OUTPUT.put_line('Total Earnings: ' || v_total_potential_earnings);
ELSIF v_employee.commission_pct IS NOT NULL AND v_employee.salary <= 80000 
    THEN 
        DBMS_OUTPUT.put_line('Manager with commission, standard');
ELSIF v_employee.commission_pct IS NOT NULL AND v_employee.salary > 90000 
    THEN 
        DBMS_OUTPUT.put_line('Manager with commission, standard');
    
END IF;

END;
/

DECLARE


BEGIN

SELECT c.course_id, c.course_name, COUNT(*) AS number_of_students_enrolled
FROM enrollments e 
LEFT JOIN courses c ON c.course_id = e.enrollment_id 
WHERE c.course_id = 103 
GROUP BY c.course_id, c.course_name;

END;
/

-- Q2 SECTION C - FETCHING A COURSE WITH 103 COURSE_ID 
-- AND COUNT THE ENROLLED STUDENTS FROM THE ENROLLMENTS TABLE 
DECLARE
    v_course_name courses.course_name%TYPE;
    v_max_students courses.max_students%TYPE;
    v_enrolled NUMBER;
    v_status VARCHAR2(100);
BEGIN
SELECT course_name, max_students
INTO v_course_name, v_max_students
FROM courses
WHERE course_id = 103;

SELECT COUNT(*)
INTO v_enrolled
FROM enrollments
WHERE course_id = 103;

IF v_enrolled >= v_max_students THEN
    v_status := 'FULL, enrollment closed';
ELSIF v_enrolled > v_max_students * 0.8 THEN
     v_status := 'Almost full, enroll soon';
ELSIF v_enrolled >= v_max_students * 0.5 THEN
    v_status := 'Filling up, limited seats';
ELSE
    v_status := 'Open, plenty of seats available';
END IF;

    DBMS_OUTPUT.PUT_LINE('Course Name: ' || v_course_name);
    DBMS_OUTPUT.PUT_LINE('Max Capacity: ' || v_max_students);
    DBMS_OUTPUT.PUT_LINE('Enrolled: ' || v_enrolled);
    DBMS_OUTPUT.PUT_LINE('Availability: ' || v_status);
END;
/

-- Q3 SECTION C - FETCHING STUDENT WITH 1020 STUDENT_ID USING IF ELSIF ELSE
DECLARE
    v_first_name students.first_name%TYPE;
    v_last_name students.last_name%TYPE;
    v_dob students.date_of_birth%TYPE;
    v_enroll_date students.enrollment_date%TYPE;
    v_age NUMBER;
    v_age_status VARCHAR2(100);
    v_cohort_note VARCHAR2(100);
BEGIN
   SELECT first_name, last_name, date_of_birth, enrollment_date
INTO v_first_name, v_last_name, v_dob, v_enroll_date
FROM students
WHERE student_id = 1020;

   v_age := TRUNC(MONTHS_BETWEEN(SYSDATE, v_dob) / 12);

IF v_age < 18 THEN
    v_age_status := 'Minor student, parental consent required';
ELSIF v_age <= 25 THEN
        v_age_status := 'Traditional student age';
    ELSE
  v_age_status := 'Mature student, eligible for the evening program';
END IF;

    IF EXTRACT(YEAR FROM v_enroll_date) = 2023 THEN
        v_cohort_note := 'First-year cohort (2023)';
    ELSE
        v_cohort_note := 'Joined in ' || EXTRACT(YEAR FROM v_enroll_date);
END IF;

DBMS_OUTPUT.PUT_LINE('Student:' || v_first_name || ' ' || v_last_name);
DBMS_OUTPUT.PUT_LINE('Age:  ' || v_age);
DBMS_OUTPUT.PUT_LINE('Status: ' || v_age_status);
DBMS_OUTPUT.PUT_LINE('Cohort Note: ' || v_cohort_note);
END;
/

