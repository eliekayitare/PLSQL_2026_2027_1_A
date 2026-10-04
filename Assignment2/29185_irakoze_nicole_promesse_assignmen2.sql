SET SERVEROUTPUT ON;

-- ============================================================
-- INSY 8311 - Database Development with PL/SQL
-- Assignment 2: PL/SQL Fundamentals
-- Student: Irakoze Nicole Promesse | ID: 29185
-- ============================================================

-- ============================================================
-- SECTION A: SQL RECAP
-- ============================================================

-- ===========================================
-- TASK A1(a): Department summary
-- Student: Irakoze Nicole Promesse | ID: 29185
-- ===========================================
-- The employee information is aggregated separately from the
-- course count so that employees and courses do not multiply
-- each other when they are joined to DEPARTMENTS.

SELECT
    d.department_name,
    d.location,
    COUNT(e.employee_id) AS employee_count,
    NVL(SUM(e.salary), 0) AS total_salary_bill,
    NVL(ROUND(AVG(e.salary), 2), 0) AS average_salary,
    (
        SELECT COUNT(*)
        FROM courses c
        WHERE c.department = d.department_name
    ) AS course_count
FROM departments d
LEFT JOIN employees e
    ON e.department = d.department_name
GROUP BY d.department_name, d.location
ORDER BY total_salary_bill DESC;


-- ===========================================
-- TASK A1(b): Departments over budget
-- Student: Irakoze Nicole Promesse | ID: 29185
-- ===========================================

SELECT
    d.department_name,
    d.budget,
    SUM(e.salary) AS total_salary_bill,
    SUM(e.salary) - d.budget AS amount_over_budget
FROM departments d
JOIN employees e
    ON e.department = d.department_name
GROUP BY d.department_name, d.budget
HAVING SUM(e.salary) > d.budget
ORDER BY amount_over_budget DESC;


-- ============================================================
-- SECTION B: VARIABLES, %TYPE, %ROWTYPE AND DBMS_OUTPUT
-- ============================================================

-- ===========================================
-- TASK B1: Variables and DBMS_OUTPUT
-- Student: Irakoze Nicole Promesse | ID: 29185
-- ===========================================
DECLARE
    v_course_name   VARCHAR2(100) := 'Database Management Systems';
    v_credits       NUMBER(1) := 4;
    v_semester_start DATE := DATE '2024-09-01';
    v_heavy_course  BOOLEAN;
    v_heavy_text    VARCHAR2(5);
BEGIN
    v_heavy_course := v_credits >= 3;

    IF v_heavy_course THEN
        v_heavy_text := 'TRUE';
    ELSE
        v_heavy_text := 'FALSE';
    END IF;

    DBMS_OUTPUT.PUT_LINE('Course: ' || v_course_name);
    DBMS_OUTPUT.PUT_LINE('Credits: ' || v_credits);
    DBMS_OUTPUT.PUT_LINE(
        'Semester Start: ' || TO_CHAR(v_semester_start, 'DD-MON-YY')
    );
    DBMS_OUTPUT.PUT_LINE('Heavy Course: ' || v_heavy_text);
END;
/

-- ===========================================
-- TASK B2: SELECT INTO with %TYPE
-- Student: Irakoze Nicole Promesse | ID: 29185
-- ===========================================
DECLARE
    v_course_name   courses.course_name%TYPE;
    v_instructor    courses.instructor%TYPE;
    v_credits       courses.credits%TYPE;
    v_max_students  courses.max_students%TYPE;
BEGIN
    SELECT course_name, instructor, credits, max_students
    INTO v_course_name, v_instructor, v_credits, v_max_students
    FROM courses
    WHERE course_id = 110;

    DBMS_OUTPUT.PUT_LINE('Course: ' || v_course_name);
    DBMS_OUTPUT.PUT_LINE('Instructor: ' || v_instructor);
    DBMS_OUTPUT.PUT_LINE('Credits: ' || v_credits);
    DBMS_OUTPUT.PUT_LINE('Maximum Students: ' || v_max_students);

    IF v_max_students <= 25 THEN
        DBMS_OUTPUT.PUT_LINE('Limited seats available!');
    END IF;
END;
/

-- ===========================================
-- TASK B3: Employee %ROWTYPE
-- Student: Irakoze Nicole Promesse | ID: 29185
-- ===========================================
DECLARE
    v_employee employees%ROWTYPE;
    v_years    NUMBER;
BEGIN
    SELECT *
    INTO v_employee
    FROM employees
    WHERE employee_id = 22;

    v_years := TRUNC(MONTHS_BETWEEN(SYSDATE, v_employee.hire_date) / 12);

    DBMS_OUTPUT.PUT_LINE('Full Name: ' ||
                         v_employee.first_name || ' ' || v_employee.last_name);
    DBMS_OUTPUT.PUT_LINE('Department: ' || v_employee.department);
    DBMS_OUTPUT.PUT_LINE('Salary: RWF ' || TO_CHAR(v_employee.salary, '999,999'));
    DBMS_OUTPUT.PUT_LINE('Hire Year: ' ||
                         EXTRACT(YEAR FROM v_employee.hire_date));
    DBMS_OUTPUT.PUT_LINE('Complete Years Worked: ' || v_years);
END;
/

-- ============================================================
-- SECTION C: IF / ELSIF / ELSE CONDITIONS
-- ============================================================

-- ===========================================
-- TASK C1: Employee Commission Checker
-- Student: Irakoze Nicole Promesse | ID: 29185
-- ===========================================
DECLARE
    v_salary        employees.salary%TYPE;
    v_commission    employees.commission_pct%TYPE;
    v_first_name    employees.first_name%TYPE;
    v_last_name     employees.last_name%TYPE;
    v_earnings      NUMBER;
BEGIN
    SELECT salary, commission_pct, first_name, last_name
    INTO v_salary, v_commission, v_first_name, v_last_name
    FROM employees
    WHERE employee_id = 1;

    IF v_commission IS NOT NULL AND v_salary > 80000 THEN
        DBMS_OUTPUT.PUT_LINE('High-value manager with commission');
    ELSIF v_commission IS NOT NULL AND v_salary <= 80000 THEN
        DBMS_OUTPUT.PUT_LINE('Manager with commission, standard tier');
    ELSIF v_commission IS NULL AND v_salary > 90000 THEN
        DBMS_OUTPUT.PUT_LINE('Senior employee, consider adding a commission incentive');
    ELSE
        DBMS_OUTPUT.PUT_LINE('Standard employee profile');
    END IF;

    v_earnings := v_salary + (v_salary * NVL(v_commission, 0));

    DBMS_OUTPUT.PUT_LINE(
        'Employee: ' || v_first_name || ' ' || v_last_name
    );
    DBMS_OUTPUT.PUT_LINE(
        'Total Potential Earnings: RWF ' ||
        TO_CHAR(v_earnings, '999,999.99')
    );
END;
/

-- ===========================================
-- TASK C2: Course Availability Check
-- Student: Irakoze Nicole Promesse | ID: 29185
-- ===========================================
DECLARE
    v_course_name  courses.course_name%TYPE;
    v_max_students courses.max_students%TYPE;
    v_enrolled     NUMBER;
    v_status       VARCHAR2(100);
BEGIN
    SELECT course_name, max_students
    INTO v_course_name, v_max_students
    FROM courses
    WHERE course_id = 103;

    SELECT COUNT(*)
    INTO v_enrolled
    FROM enrollments
    WHERE course_id = 103;

    IF v_enrolled < v_max_students * 0.5 THEN
        v_status := 'Open, plenty of seats available';
    ELSIF v_enrolled <= v_max_students * 0.8 THEN
        v_status := 'Filling up, limited seats';
    ELSIF v_enrolled < v_max_students THEN
        v_status := 'Almost full, enroll soon';
    ELSE
        v_status := 'FULL, enrollment closed';
    END IF;

    DBMS_OUTPUT.PUT_LINE('Course: ' || v_course_name);
    DBMS_OUTPUT.PUT_LINE('Maximum Capacity: ' || v_max_students);
    DBMS_OUTPUT.PUT_LINE('Current Enrollment: ' || v_enrolled);
    DBMS_OUTPUT.PUT_LINE('Availability: ' || v_status);
END;
/

-- ===========================================
-- TASK C3: Student Age Check
-- Student: Irakoze Nicole Promesse | ID: 29185
-- ===========================================
DECLARE
    v_name            students.first_name%TYPE;
    v_dob             students.date_of_birth%TYPE;
    v_enrollment_date students.enrollment_date%TYPE;
    v_age             NUMBER;
    v_year            NUMBER;
BEGIN
    SELECT first_name || ' ' || last_name, date_of_birth, enrollment_date
    INTO v_name, v_dob, v_enrollment_date
    FROM students
    WHERE student_id = 1020;

    v_age := TRUNC(MONTHS_BETWEEN(SYSDATE, v_dob) / 12);

    DBMS_OUTPUT.PUT_LINE('Student: ' || v_name);
    DBMS_OUTPUT.PUT_LINE('Age: ' || v_age);

    IF v_age < 18 THEN
        DBMS_OUTPUT.PUT_LINE('Minor student, parental consent required');
    ELSIF v_age <= 25 THEN
        DBMS_OUTPUT.PUT_LINE('Traditional student age');
    ELSE
        DBMS_OUTPUT.PUT_LINE('Mature student, eligible for the evening program');
    END IF;

    v_year := EXTRACT(YEAR FROM v_enrollment_date);

    IF v_year = 2023 THEN
        DBMS_OUTPUT.PUT_LINE('First-year cohort (2023)');
    ELSE
        DBMS_OUTPUT.PUT_LINE('Joined in ' || v_year);
    END IF;
END;
/

-- ============================================================
-- SECTION D: CASE STATEMENTS AND EXPRESSIONS
-- ============================================================

-- ===========================================
-- TASK D1: Score to Grade Conversion
-- Student: Irakoze Nicole Promesse | ID: 29185
-- ===========================================
DECLARE
    v_score       enrollments.score%TYPE;
    v_stored_grade enrollments.grade%TYPE;
    v_computed_grade VARCHAR2(20);
BEGIN
    SELECT score, grade
    INTO v_score, v_stored_grade
    FROM enrollments
    WHERE enrollment_id = 5;

    v_computed_grade :=
        CASE
            WHEN v_score IS NULL THEN 'Not yet graded'
            WHEN v_score >= 90 THEN 'A'
            WHEN v_score >= 80 THEN 'B'
            WHEN v_score >= 70 THEN 'C'
            WHEN v_score >= 60 THEN 'D'
            ELSE 'F'
        END;

    DBMS_OUTPUT.PUT_LINE('Score: ' || NVL(TO_CHAR(v_score), 'NULL'));
    DBMS_OUTPUT.PUT_LINE('Stored Grade: ' || NVL(v_stored_grade, 'NULL'));
    DBMS_OUTPUT.PUT_LINE('Computed Grade: ' || v_computed_grade);

    IF NVL(v_stored_grade, 'NULL') = v_computed_grade THEN
        DBMS_OUTPUT.PUT_LINE('Grade match: YES');
    ELSE
        DBMS_OUTPUT.PUT_LINE(
            'Grade match: NO (stored ' ||
            NVL(v_stored_grade, 'NULL') ||
            ', computed ' || v_computed_grade || ')'
        );
    END IF;
END;
/

-- ===========================================
-- TASK D2: Department Building Codes
-- Student: Irakoze Nicole Promesse | ID: 29185
-- ===========================================
DECLARE
    v_department departments%ROWTYPE;
    v_building_code VARCHAR2(50);
    v_budget_status VARCHAR2(30);
BEGIN
    SELECT *
    INTO v_department
    FROM departments
    WHERE department_name = 'Computer Science';

    v_building_code :=
        CASE v_department.department_name
            WHEN 'Computer Science' THEN 'BLD-CS | ICT Wing'
            WHEN 'Mathematics' THEN 'BLD-MT | Science Wing'
            WHEN 'Business' THEN 'BLD-BS | Commerce Wing'
            WHEN 'Engineering' THEN 'BLD-EN | Technical Wing'
            WHEN 'Psychology' THEN 'BLD-PS | Humanities Wing'
            ELSE 'BLD-GN | General Wing'
        END;

    v_budget_status :=
        CASE
            WHEN v_department.budget > 600000 THEN 'Well Funded'
            WHEN v_department.budget >= 400000 THEN 'Adequately Funded'
            ELSE 'Underfunded'
        END;

    DBMS_OUTPUT.PUT_LINE('Department: ' || v_department.department_name);
    DBMS_OUTPUT.PUT_LINE('Location: ' || v_department.location);
    DBMS_OUTPUT.PUT_LINE('Building Code: ' || v_building_code);
    DBMS_OUTPUT.PUT_LINE('Budget: RWF ' ||
                         TO_CHAR(v_department.budget, '999,999'));
    DBMS_OUTPUT.PUT_LINE('Budget Status: ' || v_budget_status);
END;
/

-- ===========================================
-- TASK D3: Job Title Rank
-- Student: Irakoze Nicole Promesse | ID: 29185
-- ===========================================
DECLARE
    v_job_title employees.job_title%TYPE;
    v_first_name employees.first_name%TYPE;
    v_last_name employees.last_name%TYPE;
    v_salary employees.salary%TYPE;
    v_rank NUMBER;
    v_rank_title VARCHAR2(40);
BEGIN
    SELECT job_title, first_name, last_name, salary
    INTO v_job_title, v_first_name, v_last_name, v_salary
    FROM employees
    WHERE employee_id = 14;

    v_rank :=
        CASE
            WHEN v_job_title = 'Full Professor' THEN 1
            WHEN v_job_title = 'Associate Professor' THEN 2
            WHEN v_job_title = 'Assistant Professor' THEN 3
            WHEN UPPER(v_job_title) LIKE '%DEVELOPER%'
              OR UPPER(v_job_title) LIKE '%ENGINEER%' THEN 4
            WHEN UPPER(v_job_title) LIKE '%ADMIN%'
              OR UPPER(v_job_title) LIKE '%COORDINATOR%' THEN 5
            ELSE 6
        END;

    v_rank_title :=
        CASE
            WHEN v_rank = 1 THEN 'Senior Academic'
            WHEN v_rank = 2 THEN 'Mid Academic'
            WHEN v_rank = 3 THEN 'Junior Academic'
            WHEN v_rank = 4 THEN 'Technical Staff'
            WHEN v_rank = 5 THEN 'Administrative Staff'
            ELSE 'General Staff'
        END;

    DBMS_OUTPUT.PUT_LINE('Employee: ' ||
                         v_first_name || ' ' || v_last_name);
    DBMS_OUTPUT.PUT_LINE('Job Title: ' || v_job_title);
    DBMS_OUTPUT.PUT_LINE('Rank Number: ' || v_rank);
    DBMS_OUTPUT.PUT_LINE('Rank Title: ' || v_rank_title);
    DBMS_OUTPUT.PUT_LINE('Salary: RWF ' || TO_CHAR(v_salary, '999,999'));

    IF v_rank <= 2 AND v_salary < 100000 THEN
        DBMS_OUTPUT.PUT_LINE('Promotion eligible');
    ELSE
        DBMS_OUTPUT.PUT_LINE('Not eligible for promotion yet');
    END IF;
END;
/

-- ============================================================
-- SECTION E: LOOPS
-- ============================================================

-- ===========================================
-- TASK E1: Basic LOOP - Tuition Fee Calculator
-- Student: Irakoze Nicole Promesse | ID: 29185
-- ===========================================
DECLARE
    v_course_id   courses.course_id%TYPE := 101;
    v_course_name courses.course_name%TYPE;
    v_credits     courses.credits%TYPE;
    v_total_credits NUMBER := 0;
    v_total_tuition NUMBER := 0;
    v_fee_per_credit CONSTANT NUMBER := 150000;
BEGIN
    LOOP
        SELECT course_name, credits
        INTO v_course_name, v_credits
        FROM courses
        WHERE course_id = v_course_id;

        v_total_credits := v_total_credits + v_credits;
        v_total_tuition := v_total_tuition + (v_credits * v_fee_per_credit);

        DBMS_OUTPUT.PUT_LINE(
            'Added: ' || v_course_name ||
            ' (' || v_credits || ') | Total: ' ||
            v_total_credits || ' credits | RWF ' ||
            TO_CHAR(v_total_tuition, '999,999')
        );

        EXIT WHEN v_total_credits >= 15;
        v_course_id := v_course_id + 1;
    END LOOP;

    DBMS_OUTPUT.PUT_LINE(
        'Final Total: ' || v_total_credits ||
        ' credits | RWF ' || TO_CHAR(v_total_tuition, '999,999')
    );
    DBMS_OUTPUT.PUT_LINE(
        'Average Cost per Credit: RWF ' ||
        TO_CHAR(v_total_tuition / v_total_credits, '999,999.00')
    );
END;
/

-- ===========================================
-- TASK E2: WHILE Loop - Department Salary Report
-- Student: Irakoze Nicole Promesse | ID: 29185
-- ===========================================
DECLARE
    CURSOR c_cs_employees IS
        SELECT employee_id, first_name, last_name, salary
        FROM employees
        WHERE department = 'Computer Science'
        ORDER BY employee_id;

    TYPE employee_table_type IS TABLE OF c_cs_employees%ROWTYPE;
    v_employees employee_table_type;

    v_index NUMBER := 1;
    v_total_employees NUMBER := 0;
    v_total_salary NUMBER := 0;
    v_high_earners NUMBER := 0;
    v_low_earners NUMBER := 0;
    v_highest_salary NUMBER := 0;
    v_highest_name VARCHAR2(200);
BEGIN
    OPEN c_cs_employees;
    FETCH c_cs_employees BULK COLLECT INTO v_employees;
    CLOSE c_cs_employees;

    WHILE v_index <= v_employees.COUNT LOOP
        v_total_employees := v_total_employees + 1;
        v_total_salary := v_total_salary + v_employees(v_index).salary;

        IF v_employees(v_index).salary > 75000 THEN
            v_high_earners := v_high_earners + 1;
        END IF;

        IF v_employees(v_index).salary < 65000 THEN
            v_low_earners := v_low_earners + 1;
        END IF;

        IF v_employees(v_index).salary > v_highest_salary THEN
            v_highest_salary := v_employees(v_index).salary;
            v_highest_name :=
                v_employees(v_index).first_name || ' ' ||
                v_employees(v_index).last_name;
        END IF;

        v_index := v_index + 1;
    END LOOP;

    DBMS_OUTPUT.PUT_LINE('===== Computer Science Salary Report =====');
    DBMS_OUTPUT.PUT_LINE('Total Employees: ' || v_total_employees);
    DBMS_OUTPUT.PUT_LINE('Total Salary Bill: RWF ' ||
                         TO_CHAR(v_total_salary, '999,999'));
    DBMS_OUTPUT.PUT_LINE('Average Salary: RWF ' ||
                         TO_CHAR(v_total_salary / v_total_employees, '999,999.00'));
    DBMS_OUTPUT.PUT_LINE('High Earners (>75k): ' || v_high_earners);
    DBMS_OUTPUT.PUT_LINE('Low Earners (<65k): ' || v_low_earners);
    DBMS_OUTPUT.PUT_LINE('Highest Paid: ' || v_highest_name ||
                         ' - RWF ' ||
                         TO_CHAR(v_highest_salary, '999,999'));
    DBMS_OUTPUT.PUT_LINE('==========================================');
END;
/

-- ===========================================
-- TASK E3: FOR Loop - Academic Performance Table
-- Student: Irakoze Nicole Promesse | ID: 29185
-- ===========================================
DECLARE
    v_name students.first_name%TYPE;
    v_last_name students.last_name%TYPE;
    v_gpa students.gpa%TYPE;
    v_enrollment_count NUMBER;
    v_performance VARCHAR2(30);
    v_load VARCHAR2(30);

    v_printed NUMBER := 0;
    v_summa NUMBER := 0;
    v_magna NUMBER := 0;
    v_cum NUMBER := 0;
    v_satisfactory NUMBER := 0;
    v_probation NUMBER := 0;
BEGIN
    DBMS_OUTPUT.PUT_LINE(
        'ID    | Student Name             | GPA  | Performance          | Course Load'
    );
    DBMS_OUTPUT.PUT_LINE(
        '----------------------------------------------------------------------------'
    );

    FOR i IN 1001..1010 LOOP
        BEGIN
            SELECT first_name, last_name, gpa
            INTO v_name, v_last_name, v_gpa
            FROM students
            WHERE student_id = i;

            SELECT COUNT(*)
            INTO v_enrollment_count
            FROM enrollments
            WHERE student_id = i;

            v_performance :=
                CASE
                    WHEN v_gpa >= 3.9 THEN 'Summa Cum Laude'
                    WHEN v_gpa >= 3.7 THEN 'Magna Cum Laude'
                    WHEN v_gpa >= 3.5 THEN 'Cum Laude'
                    WHEN v_gpa >= 3.0 THEN 'Satisfactory'
                    ELSE 'Probation'
                END;

            v_load :=
                CASE
                    WHEN v_enrollment_count <= 1 THEN 'Under-enrolled'
                    WHEN v_enrollment_count <= 3 THEN 'Normal Load'
                    ELSE 'Full Load'
                END;

            DBMS_OUTPUT.PUT_LINE(
                'ID:' || i ||
                ' | ' || RPAD(v_name || ' ' || v_last_name, 24) ||
                ' | GPA:' || TO_CHAR(v_gpa, '0.0') ||
                ' | ' || RPAD(v_performance, 20) ||
                ' | ' || v_load
            );

            v_printed := v_printed + 1;

            CASE
                WHEN v_gpa >= 3.9 THEN v_summa := v_summa + 1;
                WHEN v_gpa >= 3.7 THEN v_magna := v_magna + 1;
                WHEN v_gpa >= 3.5 THEN v_cum := v_cum + 1;
                WHEN v_gpa >= 3.0 THEN v_satisfactory := v_satisfactory + 1;
                ELSE v_probation := v_probation + 1;
            END CASE;

        EXCEPTION
            WHEN NO_DATA_FOUND THEN
                DBMS_OUTPUT.PUT_LINE('ID:' || i || ' | Student not found');
        END;
    END LOOP;

    DBMS_OUTPUT.PUT_LINE('Students Printed: ' || v_printed);
    DBMS_OUTPUT.PUT_LINE('Summa Cum Laude: ' || v_summa);
    DBMS_OUTPUT.PUT_LINE('Magna Cum Laude: ' || v_magna);
    DBMS_OUTPUT.PUT_LINE('Cum Laude: ' || v_cum);
    DBMS_OUTPUT.PUT_LINE('Satisfactory: ' || v_satisfactory);
    DBMS_OUTPUT.PUT_LINE('Probation: ' || v_probation);
END;
/

-- ============================================================
-- SECTION F: COMBINED CHALLENGE
-- ============================================================

-- ===========================================
-- TASK F1: Employee Profile Report
-- Student: Irakoze Nicole Promesse | ID: 29185
-- Salary ranges used for pay grade:
-- Grade 1: salary >= 100,000
-- Grade 2: 90,000 - 99,999
-- Grade 3: 80,000 - 89,999
-- Grade 4: 70,000 - 79,999
-- Grade 5: below 70,000
-- ===========================================
DECLARE
    v_employee employees%ROWTYPE;
    v_years_service NUMBER;
    v_service_status VARCHAR2(30);
    v_pay_grade NUMBER;
    v_raise_status VARCHAR2(30);
    v_proposed_salary NUMBER;

    v_colleagues NUMBER := 0;
    v_department_highest NUMBER := 0;
    v_colleagues_more NUMBER := 0;
BEGIN
    -- Step 1: Profile
    SELECT *
    INTO v_employee
    FROM employees
    WHERE employee_id = 5;

    v_years_service :=
        MONTHS_BETWEEN(SYSDATE, v_employee.hire_date) / 12;

    IF v_years_service < 2 THEN
        v_service_status := 'Probationary';
    ELSIF v_years_service <= 5 THEN
        v_service_status := 'Confirmed';
    ELSE
        v_service_status := 'Senior Staff';
    END IF;

    -- Step 2: Salary Analysis
    v_pay_grade :=
        CASE
            WHEN v_employee.salary >= 100000 THEN 1
            WHEN v_employee.salary >= 90000 THEN 2
            WHEN v_employee.salary >= 80000 THEN 3
            WHEN v_employee.salary >= 70000 THEN 4
            ELSE 5
        END;

    IF v_years_service > 3 AND v_employee.salary < 85000 THEN
        v_raise_status := 'Raise recommended';
        v_proposed_salary := v_employee.salary * 1.10;
    ELSE
        v_raise_status := 'No raise due';
        v_proposed_salary := v_employee.salary;
    END IF;

    -- Step 3: Department Summary
    FOR r IN (
        SELECT employee_id, salary
        FROM employees
        WHERE department = v_employee.department
    ) LOOP
        IF r.employee_id <> v_employee.employee_id THEN
            v_colleagues := v_colleagues + 1;

            IF r.salary > v_employee.salary THEN
                v_colleagues_more := v_colleagues_more + 1;
            END IF;
        END IF;

        IF r.salary > v_department_highest THEN
            v_department_highest := r.salary;
        END IF;
    END LOOP;

    -- Step 4: Report
    DBMS_OUTPUT.PUT_LINE('========================================');
    DBMS_OUTPUT.PUT_LINE(' EMPLOYEE PROFILE REPORT');
    DBMS_OUTPUT.PUT_LINE(' AUCA Staff Records System');
    DBMS_OUTPUT.PUT_LINE('========================================');
    DBMS_OUTPUT.PUT_LINE(
        'Employee: ' || v_employee.first_name || ' ' ||
        v_employee.last_name || ' (ID: ' || v_employee.employee_id || ')'
    );
    DBMS_OUTPUT.PUT_LINE('Department: ' || v_employee.department);
    DBMS_OUTPUT.PUT_LINE('Job Title: ' || v_employee.job_title);
    DBMS_OUTPUT.PUT_LINE(
        'Hire Date: ' || TO_CHAR(v_employee.hire_date, 'DD-MON-YY') ||
        ' | Years of Service: ' || TO_CHAR(v_years_service, '0.0')
    );
    DBMS_OUTPUT.PUT_LINE('Service Status: ' || v_service_status);
    DBMS_OUTPUT.PUT_LINE('----------------------------------------');
    DBMS_OUTPUT.PUT_LINE(
        'Salary: RWF ' || TO_CHAR(v_employee.salary, '999,999') ||
        ' | Pay Grade: ' || v_pay_grade
    );
    DBMS_OUTPUT.PUT_LINE('Raise Status: ' || v_raise_status);
    DBMS_OUTPUT.PUT_LINE(
        'Proposed Salary: RWF ' || TO_CHAR(v_proposed_salary, '999,999')
    );
    DBMS_OUTPUT.PUT_LINE('----------------------------------------');
    DBMS_OUTPUT.PUT_LINE('Dept. Colleagues: ' || v_colleagues);
    DBMS_OUTPUT.PUT_LINE(
        'Dept. Highest Salary: RWF ' ||
        TO_CHAR(v_department_highest, '999,999')
    );
    DBMS_OUTPUT.PUT_LINE(
        'Colleagues Earning More: ' || v_colleagues_more
    );
    DBMS_OUTPUT.PUT_LINE('========================================');
END;
/

-- ============================================================
-- SECTION G: SQL
-- ============================================================

-- ===========================================
-- TASK G1: Computer Science Salary Report
-- Student: Irakoze Nicole Promesse | ID: 29185
-- ===========================================
SELECT
    COUNT(*) AS total_employees,
    SUM(salary) AS total_salary_bill,
    ROUND(AVG(salary), 2) AS average_salary,
    SUM(CASE WHEN salary > 75000 THEN 1 ELSE 0 END) AS high_earners,
    SUM(CASE WHEN salary < 65000 THEN 1 ELSE 0 END) AS low_earners,
    MAX(salary) AS highest_salary,
    (
        SELECT first_name || ' ' || last_name
        FROM employees e2
        WHERE e2.department = 'Computer Science'
          AND e2.salary = (
              SELECT MAX(e3.salary)
              FROM employees e3
              WHERE e3.department = 'Computer Science'
          )
          AND ROWNUM = 1
    ) AS highest_paid_employee
FROM employees
WHERE department = 'Computer Science';


-- ============================================================
-- END OF ASSIGNMENT 2
-- ============================================================
