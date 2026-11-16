-- =====================================================================
-- INSY 8311 - Database Development with PL/SQL
-- Assignment 2: PL/SQL Fundamentals (Variables, Conditions and Loops)
-- =====================================================================
-- Column names are inferred from the assignment text. If any differ in
-- your schema (e.g. job_title, commission_pct, max_students, location,
-- date_of_birth), run DESCRIBE on the table and adjust before running.

SET SERVEROUTPUT ON;


-- ===========================================
-- TASK A1(a): Department overview (plain SQL)
-- Student: Mahamat Adam Hassan | ID: 27667
-- ===========================================
-- LEFT JOIN to EMPLOYEES keeps departments with no employees (counts/sums
-- become 0 through COUNT and NVL). The number of courses is computed with a
-- correlated subquery so that it is NOT multiplied by the employee rows.
SELECT d.department_name,
       d.location,
       COUNT(e.employee_id)                 AS num_employees,
       NVL(SUM(e.salary), 0)                AS total_salary_bill,
       NVL(ROUND(AVG(e.salary), 2), 0)      AS average_salary,
       (SELECT COUNT(*)
          FROM courses c
         WHERE c.department = d.department_name) AS num_courses
FROM   departments d
LEFT JOIN employees e
       ON e.department = d.department_name
GROUP BY d.department_name, d.location
ORDER BY total_salary_bill DESC;


-- ===========================================
-- TASK A1(b): Departments over budget (plain SQL)
-- Student: Mahamat Adam Hassan | ID: 27667
-- ===========================================
-- GROUP BY builds one row per department; HAVING filters on the aggregated
-- salary bill (WHERE cannot use aggregates). The last column is the overspend.
SELECT d.department_name,
       d.budget,
       SUM(e.salary)            AS total_salary_bill,
       SUM(e.salary) - d.budget AS amount_over_budget
FROM   departments d
JOIN   employees e
       ON e.department = d.department_name
GROUP BY d.department_name, d.budget
HAVING SUM(e.salary) > d.budget;


-- ===========================================
-- TASK B1: Variables and DBMS_OUTPUT
-- Student: Mahamat Adam Hassan | ID: 27667
-- ===========================================
DECLARE
    v_course_name    VARCHAR2(100);
    v_credits        NUMBER(1);
    v_semester_start DATE := DATE '2024-09-01';
    v_is_heavy       BOOLEAN;
BEGIN
    -- Take a real course from the table instead of typing a name by hand
    SELECT course_name, credits
    INTO   v_course_name, v_credits
    FROM   courses
    WHERE  course_id = 101;

    -- Boolean is TRUE when the course carries 3 or more credits
    v_is_heavy := (v_credits >= 3);

    DBMS_OUTPUT.PUT_LINE('Course: ' || v_course_name);
    DBMS_OUTPUT.PUT_LINE('Credits: ' || v_credits);
    DBMS_OUTPUT.PUT_LINE('Semester Start: ' ||
        UPPER(TO_CHAR(v_semester_start, 'DD-MON-YY', 'NLS_DATE_LANGUAGE=ENGLISH')));
    -- DBMS_OUTPUT cannot print a BOOLEAN, so convert it with CASE
    DBMS_OUTPUT.PUT_LINE('Heavy Course: ' ||
        CASE WHEN v_is_heavy THEN 'TRUE' ELSE 'FALSE' END);
END;
/


-- ===========================================
-- TASK B2: SELECT INTO with %TYPE
-- Student: Mahamat Adam Hassan | ID: 27667
-- ===========================================
DECLARE
    -- %TYPE copies the data type of the column, so no guessing
    v_course_name  courses.course_name%TYPE;
    v_instructor   courses.instructor%TYPE;
    v_credits      courses.credits%TYPE;
    v_max_students courses.max_students%TYPE;
BEGIN
    SELECT course_name, instructor, credits, max_students
    INTO   v_course_name, v_instructor, v_credits, v_max_students
    FROM   courses
    WHERE  course_id = 110;

    DBMS_OUTPUT.PUT_LINE('Course: ' || v_course_name);
    DBMS_OUTPUT.PUT_LINE('Instructor: ' || v_instructor);
    DBMS_OUTPUT.PUT_LINE('Credits: ' || v_credits);
    DBMS_OUTPUT.PUT_LINE('Max Students: ' || v_max_students);

    IF v_max_students <= 25 THEN
        DBMS_OUTPUT.PUT_LINE('Limited seats available!');
    END IF;
END;
/


-- ===========================================
-- TASK B3: %ROWTYPE
-- Student: Mahamat Adam Hassan | ID: 27667
-- ===========================================
DECLARE
    -- One variable that holds a whole EMPLOYEES row
    v_emp employees%ROWTYPE;
BEGIN
    SELECT *
    INTO   v_emp
    FROM   employees
    WHERE  employee_id = 22;

    DBMS_OUTPUT.PUT_LINE('Name: ' || v_emp.first_name || ' ' || v_emp.last_name);
    DBMS_OUTPUT.PUT_LINE('Department: ' || v_emp.department);
    DBMS_OUTPUT.PUT_LINE('Salary: RWF ' || TO_CHAR(v_emp.salary, 'FM999,999,999'));
    DBMS_OUTPUT.PUT_LINE('Hire Year: ' || EXTRACT(YEAR FROM v_emp.hire_date));
    -- Complete years = whole months worked divided by 12, truncated
    DBMS_OUTPUT.PUT_LINE('Complete Years of Service: ' ||
        TRUNC(MONTHS_BETWEEN(SYSDATE, v_emp.hire_date) / 12));
END;
/


-- ===========================================
-- TASK C1: Employee Commission Checker
-- Student: Mahamat Adam Hassan | ID: 27667
-- ===========================================
DECLARE
    v_emp            employees%ROWTYPE;
    v_total_earnings NUMBER;
BEGIN
    SELECT * INTO v_emp FROM employees WHERE employee_id = 1;

    DBMS_OUTPUT.PUT_LINE('Employee: ' || v_emp.first_name || ' ' || v_emp.last_name);

    -- Exactly one branch runs, checked from top to bottom
    IF v_emp.commission_pct IS NOT NULL AND v_emp.salary > 80000 THEN
        DBMS_OUTPUT.PUT_LINE('High-value manager with commission');
    ELSIF v_emp.commission_pct IS NOT NULL AND v_emp.salary <= 80000 THEN
        DBMS_OUTPUT.PUT_LINE('Manager with commission, standard tier');
    ELSIF v_emp.commission_pct IS NULL AND v_emp.salary > 90000 THEN
        DBMS_OUTPUT.PUT_LINE('Senior employee, consider adding a commission incentive');
    ELSE
        DBMS_OUTPUT.PUT_LINE('Standard employee profile');
    END IF;

    -- NVL turns a NULL commission into 0 so the arithmetic does not become NULL
    v_total_earnings := v_emp.salary + (v_emp.salary * NVL(v_emp.commission_pct, 0));
    DBMS_OUTPUT.PUT_LINE('Total potential earnings: RWF ' ||
        TO_CHAR(v_total_earnings, 'FM999,999,999.99'));
END;
/


-- ===========================================
-- TASK C2: Course Availability Check
-- Student: Mahamat Adam Hassan | ID: 27667
-- ===========================================
DECLARE
    v_course_name  courses.course_name%TYPE;
    v_max_students courses.max_students%TYPE;
    v_enrolled     NUMBER;
    v_status       VARCHAR2(60);
BEGIN
    SELECT course_name, max_students
    INTO   v_course_name, v_max_students
    FROM   courses
    WHERE  course_id = 103;

    -- Current enrollment counted with SQL, not typed by hand
    SELECT COUNT(*)
    INTO   v_enrolled
    FROM   enrollments
    WHERE  course_id = 103;

    -- Most severe condition first so the ranges never overlap
    IF v_enrolled >= v_max_students THEN
        v_status := 'FULL, enrollment closed';
    ELSIF v_enrolled > v_max_students * 0.8 THEN
        v_status := 'Almost full, enroll soon';
    ELSIF v_enrolled >= v_max_students * 0.5 THEN
        v_status := 'Filling up, limited seats';
    ELSE
        v_status := 'Open, plenty of seats available';
    END IF;

    DBMS_OUTPUT.PUT_LINE('Course: ' || v_course_name);
    DBMS_OUTPUT.PUT_LINE('Maximum Capacity: ' || v_max_students);
    DBMS_OUTPUT.PUT_LINE('Current Enrollment: ' || v_enrolled);
    DBMS_OUTPUT.PUT_LINE('Availability: ' || v_status);
END;
/


-- ===========================================
-- TASK C3: Student Age Check
-- Student: Mahamat Adam Hassan | ID: 27667
-- ===========================================
DECLARE
    v_first_name      students.first_name%TYPE;
    v_last_name       students.last_name%TYPE;
    v_dob             students.date_of_birth%TYPE;
    v_enrollment_date students.enrollment_date%TYPE;
    v_age             NUMBER;
BEGIN
    SELECT first_name, last_name, date_of_birth, enrollment_date
    INTO   v_first_name, v_last_name, v_dob, v_enrollment_date
    FROM   students
    WHERE  student_id = 1020;

    -- Age in whole years
    v_age := TRUNC(MONTHS_BETWEEN(SYSDATE, v_dob) / 12);

    DBMS_OUTPUT.PUT_LINE('Student: ' || v_first_name || ' ' || v_last_name);
    DBMS_OUTPUT.PUT_LINE('Age: ' || v_age);

    IF v_age < 18 THEN
        DBMS_OUTPUT.PUT_LINE('Minor student, parental consent required');
    ELSIF v_age <= 25 THEN
        DBMS_OUTPUT.PUT_LINE('Traditional student age');
    ELSE
        DBMS_OUTPUT.PUT_LINE('Mature student, eligible for the evening program');
    END IF;

    -- Separate IF for the cohort note
    IF EXTRACT(YEAR FROM v_enrollment_date) = 2023 THEN
        DBMS_OUTPUT.PUT_LINE('First-year cohort (2023)');
    ELSE
        DBMS_OUTPUT.PUT_LINE('Joined in ' || EXTRACT(YEAR FROM v_enrollment_date));
    END IF;
END;
/


-- ===========================================
-- TASK D1: Score to Grade Conversion (searched CASE)
-- Student: Mahamat Adam Hassan | ID: 27667
-- ===========================================
DECLARE
    v_score    enrollments.score%TYPE;
    v_stored   enrollments.grade%TYPE;
    v_computed VARCHAR2(20);
BEGIN
    SELECT score, grade
    INTO   v_score, v_stored
    FROM   enrollments
    WHERE  enrollment_id = 5;

    -- Searched CASE statement: NULL is tested first because NULL >= 90 is never true
    CASE
        WHEN v_score IS NULL THEN v_computed := 'Not yet graded';
        WHEN v_score >= 90   THEN v_computed := 'A';
        WHEN v_score >= 80   THEN v_computed := 'B';
        WHEN v_score >= 70   THEN v_computed := 'C';
        WHEN v_score >= 60   THEN v_computed := 'D';
        ELSE                      v_computed := 'F';
    END CASE;

    DBMS_OUTPUT.PUT_LINE('Score: ' || NVL(TO_CHAR(v_score), 'NULL'));
    DBMS_OUTPUT.PUT_LINE('Stored grade: ' || NVL(v_stored, 'NULL'));
    DBMS_OUTPUT.PUT_LINE('Computed grade: ' || v_computed);

    IF NVL(v_stored, 'NULL') = v_computed THEN
        DBMS_OUTPUT.PUT_LINE('Grade match: YES');
    ELSE
        DBMS_OUTPUT.PUT_LINE('Grade match: NO (stored ' || NVL(v_stored, 'NULL') ||
                             ', computed ' || v_computed || ')');
    END IF;
END;
/


-- ===========================================
-- TASK D2: Department Building Codes (simple CASE)
-- Student: Mahamat Adam Hassan | ID: 27667
-- ===========================================
DECLARE
    v_dept          departments%ROWTYPE;
    v_building_code VARCHAR2(50);
BEGIN
    SELECT *
    INTO   v_dept
    FROM   departments
    WHERE  department_name = 'Computer Science';

    -- Simple CASE: one expression compared to several constant values
    CASE v_dept.department_name
        WHEN 'Computer Science' THEN v_building_code := 'BLD-CS | ICT Wing';
        WHEN 'Mathematics'      THEN v_building_code := 'BLD-MT | Science Wing';
        WHEN 'Business'         THEN v_building_code := 'BLD-BS | Commerce Wing';
        WHEN 'Engineering'      THEN v_building_code := 'BLD-EN | Technical Wing';
        WHEN 'Psychology'       THEN v_building_code := 'BLD-PS | Humanities Wing';
        ELSE                         v_building_code := 'BLD-GN | General Wing';
    END CASE;

    DBMS_OUTPUT.PUT_LINE('Department: ' || v_dept.department_name);
    DBMS_OUTPUT.PUT_LINE('Building Code: ' || v_building_code);
    DBMS_OUTPUT.PUT_LINE('Budget: RWF ' || TO_CHAR(v_dept.budget, 'FM999,999,999'));
    -- CASE expression placed directly inside PUT_LINE
    DBMS_OUTPUT.PUT_LINE('Budget Status: ' ||
        CASE
            WHEN v_dept.budget > 600000  THEN 'Well Funded'
            WHEN v_dept.budget >= 400000 THEN 'Adequately Funded'
            ELSE 'Underfunded'
        END);
END;
/


-- ===========================================
-- TASK D3: Job Title Rank (searched CASE)
-- Student: Mahamat Adam Hassan | ID: 27667
-- ===========================================
DECLARE
    v_emp        employees%ROWTYPE;
    v_rank       NUMBER;
    v_rank_title VARCHAR2(30);
BEGIN
    SELECT * INTO v_emp FROM employees WHERE employee_id = 14;

    -- Searched CASE on job_title; LIKE handles "contains" (case-insensitive via UPPER)
    CASE
        WHEN v_emp.job_title = 'Full Professor' THEN
            v_rank := 1; v_rank_title := 'Senior Academic';
        WHEN v_emp.job_title = 'Associate Professor' THEN
            v_rank := 2; v_rank_title := 'Mid Academic';
        WHEN v_emp.job_title = 'Assistant Professor' THEN
            v_rank := 3; v_rank_title := 'Junior Academic';
        WHEN UPPER(v_emp.job_title) LIKE '%DEVELOPER%'
          OR UPPER(v_emp.job_title) LIKE '%ENGINEER%' THEN
            v_rank := 4; v_rank_title := 'Technical Staff';
        WHEN UPPER(v_emp.job_title) LIKE '%ADMIN%'
          OR UPPER(v_emp.job_title) LIKE '%COORDINATOR%' THEN
            v_rank := 5; v_rank_title := 'Administrative Staff';
        ELSE
            v_rank := 6; v_rank_title := 'General Staff';
    END CASE;

    DBMS_OUTPUT.PUT_LINE('Employee: ' || v_emp.first_name || ' ' || v_emp.last_name);
    DBMS_OUTPUT.PUT_LINE('Job Title: ' || v_emp.job_title);
    DBMS_OUTPUT.PUT_LINE('Rank: ' || v_rank);
    DBMS_OUTPUT.PUT_LINE('Rank Title: ' || v_rank_title);
    DBMS_OUTPUT.PUT_LINE('Salary: RWF ' || TO_CHAR(v_emp.salary, 'FM999,999,999'));

    -- "Rank 2 or better" means rank number 2 or lower (1 is best)
    IF v_rank <= 2 AND v_emp.salary < 100000 THEN
        DBMS_OUTPUT.PUT_LINE('Promotion eligible');
    ELSE
        DBMS_OUTPUT.PUT_LINE('Not eligible for promotion yet');
    END IF;
END;
/


-- ===========================================
-- TASK E1: Basic LOOP - Tuition Fee Calculator
-- Student: Mahamat Adam Hassan | ID: 27667
-- ===========================================
DECLARE
    c_fee_per_credit CONSTANT NUMBER := 150000;
    v_course_id      courses.course_id%TYPE := 101;
    v_course_name    courses.course_name%TYPE;
    v_credits        courses.credits%TYPE;
    v_total_credits  NUMBER := 0;
    v_total_tuition  NUMBER := 0;
BEGIN
    LOOP
        -- Nested block so a missing course id ends the loop instead of crashing
        BEGIN
            SELECT course_name, credits
            INTO   v_course_name, v_credits
            FROM   courses
            WHERE  course_id = v_course_id;
        EXCEPTION
            WHEN NO_DATA_FOUND THEN
                EXIT;
        END;

        -- Running totals
        v_total_credits := v_total_credits + v_credits;
        v_total_tuition := v_total_credits * c_fee_per_credit;

        DBMS_OUTPUT.PUT_LINE('Added: ' || v_course_name || ' (' || v_credits ||
            ') | Total: ' || v_total_credits || ' credits | RWF ' ||
            TO_CHAR(v_total_tuition, 'FM999,999,999'));

        EXIT WHEN v_total_credits >= 15;      -- stop once 15 credits are reached
        v_course_id := v_course_id + 1;       -- next course in course_id order
    END LOOP;

    DBMS_OUTPUT.PUT_LINE('-----------------------------------');
    DBMS_OUTPUT.PUT_LINE('Final total credits: ' || v_total_credits);
    DBMS_OUTPUT.PUT_LINE('Final tuition: RWF ' || TO_CHAR(v_total_tuition, 'FM999,999,999'));
    IF v_total_credits > 0 THEN
        DBMS_OUTPUT.PUT_LINE('Average cost per credit: RWF ' ||
            TO_CHAR(v_total_tuition / v_total_credits, 'FM999,999,999'));
    END IF;
END;
/


-- ===========================================
-- TASK E2: WHILE Loop - Department Salary Report
-- Student: Mahamat Adam Hassan | ID: 27667
-- ===========================================
DECLARE
    -- Explicit cursor over every Computer Science employee
    CURSOR c_cs IS
        SELECT *
        FROM   employees
        WHERE  department = 'Computer Science'
        ORDER BY employee_id;

    v_emp           employees%ROWTYPE;
    v_count         NUMBER := 0;
    v_total_salary  NUMBER := 0;
    v_high_earners  NUMBER := 0;
    v_low_earners   NUMBER := 0;
    v_top_name      VARCHAR2(100);
    v_top_salary    NUMBER := 0;
BEGIN
    OPEN c_cs;
    FETCH c_cs INTO v_emp;

    -- Keep looping while the last FETCH found a row
    WHILE c_cs%FOUND LOOP
        v_count        := v_count + 1;
        v_total_salary := v_total_salary + v_emp.salary;

        IF v_emp.salary > 75000 THEN
            v_high_earners := v_high_earners + 1;
        END IF;
        IF v_emp.salary < 65000 THEN
            v_low_earners := v_low_earners + 1;
        END IF;

        -- Track the highest-paid employee seen so far
        IF v_emp.salary > v_top_salary THEN
            v_top_salary := v_emp.salary;
            v_top_name   := v_emp.first_name || ' ' || v_emp.last_name;
        END IF;

        FETCH c_cs INTO v_emp;   -- next row (without this the loop never ends)
    END LOOP;
    CLOSE c_cs;

    DBMS_OUTPUT.PUT_LINE('===== Computer Science Salary Report =====');
    DBMS_OUTPUT.PUT_LINE('Total Employees: ' || v_count);
    DBMS_OUTPUT.PUT_LINE('Total Salary Bill: RWF ' || TO_CHAR(v_total_salary, 'FM999,999,999'));
    IF v_count > 0 THEN
        DBMS_OUTPUT.PUT_LINE('Average Salary: RWF ' ||
            TO_CHAR(ROUND(v_total_salary / v_count, 2), 'FM999,999,999.00'));
    END IF;
    DBMS_OUTPUT.PUT_LINE('High Earners (>75k): ' || v_high_earners);
    DBMS_OUTPUT.PUT_LINE('Low Earners (<65k): ' || v_low_earners);
    DBMS_OUTPUT.PUT_LINE('Highest Paid: ' || v_top_name || ' - RWF ' ||
        TO_CHAR(v_top_salary, 'FM999,999,999'));
    DBMS_OUTPUT.PUT_LINE('==========================================');
END;
/


-- ===========================================
-- TASK E3: FOR Loop - Academic Performance Table
-- Student: Mahamat Adam Hassan | ID: 27667
-- ===========================================
DECLARE
    v_first_name  students.first_name%TYPE;
    v_last_name   students.last_name%TYPE;
    v_gpa         students.gpa%TYPE;
    v_enrollments NUMBER;
    v_label       VARCHAR2(30);
    v_load        VARCHAR2(20);

    v_printed     NUMBER := 0;
    v_summa       NUMBER := 0;
    v_magna       NUMBER := 0;
    v_cum         NUMBER := 0;
    v_satisf      NUMBER := 0;
    v_prob        NUMBER := 0;
BEGIN
    FOR i IN 1001 .. 1010 LOOP
        BEGIN
            SELECT first_name, last_name, gpa
            INTO   v_first_name, v_last_name, v_gpa
            FROM   students
            WHERE  student_id = i;

            SELECT COUNT(*)
            INTO   v_enrollments
            FROM   enrollments
            WHERE  student_id = i;

            -- First CASE: performance label from GPA (also counts each label)
            CASE
                WHEN v_gpa >= 3.9 THEN v_label := 'Summa Cum Laude'; v_summa  := v_summa  + 1;
                WHEN v_gpa >= 3.7 THEN v_label := 'Magna Cum Laude'; v_magna  := v_magna  + 1;
                WHEN v_gpa >= 3.5 THEN v_label := 'Cum Laude';       v_cum    := v_cum    + 1;
                WHEN v_gpa >= 3.0 THEN v_label := 'Satisfactory';    v_satisf := v_satisf + 1;
                ELSE                   v_label := 'Probation';       v_prob   := v_prob   + 1;
            END CASE;

            -- Second CASE: course load from number of enrollments
            CASE
                WHEN v_enrollments <= 1 THEN v_load := 'Under-enrolled';
                WHEN v_enrollments <= 3 THEN v_load := 'Normal Load';
                ELSE                         v_load := 'Full Load';
            END CASE;

            v_printed := v_printed + 1;
            DBMS_OUTPUT.PUT_LINE('ID:' || i || ' | ' || v_first_name || ' ' || v_last_name ||
                ' | GPA:' || TO_CHAR(v_gpa, 'FM0.0#') || ' | ' || v_label || ' | ' || v_load);
        EXCEPTION
            WHEN NO_DATA_FOUND THEN
                DBMS_OUTPUT.PUT_LINE('ID:' || i || ' | student not found');
        END;
    END LOOP;

    DBMS_OUTPUT.PUT_LINE('-----------------------------------');
    DBMS_OUTPUT.PUT_LINE('Students printed: ' || v_printed);
    DBMS_OUTPUT.PUT_LINE('Summa Cum Laude: ' || v_summa);
    DBMS_OUTPUT.PUT_LINE('Magna Cum Laude: ' || v_magna);
    DBMS_OUTPUT.PUT_LINE('Cum Laude: '       || v_cum);
    DBMS_OUTPUT.PUT_LINE('Satisfactory: '    || v_satisf);
    DBMS_OUTPUT.PUT_LINE('Probation: '       || v_prob);
END;
/


-- ===========================================
-- TASK F1: Combined Challenge - Employee Profile Report
-- Student: Mahamat Adam Hassan | ID: 27667
-- ===========================================
DECLARE
    v_emp           employees%ROWTYPE;
    v_years         NUMBER;
    v_service       VARCHAR2(20);
    v_pay_grade     NUMBER;
    v_raise_status  VARCHAR2(30);
    v_proposed      NUMBER;
    v_colleagues    NUMBER := 0;
    v_dept_max      NUMBER := 0;
    v_earn_more     NUMBER := 0;
BEGIN
    -- ---------- Step 1: Profile ----------
    SELECT * INTO v_emp FROM employees WHERE employee_id = 5;

    v_years := MONTHS_BETWEEN(SYSDATE, v_emp.hire_date) / 12;

    IF v_years < 2 THEN
        v_service := 'Probationary';
    ELSIF v_years <= 5 THEN
        v_service := 'Confirmed';
    ELSE
        v_service := 'Senior Staff';
    END IF;

    -- ---------- Step 2: Salary Analysis ----------
    -- Pay grade ranges (my own design):
    --   Grade 1: salary < 50,000
    --   Grade 2: 50,000 - 64,999
    --   Grade 3: 65,000 - 79,999
    --   Grade 4: 80,000 - 94,999
    --   Grade 5: 95,000 and above
    CASE
        WHEN v_emp.salary < 50000 THEN v_pay_grade := 1;
        WHEN v_emp.salary < 65000 THEN v_pay_grade := 2;
        WHEN v_emp.salary < 80000 THEN v_pay_grade := 3;
        WHEN v_emp.salary < 95000 THEN v_pay_grade := 4;
        ELSE                           v_pay_grade := 5;
    END CASE;

    IF v_years > 3 AND v_emp.salary < 85000 THEN
        v_raise_status := 'Raise recommended';
        v_proposed     := v_emp.salary * 1.10;
    ELSE
        v_raise_status := 'No raise due';
        v_proposed     := v_emp.salary;   -- unchanged when no raise is due
    END IF;

    -- ---------- Step 3: Department Summary (FOR loop) ----------
    FOR r IN (SELECT employee_id, salary
              FROM   employees
              WHERE  department = v_emp.department) LOOP

        -- Highest salary in the department (Tom included)
        IF r.salary > v_dept_max THEN
            v_dept_max := r.salary;
        END IF;

        -- Colleagues = everyone except Tom
        IF r.employee_id <> v_emp.employee_id THEN
            v_colleagues := v_colleagues + 1;
            IF r.salary > v_emp.salary THEN
                v_earn_more := v_earn_more + 1;
            END IF;
        END IF;
    END LOOP;

    -- ---------- Step 4: Report ----------
    DBMS_OUTPUT.PUT_LINE('========================================');
    DBMS_OUTPUT.PUT_LINE(' EMPLOYEE PROFILE REPORT');
    DBMS_OUTPUT.PUT_LINE(' AUCA Staff Records System');
    DBMS_OUTPUT.PUT_LINE('========================================');
    DBMS_OUTPUT.PUT_LINE('Employee: ' || v_emp.first_name || ' ' || v_emp.last_name ||
                         ' (ID: ' || v_emp.employee_id || ')');
    DBMS_OUTPUT.PUT_LINE('Department: ' || v_emp.department);
    DBMS_OUTPUT.PUT_LINE('Job Title: ' || v_emp.job_title);
    DBMS_OUTPUT.PUT_LINE('Hire Date: ' ||
        UPPER(TO_CHAR(v_emp.hire_date, 'DD-MON-YY', 'NLS_DATE_LANGUAGE=ENGLISH')) ||
        ' | Years of Service: ' || TO_CHAR(v_years, 'FM990.0'));
    DBMS_OUTPUT.PUT_LINE('Service Status: ' || v_service);
    DBMS_OUTPUT.PUT_LINE('----------------------------------------');
    DBMS_OUTPUT.PUT_LINE('Salary: RWF ' || TO_CHAR(v_emp.salary, 'FM999,999') ||
                         ' | Pay Grade: ' || v_pay_grade);
    DBMS_OUTPUT.PUT_LINE('Raise Status: ' || v_raise_status);
    DBMS_OUTPUT.PUT_LINE('Proposed Salary: RWF ' || TO_CHAR(v_proposed, 'FM999,999'));
    DBMS_OUTPUT.PUT_LINE('----------------------------------------');
    DBMS_OUTPUT.PUT_LINE('Dept. Colleagues: ' || v_colleagues);
    DBMS_OUTPUT.PUT_LINE('Dept. Highest Salary: RWF ' || TO_CHAR(v_dept_max, 'FM999,999'));
    DBMS_OUTPUT.PUT_LINE('Colleagues Earning More: ' || v_earn_more);
    DBMS_OUTPUT.PUT_LINE('========================================');
END;
/


-- ===========================================
-- TASK G1: Same figures as E2 in one plain SQL query
-- Student: Mahamat Adam Hassan | ID: 27667
-- ===========================================
-- Conditional aggregation (SUM + CASE) counts high/low earners in one pass.
-- MAX(...) KEEP (DENSE_RANK LAST ORDER BY salary) returns the name of the
-- employee who has the highest salary without needing a second query.
SELECT COUNT(*)                                   AS total_employees,
       SUM(salary)                                AS total_salary_bill,
       ROUND(AVG(salary), 2)                      AS average_salary,
       SUM(CASE WHEN salary > 75000 THEN 1 ELSE 0 END) AS high_earners,
       SUM(CASE WHEN salary < 65000 THEN 1 ELSE 0 END) AS low_earners,
       MAX(first_name || ' ' || last_name)
           KEEP (DENSE_RANK LAST ORDER BY salary) AS highest_paid_name,
       MAX(salary)                                AS highest_paid_salary
FROM   employees
WHERE  department = 'Computer Science';
