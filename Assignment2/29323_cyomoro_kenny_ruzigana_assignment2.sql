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

-- Q3 SECTION D - SCORE TO GRADE CONVERTION
DECLARE
    v_score enrollments.score%TYPE;
    v_stored_grade enrollments.grade%TYPE;
    v_computed_grade VARCHAR2(20);
BEGIN
SELECT score, grade
INTO v_score, v_stored_grade
FROM enrollments
WHERE enrollment_id = 5;

v_computed_grade :=
CASE
WHEN v_score IS NULL   THEN 'Not yet graded'
WHEN v_score >= 90 THEN 'A'
WHEN v_score >= 80 THEN 'B'
WHEN v_score >= 70 THEN 'C'
WHEN v_score >= 60 THEN 'D'
ELSE 'F'
        END;

IF v_computed_grade = v_stored_grade THEN
    DBMS_OUTPUT.PUT_LINE('Grade match: YES');
ELSE
    DBMS_OUTPUT.PUT_LINE('Grade match: NO (stored ' || v_stored_grade ||
                             ', computed ' || v_computed_grade || ')');
    END IF;
END;
/

-- Q2 SECTION D - DEPARTMENT BUILD CODES
DECLARE
    v_dept_name   departments.department_name%TYPE;
    v_budget      departments.budget%TYPE;
    v_building    VARCHAR2(50);
    v_budget_stat VARCHAR2(30);
BEGIN
    SELECT department_name, budget
      INTO v_dept_name, v_budget
      FROM departments
     WHERE department_name = 'Computer Science';

v_building :=
CASE v_dept_name
WHEN 'Computer Science' THEN 'BLD-CS | ICT Wing'
 WHEN 'Mathematics' THEN 'BLD-MT | Science Wing'
WHEN 'Business'  THEN 'BLD-BS | Commerce Wing'
WHEN 'Engineering'THEN 'BLD-EN | Technical Wing'
WHEN 'Psychology' THEN 'BLD-PS | Humanities Wing'
 ELSE  'BLD-GN | General Wing'
END;

v_budget_stat :=
CASE
 WHEN v_budget > 600000 THEN 'Well Funded'
WHEN v_budget >= 400000 THEN 'Adequately Funded'
ELSE 'Underfunded'
END;

DBMS_OUTPUT.PUT_LINE('Department:  ' || v_dept_name);
DBMS_OUTPUT.PUT_LINE('Budget: ' || v_budget);
DBMS_OUTPUT.PUT_LINE('Building Code: ' || v_building);
DBMS_OUTPUT.PUT_LINE('Budget Status: ' || v_budget_stat);
END;
/

-- Q3 SECTION D - JOB TITLE RANK
DECLARE
v_first_name employees.first_name%TYPE;
v_last_name employees.last_name%TYPE;
v_job_title employees.job_title%TYPE;
v_salary employees.salary%TYPE;
v_rank_num NUMBER;
v_rank_title VARCHAR2(50);
BEGIN
SELECT first_name, last_name, job_title, salary
INTO v_first_name, v_last_name, v_job_title, v_salary
FROM employees
WHERE employee_id = 14;
v_rank_num :=
CASE
WHEN v_job_title = 'Full Professor' THEN 1
WHEN v_job_title = 'Associate Professor' THEN 2
WHEN v_job_title = 'Assistant Professor' THEN 3
WHEN v_job_title LIKE '%Developer%' OR v_job_title LIKE '%Engineer%' THEN 4
WHEN v_job_title LIKE '%Admin%' OR v_job_title LIKE '%Coordinator%' THEN 5
ELSE 6
END;
v_rank_title :=
CASE v_rank_num
WHEN 1 THEN 'Senior Academic'
WHEN 2 THEN 'Mid Academic'
WHEN 3 THEN 'Junior Academic'
WHEN 4 THEN 'Technical Staff'
WHEN 5 THEN 'Administrative Staff'
ELSE 'General Staff'
END;
DBMS_OUTPUT.PUT_LINE('Name: ' || v_first_name || ' ' || v_last_name);
DBMS_OUTPUT.PUT_LINE('Job Title: ' || v_job_title);
DBMS_OUTPUT.PUT_LINE('Rank Number: ' || v_rank_num);
DBMS_OUTPUT.PUT_LINE('Rank Title: ' || v_rank_title);
DBMS_OUTPUT.PUT_LINE('Salary: ' || v_salary);
IF v_rank_num <= 2 AND v_salary < 100000 THEN
DBMS_OUTPUT.PUT_LINE('Promotion eligible');
ELSE
DBMS_OUTPUT.PUT_LINE('Not eligible for promotion yet');
END IF;
END;
/

-- Q1 SECTION E - Basic LOOP: Tuition Fee Calculator
DECLARE
v_course_id courses.course_id%TYPE;
v_course_name courses.course_name%TYPE;
v_credits courses.credits%TYPE;
v_total_credits NUMBER := 0;
v_total_tuition NUMBER := 0;
v_avg_cost NUMBER;
v_tuition_per_credit CONSTANT NUMBER := 150000;
v_done BOOLEAN := FALSE;
BEGIN
v_course_id := 101;
LOOP
EXIT WHEN v_done OR v_total_credits >= 15;
BEGIN
SELECT course_name, credits
INTO v_course_name, v_credits
FROM courses
WHERE course_id = v_course_id;
EXCEPTION
WHEN NO_DATA_FOUND THEN
v_done := TRUE;
END;
IF NOT v_done THEN
v_total_credits := v_total_credits + v_credits;
v_total_tuition := v_total_credits * v_tuition_per_credit;
DBMS_OUTPUT.PUT_LINE('Added: ' || v_course_name || ' (' || v_credits || ') | Total: ' || v_total_credits || ' credits | RWF ' || v_total_tuition);
v_course_id := v_course_id + 1;
END IF;
END LOOP;
IF v_total_credits > 0 THEN
v_avg_cost := v_total_tuition / v_total_credits;
ELSE
v_avg_cost := 0;
END IF;
DBMS_OUTPUT.PUT_LINE('Final total credits: ' || v_total_credits);
DBMS_OUTPUT.PUT_LINE('Final total tuition: RWF ' || v_total_tuition);
DBMS_OUTPUT.PUT_LINE('Average cost per credit: RWF ' || v_avg_cost);
END;
/

-- Q2 SECTION E - WHILE Loop: Department Salary Report.
DECLARE
CURSOR c_emp IS
SELECT first_name, last_name, salary
FROM employees
WHERE department = 'Computer Science'
ORDER BY employee_id;
v_first_name employees.first_name%TYPE;
v_last_name employees.last_name%TYPE;
v_salary employees.salary%TYPE;
v_total_emp NUMBER := 0;
v_total_salary NUMBER := 0;
v_high_count NUMBER := 0;
v_low_count NUMBER := 0;
v_highest_salary NUMBER := 0;
v_highest_name VARCHAR2(100);
v_avg NUMBER;
v_row_found BOOLEAN;
BEGIN
OPEN c_emp;
FETCH c_emp INTO v_first_name, v_last_name, v_salary;
v_row_found := c_emp%FOUND;
WHILE v_row_found LOOP
v_total_emp := v_total_emp + 1;
v_total_salary := v_total_salary + v_salary;
IF v_salary > 75000 THEN
v_high_count := v_high_count + 1;
END IF;
IF v_salary < 65000 THEN
v_low_count := v_low_count + 1;
END IF;
IF v_salary > v_highest_salary THEN
v_highest_salary := v_salary;
v_highest_name := v_first_name || ' ' || v_last_name;
END IF;
FETCH c_emp INTO v_first_name, v_last_name, v_salary;
v_row_found := c_emp%FOUND;
END LOOP;
CLOSE c_emp;
IF v_total_emp > 0 THEN
v_avg := v_total_salary / v_total_emp;
ELSE
v_avg := 0;
END IF;
DBMS_OUTPUT.PUT_LINE('===== Computer Science Salary Report =====');
DBMS_OUTPUT.PUT_LINE('Total Employees: ' || v_total_emp);
DBMS_OUTPUT.PUT_LINE('Total Salary Bill: RWF ' || v_total_salary);
DBMS_OUTPUT.PUT_LINE('Average Salary: RWF ' || v_avg);
DBMS_OUTPUT.PUT_LINE('High Earners (>75k): ' || v_high_count);
DBMS_OUTPUT.PUT_LINE('Low Earners (<65k): ' || v_low_count);
DBMS_OUTPUT.PUT_LINE('Highest Paid: ' || v_highest_name || ' - RWF ' || v_highest_salary);
DBMS_OUTPUT.PUT_LINE('==========================================');
END;
/

--Q3 SECTION E - FOR Loop: Academic Performance Table.
DECLARE
v_first_name students.first_name%TYPE;
v_last_name students.last_name%TYPE;
v_gpa students.gpa%TYPE;
v_enroll_count NUMBER;
v_perf_label VARCHAR2(30);
v_load_label VARCHAR2(30);
v_printed NUMBER := 0;
v_summa NUMBER := 0;
v_magna NUMBER := 0;
v_cum NUMBER := 0;
v_sat NUMBER := 0;
v_prob NUMBER := 0;
BEGIN
FOR i IN 1001..1010 LOOP
BEGIN
SELECT first_name, last_name, gpa
INTO v_first_name, v_last_name, v_gpa
FROM students
WHERE student_id = i;
EXCEPTION
WHEN NO_DATA_FOUND THEN
v_first_name := NULL;
END;
IF v_first_name IS NOT NULL THEN
SELECT COUNT(*)
INTO v_enroll_count
FROM enrollments
WHERE student_id = i;
v_perf_label :=
CASE
WHEN v_gpa >= 3.9 THEN 'Summa Cum Laude'
WHEN v_gpa >= 3.7 THEN 'Magna Cum Laude'
WHEN v_gpa >= 3.5 THEN 'Cum Laude'
WHEN v_gpa >= 3.0 THEN 'Satisfactory'
ELSE 'Probation'
END;
v_load_label :=
CASE
WHEN v_enroll_count >= 4 THEN 'Full Load'
WHEN v_enroll_count >= 2 THEN 'Normal Load'
ELSE 'Under-enrolled'
END;
DBMS_OUTPUT.PUT_LINE('ID:' || i || ' | ' || v_first_name || ' ' || v_last_name);
DBMS_OUTPUT.PUT_LINE(' | GPA:' || v_gpa || ' | ' || v_perf_label);
DBMS_OUTPUT.PUT_LINE(' | ' || v_load_label);
v_printed := v_printed + 1;
IF v_perf_label = 'Summa Cum Laude' THEN
v_summa := v_summa + 1;
ELSIF v_perf_label = 'Magna Cum Laude' THEN
v_magna := v_magna + 1;
ELSIF v_perf_label = 'Cum Laude' THEN
v_cum := v_cum + 1;
ELSIF v_perf_label = 'Satisfactory' THEN
v_sat := v_sat + 1;
ELSE
v_prob := v_prob + 1;
END IF;
END IF;
END LOOP;
DBMS_OUTPUT.PUT_LINE('Students printed: ' || v_printed);
DBMS_OUTPUT.PUT_LINE('Summa Cum Laude: ' || v_summa);
DBMS_OUTPUT.PUT_LINE('Magna Cum Laude: ' || v_magna);
DBMS_OUTPUT.PUT_LINE('Cum Laude: ' || v_cum);
DBMS_OUTPUT.PUT_LINE('Satisfactory: ' || v_sat);
DBMS_OUTPUT.PUT_LINE('Probation: ' || v_prob);
END;
/

SET SERVEROUTPUT ON;

-- Section F: Combined Challenge (20 pts)
DECLARE
v_emp employees%ROWTYPE;
v_years_service NUMBER;
v_service_status VARCHAR2(30);
v_pay_grade NUMBER;
v_raise_status VARCHAR2(50);
v_proposed_salary NUMBER;
v_colleagues NUMBER := 0;
v_dept_highest NUMBER := 0;
v_earning_more NUMBER := 0;
BEGIN
SELECT *
INTO v_emp
FROM employees
WHERE employee_id = 5;
v_years_service := TRUNC(MONTHS_BETWEEN(SYSDATE, v_emp.hire_date) / 12 * 10) / 10;
IF v_years_service < 2 THEN
v_service_status := 'Probationary';
ELSIF v_years_service <= 5 THEN
v_service_status := 'Confirmed';
ELSE
v_service_status := 'Senior Staff';
END IF;
-- Pay grade ranges: 1 = below 50000, 2 = 50000 to 64999, 3 = 65000 to 79999, 4 = 80000 to 99999, 5 = 100000 and above
v_pay_grade :=
CASE
WHEN v_emp.salary < 50000 THEN 1
WHEN v_emp.salary < 65000 THEN 2
WHEN v_emp.salary < 80000 THEN 3
WHEN v_emp.salary < 100000 THEN 4
ELSE 5
END;
IF v_years_service > 3 AND v_emp.salary < 85000 THEN
v_raise_status := 'Raise recommended';
v_proposed_salary := v_emp.salary * 1.10;
ELSE
v_raise_status := 'No raise due';
v_proposed_salary := v_emp.salary;
END IF;
FOR rec IN (SELECT employee_id, salary FROM employees WHERE department = v_emp.department AND employee_id != v_emp.employee_id) LOOP
v_colleagues := v_colleagues + 1;
IF rec.salary > v_dept_highest THEN
v_dept_highest := rec.salary;
END IF;
IF rec.salary > v_emp.salary THEN
v_earning_more := v_earning_more + 1;
END IF;
END LOOP;
DBMS_OUTPUT.PUT_LINE('========================================');
DBMS_OUTPUT.PUT_LINE('EMPLOYEE PROFILE REPORT');
DBMS_OUTPUT.PUT_LINE('AUCA Staff Records System');
DBMS_OUTPUT.PUT_LINE('========================================');
DBMS_OUTPUT.PUT_LINE('Employee: ' || v_emp.first_name || ' ' || v_emp.last_name || ' (ID: ' || v_emp.employee_id || ')');
DBMS_OUTPUT.PUT_LINE('Department: ' || v_emp.department);
DBMS_OUTPUT.PUT_LINE('Job Title: ' || v_emp.job_title);
DBMS_OUTPUT.PUT_LINE('Hire Date: ' || TO_CHAR(v_emp.hire_date, 'DD-MON-YY') || ' | Years of Service: ' || v_years_service);
DBMS_OUTPUT.PUT_LINE('Service Status: ' || v_service_status);
DBMS_OUTPUT.PUT_LINE('----------------------------------------');
DBMS_OUTPUT.PUT_LINE('Salary: RWF ' || TO_CHAR(v_emp.salary, '999,999') || ' | Pay Grade: ' || v_pay_grade);
DBMS_OUTPUT.PUT_LINE('Raise Status: ' || v_raise_status);
DBMS_OUTPUT.PUT_LINE('Proposed Salary: RWF ' || TO_CHAR(v_proposed_salary, '999,999'));
DBMS_OUTPUT.PUT_LINE('----------------------------------------');
DBMS_OUTPUT.PUT_LINE('Dept. Colleagues: ' || v_colleagues);
DBMS_OUTPUT.PUT_LINE('Dept. Highest Salary: RWF ' || TO_CHAR(v_dept_highest, '999,999'));
DBMS_OUTPUT.PUT_LINE('Colleagues Earning More: ' || v_earning_more);
DBMS_OUTPUT.PUT_LINE('========================================');
END;
/

-- Section G: SQL
SELECT
COUNT(*) AS total_employees,
SUM(salary) AS total_salary_bill,
ROUND(AVG(salary), 2) AS average_salary,
SUM(CASE WHEN salary > 75000 THEN 1 ELSE 0 END) AS high_earners,
SUM(CASE WHEN salary < 65000 THEN 1 ELSE 0 END) AS low_earners,
(SELECT MIN(first_name || ' ' || last_name)
FROM employees
WHERE department = 'Computer Science'
AND salary = (SELECT MAX(salary) FROM employees WHERE department = 'Computer Science')) AS highest_paid_name,
(SELECT MAX(salary) FROM employees WHERE department = 'Computer Science') AS highest_paid_salary
FROM employees
WHERE department = 'Computer Science';
