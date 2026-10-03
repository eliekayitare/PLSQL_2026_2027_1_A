SET SERVEROUTPUT ON;

-- ===========================================
-- ASSIGNMENT 2: PL/SQL FUNDAMENTALS
-- Student: MUTWARE Shammah
-- Student ID: 20253SEN015
-- ===========================================


-- ===========================================
-- SECTION A: SQL RECAP
-- ===========================================

-- TASK A1(a)
-- Department employee and course report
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
--TASK A1(b)
-- USING GROUP BY AND HAVING 
SELECT
    d.department_name,
    d.budget,
    SUM(e.salary) AS total_salary_bill,
    SUM(e.salary) - d.budget AS amount_over_budget
FROM departments d
JOIN employees e
    ON e.department = d.department_name
GROUP BY d.department_name, d.budget
HAVING SUM(e.salary) > d.budget;
-- ===========================================
-- TASK B1: Variables and DBMS_OUTPUT
-- ===========================================

DECLARE
    v_course_name VARCHAR2(100) := 'Database Management Systems';
    v_credits NUMBER(1) := 4;
    v_start_date DATE := DATE '2024-09-01';
    v_heavy_course BOOLEAN;
BEGIN
    IF v_credits >= 3 THEN
        v_heavy_course := TRUE;
    ELSE
        v_heavy_course := FALSE;
    END IF;

    DBMS_OUTPUT.PUT_LINE('Course: ' || v_course_name);
    DBMS_OUTPUT.PUT_LINE('Credits: ' || v_credits);
    DBMS_OUTPUT.PUT_LINE(
        'Semester Start: ' || TO_CHAR(v_start_date, 'DD-MON-YY')
    );

    IF v_heavy_course THEN
        DBMS_OUTPUT.PUT_LINE('Heavy Course: TRUE');
    ELSE
        DBMS_OUTPUT.PUT_LINE('Heavy Course: FALSE');
    END IF;
END;
/
-- ===========================================
-- TASK B2: SELECT INTO and %TYPE
-- ===========================================

DECLARE
    v_course_name courses.course_name%TYPE;
    v_instructor courses.instructor%TYPE;
    v_credits courses.credits%TYPE;
    v_max_students courses.max_students%TYPE;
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
-- TASK B3: %ROWTYPE
-- ===========================================

DECLARE
    v_employee employees%ROWTYPE;
    v_years NUMBER;
BEGIN
    SELECT *
    INTO v_employee
    FROM employees
    WHERE employee_id = 22;

    v_years := TRUNC(
        MONTHS_BETWEEN(SYSDATE, v_employee.hire_date) / 12
    );

    DBMS_OUTPUT.PUT_LINE(
        'Name: ' || v_employee.first_name || ' ' || v_employee.last_name
    );

    DBMS_OUTPUT.PUT_LINE(
        'Department: ' || v_employee.department
    );

    DBMS_OUTPUT.PUT_LINE(
        'Salary: RWF ' || v_employee.salary
    );

    DBMS_OUTPUT.PUT_LINE(
        'Hire Year: ' || EXTRACT(YEAR FROM v_employee.hire_date)
    );

    DBMS_OUTPUT.PUT_LINE(
        'Years Worked: ' || v_years
    );
END;
/
-- ===========================================
-- TASK C1: Employee Commission Checker
-- ===========================================

DECLARE
    v_salary employees.salary%TYPE;
    v_commission employees.commission_pct%TYPE;
    v_total NUMBER;
BEGIN
    SELECT salary, commission_pct
    INTO v_salary, v_commission
    FROM employees
    WHERE employee_id = 1;

    IF v_commission IS NOT NULL AND v_salary > 80000 THEN
        DBMS_OUTPUT.PUT_LINE('High-value manager with commission');

    ELSIF v_commission IS NOT NULL AND v_salary <= 80000 THEN
        DBMS_OUTPUT.PUT_LINE('Manager with commission, standard tier');

    ELSIF v_commission IS NULL AND v_salary > 90000 THEN
        DBMS_OUTPUT.PUT_LINE(
            'Senior employee, consider adding a commission incentive'
        );

    ELSE
        DBMS_OUTPUT.PUT_LINE('Standard employee profile');
    END IF;

    v_total := v_salary + (v_salary * NVL(v_commission, 0));

    DBMS_OUTPUT.PUT_LINE(
        'Total potential earnings: RWF ' || v_total
    );
END;
/


-- ===========================================
-- TASK C2: Course Availability Check
-- ===========================================

DECLARE
    v_course_name courses.course_name%TYPE;
    v_max courses.max_students%TYPE;
    v_enrolled NUMBER;
BEGIN
    SELECT course_name, max_students
    INTO v_course_name, v_max
    FROM courses
    WHERE course_id = 103;

    SELECT COUNT(*)
    INTO v_enrolled
    FROM enrollments
    WHERE course_id = 103;

    DBMS_OUTPUT.PUT_LINE('Course: ' || v_course_name);
    DBMS_OUTPUT.PUT_LINE('Maximum Capacity: ' || v_max);
    DBMS_OUTPUT.PUT_LINE('Current Enrollment: ' || v_enrolled);

    IF v_enrolled < v_max * 0.5 THEN
        DBMS_OUTPUT.PUT_LINE('Open, plenty of seats available');

    ELSIF v_enrolled <= v_max * 0.8 THEN
        DBMS_OUTPUT.PUT_LINE('Filling up, limited seats');

    ELSIF v_enrolled < v_max THEN
        DBMS_OUTPUT.PUT_LINE('Almost full, enroll soon');

    ELSE
        DBMS_OUTPUT.PUT_LINE('FULL, enrollment closed');
    END IF;
END;
/
-- ===========================================
-- TASK C3: Student Age Check
-- ===========================================

DECLARE
    v_dob students.date_of_birth%TYPE;
    v_enrollment_date students.enrollment_date%TYPE;
    v_age NUMBER;
    v_year NUMBER;
BEGIN
    SELECT date_of_birth, enrollment_date
    INTO v_dob, v_enrollment_date
    FROM students
    WHERE student_id = 1022;

    v_age := TRUNC(MONTHS_BETWEEN(SYSDATE, v_dob) / 12);

    DBMS_OUTPUT.PUT_LINE('Age: ' || v_age);

    IF v_age < 18 THEN
        DBMS_OUTPUT.PUT_LINE('Minor student, parental consent required');

    ELSIF v_age <= 25 THEN
        DBMS_OUTPUT.PUT_LINE('Traditional student age');

    ELSE
        DBMS_OUTPUT.PUT_LINE(
            'Mature student, eligible for the evening program'
        );
    END IF;

    v_year := EXTRACT(YEAR FROM v_enrollment_date);

    IF v_year = 2023 THEN
        DBMS_OUTPUT.PUT_LINE('First-year cohort (2023)');
    ELSE
        DBMS_OUTPUT.PUT_LINE('Joined in ' || v_year);
    END IF;
END;
/
-- ===========================================
-- TASK D1: Score to Grade Conversion
-- ===========================================

DECLARE
    v_score enrollments.score%TYPE;
    v_stored_grade enrollments.grade%TYPE;
    v_computed_grade VARCHAR2(20);
BEGIN
    SELECT score, grade
    INTO v_score, v_stored_grade
    FROM enrollments
    WHERE enrollment_id = 35;

    v_computed_grade :=
        CASE
            WHEN v_score IS NULL THEN 'Not yet graded'
            WHEN v_score >= 90 THEN 'A'
            WHEN v_score >= 80 THEN 'B'
            WHEN v_score >= 70 THEN 'C'
            WHEN v_score >= 60 THEN 'D'
            ELSE 'F'
        END;

    DBMS_OUTPUT.PUT_LINE('Score: ' || v_score);
    DBMS_OUTPUT.PUT_LINE('Stored Grade: ' || v_stored_grade);
    DBMS_OUTPUT.PUT_LINE('Computed Grade: ' || v_computed_grade);

    IF v_stored_grade = v_computed_grade THEN
        DBMS_OUTPUT.PUT_LINE('Grade match: YES');
    ELSE
        DBMS_OUTPUT.PUT_LINE(
            'Grade match: NO (stored ' ||
            v_stored_grade ||
            ', computed ' ||
            v_computed_grade || ')'
        );
    END IF;
END;
/
-- ===========================================
-- TASK D2: Department Building Codes
-- ===========================================

DECLARE
    v_name departments.department_name%TYPE;
    v_budget departments.budget%TYPE;
    v_building VARCHAR2(50);
    v_status VARCHAR2(30);
BEGIN
    SELECT department_name, budget
    INTO v_name, v_budget
    FROM departments
    WHERE department_name = 'Computer Science';

    v_building :=
        CASE v_name
            WHEN 'Computer Science' THEN 'BLD-CS | ICT Wing'
            WHEN 'Mathematics' THEN 'BLD-MT | Science Wing'
            WHEN 'Business' THEN 'BLD-BS | Commerce Wing'
            WHEN 'Engineering' THEN 'BLD-EN | Technical Wing'
            WHEN 'Psychology' THEN 'BLD-PS | Humanities Wing'
            ELSE 'BLD-GN | General Wing'
        END;

    v_status :=
        CASE
            WHEN v_budget > 600000 THEN 'Well Funded'
            WHEN v_budget >= 400000 THEN 'Adequately Funded'
            ELSE 'Underfunded'
        END;

    DBMS_OUTPUT.PUT_LINE('Department: ' || v_name);
    DBMS_OUTPUT.PUT_LINE('Building: ' || v_building);
    DBMS_OUTPUT.PUT_LINE('Budget: RWF ' || v_budget);
    DBMS_OUTPUT.PUT_LINE('Budget Status: ' || v_status);
END;
/
-- ===========================================
-- TASK D3: Job Title Rank
-- ===========================================

DECLARE
    v_name VARCHAR2(100);
    v_title employees.job_title%TYPE;
    v_salary employees.salary%TYPE;
    v_rank NUMBER;
    v_rank_title VARCHAR2(50);
BEGIN
    SELECT first_name || ' ' || last_name,
           job_title,
           salary
    INTO v_name, v_title, v_salary
    FROM employees
    WHERE employee_id = 14;

    CASE
        WHEN v_title = 'Full Professor' THEN
            v_rank := 1;
            v_rank_title := 'Senior Academic';

        WHEN v_title = 'Associate Professor' THEN
            v_rank := 2;
            v_rank_title := 'Mid Academic';

        WHEN v_title = 'Assistant Professor' THEN
            v_rank := 3;
            v_rank_title := 'Junior Academic';

        WHEN v_title LIKE '%Developer%'
          OR v_title LIKE '%Engineer%' THEN
            v_rank := 4;
            v_rank_title := 'Technical Staff';

        WHEN v_title LIKE '%Admin%'
          OR v_title LIKE '%Coordinator%' THEN
            v_rank := 5;
            v_rank_title := 'Administrative Staff';

        ELSE
            v_rank := 6;
            v_rank_title := 'General Staff';
    END CASE;

    DBMS_OUTPUT.PUT_LINE('Employee: ' || v_name);
    DBMS_OUTPUT.PUT_LINE('Job Title: ' || v_title);
    DBMS_OUTPUT.PUT_LINE('Rank: ' || v_rank);
    DBMS_OUTPUT.PUT_LINE('Rank Title: ' || v_rank_title);
    DBMS_OUTPUT.PUT_LINE('Salary: RWF ' || v_salary);

    IF v_rank <= 2 AND v_salary < 100000 THEN
        DBMS_OUTPUT.PUT_LINE('Promotion eligible');
    ELSE
        DBMS_OUTPUT.PUT_LINE('Not eligible for promotion yet');
    END IF;
END;
/
-- ===========================================
-- TASK E1: Tuition Fee Calculator
-- ===========================================

DECLARE
    v_course_id courses.course_id%TYPE := 101;
    v_course_name courses.course_name%TYPE;
    v_credits courses.credits%TYPE;
    v_total_credits NUMBER := 0;
    v_total_tuition NUMBER := 0;
    v_tuition_per_credit NUMBER := 150000;
BEGIN
    LOOP
        SELECT course_name, credits
        INTO v_course_name, v_credits
        FROM courses
        WHERE course_id = v_course_id;

        v_total_credits := v_total_credits + v_credits;
        v_total_tuition := v_total_tuition + (v_credits * v_tuition_per_credit);

        DBMS_OUTPUT.PUT_LINE(
            'Added: ' || v_course_name ||
            ' (' || v_credits || ') | Total: ' ||
            v_total_credits || ' credits | RWF ' ||
            TO_CHAR(v_total_tuition, '999,999,999')
        );

        EXIT WHEN v_total_credits >= 15;

        v_course_id := v_course_id + 1;
    END LOOP;

    DBMS_OUTPUT.PUT_LINE('Final Total Credits: ' || v_total_credits);
    DBMS_OUTPUT.PUT_LINE(
        'Final Total Tuition: RWF ' ||
        TO_CHAR(v_total_tuition, '999,999,999')
    );
    DBMS_OUTPUT.PUT_LINE(
        'Average Cost Per Credit: RWF ' ||
        TO_CHAR(v_total_tuition / v_total_credits, '999,999')
    );
END;
/

-- ===========================================
-- TASK E2: WHILE Loop - Department Salary Report
-- ===========================================

DECLARE
    CURSOR c_emp IS
        SELECT employee_id, first_name, last_name, salary
        FROM employees
        WHERE department = 'Computer Science'
        ORDER BY employee_id;

    v_employee_id employees.employee_id%TYPE;
    v_first_name employees.first_name%TYPE;
    v_last_name employees.last_name%TYPE;
    v_salary employees.salary%TYPE;

    v_total_employees NUMBER := 0;
    v_total_salary NUMBER := 0;
    v_high_earners NUMBER := 0;
    v_low_earners NUMBER := 0;

    v_highest_salary NUMBER := 0;
    v_highest_name VARCHAR2(100);

BEGIN
    OPEN c_emp;

    FETCH c_emp
    INTO v_employee_id, v_first_name, v_last_name, v_salary;

    WHILE c_emp%FOUND LOOP

        v_total_employees := v_total_employees + 1;
        v_total_salary := v_total_salary + v_salary;

        IF v_salary > 75000 THEN
            v_high_earners := v_high_earners + 1;
        END IF;

        IF v_salary < 65000 THEN
            v_low_earners := v_low_earners + 1;
        END IF;

        IF v_salary > v_highest_salary THEN
            v_highest_salary := v_salary;
            v_highest_name := v_first_name || ' ' || v_last_name;
        END IF;

        FETCH c_emp
        INTO v_employee_id, v_first_name, v_last_name, v_salary;

    END LOOP;

    CLOSE c_emp;

    DBMS_OUTPUT.PUT_LINE('===== Computer Science Salary Report =====');
    DBMS_OUTPUT.PUT_LINE('Total Employees: ' || v_total_employees);
    DBMS_OUTPUT.PUT_LINE(
        'Total Salary Bill: RWF ' ||
        TO_CHAR(v_total_salary, '999,999,999')
    );
    DBMS_OUTPUT.PUT_LINE(
        'Average Salary: RWF ' ||
        TO_CHAR(v_total_salary / v_total_employees, '999,999')
    );
    DBMS_OUTPUT.PUT_LINE('High Earners (>75k): ' || v_high_earners);
    DBMS_OUTPUT.PUT_LINE('Low Earners (<65k): ' || v_low_earners);
    DBMS_OUTPUT.PUT_LINE(
        'Highest Paid: ' || v_highest_name ||
        ' - RWF ' ||
        TO_CHAR(v_highest_salary, '999,999')
    );
    DBMS_OUTPUT.PUT_LINE('==========================================');
END;
/
-- ===========================================
-- TASK E3: FOR Loop - Academic Performance Table
-- ===========================================

DECLARE
    v_name VARCHAR2(100);
    v_gpa students.gpa%TYPE;
    v_enrollments NUMBER;

    v_performance VARCHAR2(30);
    v_course_load VARCHAR2(30);

    v_printed NUMBER := 0;

    v_summa NUMBER := 0;
    v_magna NUMBER := 0;
    v_cum NUMBER := 0;
    v_satisfactory NUMBER := 0;
    v_probation NUMBER := 0;

BEGIN
    FOR i IN 1021..1030 LOOP

        SELECT first_name || ' ' || last_name, gpa
        INTO v_name, v_gpa
        FROM students
        WHERE student_id = i;

        SELECT COUNT(*)
        INTO v_enrollments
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

        v_course_load :=
            CASE
                WHEN v_enrollments <= 1 THEN 'Under-enrolled'
                WHEN v_enrollments <= 3 THEN 'Normal Load'
                ELSE 'Full Load'
            END;

        DBMS_OUTPUT.PUT_LINE(
            'ID:' || i ||
            ' | ' || v_name ||
            ' | GPA:' || v_gpa ||
            ' | ' || v_performance ||
            ' | ' || v_course_load
        );

        v_printed := v_printed + 1;

        CASE v_performance
            WHEN 'Summa Cum Laude' THEN
                v_summa := v_summa + 1;
            WHEN 'Magna Cum Laude' THEN
                v_magna := v_magna + 1;
            WHEN 'Cum Laude' THEN
                v_cum := v_cum + 1;
            WHEN 'Satisfactory' THEN
                v_satisfactory := v_satisfactory + 1;
            WHEN 'Probation' THEN
                v_probation := v_probation + 1;
        END CASE;

    END LOOP;

    DBMS_OUTPUT.PUT_LINE('------------------------------------------');
    DBMS_OUTPUT.PUT_LINE('Students Printed: ' || v_printed);
    DBMS_OUTPUT.PUT_LINE('Summa Cum Laude: ' || v_summa);
    DBMS_OUTPUT.PUT_LINE('Magna Cum Laude: ' || v_magna);
    DBMS_OUTPUT.PUT_LINE('Cum Laude: ' || v_cum);
    DBMS_OUTPUT.PUT_LINE('Satisfactory: ' || v_satisfactory);
    DBMS_OUTPUT.PUT_LINE('Probation: ' || v_probation);
END;
/
-- ===========================================
-- TASK F1: Combined Employee Profile Report
-- Student: MUTWARE Shammah | ID: 20253SEN015
--
-- Pay Grade:
-- 1 = salary below 60,000
-- 2 = 60,000 to 74,999
-- 3 = 75,000 to 84,999
-- 4 = 85,000 to 99,999
-- 5 = 100,000 or more
-- ===========================================

DECLARE
    v_emp employees%ROWTYPE;

    v_years_service NUMBER;
    v_service_status VARCHAR2(30);

    v_pay_grade NUMBER;
    v_raise_status VARCHAR2(50);
    v_proposed_salary NUMBER;

    v_colleagues NUMBER := 0;
    v_highest_salary NUMBER := 0;
    v_more_than_tom NUMBER := 0;

BEGIN

    -- STEP 1: Profile
    SELECT *
    INTO v_emp
    FROM employees
    WHERE employee_id = 5;

    v_years_service :=
        MONTHS_BETWEEN(SYSDATE, v_emp.hire_date) / 12;

    IF v_years_service < 2 THEN
        v_service_status := 'Probationary';

    ELSIF v_years_service <= 5 THEN
        v_service_status := 'Confirmed';

    ELSE
        v_service_status := 'Senior Staff';
    END IF;


    -- STEP 2: Salary Analysis
    v_pay_grade :=
        CASE
            WHEN v_emp.salary < 60000 THEN 1
            WHEN v_emp.salary < 75000 THEN 2
            WHEN v_emp.salary < 85000 THEN 3
            WHEN v_emp.salary < 100000 THEN 4
            ELSE 5
        END;

    IF v_years_service > 3
       AND v_emp.salary < 85000 THEN

        v_raise_status := 'Raise recommended';
        v_proposed_salary := v_emp.salary * 1.10;

    ELSE

        v_raise_status := 'No raise due';
        v_proposed_salary := v_emp.salary;

    END IF;


    -- STEP 3: Department Summary
    FOR emp_rec IN (
        SELECT employee_id, salary
        FROM employees
        WHERE department = v_emp.department
    ) LOOP

        IF emp_rec.employee_id <> v_emp.employee_id THEN
            v_colleagues := v_colleagues + 1;

            IF emp_rec.salary > v_emp.salary THEN
                v_more_than_tom := v_more_than_tom + 1;
            END IF;
        END IF;

        IF emp_rec.salary > v_highest_salary THEN
            v_highest_salary := emp_rec.salary;
        END IF;

    END LOOP;


    -- STEP 4: Report
    DBMS_OUTPUT.PUT_LINE('========================================');
    DBMS_OUTPUT.PUT_LINE(' EMPLOYEE PROFILE REPORT');
    DBMS_OUTPUT.PUT_LINE(' AUCA Staff Records System');
    DBMS_OUTPUT.PUT_LINE('========================================');

    DBMS_OUTPUT.PUT_LINE(
        'Employee: ' ||
        v_emp.first_name || ' ' ||
        v_emp.last_name ||
        ' (ID: ' || v_emp.employee_id || ')'
    );

    DBMS_OUTPUT.PUT_LINE(
        'Department: ' || v_emp.department
    );

    DBMS_OUTPUT.PUT_LINE(
        'Job Title: ' || v_emp.job_title
    );

    DBMS_OUTPUT.PUT_LINE(
        'Hire Date: ' ||
        TO_CHAR(v_emp.hire_date, 'DD-MON-YY') ||
        ' | Years of Service: ' ||
        TO_CHAR(v_years_service, '90.0')
    );

    DBMS_OUTPUT.PUT_LINE(
        'Service Status: ' || v_service_status
    );

    DBMS_OUTPUT.PUT_LINE('----------------------------------------');

    DBMS_OUTPUT.PUT_LINE(
        'Salary: RWF ' ||
        TO_CHAR(v_emp.salary, '999,999') ||
        ' | Pay Grade: ' || v_pay_grade
    );

    DBMS_OUTPUT.PUT_LINE(
        'Raise Status: ' || v_raise_status
    );

    DBMS_OUTPUT.PUT_LINE(
        'Proposed Salary: RWF ' ||
        TO_CHAR(v_proposed_salary, '999,999')
    );

    DBMS_OUTPUT.PUT_LINE('----------------------------------------');

    DBMS_OUTPUT.PUT_LINE(
        'Dept. Colleagues: ' || v_colleagues
    );

    DBMS_OUTPUT.PUT_LINE(
        'Dept. Highest Salary: RWF ' ||
        TO_CHAR(v_highest_salary, '999,999')
    );

    DBMS_OUTPUT.PUT_LINE(
        'Colleagues Earning More: ' ||
        v_more_than_tom
    );

    DBMS_OUTPUT.PUT_LINE('========================================');

END;
/
-- ===========================================
-- TASK G1: Computer Science Salary Verification
-- ===========================================

SELECT
    COUNT(*) AS total_employees,
    SUM(salary) AS total_salary_bill,
    ROUND(AVG(salary), 2) AS average_salary,

    SUM(CASE
        WHEN salary > 75000 THEN 1
        ELSE 0
    END) AS high_earners,

    SUM(CASE
        WHEN salary < 65000 THEN 1
        ELSE 0
    END) AS low_earners,

    MAX(first_name || ' ' || last_name)
        KEEP (DENSE_RANK FIRST ORDER BY salary DESC)
        AS highest_paid_employee,

    MAX(salary) AS highest_salary

FROM employees
WHERE department = 'Computer Science';