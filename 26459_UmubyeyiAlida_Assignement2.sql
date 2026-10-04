-- =====================================================================
-- Assignment 2: PL/SQL Fundamentals
-- Student: Umubyeyi Alida | ID: 26459
-- =====================================================================

-- Turn on DBMS_OUTPUT so every PUT_LINE below is shown.
SET SERVEROUTPUT ON;


-- ===========================================
-- TASK A1(a): Department Summary (plain SQL)
-- Student: Umubyeyi Alida | ID: 26459
-- ===========================================
-- Starts from DEPARTMENTS so every department appears.
-- LEFT JOIN to EMPLOYEES keeps departments with no staff (COUNT/SUM give 0 via NVL).
-- The course count is a correlated subquery, so it is computed per department
-- and is NOT multiplied by the number of employee rows in the join.
SELECT d.department_name,
       d.location,
       COUNT(e.employee_id)AS num_employees,
       NVL(SUM(e.salary), 0)AS total_salary_bill,
       NVL(ROUND(AVG(e.salary), 2), 0) AS avg_salary,
       (SELECT COUNT(*)FROM courses c
         WHERE c.department = d.department_name)AS num_courses
  FROM departments d
  LEFT JOIN employees e
         ON e.department = d.department_name
 GROUP BY d.department_id, d.department_name, d.location
 ORDER BY total_salary_bill DESC;


-- ===========================================
-- TASK A1(b): Departments Over Budget (plain SQL)
-- Student: Umubyeyi Alida | ID: 26459
-- ===========================================
-- GROUP BY totals the salaries per department; HAVING keeps only the
-- groups whose total is larger than the department budget.
SELECT d.department_name,
       d.budget,
       SUM(e.salary)AS total_salary_bill,
       SUM(e.salary) - d.budget AS amount_over_budget
  FROM departments d
  JOIN employees e
    ON e.department = d.department_name 
 GROUP BY d.department_name, d.budget
HAVING SUM(e.salary) > d.budget
 ORDER BY amount_over_budget DESC;


-- ===========================================
-- TASK B1: Variables and DBMS_OUTPUT
-- Student: Umubyeyi Alida | ID: 26459
-- ===========================================
SET SERVEROUTPUT ON;

DECLARE
    -- Declared with the explicit types the task requires.
    v_course_name  VARCHAR2(100);
    v_credits      NUMBER(1);                       -- holds 1..5
    v_sem_start    DATE    := DATE '2026-09-01';    -- ANSI date literal
    v_heavy        BOOLEAN;
    v_heavy_text   VARCHAR2(5);                     -- text form of the BOOLEAN
BEGIN
    -- Take the name and credits of a real course instead of typing them
    -- (the first course by ID).
    SELECT course_name, credits
      INTO v_course_name, v_credits
      FROM courses
     WHERE course_id = (SELECT MIN(course_id) FROM courses);

    -- A BOOLEAN can be assigned directly from a comparison.
    v_heavy := (v_credits >= 3);

    -- DBMS_OUTPUT cannot print a BOOLEAN, so convert it to text first.
    IF v_heavy THEN
        v_heavy_text := 'TRUE';
    ELSE
        v_heavy_text := 'FALSE';
    END IF;

    DBMS_OUTPUT.PUT_LINE('Course: ' || v_course_name);
    DBMS_OUTPUT.PUT_LINE('Credits: '|| v_credits);
    DBMS_OUTPUT.PUT_LINE('Semester Start: '|| TO_CHAR(v_sem_start, 'DD-MON-YY'));
    DBMS_OUTPUT.PUT_LINE('Heavy Course: '|| v_heavy_text);
END;
/


-- ===========================================
-- TASK B2: SELECT INTO with %TYPE
-- Student: Umubyeyi Alida | ID: 26459
-- ===========================================
DECLARE
    -- %TYPE anchors each variable to its column's data type.
    v_course_name  courses.course_name%TYPE;
    v_instructor   courses.instructor%TYPE;
    v_credits      courses.credits%TYPE;
    v_max_students courses.max_students%TYPE;
BEGIN
    -- Fetch one row (course 110, Machine Learning) into the variables.
    SELECT course_name, instructor, credits, max_students
      INTO v_course_name, v_instructor, v_credits, v_max_students
      FROM courses
     WHERE course_id = 110;

    DBMS_OUTPUT.PUT_LINE('Course: '       || v_course_name);
    DBMS_OUTPUT.PUT_LINE('Instructor: '   || v_instructor);
    DBMS_OUTPUT.PUT_LINE('Credits: '      || v_credits);
    DBMS_OUTPUT.PUT_LINE('Max Students: ' || v_max_students);

    -- Extra warning only when the course is small.
    IF v_max_students <= 25 THEN
        DBMS_OUTPUT.PUT_LINE('Limited seats available!');
    END IF;
EXCEPTION
    WHEN NO_DATA_FOUND THEN
        DBMS_OUTPUT.PUT_LINE('Course 110 not found.');
END;
/


-- ===========================================
-- TASK B3: %ROWTYPE
-- Student: Umubyeyi Alida | ID: 26459
-- ===========================================
DECLARE
    -- One record that holds every column of an EMPLOYEES row.
    r_emp        employees%ROWTYPE;
    v_years      NUMBER;
BEGIN
    -- SELECT * INTO fills the whole record in one statement.
    SELECT *
      INTO r_emp
      FROM employees
     WHERE employee_id = 22;

    -- Complete years worked: whole months / 12, truncated.
    v_years := TRUNC(MONTHS_BETWEEN(SYSDATE, r_emp.hire_date) / 12);

    DBMS_OUTPUT.PUT_LINE('Name: '       || r_emp.first_name || ' ' || r_emp.last_name);
    DBMS_OUTPUT.PUT_LINE('Department: ' || r_emp.department);
    DBMS_OUTPUT.PUT_LINE('Salary: RWF ' || TO_CHAR(r_emp.salary, 'FM999,999,990'));
    DBMS_OUTPUT.PUT_LINE('Hire Year: '  || EXTRACT(YEAR FROM r_emp.hire_date));
    DBMS_OUTPUT.PUT_LINE('Complete Years Worked: ' || v_years);
EXCEPTION
    WHEN NO_DATA_FOUND THEN
        DBMS_OUTPUT.PUT_LINE('Employee 22 not found.');
END;
/


-- ===========================================
-- TASK C1: Employee Commission Checker
-- Student: Umubyeyi Alida | ID: 26459
-- ===========================================
DECLARE
    v_first_name  employees.first_name%TYPE;
    v_last_name   employees.last_name%TYPE;
    v_salary      employees.salary%TYPE;
    v_comm        employees.commission_pct%TYPE;
    v_total       NUMBER;
BEGIN
    SELECT first_name, last_name, salary, commission_pct
      INTO v_first_name, v_last_name, v_salary, v_comm
      FROM employees
     WHERE employee_id = 1;

    DBMS_OUTPUT.PUT_LINE('Employee: ' || v_first_name || ' ' || v_last_name);

    -- Conditions are checked top to bottom; exactly one branch runs.
    IF v_comm IS NOT NULL AND v_salary > 80000 THEN
        DBMS_OUTPUT.PUT_LINE('High-value manager with commission');
    ELSIF v_comm IS NOT NULL AND v_salary <= 80000 THEN
        DBMS_OUTPUT.PUT_LINE('Manager with commission, standard tier');
    ELSIF v_comm IS NULL AND v_salary > 90000 THEN
        DBMS_OUTPUT.PUT_LINE('Senior employee, consider adding a commission incentive');
    ELSE
        DBMS_OUTPUT.PUT_LINE('Standard employee profile');
    END IF;

    -- NVL turns a NULL commission into 0 so the sum is not NULL.
    v_total := v_salary + (v_salary * NVL(v_comm, 0));
    DBMS_OUTPUT.PUT_LINE('Total Potential Earnings: RWF ' || TO_CHAR(v_total, 'FM999,999,990.00'));
EXCEPTION
    WHEN NO_DATA_FOUND THEN
        DBMS_OUTPUT.PUT_LINE('Employee 1 not found.');
END;
/


-- ===========================================
-- TASK C2: Course Availability Check
-- Student: Umubyeyi Alida | ID: 26459
-- ===========================================
DECLARE
    v_course_name  courses.course_name%TYPE;
    v_max_students courses.max_students%TYPE;
    v_enrolled     NUMBER;
    v_status       VARCHAR2(50);
BEGIN
    SELECT course_name, max_students
      INTO v_course_name, v_max_students
      FROM courses
     WHERE course_id = 103;

    -- Current enrollment is counted, not stored, so it is always up to date.
    SELECT COUNT(*)
      INTO v_enrolled
      FROM enrollments
     WHERE course_id = 103;

    -- Thresholds are fractions of capacity; FULL is tested first so a full
    -- course can never fall into a lower band.
    IF v_enrolled >= v_max_students THEN
        v_status := 'FULL, enrollment closed';
    ELSIF v_enrolled < v_max_students * 0.5 THEN
        v_status := 'Open, plenty of seats available';
    ELSIF v_enrolled <= v_max_students * 0.8 THEN
        v_status := 'Filling up, limited seats';
    ELSE
        -- above 80% but below capacity
        v_status := 'Almost full, enroll soon';
    END IF;

    DBMS_OUTPUT.PUT_LINE('Course: '             || v_course_name);
    DBMS_OUTPUT.PUT_LINE('Maximum Capacity: '   || v_max_students);
    DBMS_OUTPUT.PUT_LINE('Current Enrollment: ' || v_enrolled);
    DBMS_OUTPUT.PUT_LINE('Status: '             || v_status);
EXCEPTION
    WHEN NO_DATA_FOUND THEN
        DBMS_OUTPUT.PUT_LINE('Course 103 not found.');
END;
/


-- ===========================================
-- TASK C3: Student Age Check
-- Student: Umubyeyi Alida | ID: 26459
-- ===========================================
DECLARE
    v_first_name  students.first_name%TYPE;
    v_last_name   students.last_name%TYPE;
    v_dob         students.date_of_birth%TYPE;
    v_enr_date    students.enrollment_date%TYPE;
    v_age         NUMBER;
BEGIN
    SELECT first_name, last_name, date_of_birth, enrollment_date
      INTO v_first_name, v_last_name, v_dob, v_enr_date
      FROM students
     WHERE student_id = 1020;

    -- Age in whole years.
    v_age := TRUNC(MONTHS_BETWEEN(SYSDATE, v_dob) / 12);

    DBMS_OUTPUT.PUT_LINE('Student: ' || v_first_name || ' ' || v_last_name);
    DBMS_OUTPUT.PUT_LINE('Age: '     || v_age);

    -- First IF: age band.
    IF v_age < 18 THEN
        DBMS_OUTPUT.PUT_LINE('Minor student, parental consent required');
    ELSIF v_age <= 25 THEN
        DBMS_OUTPUT.PUT_LINE('Traditional student age');
    ELSE
        DBMS_OUTPUT.PUT_LINE('Mature student, eligible for the evening program');
    END IF;

    -- Second, separate IF: enrollment cohort.
    IF EXTRACT(YEAR FROM v_enr_date) = 2023 THEN
        DBMS_OUTPUT.PUT_LINE('First-year cohort (2023)');
    ELSE
        DBMS_OUTPUT.PUT_LINE('Joined in ' || EXTRACT(YEAR FROM v_enr_date));
    END IF;
EXCEPTION
    WHEN NO_DATA_FOUND THEN
        DBMS_OUTPUT.PUT_LINE('Student 1020 not found.');
END;
/


-- ===========================================
-- TASK D1: Score to Grade Conversion
-- Student: Umubyeyi Alida | ID: 26459
-- ===========================================
DECLARE
    v_score     enrollments.score%TYPE;
    v_stored    enrollments.grade%TYPE;
    v_computed  VARCHAR2(20);
BEGIN
    SELECT score, grade
      INTO v_score, v_stored
      FROM enrollments
     WHERE enrollment_id = 5;

    -- Searched CASE statement: each WHEN is its own condition.
    -- NULL is checked first because comparisons with NULL are never TRUE.
    CASE
        WHEN v_score IS NULL THEN v_computed := 'Not yet graded';
        WHEN v_score >= 90   THEN v_computed := 'A';
        WHEN v_score >= 80   THEN v_computed := 'B';
        WHEN v_score >= 70   THEN v_computed := 'C';
        WHEN v_score >= 60   THEN v_computed := 'D';
        ELSE                      v_computed := 'F';
    END CASE;

    DBMS_OUTPUT.PUT_LINE('Score: '          || NVL(TO_CHAR(v_score), 'NULL'));
    DBMS_OUTPUT.PUT_LINE('Stored Grade: '   || NVL(v_stored, 'NULL'));
    DBMS_OUTPUT.PUT_LINE('Computed Grade: ' || v_computed);

    -- NVL lets two NULL grades compare equal instead of failing silently.
    IF NVL(v_stored, 'Not yet graded') = v_computed THEN
        DBMS_OUTPUT.PUT_LINE('Grade match: YES');
    ELSE
        DBMS_OUTPUT.PUT_LINE('Grade match: NO (stored ' || NVL(v_stored, 'NULL')
                             || ', computed ' || v_computed || ')');
    END IF;
EXCEPTION
    WHEN NO_DATA_FOUND THEN
        DBMS_OUTPUT.PUT_LINE('Enrollment 5 not found.');
END;
/


-- ===========================================
-- TASK D2: Department Building Codes
-- Student: Umubyeyi Alida | ID: 26459
-- ===========================================
DECLARE
    r_dept      departments%ROWTYPE;
    v_building  VARCHAR2(50);
BEGIN
    SELECT *
      INTO r_dept
      FROM departments
     WHERE department_name = 'Computer Science';

    -- Simple CASE: one selector (department_name) compared to each value.
    CASE r_dept.department_name
        WHEN 'Computer Science' THEN v_building := 'BLD-CS | ICT Wing';
        WHEN 'Mathematics'      THEN v_building := 'BLD-MT | Science Wing';
        WHEN 'Business'         THEN v_building := 'BLD-BS | Commerce Wing';
        WHEN 'Engineering'      THEN v_building := 'BLD-EN | Technical Wing';
        WHEN 'Psychology'       THEN v_building := 'BLD-PS | Humanities Wing';
        ELSE                         v_building := 'BLD-GN | General Wing';
    END CASE;

    DBMS_OUTPUT.PUT_LINE('Department: '    || r_dept.department_name);
    DBMS_OUTPUT.PUT_LINE('Building Code: ' || v_building);
    DBMS_OUTPUT.PUT_LINE('Budget: RWF '    || TO_CHAR(r_dept.budget, 'FM999,999,990'));

    -- CASE *expression* used inline inside PUT_LINE (returns a value).
    DBMS_OUTPUT.PUT_LINE('Budget Status: ' ||
        CASE
            WHEN r_dept.budget > 600000  THEN 'Well Funded'
            WHEN r_dept.budget >= 400000 THEN 'Adequately Funded'
            ELSE                              'Underfunded'
        END);
EXCEPTION
    WHEN NO_DATA_FOUND THEN
        DBMS_OUTPUT.PUT_LINE('Computer Science department not found.');
END;
/


-- ===========================================
-- TASK D3: Job Title Rank
-- Student: Umubyeyi Alida | ID: 26459
-- ===========================================
DECLARE
    v_first_name  employees.first_name%TYPE;
    v_last_name   employees.last_name%TYPE;
    v_job_title   employees.job_title%TYPE;
    v_salary      employees.salary%TYPE;
    v_rank_no     NUMBER(1);
    v_rank_title  VARCHAR2(30);
BEGIN
    SELECT first_name, last_name, job_title, salary
      INTO v_first_name, v_last_name, v_job_title, v_salary
      FROM employees
     WHERE employee_id = 14;

    -- Searched CASE: exact titles first, then pattern matches with LIKE.
    CASE
        WHEN v_job_title = 'Full Professor' THEN
            v_rank_no := 1; v_rank_title := 'Senior Academic';
        WHEN v_job_title = 'Associate Professor' THEN
            v_rank_no := 2; v_rank_title := 'Mid Academic';
        WHEN v_job_title = 'Assistant Professor' THEN
            v_rank_no := 3; v_rank_title := 'Junior Academic';
        WHEN v_job_title LIKE '%Developer%' OR v_job_title LIKE '%Engineer%' THEN
            v_rank_no := 4; v_rank_title := 'Technical Staff';
        WHEN v_job_title LIKE '%Admin%' OR v_job_title LIKE '%Coordinator%' THEN
            v_rank_no := 5; v_rank_title := 'Administrative Staff';
        ELSE
            v_rank_no := 6; v_rank_title := 'General Staff';
    END CASE;

    DBMS_OUTPUT.PUT_LINE('Employee: '   || v_first_name || ' ' || v_last_name);
    DBMS_OUTPUT.PUT_LINE('Job Title: '  || v_job_title);
    DBMS_OUTPUT.PUT_LINE('Rank: '       || v_rank_no || ' - ' || v_rank_title);
    DBMS_OUTPUT.PUT_LINE('Salary: RWF ' || TO_CHAR(v_salary, 'FM999,999,990'));

    -- "Rank 2 or better" means a rank number of 2 or lower.
    IF v_rank_no <= 2 AND v_salary < 100000 THEN
        DBMS_OUTPUT.PUT_LINE('Promotion eligible');
    ELSE
        DBMS_OUTPUT.PUT_LINE('Not eligible for promotion yet');
    END IF;
EXCEPTION
    WHEN NO_DATA_FOUND THEN
        DBMS_OUTPUT.PUT_LINE('Employee 14 not found.');
END;
/


-- ===========================================
-- TASK E1: Basic LOOP - Tuition Fee Calculator
-- Student: Umubyeyi Alida | ID: 26459
-- ===========================================
DECLARE
    c_fee_per_credit CONSTANT NUMBER := 150000;   -- RWF per credit (given)

    -- Courses in ID order starting from 101; a cursor avoids breaking
    -- if any course_id in the sequence is missing.
    CURSOR c_courses IS
        SELECT course_name, credits
          FROM courses
         WHERE course_id >= 101
         ORDER BY course_id;

    v_course_name   courses.course_name%TYPE;
    v_credits       courses.credits%TYPE;
    v_total_credits NUMBER := 0;
    v_total_tuition NUMBER := 0;
BEGIN
    OPEN c_courses;
    LOOP
        FETCH c_courses INTO v_course_name, v_credits;
        EXIT WHEN c_courses%NOTFOUND;          -- safety: ran out of courses

        -- Add this course to the running totals.
        v_total_credits := v_total_credits + v_credits;
        v_total_tuition := v_total_credits * c_fee_per_credit;

        DBMS_OUTPUT.PUT_LINE('Added: ' || v_course_name || ' (' || v_credits || ')'
            || ' | Total: ' || v_total_credits || ' credits'
            || ' | RWF ' || TO_CHAR(v_total_tuition, 'FM999,999,990'));

        -- Main exit condition from the task.
        EXIT WHEN v_total_credits >= 15;
    END LOOP;
    CLOSE c_courses;

    DBMS_OUTPUT.PUT_LINE('----------------------------------------');
    DBMS_OUTPUT.PUT_LINE('Final Total: ' || v_total_credits || ' credits | RWF '
                         || TO_CHAR(v_total_tuition, 'FM999,999,990'));
    -- Guard against division by zero if no course was fetched.
    IF v_total_credits > 0 THEN
        DBMS_OUTPUT.PUT_LINE('Average Cost per Credit: RWF '
            || TO_CHAR(v_total_tuition / v_total_credits, 'FM999,999,990.00'));
    END IF;
END;
/


-- ===========================================
-- TASK E2: WHILE Loop - Department Salary Report
-- Student: Umubyeyi Alida | ID: 26459
-- ===========================================
DECLARE
    CURSOR c_cs IS
        SELECT first_name, last_name, salary
          FROM employees
         WHERE department = 'Computer Science';

    r_emp         c_cs%ROWTYPE;          -- record shaped like the cursor row
    v_count       NUMBER := 0;
    v_total       NUMBER := 0;
    v_high        NUMBER := 0;           -- salary > 75,000
    v_low         NUMBER := 0;           -- salary < 65,000
    v_max_salary  employees.salary%TYPE := -1;
    v_max_name    VARCHAR2(100);
BEGIN
    OPEN c_cs;
    FETCH c_cs INTO r_emp;               -- priming fetch before the WHILE test

    -- Loop while the last fetch returned a row.
    WHILE c_cs%FOUND LOOP
        v_count := v_count + 1;
        v_total := v_total + r_emp.salary;

        IF r_emp.salary > 75000 THEN
            v_high := v_high + 1;
        ELSIF r_emp.salary < 65000 THEN
            v_low := v_low + 1;
        END IF;

        -- Keep the highest-paid employee seen so far.
        IF r_emp.salary > v_max_salary THEN
            v_max_salary := r_emp.salary;
            v_max_name   := r_emp.first_name || ' ' || r_emp.last_name;
        END IF;

        FETCH c_cs INTO r_emp;           -- next row; ends loop when none left
    END LOOP;
    CLOSE c_cs;

    DBMS_OUTPUT.PUT_LINE('===== Computer Science Salary Report =====');
    DBMS_OUTPUT.PUT_LINE('Total Employees: '      || v_count);
    DBMS_OUTPUT.PUT_LINE('Total Salary Bill: RWF ' || TO_CHAR(v_total, 'FM999,999,990'));
    IF v_count > 0 THEN
        DBMS_OUTPUT.PUT_LINE('Average Salary: RWF '
            || TO_CHAR(ROUND(v_total / v_count, 2), 'FM999,999,990.00'));
        DBMS_OUTPUT.PUT_LINE('High Earners (>75k): ' || v_high);
        DBMS_OUTPUT.PUT_LINE('Low Earners (<65k): '  || v_low);
        DBMS_OUTPUT.PUT_LINE('Highest Paid: ' || v_max_name || ' - RWF '
            || TO_CHAR(v_max_salary, 'FM999,999,990'));
    ELSE
        DBMS_OUTPUT.PUT_LINE('No employees found in Computer Science.');
    END IF;
    DBMS_OUTPUT.PUT_LINE('==========================================');
END;
/


-- ===========================================
-- TASK E3: FOR Loop - Academic Performance Table
-- Student: Umubyeyi Alida | ID: 26459
-- ===========================================
DECLARE
    v_first_name  students.first_name%TYPE;
    v_last_name   students.last_name%TYPE;
    v_gpa         students.gpa%TYPE;
    v_enrolls     NUMBER;
    v_perf        VARCHAR2(20);
    v_load        VARCHAR2(20);

    -- Counters for the summary.
    v_printed     NUMBER := 0;
    v_summa       NUMBER := 0;
    v_magna       NUMBER := 0;
    v_cum         NUMBER := 0;
    v_satis       NUMBER := 0;
    v_prob        NUMBER := 0;
BEGIN
    -- Numeric FOR loop: i runs 1001..1010, declared implicitly.
    FOR i IN 1001 .. 1010 LOOP
        BEGIN  -- inner block so a missing ID does not stop the loop
            SELECT first_name, last_name, gpa
              INTO v_first_name, v_last_name, v_gpa
              FROM students
             WHERE student_id = i;

            SELECT COUNT(*)
              INTO v_enrolls
              FROM enrollments
             WHERE student_id = i;

            -- CASE 1: performance label from GPA.
            v_perf := CASE
                          WHEN v_gpa >= 3.9 THEN 'Summa Cum Laude'
                          WHEN v_gpa >= 3.7 THEN 'Magna Cum Laude'
                          WHEN v_gpa >= 3.5 THEN 'Cum Laude'
                          WHEN v_gpa >= 3.0 THEN 'Satisfactory'
                          ELSE                   'Probation'
                      END;

            -- CASE 2: course load from the number of enrollments.
            v_load := CASE
                          WHEN v_enrolls <= 1 THEN 'Under-enrolled'
                          WHEN v_enrolls <= 3 THEN 'Normal Load'
                          ELSE                     'Full Load'
                      END;

            DBMS_OUTPUT.PUT_LINE('ID:' || i || ' | ' || v_first_name || ' ' || v_last_name
                || ' | GPA:' || v_gpa || ' | ' || v_perf || ' | ' || v_load);

            -- Update the summary counters.
            v_printed := v_printed + 1;
            CASE v_perf
                WHEN 'Summa Cum Laude' THEN v_summa := v_summa + 1;
                WHEN 'Magna Cum Laude' THEN v_magna := v_magna + 1;
                WHEN 'Cum Laude'       THEN v_cum   := v_cum + 1;
                WHEN 'Satisfactory'    THEN v_satis := v_satis + 1;
                ELSE                        v_prob  := v_prob + 1;
            END CASE;
        EXCEPTION
            WHEN NO_DATA_FOUND THEN
                DBMS_OUTPUT.PUT_LINE('ID:' || i || ' | not found');
        END;
    END LOOP;

    DBMS_OUTPUT.PUT_LINE('----------------------------------------');
    DBMS_OUTPUT.PUT_LINE('Students Printed: ' || v_printed);
    DBMS_OUTPUT.PUT_LINE('Summa Cum Laude: '  || v_summa);
    DBMS_OUTPUT.PUT_LINE('Magna Cum Laude: '  || v_magna);
    DBMS_OUTPUT.PUT_LINE('Cum Laude: '        || v_cum);
    DBMS_OUTPUT.PUT_LINE('Satisfactory: '     || v_satis);
    DBMS_OUTPUT.PUT_LINE('Probation: '        || v_prob);
END;
/


-- ===========================================
-- TASK F1: Combined Challenge - Employee Profile Report
-- Student: Umubyeyi Alida | ID: 26459
-- ===========================================
DECLARE
    c_emp_id       CONSTANT employees.employee_id%TYPE := 5;

    -- Step 1 variables
    r_emp          employees%ROWTYPE;
    v_years        NUMBER;
    v_service      VARCHAR2(20);

    -- Step 2 variables
    v_pay_grade    NUMBER(1);
    v_raise_status VARCHAR2(30);
    v_proposed     NUMBER;

    -- Step 3 variables
    v_colleagues   NUMBER := 0;
    v_dept_max     employees.salary%TYPE := 0;
    v_earn_more    NUMBER := 0;
BEGIN
    ---------------------------------------------------------------
    -- STEP 1: Profile (%ROWTYPE + IF/ELSIF/ELSE)
    ---------------------------------------------------------------
    SELECT *
      INTO r_emp
      FROM employees
     WHERE employee_id = c_emp_id;

    -- Years of service as a decimal value.
    v_years := MONTHS_BETWEEN(SYSDATE, r_emp.hire_date) / 12;

    IF v_years < 2 THEN
        v_service := 'Probationary';
    ELSIF v_years <= 5 THEN
        v_service := 'Confirmed';
    ELSE
        v_service := 'Senior Staff';
    END IF;

    ---------------------------------------------------------------
    -- STEP 2: Salary Analysis (CASE + IF)
    -- Pay grade ranges (my design):
    --   Grade 1: salary <  50,000
    --   Grade 2: 50,000 - 64,999
    --   Grade 3: 65,000 - 79,999
    --   Grade 4: 80,000 - 99,999
    --   Grade 5: salary >= 100,000
    ---------------------------------------------------------------
    v_pay_grade := CASE
                       WHEN r_emp.salary < 50000  THEN 1
                       WHEN r_emp.salary < 65000  THEN 2
                       WHEN r_emp.salary < 80000  THEN 3
                       WHEN r_emp.salary < 100000 THEN 4
                       ELSE                            5
                   END;

    -- Raise rule from the task: > 3 years of service AND salary < 85,000.
    IF v_years > 3 AND r_emp.salary < 85000 THEN
        v_raise_status := 'Raise recommended';
        v_proposed     := r_emp.salary * 1.10;
    ELSE
        v_raise_status := 'No raise due';
        v_proposed     := r_emp.salary;      -- unchanged
    END IF;

    ---------------------------------------------------------------
    -- STEP 3: Department Summary (cursor FOR loop)
    ---------------------------------------------------------------
    FOR r_col IN (SELECT employee_id, salary
                    FROM employees
                   WHERE department = r_emp.department) LOOP
        -- Highest salary in the department (Tom included).
        IF r_col.salary > v_dept_max THEN
            v_dept_max := r_col.salary;
        END IF;

        -- Colleagues exclude Tom himself.
        IF r_col.employee_id <> r_emp.employee_id THEN
            v_colleagues := v_colleagues + 1;
            IF r_col.salary > r_emp.salary THEN
                v_earn_more := v_earn_more + 1;
            END IF;
        END IF;
    END LOOP;

    ---------------------------------------------------------------
    -- STEP 4: Report (formatted output)
    ---------------------------------------------------------------
    DBMS_OUTPUT.PUT_LINE('========================================');
    DBMS_OUTPUT.PUT_LINE('EMPLOYEE PROFILE REPORT');
    DBMS_OUTPUT.PUT_LINE('AUCA Staff Records System');
    DBMS_OUTPUT.PUT_LINE('========================================');
    DBMS_OUTPUT.PUT_LINE('Employee: ' || r_emp.first_name || ' ' || r_emp.last_name
                         || ' (ID: ' || r_emp.employee_id || ')');
    DBMS_OUTPUT.PUT_LINE('Department: ' || r_emp.department);
    DBMS_OUTPUT.PUT_LINE('Job Title: '  || r_emp.job_title);
    DBMS_OUTPUT.PUT_LINE('Hire Date: '  || TO_CHAR(r_emp.hire_date, 'DD-MON-YY')
                         || ' | Years of Service: ' || TO_CHAR(v_years, 'FM990.0'));
    DBMS_OUTPUT.PUT_LINE('Service Status: ' || v_service);
    DBMS_OUTPUT.PUT_LINE('----------------------------------------');
    DBMS_OUTPUT.PUT_LINE('Salary: RWF ' || TRIM(TO_CHAR(r_emp.salary, '999,999'))
                         || ' | Pay Grade: ' || v_pay_grade);
    DBMS_OUTPUT.PUT_LINE('Raise Status: ' || v_raise_status);
    DBMS_OUTPUT.PUT_LINE('Proposed Salary: RWF ' || TRIM(TO_CHAR(v_proposed, '999,999')));
    DBMS_OUTPUT.PUT_LINE('----------------------------------------');
    DBMS_OUTPUT.PUT_LINE('Dept. Colleagues: '       || v_colleagues);
    DBMS_OUTPUT.PUT_LINE('Dept. Highest Salary: RWF ' || TRIM(TO_CHAR(v_dept_max, '999,999')));
    DBMS_OUTPUT.PUT_LINE('Colleagues Earning More: ' || v_earn_more);
    DBMS_OUTPUT.PUT_LINE('========================================');
EXCEPTION
    WHEN NO_DATA_FOUND THEN
        DBMS_OUTPUT.PUT_LINE('Employee ' || c_emp_id || ' not found.');
END;
/


-- ===========================================
-- TASK G1: E2 Figures in One SQL Query (plain SQL)
-- Student: Umubyeyi Alida | ID: 26459
-- ===========================================
-- Conditional aggregation (SUM of CASE) counts high/low earners in one pass.
-- KEEP (DENSE_RANK FIRST ORDER BY salary DESC) returns the name that belongs
-- to the top salary without a second query.
SELECT COUNT(*)                                             AS total_employees,
       SUM(salary)                                          AS total_salary_bill,
       ROUND(AVG(salary), 2)                                AS average_salary,
       SUM(CASE WHEN salary > 75000 THEN 1 ELSE 0 END)      AS high_earners,
       SUM(CASE WHEN salary < 65000 THEN 1 ELSE 0 END)      AS low_earners,
       MAX(first_name || ' ' || last_name)
           KEEP (DENSE_RANK FIRST ORDER BY salary DESC)     AS highest_paid_name,
       MAX(salary)                                          AS highest_salary
  FROM employees
 WHERE department = 'Computer Science';
  
  