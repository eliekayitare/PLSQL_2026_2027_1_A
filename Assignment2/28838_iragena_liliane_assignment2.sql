
-- =========================================================
-- ADVENTIST UNIVERSITY OF CENTRAL AFRICA (AUCA)
-- Department of Information Technology
-- Course: INSY 8311 – Database Development with PL/SQL
-- Assignment 2: PL/SQL Fundamentals
-- Student: Iragena Liliane
-- Student ID: 28838
-- =========================================================

SET SERVEROUTPUT ON;

-- =========================================================
-- SECTION A: SQL RECAP
-- TASK A1(a): Department Summary
-- =========================================================

-- Display every department with its location, number of
-- employees, total salary bill, average salary and courses.
-- LEFT JOIN keeps departments even when they have no employees.
-- The correlated subquery counts courses independently.

SELECT
    d.department_name,
    d.location,
    COUNT(e.employee_id) AS number_of_employees,
    NVL(SUM(e.salary), 0) AS total_salary_bill,
    NVL(ROUND(AVG(e.salary), 2), 0) AS average_salary,
    (
        SELECT COUNT(*)
        FROM courses c
        WHERE c.department = d.department_name
    ) AS number_of_courses
FROM departments d
LEFT JOIN employees e
    ON e.department = d.department_name
GROUP BY
    d.department_name,
    d.location
ORDER BY
    total_salary_bill DESC;

-- =========================================================
-- TASK A1(b): Departments Over Budget
-- Student: Iragena Liliane | ID: 28838
-- =========================================================

-- Calculate the total salary bill for each department.
-- GROUP BY groups employees by department.
-- HAVING returns only departments whose salary bill
-- is greater than their allocated budget.

SELECT
    d.department_name,
    d.budget,
    SUM(e.salary) AS total_salary_bill,
    SUM(e.salary) - d.budget AS amount_over_budget
FROM departments d
JOIN employees e
    ON e.department = d.department_name
GROUP BY
    d.department_name,
    d.budget
HAVING SUM(e.salary) > d.budget
ORDER BY amount_over_budget DESC;
-- =========================================================
-- SECTION B: PL/SQL VARIABLES
-- TASK B1: Declare Variables and Display Values
-- =========================================================

DECLARE
    v_student_name VARCHAR2(50) := 'Iragena Liliane';
    v_student_id   NUMBER := 28838;
    v_course       VARCHAR2(50) := 'Database Development with PL/SQL';
BEGIN
    DBMS_OUTPUT.PUT_LINE('STUDENT INFORMATION');
    DBMS_OUTPUT.PUT_LINE('-------------------');
    DBMS_OUTPUT.PUT_LINE('Student Name: ' || v_student_name);
    DBMS_OUTPUT.PUT_LINE('Student ID: ' || v_student_id);
    DBMS_OUTPUT.PUT_LINE('Course: ' || v_course);
END;
/
-- =========================================================
-- TASK B2: SELECT INTO Using %TYPE
-- =========================================================

DECLARE
    v_first_name employees.first_name%TYPE;
    v_last_name  employees.last_name%TYPE;
    v_salary     employees.salary%TYPE;
BEGIN
    SELECT first_name, last_name, salary
    INTO v_first_name, v_last_name, v_salary
    FROM employees
    WHERE employee_id = 1;

    DBMS_OUTPUT.PUT_LINE('EMPLOYEE INFORMATION');
    DBMS_OUTPUT.PUT_LINE('--------------------');
    DBMS_OUTPUT.PUT_LINE('First Name: ' || v_first_name);
    DBMS_OUTPUT.PUT_LINE('Last Name: ' || v_last_name);
    DBMS_OUTPUT.PUT_LINE('Salary: ' || v_salary);
END;
/
-- =========================================================
-- TASK B3: Using %ROWTYPE
-- =========================================================

DECLARE
    v_employee employees%ROWTYPE;
BEGIN
    SELECT *
    INTO v_employee
    FROM employees
    WHERE employee_id = 1;

    DBMS_OUTPUT.PUT_LINE('COMPLETE EMPLOYEE PROFILE');
    DBMS_OUTPUT.PUT_LINE('-------------------------');
    DBMS_OUTPUT.PUT_LINE('Employee ID: ' || v_employee.employee_id);
    DBMS_OUTPUT.PUT_LINE('First Name: ' || v_employee.first_name);
    DBMS_OUTPUT.PUT_LINE('Last Name: ' || v_employee.last_name);
    DBMS_OUTPUT.PUT_LINE('Email: ' || NVL(v_employee.email, 'Not provided'));
    DBMS_OUTPUT.PUT_LINE('Phone: ' || NVL(v_employee.phone, 'Not provided'));
    DBMS_OUTPUT.PUT_LINE('Job Title: ' || NVL(v_employee.job_title, 'Not provided'));
    DBMS_OUTPUT.PUT_LINE('Salary: ' || v_employee.salary);
    DBMS_OUTPUT.PUT_LINE('Department: ' || NVL(v_employee.department, 'Not assigned'));
END;
/
-- =========================================================
-- SECTION C: CONDITIONAL STATEMENTS
-- TASK C1: IF Statement
-- =========================================================

DECLARE
    v_salary employees.salary%TYPE;
BEGIN
    SELECT salary
    INTO v_salary
    FROM employees
    WHERE employee_id = 1;

    IF v_salary >= 80000 THEN
        DBMS_OUTPUT.PUT_LINE('Salary Category: HIGH');
    END IF;
END;
/
-- =========================================================
-- TASK C2: IF / ELSE Statement
-- =========================================================

DECLARE
    v_salary employees.salary%TYPE;
BEGIN
    SELECT salary
    INTO v_salary
    FROM employees
    WHERE employee_id = 1;

    IF v_salary >= 90000 THEN
        DBMS_OUTPUT.PUT_LINE('Salary Category: HIGH');
    ELSE
        DBMS_OUTPUT.PUT_LINE('Salary Category: NORMAL');
    END IF;
END;
/
-- =========================================================
-- TASK C3: IF / ELSIF / ELSE Statement
-- =========================================================

DECLARE
    v_salary employees.salary%TYPE;
BEGIN
    SELECT salary
    INTO v_salary
    FROM employees
    WHERE employee_id = 1;

    IF v_salary >= 90000 THEN
        DBMS_OUTPUT.PUT_LINE('Salary Category: HIGH');
    ELSIF v_salary >= 70000 THEN
        DBMS_OUTPUT.PUT_LINE('Salary Category: MEDIUM');
    ELSE
        DBMS_OUTPUT.PUT_LINE('Salary Category: LOW');
    END IF;
END;
/
-- =========================================================
-- SECTION D: CASE STATEMENTS
-- TASK D1: Simple CASE Statement
-- =========================================================

DECLARE
    v_job_title employees.job_title%TYPE;
BEGIN
    SELECT job_title
    INTO v_job_title
    FROM employees
    WHERE employee_id = 1;

    CASE v_job_title
        WHEN 'Department Head' THEN
            DBMS_OUTPUT.PUT_LINE('Role Category: MANAGEMENT');
        WHEN 'Developer' THEN
            DBMS_OUTPUT.PUT_LINE('Role Category: TECHNICAL');
        WHEN 'Analyst' THEN
            DBMS_OUTPUT.PUT_LINE('Role Category: ANALYTICAL');
        ELSE
            DBMS_OUTPUT.PUT_LINE('Role Category: OTHER');
    END CASE;
END;
/
-- =========================================================
-- TASK D2: Searched CASE Statement
-- =========================================================

DECLARE
    v_salary employees.salary%TYPE;
BEGIN
    SELECT salary
    INTO v_salary
    FROM employees
    WHERE employee_id = 1;

    CASE
        WHEN v_salary >= 90000 THEN
            DBMS_OUTPUT.PUT_LINE('Salary Level: HIGH');
        WHEN v_salary >= 70000 THEN
            DBMS_OUTPUT.PUT_LINE('Salary Level: MEDIUM');
        ELSE
            DBMS_OUTPUT.PUT_LINE('Salary Level: LOW');
    END CASE;
END;
/
-- =========================================================
-- TASK D3: CASE Expression
-- =========================================================

DECLARE
    v_salary employees.salary%TYPE;
    v_category VARCHAR2(20);
BEGIN
    SELECT salary
    INTO v_salary
    FROM employees
    WHERE employee_id = 1;

    v_category :=
        CASE
            WHEN v_salary >= 90000 THEN 'HIGH'
            WHEN v_salary >= 70000 THEN 'MEDIUM'
            ELSE 'LOW'
        END;

    DBMS_OUTPUT.PUT_LINE('Employee Salary: ' || v_salary);
    DBMS_OUTPUT.PUT_LINE('Salary Category: ' || v_category);
END;
/
-- =========================================================
-- SECTION E: LOOPS
-- TASK E1: Basic LOOP - Calculate Tuition
-- =========================================================

DECLARE
    v_credits NUMBER := 3;
    v_cost_per_credit NUMBER := 50000;
    v_total_tuition NUMBER := 0;
    v_counter NUMBER := 1;
BEGIN
    LOOP
        v_total_tuition := v_total_tuition + v_cost_per_credit;
        v_counter := v_counter + 1;

        EXIT WHEN v_counter > v_credits;
    END LOOP;

    DBMS_OUTPUT.PUT_LINE('Number of Credits: ' || v_credits);
    DBMS_OUTPUT.PUT_LINE('Cost Per Credit: ' || v_cost_per_credit);
    DBMS_OUTPUT.PUT_LINE('Total Tuition: ' || v_total_tuition);
END;
/
-- =========================================================
-- TASK E2: WHILE LOOP - Department Salary Report
-- =========================================================

DECLARE
    CURSOR c_employees IS
        SELECT first_name, last_name, salary
        FROM employees
        WHERE department = 'Computer Science'
        ORDER BY employee_id;

    v_first_name employees.first_name%TYPE;
    v_last_name  employees.last_name%TYPE;
    v_salary     employees.salary%TYPE;
    v_total_salary NUMBER := 0;
    v_employee_count NUMBER := 0;
BEGIN
    OPEN c_employees;

    FETCH c_employees INTO v_first_name, v_last_name, v_salary;

    WHILE c_employees%FOUND LOOP
        DBMS_OUTPUT.PUT_LINE(
            v_first_name || ' ' || v_last_name ||
            ' - Salary: ' || v_salary
        );

        v_total_salary := v_total_salary + v_salary;
        v_employee_count := v_employee_count + 1;

        FETCH c_employees INTO v_first_name, v_last_name, v_salary;
    END LOOP;

    CLOSE c_employees;

    DBMS_OUTPUT.PUT_LINE('------------------------------');
    DBMS_OUTPUT.PUT_LINE('Department: Computer Science');
    DBMS_OUTPUT.PUT_LINE('Number of Employees: ' || v_employee_count);
    DBMS_OUTPUT.PUT_LINE('Total Salary Bill: ' || v_total_salary);
END;
/
-- =========================================================
-- TASK E3: FOR LOOP - Academic Performance Report
-- =========================================================

DECLARE
    v_count NUMBER := 0;
BEGIN
    DBMS_OUTPUT.PUT_LINE('ACADEMIC PERFORMANCE REPORT');
    DBMS_OUTPUT.PUT_LINE('---------------------------');

    FOR student_rec IN (
        SELECT student_id, first_name, last_name, gpa
        FROM students
        ORDER BY student_id
    )
    LOOP
        DBMS_OUTPUT.PUT_LINE(
            'ID: ' || student_rec.student_id ||
            ' | Name: ' || student_rec.first_name ||
            ' ' || student_rec.last_name ||
            ' | GPA: ' || student_rec.gpa
        );

        v_count := v_count + 1;
    END LOOP;

    DBMS_OUTPUT.PUT_LINE('---------------------------');
    DBMS_OUTPUT.PUT_LINE('Total Students: ' || v_count);
END;
/
-- =========================================================
-- SECTION F: COMBINED REPORT
-- TASK F1: Combined Employee Profile Report
-- =========================================================

DECLARE
    CURSOR c_employee IS
        SELECT
            e.employee_id,
            e.first_name,
            e.last_name,
            e.job_title,
            e.salary,
            e.department,
            d.location
        FROM employees e
        LEFT JOIN departments d
            ON e.department = d.department_name
        ORDER BY e.employee_id;

    v_count NUMBER := 0;
BEGIN
    DBMS_OUTPUT.PUT_LINE('COMBINED EMPLOYEE PROFILE REPORT');
    DBMS_OUTPUT.PUT_LINE('================================');

    FOR emp_rec IN c_employee LOOP
        DBMS_OUTPUT.PUT_LINE(
            'ID: ' || emp_rec.employee_id ||
            ' | Name: ' || emp_rec.first_name ||
            ' ' || emp_rec.last_name ||
            ' | Job: ' || emp_rec.job_title ||
            ' | Salary: ' || emp_rec.salary ||
            ' | Department: ' || emp_rec.department ||
            ' | Location: ' || NVL(emp_rec.location, 'Not assigned')
        );

        v_count := v_count + 1;
    END LOOP;

    DBMS_OUTPUT.PUT_LINE('================================');
    DBMS_OUTPUT.PUT_LINE('Total Employees: ' || v_count);
END;
/
-- =========================================================
-- SECTION G: SQL COMPARISON
-- TASK G1: Plain SQL Matching E2
-- =========================================================

SELECT
    d.department_name,
    COUNT(e.employee_id) AS number_of_employees,
    NVL(SUM(e.salary), 0) AS total_salary_bill,
    NVL(ROUND(AVG(e.salary), 2), 0) AS average_salary
FROM departments d
LEFT JOIN employees e
    ON e.department = d.department_name
WHERE d.department_name = 'Computer Science'
GROUP BY d.department_name;