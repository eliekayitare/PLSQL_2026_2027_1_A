-- ============================================================
-- File    : 28478_melissa_assignment2.sql
-- Course  : INSY 8311 - Database Development with PL/SQL
-- Student : Melissa | ID: 28478
-- Date    : October 2026
-- ============================================================

SET SERVEROUTPUT ON


-- ============================================================
-- SECTION A: SQL RECAP (10 pts)
-- ============================================================

-- ===========================================
-- TASK A1(a): Department Summary Query
-- Student: Melissa | ID: 28478
-- ===========================================
-- LEFT JOIN keeps departments with no employees (they show 0).
-- A correlated subquery counts courses separately to avoid a cross-product
-- that would inflate both employee and course counts in the same query.
-- Results ordered by total salary bill descending.

SELECT
    d.department_name,
    d.location,
    COUNT(e.employee_id)                           AS num_employees,
    NVL(SUM(e.salary), 0)                          AS total_salary_bill,
    ROUND(NVL(AVG(e.salary), 0), 2)                AS avg_salary,
    (SELECT COUNT(*)
       FROM courses c
      WHERE c.department = d.department_name)       AS num_courses
FROM departments d
    LEFT JOIN employees e ON e.department = d.department_name
GROUP BY d.department_name, d.location
ORDER BY total_salary_bill DESC;


-- ===========================================
-- TASK A1(b): Departments Over Budget
-- Student: Melissa | ID: 28478
-- ===========================================
-- GROUP BY aggregates salary per department.
-- HAVING keeps only those where the total salary bill exceeds the budget.

SELECT
    d.department_name,
    d.budget,
    SUM(e.salary)            AS total_salary_bill,
    SUM(e.salary) - d.budget AS amount_over_budget
FROM departments d
    JOIN employees e ON e.department = d.department_name
GROUP BY d.department_name, d.budget
HAVING SUM(e.salary) > d.budget
ORDER BY amount_over_budget DESC;


-- ============================================================
-- SECTION B: VARIABLES, %TYPE, %ROWTYPE AND DBMS_OUTPUT (15 pts)
-- ============================================================

-- ===========================================
-- TASK B1: Variables and DBMS_OUTPUT
-- Student: Melissa | ID: 28478
-- ===========================================
-- Declares four variables of different types and prints them.
-- BOOLEAN cannot be passed to DBMS_OUTPUT directly, so an IF block
-- converts it to the string 'TRUE' or 'FALSE' before printing.

DECLARE
    v_course_name VARCHAR2(100) := 'Database Management Systems';
    v_credits     NUMBER(1)     := 4;
    v_start_date  DATE          := DATE '2024-09-01';
    v_is_heavy    BOOLEAN;
    v_heavy_text  VARCHAR2(5);
BEGIN
    IF v_credits >= 3 THEN
        v_is_heavy   := TRUE;
        v_heavy_text := 'TRUE';
    ELSE
        v_is_heavy   := FALSE;
        v_heavy_text := 'FALSE';
    END IF;

    DBMS_OUTPUT.PUT_LINE('Course: '         || v_course_name);
    DBMS_OUTPUT.PUT_LINE('Credits: '        || v_credits);
    DBMS_OUTPUT.PUT_LINE('Semester Start: ' || TO_CHAR(v_start_date, 'DD-MON-YY'));
    DBMS_OUTPUT.PUT_LINE('Heavy Course: '   || v_heavy_text);
END;
/


-- ===========================================
-- TASK B2: SELECT INTO with %TYPE
-- Student: Melissa | ID: 28478
-- ===========================================
-- Fetches course_id 110 (Machine Learning) using SELECT INTO.
-- %TYPE anchors each variable to its column so types always match the schema.
-- An extra warning is printed if max_students is 25 or fewer.

DECLARE
    v_course_name  courses.course_name%TYPE;
    v_instructor   courses.instructor%TYPE;
    v_credits      courses.credits%TYPE;
    v_max_students courses.max_students%TYPE;
BEGIN
    SELECT course_name, instructor, credits, max_students
      INTO v_course_name, v_instructor, v_credits, v_max_students
      FROM courses
     WHERE course_id = 110;

    DBMS_OUTPUT.PUT_LINE('Course Name  : ' || v_course_name);
    DBMS_OUTPUT.PUT_LINE('Instructor   : ' || v_instructor);
    DBMS_OUTPUT.PUT_LINE('Credits      : ' || v_credits);
    DBMS_OUTPUT.PUT_LINE('Max Students : ' || v_max_students);

    IF v_max_students <= 25 THEN
        DBMS_OUTPUT.PUT_LINE('Limited seats available!');
    END IF;
END;
/


-- ===========================================
-- TASK B3: %ROWTYPE
-- Student: Melissa | ID: 28478
-- ===========================================
-- Fetches the full row for employee_id 22 (Amy, Full Professor) into a
-- single %ROWTYPE variable, giving access to all columns without declaring
-- each one individually.
-- EXTRACT gives the hire year; TRUNC(MONTHS_BETWEEN / 12) gives complete years.

DECLARE
    v_emp           employees%ROWTYPE;
    v_hire_year     NUMBER;
    v_years_service NUMBER;
BEGIN
    SELECT * INTO v_emp
      FROM employees
     WHERE employee_id = 22;

    v_hire_year     := EXTRACT(YEAR FROM v_emp.hire_date);
    v_years_service := TRUNC(MONTHS_BETWEEN(SYSDATE, v_emp.hire_date) / 12);

    DBMS_OUTPUT.PUT_LINE('Full Name   : ' || v_emp.first_name || ' ' || v_emp.last_name);
    DBMS_OUTPUT.PUT_LINE('Department  : ' || v_emp.department);
    DBMS_OUTPUT.PUT_LINE('Salary      : RWF ' || v_emp.salary);
    DBMS_OUTPUT.PUT_LINE('Hire Year   : ' || v_hire_year);
    DBMS_OUTPUT.PUT_LINE('Years Worked: ' || v_years_service || ' complete year(s)');
END;
/


-- ============================================================
