-- ============================================================
-- AUCA - INSY 8311 Database Development with PL/SQL
-- Assignment 2: PL/SQL Fundamentals
-- Student: Mutangana Benoni
-- ID: 20252SEN412
-- ============================================================

-- Needed so DBMS_OUTPUT.PUT_LINE results are displayed
SET SERVEROUTPUT ON;

-- ============================================================
-- SECTION A: SQL RECAP
-- ============================================================

-- ===========================================
-- TASK A1(a): Department Summary
-- Student: Mutangana Benoni | ID: 20252SEN412
-- ===========================================

-- Plan: start from DEPARTMENTS and LEFT JOIN EMPLOYEES so that
-- departments without employees still appear. COUNT/SUM/AVG only
-- look at employees. Courses are counted in a correlated subquery,
-- so the employee rows are NOT multiplied by the course rows.
-- NVL turns the NULL aggregates of empty departments into 0.
SELECT
    d.department_name,
    d.location,
    COUNT(e.employee_id)             AS number_of_employees,
    NVL(SUM(e.salary), 0)            AS total_salary_bill,
    NVL(ROUND(AVG(e.salary), 2), 0)  AS average_salary,
    (
        -- correlated subquery: runs once per department row
        SELECT COUNT(*)
        FROM courses c
        WHERE c.department = d.department_name
    ) AS number_of_courses
FROM departments d
LEFT JOIN employees e
    ON e.department = d.department_name
GROUP BY d.department_name, d.location
ORDER BY total_salary_bill DESC;   -- highest salary bill first


-- ===========================================
-- TASK A1(b): Departments Over Budget
-- Student: Mutangana Benoni | ID: 20252SEN412
-- ===========================================

-- Plan: group employees by department, then use HAVING to keep
-- only the groups whose total salary is greater than the budget.
-- (HAVING filters groups; WHERE would filter single rows.)
SELECT
    d.department_name,
    d.budget,
    SUM(e.salary)            AS total_salary_bill,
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
-- Student: Mutangana Benoni | ID: 20252SEN412
-- ===========================================

DECLARE
    -- Course name taken from the COURSES table
    v_course_name    VARCHAR2(100) := 'Database Management Systems';
    v_credits        NUMBER(1)     := 4;                 -- between 1 and 5
    v_semester_start DATE          := DATE '2024-09-01';
    v_heavy_course   BOOLEAN;
    v_heavy_text     VARCHAR2(10);  -- text version of the BOOLEAN
BEGIN
    -- A course is "heavy" when it has 3 or more credits
    IF v_credits >= 3 THEN
        v_heavy_course := TRUE;
    ELSE
        v_heavy_course := FALSE;
    END IF;

    -- DBMS_OUTPUT cannot print a BOOLEAN, so convert it to text first
    IF v_heavy_course THEN
        v_heavy_text := 'TRUE';
    ELSE
        v_heavy_text := 'FALSE';
    END IF;

    DBMS_OUTPUT.PUT_LINE('Course: ' || v_course_name);
    DBMS_OUTPUT.PUT_LINE('Credits: ' || v_credits);
    DBMS_OUTPUT.PUT_LINE('Semester Start: ' || TO_CHAR(v_semester_start, 'DD-MON-YY'));
    DBMS_OUTPUT.PUT_LINE('Heavy Course: ' || v_heavy_text);
END;
/


-- ===========================================
-- TASK B2: SELECT INTO and %TYPE
-- Student: Mutangana Benoni | ID: 20252SEN412
-- ===========================================

DECLARE
    -- %TYPE copies the data type of each column, so no guessing
    v_course_name  courses.course_name%TYPE;
    v_instructor   courses.instructor%TYPE;
    v_credits      courses.credits%TYPE;
    v_max_students courses.max_students%TYPE;
BEGIN
    -- Fetch the single row for course 110 (Machine Learning)
    SELECT course_name, instructor, credits, max_students
    INTO   v_course_name, v_instructor, v_credits, v_max_students
    FROM   courses
    WHERE  course_id = 110;

    DBMS_OUTPUT.PUT_LINE('Course: ' || v_course_name);
    DBMS_OUTPUT.PUT_LINE('Instructor: ' || v_instructor);
    DBMS_OUTPUT.PUT_LINE('Credits: ' || v_credits);
    DBMS_OUTPUT.PUT_LINE('Maximum Students: ' || v_max_students);

    -- Warn when the course has 25 seats or fewer
    IF v_max_students <= 25 THEN
        DBMS_OUTPUT.PUT_LINE('Limited seats available!');
    END IF;
END;
/


-- ===========================================
-- TASK B3: %ROWTYPE
-- Student: Mutangana Benoni | ID: 20252SEN412
-- ===========================================

DECLARE
    -- One variable that can hold a whole row of EMPLOYEES
    v_employee     employees%ROWTYPE;
    v_years_worked NUMBER;
BEGIN
    SELECT *
    INTO   v_employee
    FROM   employees
    WHERE  employee_id = 22;

    -- Complete years = whole months between the dates divided by 12, cut off
    v_years_worked := TRUNC(MONTHS_BETWEEN(SYSDATE, v_employee.hire_date) / 12);

    DBMS_OUTPUT.PUT_LINE('Full Name: ' || v_employee.first_name || ' ' || v_employee.last_name);
    DBMS_OUTPUT.PUT_LINE('Department: ' || v_employee.department);
    DBMS_OUTPUT.PUT_LINE('Salary: RWF ' || TO_CHAR(v_employee.salary, 'FM999,999,999'));
    DBMS_OUTPUT.PUT_LINE('Hire Year: ' || EXTRACT(YEAR FROM v_employee.hire_date));
    DBMS_OUTPUT.PUT_LINE('Complete Years Worked: ' || v_years_worked);
END;
/


-- ============================================================
-- SECTION C: IF / ELSIF / ELSE
-- ============================================================

-- ===========================================
-- TASK C1: Employee Commission Checker
-- Student: Mutangana Benoni | ID: 20252SEN412
-- ===========================================

DECLARE
    v_salary         employees.salary%TYPE;
    v_commission     employees.commission_pct%TYPE;
    v_total_earnings NUMBER;
BEGIN
    SELECT salary, commission_pct
    INTO   v_salary, v_commission
    FROM   employees
    WHERE  employee_id = 1;

    -- Exactly one message is printed: the first true branch wins
    IF v_commission IS NOT NULL AND v_salary > 80000 THEN
        DBMS_OUTPUT.PUT_LINE('High-value manager with commission');

    ELSIF v_commission IS NOT NULL AND v_salary <= 80000 THEN
        DBMS_OUTPUT.PUT_LINE('Manager with commission, standard tier');

    ELSIF v_commission IS NULL AND v_salary > 90000 THEN
        DBMS_OUTPUT.PUT_LINE('Senior employee, consider adding a commission incentive');

    ELSE
        DBMS_OUTPUT.PUT_LINE('Standard employee profile');
    END IF;

    -- NVL treats a missing commission as 0 so the sum is never NULL
    v_total_earnings := v_salary + (v_salary * NVL(v_commission, 0));

    DBMS_OUTPUT.PUT_LINE('Total Potential Earnings: RWF ' || TO_CHAR(v_total_earnings, 'FM999,999,999.00'));
END;
/


-- ===========================================
-- TASK C2: Course Availability Check
-- Student: Mutangana Benoni | ID: 20252SEN412
-- ===========================================

DECLARE
    v_course_name  courses.course_name%TYPE;
    v_max_students courses.max_students%TYPE;
    v_enrolled     NUMBER;
    v_status       VARCHAR2(100);
BEGIN
    SELECT course_name, max_students
    INTO   v_course_name, v_max_students
    FROM   courses
    WHERE  course_id = 103;

    -- Count the students enrolled in course 103
    SELECT COUNT(*)
    INTO   v_enrolled
    FROM   enrollments
    WHERE  course_id = 103;

    -- Compare the enrollment with 50% and 80% of the capacity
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
-- Student: Mutangana Benoni | ID: 20252SEN412
-- ===========================================

DECLARE
    v_date_of_birth   students.date_of_birth%TYPE;
    v_enrollment_date students.enrollment_date%TYPE;
    v_age             NUMBER;
BEGIN
    SELECT date_of_birth, enrollment_date
    INTO   v_date_of_birth, v_enrollment_date
    FROM   students
    WHERE  student_id = 1020;

    -- Age in whole years
    v_age := TRUNC(MONTHS_BETWEEN(SYSDATE, v_date_of_birth) / 12);
    DBMS_OUTPUT.PUT_LINE('Age: ' || v_age);

    -- First IF chain: age category
    IF v_age < 18 THEN
        DBMS_OUTPUT.PUT_LINE('Minor student, parental consent required');
    ELSIF v_age <= 25 THEN
        DBMS_OUTPUT.PUT_LINE('Traditional student age');
    ELSE
        DBMS_OUTPUT.PUT_LINE('Mature student, eligible for the evening program');
    END IF;

    -- Separate IF: enrollment cohort note
    IF EXTRACT(YEAR FROM v_enrollment_date) = 2023 THEN
        DBMS_OUTPUT.PUT_LINE('First-year cohort (2023)');
    ELSE
        DBMS_OUTPUT.PUT_LINE('Joined in ' || EXTRACT(YEAR FROM v_enrollment_date));
    END IF;
END;
/


-- ============================================================
-- SECTION D: CASE STATEMENTS AND EXPRESSIONS
-- ============================================================

-- ===========================================
-- TASK D1: Score to Grade Conversion
-- Student: Mutangana Benoni | ID: 20252SEN412
-- ===========================================

DECLARE
    v_score          enrollments.score%TYPE;
    v_stored_grade   enrollments.grade%TYPE;
    v_computed_grade VARCHAR2(20);
BEGIN
    SELECT score, grade
    INTO   v_score, v_stored_grade
    FROM   enrollments
    WHERE  enrollment_id = 5;

    -- Searched CASE: conditions are tested from top to bottom.
    -- The NULL check comes first because a NULL score would
    -- otherwise fall through to 'F'.
    v_computed_grade :=
        CASE
            WHEN v_score IS NULL THEN 'Not yet graded'
            WHEN v_score >= 90   THEN 'A'
            WHEN v_score >= 80   THEN 'B'
            WHEN v_score >= 70   THEN 'C'
            WHEN v_score >= 60   THEN 'D'
            ELSE 'F'
        END;

    DBMS_OUTPUT.PUT_LINE('Score: ' || v_score);
    DBMS_OUTPUT.PUT_LINE('Stored Grade: ' || v_stored_grade);
    DBMS_OUTPUT.PUT_LINE('Computed Grade: ' || v_computed_grade);

    -- Compare the stored grade with the computed one.
    -- NVL keeps the message readable if the stored grade is NULL.
    IF v_stored_grade = v_computed_grade THEN
        DBMS_OUTPUT.PUT_LINE('Grade match: YES');
    ELSE
        DBMS_OUTPUT.PUT_LINE('Grade match: NO (stored ' || NVL(v_stored_grade, 'none') ||
                             ', computed ' || v_computed_grade || ')');
    END IF;
END;
/


-- ===========================================
-- TASK D2: Department Building Codes
-- Student: Mutangana Benoni | ID: 20252SEN412
-- ===========================================

DECLARE
    v_department_name departments.department_name%TYPE;
    v_budget          departments.budget%TYPE;
    v_building_code   VARCHAR2(50);
    v_budget_status   VARCHAR2(30);
BEGIN
    SELECT department_name, budget
    INTO   v_department_name, v_budget
    FROM   departments
    WHERE  department_name = 'Computer Science';

    -- Simple CASE: compares ONE expression with several fixed values
    v_building_code :=
        CASE v_department_name
            WHEN 'Computer Science' THEN 'BLD-CS | ICT Wing'
            WHEN 'Mathematics'      THEN 'BLD-MT | Science Wing'
            WHEN 'Business'         THEN 'BLD-BS | Commerce Wing'
            WHEN 'Engineering'      THEN 'BLD-EN | Technical Wing'
            WHEN 'Psychology'       THEN 'BLD-PS | Humanities Wing'
            ELSE 'BLD-GN | General Wing'
        END;

    -- CASE expression used inside an assignment for the budget status
    v_budget_status :=
        CASE
            WHEN v_budget > 600000  THEN 'Well Funded'
            WHEN v_budget >= 400000 THEN 'Adequately Funded'
            ELSE 'Underfunded'
        END;

    DBMS_OUTPUT.PUT_LINE('Department: ' || v_department_name);
    DBMS_OUTPUT.PUT_LINE('Building Code: ' || v_building_code);
    DBMS_OUTPUT.PUT_LINE('Budget: RWF ' || TO_CHAR(v_budget, 'FM999,999,999'));
    DBMS_OUTPUT.PUT_LINE('Budget Status: ' || v_budget_status);
END;
/


-- ===========================================
-- TASK D3: Job Title Rank
-- Student: Mutangana Benoni | ID: 20252SEN412
-- ===========================================

DECLARE
    v_first_name employees.first_name%TYPE;
    v_last_name  employees.last_name%TYPE;
    v_job_title  employees.job_title%TYPE;
    v_salary     employees.salary%TYPE;

    v_rank       NUMBER;
    v_rank_title VARCHAR2(50);
BEGIN
    SELECT first_name, last_name, job_title, salary
    INTO   v_first_name, v_last_name, v_job_title, v_salary
    FROM   employees
    WHERE  employee_id = 14;

    -- Searched CASE statement: exact titles first, then titles that
    -- only CONTAIN a keyword (INSTR > 0), then everything else
    CASE
        WHEN v_job_title = 'Full Professor' THEN
            v_rank := 1;
            v_rank_title := 'Senior Academic';

        WHEN v_job_title = 'Associate Professor' THEN
            v_rank := 2;
            v_rank_title := 'Mid Academic';

        WHEN v_job_title = 'Assistant Professor' THEN
            v_rank := 3;
            v_rank_title := 'Junior Academic';

        WHEN INSTR(v_job_title, 'Developer') > 0
          OR INSTR(v_job_title, 'Engineer') > 0 THEN
            v_rank := 4;
            v_rank_title := 'Technical Staff';

        WHEN INSTR(v_job_title, 'Admin') > 0
          OR INSTR(v_job_title, 'Coordinator') > 0 THEN
            v_rank := 5;
            v_rank_title := 'Administrative Staff';

        ELSE
            v_rank := 6;
            v_rank_title := 'General Staff';
    END CASE;

    DBMS_OUTPUT.PUT_LINE('Employee: ' || v_first_name || ' ' || v_last_name);
    DBMS_OUTPUT.PUT_LINE('Job Title: ' || v_job_title);
    DBMS_OUTPUT.PUT_LINE('Rank Number: ' || v_rank);
    DBMS_OUTPUT.PUT_LINE('Rank Title: ' || v_rank_title);
    DBMS_OUTPUT.PUT_LINE('Salary: RWF ' || TO_CHAR(v_salary, 'FM999,999,999'));

    -- Promotion rule: rank 2 or better AND salary below 100,000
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
-- Student: Mutangana Benoni | ID: 20252SEN412
-- ===========================================

DECLARE
    v_course_id          courses.course_id%TYPE := 101;  -- first course
    v_course_name        courses.course_name%TYPE;
    v_credits            courses.credits%TYPE;

    v_total_credits      NUMBER := 0;       -- running total of credits
    v_total_tuition      NUMBER := 0;       -- running total of tuition
    v_tuition_per_credit NUMBER := 150000;  -- RWF per credit
BEGIN
    LOOP
        -- Course ids are consecutive (101, 102, ...), so adding 1 gives the next course
        SELECT course_name, credits
        INTO   v_course_name, v_credits
        FROM   courses
        WHERE  course_id = v_course_id;

        v_total_credits := v_total_credits + v_credits;
        v_total_tuition := v_total_tuition + (v_credits * v_tuition_per_credit);

        DBMS_OUTPUT.PUT_LINE('Added: ' || v_course_name || ' (' || v_credits || ')' ||
                             ' | Total: ' || v_total_credits || ' credits' ||
                             ' | RWF ' || TO_CHAR(v_total_tuition, 'FM999,999,999'));

        -- Stop as soon as the total reaches 15 credits or more
        EXIT WHEN v_total_credits >= 15;

        v_course_id := v_course_id + 1;
    END LOOP;

    DBMS_OUTPUT.PUT_LINE('Final Total Credits: ' || v_total_credits);
    DBMS_OUTPUT.PUT_LINE('Final Tuition: RWF ' || TO_CHAR(v_total_tuition, 'FM999,999,999'));
    DBMS_OUTPUT.PUT_LINE('Average Cost Per Credit: RWF ' ||
                         TO_CHAR(v_total_tuition / v_total_credits, 'FM999,999,999.00'));
END;
/


-- ===========================================
-- TASK E2: WHILE LOOP - Department Salary Report
-- Student: Mutangana Benoni | ID: 20252SEN412
-- ===========================================

DECLARE
    -- Explicit cursor over the Computer Science employees
    CURSOR c_cs_employees IS
        SELECT employee_id, first_name, last_name, salary
        FROM   employees
        WHERE  department = 'Computer Science'
        ORDER BY employee_id;

    v_employee_id employees.employee_id%TYPE;
    v_first_name  employees.first_name%TYPE;
    v_last_name   employees.last_name%TYPE;
    v_salary      employees.salary%TYPE;

    v_total_employees NUMBER := 0;
    v_total_salary    NUMBER := 0;
    v_high_earners    NUMBER := 0;   -- salary above 75,000
    v_low_earners     NUMBER := 0;   -- salary below 65,000
    v_highest_salary  NUMBER := 0;
    v_highest_name    VARCHAR2(100);
BEGIN
    OPEN c_cs_employees;

    -- First fetch happens BEFORE the loop so %FOUND has a value
    FETCH c_cs_employees INTO v_employee_id, v_first_name, v_last_name, v_salary;

    WHILE c_cs_employees%FOUND LOOP

        v_total_employees := v_total_employees + 1;
        v_total_salary    := v_total_salary + v_salary;

        IF v_salary > 75000 THEN
            v_high_earners := v_high_earners + 1;
        END IF;

        IF v_salary < 65000 THEN
            v_low_earners := v_low_earners + 1;
        END IF;

        -- Remember the highest-paid employee seen so far
        IF v_salary > v_highest_salary THEN
            v_highest_salary := v_salary;
            v_highest_name   := v_first_name || ' ' || v_last_name;
        END IF;

        -- Second fetch at the END of the loop body moves to the next row.
        -- Without it %FOUND would stay TRUE forever (infinite loop).
        FETCH c_cs_employees INTO v_employee_id, v_first_name, v_last_name, v_salary;

    END LOOP;

    CLOSE c_cs_employees;

    DBMS_OUTPUT.PUT_LINE('===== Computer Science Salary Report =====');
    DBMS_OUTPUT.PUT_LINE('Total Employees: ' || v_total_employees);
    DBMS_OUTPUT.PUT_LINE('Total Salary Bill: RWF ' || TO_CHAR(v_total_salary, 'FM999,999,999'));
    -- Guard against dividing by zero if the department were empty
    IF v_total_employees > 0 THEN
        DBMS_OUTPUT.PUT_LINE('Average Salary: RWF ' ||
                             TO_CHAR(v_total_salary / v_total_employees, 'FM999,999,999.00'));
    ELSE
        DBMS_OUTPUT.PUT_LINE('Average Salary: RWF 0');
    END IF;
    DBMS_OUTPUT.PUT_LINE('High Earners (>75k): ' || v_high_earners);
    DBMS_OUTPUT.PUT_LINE('Low Earners (<65k): ' || v_low_earners);
    DBMS_OUTPUT.PUT_LINE('Highest Paid: ' || v_highest_name || ' - RWF ' ||
                         TO_CHAR(v_highest_salary, 'FM999,999,999'));
    DBMS_OUTPUT.PUT_LINE('==========================================');
END;
/


-- ===========================================
-- TASK E3: FOR LOOP - Academic Performance Table
-- Student: Mutangana Benoni | ID: 20252SEN412
-- ===========================================

DECLARE
    v_student_name     VARCHAR2(100);   -- first name + last name
    v_gpa              students.gpa%TYPE;
    v_enrollment_count NUMBER;

    v_performance      VARCHAR2(30);
    v_course_load      VARCHAR2(30);

    -- Counters for the summary at the end
    v_students_printed NUMBER := 0;
    v_summa            NUMBER := 0;
    v_magna            NUMBER := 0;
    v_cum              NUMBER := 0;
    v_satisfactory     NUMBER := 0;
    v_probation        NUMBER := 0;
BEGIN
    -- Numeric FOR loop: i takes the values 1001, 1002, ... 1010
    FOR i IN 1001..1010 LOOP

        SELECT first_name || ' ' || last_name, gpa
        INTO   v_student_name, v_gpa
        FROM   students
        WHERE  student_id = i;

        -- Number of courses this student is enrolled in
        SELECT COUNT(*)
        INTO   v_enrollment_count
        FROM   enrollments
        WHERE  student_id = i;

        -- First CASE: performance label from the GPA
        v_performance :=
            CASE
                WHEN v_gpa >= 3.9 THEN 'Summa Cum Laude'
                WHEN v_gpa >= 3.7 THEN 'Magna Cum Laude'
                WHEN v_gpa >= 3.5 THEN 'Cum Laude'
                WHEN v_gpa >= 3.0 THEN 'Satisfactory'
                ELSE 'Probation'
            END;

        -- Second CASE: course load from the enrollment count
        v_course_load :=
            CASE
                WHEN v_enrollment_count <= 1 THEN 'Under-enrolled'
                WHEN v_enrollment_count <= 3 THEN 'Normal Load'
                ELSE 'Full Load'
            END;

        -- FM removes padding; 0.0# shows 3.8 as 3.8 and 3.85 as 3.85
        DBMS_OUTPUT.PUT_LINE('ID:' || i ||
                             ' | ' || v_student_name ||
                             ' | GPA:' || TO_CHAR(v_gpa, 'FM0.0#') ||
                             ' | ' || v_performance ||
                             ' | ' || v_course_load);

        v_students_printed := v_students_printed + 1;

        -- Count students per performance label
        CASE v_performance
            WHEN 'Summa Cum Laude' THEN v_summa        := v_summa + 1;
            WHEN 'Magna Cum Laude' THEN v_magna        := v_magna + 1;
            WHEN 'Cum Laude'       THEN v_cum          := v_cum + 1;
            WHEN 'Satisfactory'    THEN v_satisfactory := v_satisfactory + 1;
            ELSE                        v_probation    := v_probation + 1;
        END CASE;

    END LOOP;

    DBMS_OUTPUT.PUT_LINE('Students Printed: ' || v_students_printed);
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
-- Student: Mutangana Benoni | ID: 20252SEN412
-- ===========================================

DECLARE
    v_employee        employees%ROWTYPE;   -- full row of employee 5

    v_years_service   NUMBER;
    v_service_status  VARCHAR2(30);

    /*
       Pay grade ranges (my own design):
       Grade 1: salary <= 50,000
       Grade 2: 50,001 - 70,000
       Grade 3: 70,001 - 85,000
       Grade 4: 85,001 - 100,000
       Grade 5: above 100,000
    */
    v_pay_grade       NUMBER;
    v_raise_status    VARCHAR2(50);
    v_proposed_salary NUMBER;

    v_colleagues      NUMBER := 0;   -- colleagues excluding Tom
    v_highest_salary  NUMBER := 0;   -- highest salary in the department
    v_colleagues_more NUMBER := 0;   -- colleagues earning more than Tom
BEGIN

    -- ---------- Step 1: Profile ----------
    SELECT *
    INTO   v_employee
    FROM   employees
    WHERE  employee_id = 5;

    -- Years of service (decimal) from the hire date
    v_years_service := MONTHS_BETWEEN(SYSDATE, v_employee.hire_date) / 12;

    IF v_years_service < 2 THEN
        v_service_status := 'Probationary';
    ELSIF v_years_service <= 5 THEN
        v_service_status := 'Confirmed';
    ELSE
        v_service_status := 'Senior Staff';
    END IF;


    -- ---------- Step 2: Salary Analysis ----------
    -- Pay grade from the salary ranges described above
    v_pay_grade :=
        CASE
            WHEN v_employee.salary <= 50000  THEN 1
            WHEN v_employee.salary <= 70000  THEN 2
            WHEN v_employee.salary <= 85000  THEN 3
            WHEN v_employee.salary <= 100000 THEN 4
            ELSE 5
        END;

    -- Raise rule: more than 3 years of service AND salary below 85,000
    IF v_years_service > 3 AND v_employee.salary < 85000 THEN
        v_raise_status    := 'Raise recommended';
        v_proposed_salary := v_employee.salary * 1.10;   -- +10%
    ELSE
        v_raise_status    := 'No raise due';
        v_proposed_salary := v_employee.salary;           -- unchanged
    END IF;


    -- ---------- Step 3: Department Summary ----------
    -- FOR loop over every employee in Tom's department
    FOR emp IN (SELECT employee_id, salary
                FROM   employees
                WHERE  department = v_employee.department)
    LOOP
        -- Colleagues = everyone except Tom
        IF emp.employee_id <> v_employee.employee_id THEN
            v_colleagues := v_colleagues + 1;

            IF emp.salary > v_employee.salary THEN
                v_colleagues_more := v_colleagues_more + 1;
            END IF;
        END IF;

        -- Highest salary in the whole department
        IF emp.salary > v_highest_salary THEN
            v_highest_salary := emp.salary;
        END IF;
    END LOOP;


    -- ---------- Step 4: Report ----------
    DBMS_OUTPUT.PUT_LINE('========================================');
    DBMS_OUTPUT.PUT_LINE(' EMPLOYEE PROFILE REPORT');
    DBMS_OUTPUT.PUT_LINE(' AUCA Staff Records System');
    DBMS_OUTPUT.PUT_LINE('========================================');
    DBMS_OUTPUT.PUT_LINE('Employee: ' || v_employee.first_name || ' ' ||
                         v_employee.last_name || ' (ID: ' || v_employee.employee_id || ')');
    DBMS_OUTPUT.PUT_LINE('Department: ' || v_employee.department);
    DBMS_OUTPUT.PUT_LINE('Job Title: ' || v_employee.job_title);
    DBMS_OUTPUT.PUT_LINE('Hire Date: ' || TO_CHAR(v_employee.hire_date, 'DD-MON-YY') ||
                         ' | Years of Service: ' || TO_CHAR(v_years_service, 'FM0.0'));
    DBMS_OUTPUT.PUT_LINE('Service Status: ' || v_service_status);
    DBMS_OUTPUT.PUT_LINE('----------------------------------------');
    DBMS_OUTPUT.PUT_LINE('Salary: RWF ' || TO_CHAR(v_employee.salary, 'FM999,999,999') ||
                         ' | Pay Grade: ' || v_pay_grade);
    DBMS_OUTPUT.PUT_LINE('Raise Status: ' || v_raise_status);
    DBMS_OUTPUT.PUT_LINE('Proposed Salary: RWF ' || TO_CHAR(v_proposed_salary, 'FM999,999,999'));
    DBMS_OUTPUT.PUT_LINE('----------------------------------------');
    DBMS_OUTPUT.PUT_LINE('Dept. Colleagues: ' || v_colleagues);
    DBMS_OUTPUT.PUT_LINE('Dept. Highest Salary: RWF ' || TO_CHAR(v_highest_salary, 'FM999,999,999'));
    DBMS_OUTPUT.PUT_LINE('Colleagues Earning More: ' || v_colleagues_more);
    DBMS_OUTPUT.PUT_LINE('========================================');
END;
/


-- ============================================================
-- SECTION G: SQL
-- ============================================================

-- ===========================================
-- TASK G1: Computer Science Salary Report
-- Student: Mutangana Benoni | ID: 20252SEN412
-- ===========================================

-- One plain SQL query that returns the same figures as the E2 report.
-- SUM(CASE ...) counts rows that meet a condition.
-- KEEP (DENSE_RANK LAST ORDER BY salary, employee_id DESC) picks the name
-- of the highest-paid employee in the same query; on a tie it picks the
-- lowest employee_id, which is the same employee E2 reports.
SELECT
    COUNT(*)                                        AS total_employees,
    SUM(salary)                                     AS total_salary_bill,
    ROUND(AVG(salary), 2)                           AS average_salary,
    SUM(CASE WHEN salary > 75000 THEN 1 ELSE 0 END) AS high_earners,
    SUM(CASE WHEN salary < 65000 THEN 1 ELSE 0 END) AS low_earners,
    MAX(first_name || ' ' || last_name)
        KEEP (DENSE_RANK LAST ORDER BY salary, employee_id DESC) AS highest_paid_employee,
    MAX(salary)                                     AS highest_salary
FROM employees
WHERE department = 'Computer Science';


-- ============================================================
-- END OF ASSIGNMENT 2
-- Student: Mutangana Benoni
-- ID: 20252SEN412
-- ============================================================
