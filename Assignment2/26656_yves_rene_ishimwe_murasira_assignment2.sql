-- ===========================================
-- TASK A1: SQL Recap
-- Student: Yves Rene Ishimwe Murasira | ID: 26656
-- ===========================================

-- A1(a): department name, location, employee count, total salary, average
-- salary, and course count. LEFT JOIN keeps departments with no employees;
-- the course count is a correlated subquery so it isn't distorted by the
-- employee join's row multiplication.
SELECT d.department_name,
       d.location,
       COUNT(e.employee_id)                                    AS num_employees,
       NVL(SUM(e.salary), 0)                                   AS total_salary,
       NVL(ROUND(AVG(e.salary), 2), 0)                         AS avg_salary,
       (SELECT COUNT(*) FROM courses c
        WHERE c.department = d.department_name)                AS num_courses
FROM   departments d
LEFT JOIN employees e ON e.department = d.department_name
GROUP BY d.department_id, d.department_name, d.location
ORDER BY total_salary DESC;

-- A1(b): departments spending more than their budget. INNER JOIN is fine
-- here since a department with no employees can't be over budget.
SELECT d.department_name,
       d.budget,
       SUM(e.salary)              AS total_salary_bill,
       SUM(e.salary) - d.budget   AS amount_over_budget
FROM   departments d
JOIN   employees e ON e.department = d.department_name
GROUP BY d.department_id, d.department_name, d.budget
HAVING SUM(e.salary) > d.budget;



-- TASK B1: Variables and DBMS_OUTPUT


DECLARE
    v_course_name   VARCHAR2(100) := 'Database Management Systems';
    v_credits       NUMBER(1)     := 4;
    v_start_date    DATE          := DATE '2024-09-01';
    v_is_heavy      BOOLEAN;
    v_is_heavy_txt  VARCHAR2(5);
BEGIN
    -- BOOLEAN can't be printed directly, so convert it to text first.
    v_is_heavy := v_credits >= 3;
    IF v_is_heavy THEN
        v_is_heavy_txt := 'TRUE';
    ELSE
        v_is_heavy_txt := 'FALSE';
    END IF;

    DBMS_OUTPUT.PUT_LINE('Course: ' || v_course_name);
    DBMS_OUTPUT.PUT_LINE('Credits: ' || v_credits);
    DBMS_OUTPUT.PUT_LINE('Semester Start: ' || TO_CHAR(v_start_date, 'DD-MON-YY'));
    DBMS_OUTPUT.PUT_LINE('Heavy Course: ' || v_is_heavy_txt);
END;
/


-- TASK B2: SELECT INTO with %TYPE
-
DECLARE
    v_course_name   courses.course_name%TYPE;
    v_instructor    courses.instructor%TYPE;
    v_credits       courses.credits%TYPE;
    v_max_students  courses.max_students%TYPE;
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


-- TASK B3: %ROWTYPE

DECLARE
    v_emp     employees%ROWTYPE;
    v_years   NUMBER;
BEGIN
    SELECT * INTO v_emp FROM employees WHERE employee_id = 22;

    v_years := TRUNC(MONTHS_BETWEEN(SYSDATE, v_emp.hire_date) / 12);

    DBMS_OUTPUT.PUT_LINE('Name: ' || v_emp.first_name || ' ' || v_emp.last_name);
    DBMS_OUTPUT.PUT_LINE('Department: ' || v_emp.department);
    DBMS_OUTPUT.PUT_LINE('Salary: ' || v_emp.salary);
    DBMS_OUTPUT.PUT_LINE('Hire Year: ' || EXTRACT(YEAR FROM v_emp.hire_date));
    DBMS_OUTPUT.PUT_LINE('Years of Service: ' || v_years);
END;
/


-- TASK C1: Employee Commission Checker

DECLARE
    v_emp             employees%ROWTYPE;
    v_total_earnings  NUMBER;
BEGIN
    SELECT * INTO v_emp FROM employees WHERE employee_id = 1;

    IF v_emp.commission_pct IS NOT NULL AND v_emp.salary > 80000 THEN
        DBMS_OUTPUT.PUT_LINE('High-value manager with commission');
    ELSIF v_emp.commission_pct IS NOT NULL AND v_emp.salary <= 80000 THEN
        DBMS_OUTPUT.PUT_LINE('Manager with commission, standard tier');
    ELSIF v_emp.commission_pct IS NULL AND v_emp.salary > 90000 THEN
        DBMS_OUTPUT.PUT_LINE('Senior employee, consider adding a commission incentive');
    ELSE
        DBMS_OUTPUT.PUT_LINE('Standard employee profile');
    END IF;

    v_total_earnings := v_emp.salary + (v_emp.salary * NVL(v_emp.commission_pct, 0));
    DBMS_OUTPUT.PUT_LINE('Total Potential Earnings: ' || v_total_earnings);
END;
/


-- TASK C2: Course Availability Check

DECLARE
    v_course    courses%ROWTYPE;
    v_enrolled  NUMBER;
    v_status    VARCHAR2(50);
BEGIN
    SELECT * INTO v_course FROM courses WHERE course_id = 103;

    SELECT COUNT(*) INTO v_enrolled FROM enrollments WHERE course_id = 103;

    IF v_enrolled < v_course.max_students * 0.5 THEN
        v_status := 'Open, plenty of seats available';
    ELSIF v_enrolled <= v_course.max_students * 0.8 THEN
        v_status := 'Filling up, limited seats';
    ELSIF v_enrolled < v_course.max_students THEN
        v_status := 'Almost full, enroll soon';
    ELSE
        v_status := 'FULL, enrollment closed';
    END IF;

    DBMS_OUTPUT.PUT_LINE('Course: ' || v_course.course_name);
    DBMS_OUTPUT.PUT_LINE('Max Capacity: ' || v_course.max_students);
    DBMS_OUTPUT.PUT_LINE('Current Enrollment: ' || v_enrolled);
    DBMS_OUTPUT.PUT_LINE('Status: ' || v_status);
END;
/


-- TASK C3: Student Age Check

DECLARE
    v_student  students%ROWTYPE;
    v_age      NUMBER;
BEGIN
    SELECT * INTO v_student FROM students WHERE student_id = 1020;

    v_age := TRUNC(MONTHS_BETWEEN(SYSDATE, v_student.date_of_birth) / 12);

    IF v_age < 18 THEN
        DBMS_OUTPUT.PUT_LINE('Minor student, parental consent required');
    ELSIF v_age <= 25 THEN
        DBMS_OUTPUT.PUT_LINE('Traditional student age');
    ELSE
        DBMS_OUTPUT.PUT_LINE('Mature student, eligible for the evening program');
    END IF;

    IF EXTRACT(YEAR FROM v_student.enrollment_date) = 2023 THEN
        DBMS_OUTPUT.PUT_LINE('First-year cohort (2023)');
    ELSE
        DBMS_OUTPUT.PUT_LINE('Joined in ' || EXTRACT(YEAR FROM v_student.enrollment_date));
    END IF;
END;
/


-- TASK D1: Score to Grade Conversion

DECLARE
    v_score           enrollments.score%TYPE;
    v_stored_grade    enrollments.grade%TYPE;
    v_computed_grade  VARCHAR2(20);
BEGIN
    SELECT score, grade INTO v_score, v_stored_grade
    FROM   enrollments
    WHERE  enrollment_id = 5;

    IF v_score IS NULL THEN
        v_computed_grade := 'Not yet graded';
    ELSE
        CASE
            WHEN v_score >= 90 THEN v_computed_grade := 'A';
            WHEN v_score >= 80 THEN v_computed_grade := 'B';
            WHEN v_score >= 70 THEN v_computed_grade := 'C';
            WHEN v_score >= 60 THEN v_computed_grade := 'D';
            ELSE v_computed_grade := 'F';
        END CASE;
    END IF;

    DBMS_OUTPUT.PUT_LINE('Stored Grade: ' || v_stored_grade);
    DBMS_OUTPUT.PUT_LINE('Computed Grade: ' || v_computed_grade);

    IF v_stored_grade = v_computed_grade THEN
        DBMS_OUTPUT.PUT_LINE('Grade match: YES');
    ELSE
        DBMS_OUTPUT.PUT_LINE('Grade match: NO (stored ' || v_stored_grade
            || ', computed ' || v_computed_grade || ')');
    END IF;
END;
/


-- TASK D2: Department Building Codes

DECLARE
    v_dept            departments%ROWTYPE;
    v_building_code   VARCHAR2(50);
    v_funding_status  VARCHAR2(30);
BEGIN
    SELECT * INTO v_dept FROM departments WHERE department_name = 'Computer Science';

    CASE v_dept.department_name
        WHEN 'Computer Science' THEN v_building_code := 'BLD-CS | ICT Wing';
        WHEN 'Mathematics'      THEN v_building_code := 'BLD-MT | Science Wing';
        WHEN 'Business'         THEN v_building_code := 'BLD-BS | Commerce Wing';
        WHEN 'Engineering'      THEN v_building_code := 'BLD-EN | Technical Wing';
        WHEN 'Psychology'       THEN v_building_code := 'BLD-PS | Humanities Wing';
        ELSE v_building_code := 'BLD-GN | General Wing';
    END CASE;

    v_funding_status := CASE
        WHEN v_dept.budget > 600000 THEN 'Well Funded'
        WHEN v_dept.budget >= 400000 THEN 'Adequately Funded'
        ELSE 'Underfunded'
    END;

    DBMS_OUTPUT.PUT_LINE('Department: ' || v_dept.department_name);
    DBMS_OUTPUT.PUT_LINE('Building Code: ' || v_building_code);
    DBMS_OUTPUT.PUT_LINE('Budget Status: ' || v_funding_status);
END;
/


-- TASK D3: Job Title Rank


DECLARE
    v_emp         employees%ROWTYPE;
    v_rank_num    NUMBER;
    v_rank_title  VARCHAR2(30);
BEGIN
    SELECT * INTO v_emp FROM employees WHERE employee_id = 14;

    CASE
        WHEN v_emp.job_title = 'Full Professor' THEN
            v_rank_num := 1; v_rank_title := 'Senior Academic';
        WHEN v_emp.job_title = 'Associate Professor' THEN
            v_rank_num := 2; v_rank_title := 'Mid Academic';
        WHEN v_emp.job_title = 'Assistant Professor' THEN
            v_rank_num := 3; v_rank_title := 'Junior Academic';
        WHEN v_emp.job_title LIKE '%Developer%' OR v_emp.job_title LIKE '%Engineer%' THEN
            v_rank_num := 4; v_rank_title := 'Technical Staff';
        WHEN v_emp.job_title LIKE '%Admin%' OR v_emp.job_title LIKE '%Coordinator%' THEN
            v_rank_num := 5; v_rank_title := 'Administrative Staff';
        ELSE
            v_rank_num := 6; v_rank_title := 'General Staff';
    END CASE;

    DBMS_OUTPUT.PUT_LINE('Employee: ' || v_emp.first_name || ' ' || v_emp.last_name);
    DBMS_OUTPUT.PUT_LINE('Job Title: ' || v_emp.job_title);
    DBMS_OUTPUT.PUT_LINE('Rank: ' || v_rank_num || ' - ' || v_rank_title);
    DBMS_OUTPUT.PUT_LINE('Salary: ' || v_emp.salary);

    IF v_rank_num <= 2 AND v_emp.salary < 100000 THEN
        DBMS_OUTPUT.PUT_LINE('Promotion eligible');
    ELSE
        DBMS_OUTPUT.PUT_LINE('Not eligible for promotion yet');
    END IF;
END;
/


-- TASK E1: Basic LOOP - Tuition Fee Calculator

DECLARE
    v_course_id      courses.course_id%TYPE := 101;
    v_course_name    courses.course_name%TYPE;
    v_credits        courses.credits%TYPE;
    v_total_credits  NUMBER := 0;
    v_total_tuition  NUMBER := 0;
    c_rate           CONSTANT NUMBER := 150000;
BEGIN
    LOOP
        SELECT course_name, credits INTO v_course_name, v_credits
        FROM   courses WHERE course_id = v_course_id;

        v_total_credits := v_total_credits + v_credits;
        v_total_tuition := v_total_tuition + (v_credits * c_rate);

        DBMS_OUTPUT.PUT_LINE('Added: ' || v_course_name || ' (' || v_credits
            || ') | Total: ' || v_total_credits || ' credits | RWF '
            || TO_CHAR(v_total_tuition, '999,999,999'));

        EXIT WHEN v_total_credits >= 15;
        v_course_id := v_course_id + 1;
    END LOOP;

    DBMS_OUTPUT.PUT_LINE('Final Total: ' || v_total_credits || ' credits | RWF '
        || TO_CHAR(v_total_tuition, '999,999,999'));
    DBMS_OUTPUT.PUT_LINE('Average Cost per Credit: RWF '
        || TO_CHAR(ROUND(v_total_tuition / v_total_credits, 2), '999,999.99'));
END;
/


-- TASK E2: WHILE Loop - Department Salary Report

DECLARE
    CURSOR c_emp IS
        SELECT * FROM employees WHERE department = 'Computer Science';
    v_emp           employees%ROWTYPE;
    v_total_salary  NUMBER := 0;
    v_count         NUMBER := 0;
    v_high_earners  NUMBER := 0;
    v_low_earners   NUMBER := 0;
    v_max_salary    NUMBER := 0;
    v_top_name      VARCHAR2(100);
BEGIN
    OPEN c_emp;
    FETCH c_emp INTO v_emp;

    WHILE c_emp%FOUND LOOP
        v_count        := v_count + 1;
        v_total_salary := v_total_salary + v_emp.salary;

        IF v_emp.salary > 75000 THEN
            v_high_earners := v_high_earners + 1;
        ELSIF v_emp.salary < 65000 THEN
            v_low_earners := v_low_earners + 1;
        END IF;

        IF v_emp.salary > v_max_salary THEN
            v_max_salary := v_emp.salary;
            v_top_name   := v_emp.first_name || ' ' || v_emp.last_name;
        END IF;

        FETCH c_emp INTO v_emp;
    END LOOP;
    CLOSE c_emp;

    DBMS_OUTPUT.PUT_LINE('===== Computer Science Salary Report =====');
    DBMS_OUTPUT.PUT_LINE('Total Employees: ' || v_count);
    DBMS_OUTPUT.PUT_LINE('Total Salary Bill: RWF ' || TO_CHAR(v_total_salary, '999,999,999'));
    DBMS_OUTPUT.PUT_LINE('Average Salary: RWF ' || TO_CHAR(ROUND(v_total_salary / v_count, 2), '999,999.99'));
    DBMS_OUTPUT.PUT_LINE('High Earners (>75k): ' || v_high_earners);
    DBMS_OUTPUT.PUT_LINE('Low Earners (<65k): ' || v_low_earners);
    DBMS_OUTPUT.PUT_LINE('Highest Paid: ' || v_top_name || ' - RWF ' || TO_CHAR(v_max_salary, '999,999,999'));
    DBMS_OUTPUT.PUT_LINE('==========================================');
END;
/



-- TASK E3: FOR Loop - Academic Performance Table

DECLARE
    v_name              VARCHAR2(100);
    v_gpa               students.gpa%TYPE;
    v_enroll_count      NUMBER;
    v_perf_label        VARCHAR2(30);
    v_load_label        VARCHAR2(30);
    v_students_printed  NUMBER := 0;
    v_summa  NUMBER := 0;
    v_magna  NUMBER := 0;
    v_cum    NUMBER := 0;
    v_satis  NUMBER := 0;
    v_prob   NUMBER := 0;
BEGIN
    FOR v_id IN 1001..1010 LOOP
        SELECT first_name || ' ' || last_name, gpa
        INTO   v_name, v_gpa
        FROM   students WHERE student_id = v_id;

        SELECT COUNT(*) INTO v_enroll_count
        FROM   enrollments WHERE student_id = v_id;

        CASE
            WHEN v_gpa >= 3.9 THEN v_perf_label := 'Summa Cum Laude'; v_summa := v_summa + 1;
            WHEN v_gpa >= 3.7 THEN v_perf_label := 'Magna Cum Laude'; v_magna := v_magna + 1;
            WHEN v_gpa >= 3.5 THEN v_perf_label := 'Cum Laude';       v_cum   := v_cum + 1;
            WHEN v_gpa >= 3.0 THEN v_perf_label := 'Satisfactory';    v_satis := v_satis + 1;
            ELSE v_perf_label := 'Probation'; v_prob := v_prob + 1;
        END CASE;

        CASE
            WHEN v_enroll_count <= 1 THEN v_load_label := 'Under-enrolled';
            WHEN v_enroll_count <= 3 THEN v_load_label := 'Normal Load';
            ELSE v_load_label := 'Full Load';
        END CASE;

        DBMS_OUTPUT.PUT_LINE('ID:' || v_id || ' | ' || RPAD(v_name, 18)
            || '| GPA:' || v_gpa || ' | ' || RPAD(v_perf_label, 18) || '| ' || v_load_label);

        v_students_printed := v_students_printed + 1;
    END LOOP;

    DBMS_OUTPUT.PUT_LINE('Students printed: ' || v_students_printed);
    DBMS_OUTPUT.PUT_LINE('Summa Cum Laude: ' || v_summa);
    DBMS_OUTPUT.PUT_LINE('Magna Cum Laude: ' || v_magna);
    DBMS_OUTPUT.PUT_LINE('Cum Laude: ' || v_cum);
    DBMS_OUTPUT.PUT_LINE('Satisfactory: ' || v_satis);
    DBMS_OUTPUT.PUT_LINE('Probation: ' || v_prob);
END;
/


-- TASK F1: Combined Challenge - Employee Profile Report

DECLARE
    v_emp               employees%ROWTYPE;
    v_years_service     NUMBER;
    v_service_status    VARCHAR2(20);
    v_pay_grade         NUMBER;
    v_raise_status      VARCHAR2(30);
    v_proposed_salary   NUMBER;
    v_colleague_count   NUMBER := 0;
    v_dept_max_salary   NUMBER := 0;
    v_earning_more      NUMBER := 0;
BEGIN
    SELECT * INTO v_emp FROM employees WHERE employee_id = 5;

    -- Step 1: Profile
    v_years_service := MONTHS_BETWEEN(SYSDATE, v_emp.hire_date) / 12;

    IF v_years_service < 2 THEN
        v_service_status := 'Probationary';
    ELSIF v_years_service <= 5 THEN
        v_service_status := 'Confirmed';
    ELSE
        v_service_status := 'Senior Staff';
    END IF;

    -- Step 2: Salary Analysis
    -- Pay grade bands: 1 <60k, 2 60-69.9k, 3 70-79.9k, 4 80-89.9k, 5 >=90k
    CASE
        WHEN v_emp.salary < 60000 THEN v_pay_grade := 1;
        WHEN v_emp.salary < 70000 THEN v_pay_grade := 2;
        WHEN v_emp.salary < 80000 THEN v_pay_grade := 3;
        WHEN v_emp.salary < 90000 THEN v_pay_grade := 4;
        ELSE v_pay_grade := 5;
    END CASE;

    IF v_years_service > 3 AND v_emp.salary < 85000 THEN
        v_raise_status := 'Raise recommended';
        v_proposed_salary := v_emp.salary * 1.10;
    ELSE
        v_raise_status := 'No raise due';
        v_proposed_salary := v_emp.salary;
    END IF;

    -- Step 3: Department Summary
    FOR v_colleague IN (SELECT * FROM employees
                        WHERE department = v_emp.department
                        AND   employee_id != v_emp.employee_id) LOOP
        v_colleague_count := v_colleague_count + 1;

        IF v_colleague.salary > v_dept_max_salary THEN
            v_dept_max_salary := v_colleague.salary;
        END IF;

        IF v_colleague.salary > v_emp.salary THEN
            v_earning_more := v_earning_more + 1;
        END IF;
    END LOOP;

    IF v_emp.salary > v_dept_max_salary THEN
        v_dept_max_salary := v_emp.salary;
    END IF;

    -- Step 4: Report
    DBMS_OUTPUT.PUT_LINE('========================================');
    DBMS_OUTPUT.PUT_LINE('EMPLOYEE PROFILE REPORT');
    DBMS_OUTPUT.PUT_LINE('AUCA Staff Records System');
    DBMS_OUTPUT.PUT_LINE('========================================');
    DBMS_OUTPUT.PUT_LINE('Employee: ' || v_emp.first_name || ' ' || v_emp.last_name || ' (ID: ' || v_emp.employee_id || ')');
    DBMS_OUTPUT.PUT_LINE('Department: ' || v_emp.department);
    DBMS_OUTPUT.PUT_LINE('Job Title: ' || v_emp.job_title);
    DBMS_OUTPUT.PUT_LINE('Hire Date: ' || TO_CHAR(v_emp.hire_date, 'DD-MON-YY') || ' | Years of Service: ' || ROUND(v_years_service, 1));
    DBMS_OUTPUT.PUT_LINE('Service Status: ' || v_service_status);
    DBMS_OUTPUT.PUT_LINE(' ');
    DBMS_OUTPUT.PUT_LINE('Salary: RWF ' || TO_CHAR(v_emp.salary, '999,999') || ' | Pay Grade: ' || v_pay_grade);
    DBMS_OUTPUT.PUT_LINE('Raise Status: ' || v_raise_status);
    DBMS_OUTPUT.PUT_LINE('Proposed Salary: RWF ' || TO_CHAR(v_proposed_salary, '999,999'));
    DBMS_OUTPUT.PUT_LINE(' ');
    DBMS_OUTPUT.PUT_LINE('Dept. Colleagues: ' || v_colleague_count);
    DBMS_OUTPUT.PUT_LINE('Dept. Highest Salary: RWF ' || TO_CHAR(v_dept_max_salary, '999,999'));
    DBMS_OUTPUT.PUT_LINE('Colleagues Earning More: ' || v_earning_more);
    DBMS_OUTPUT.PUT_LINE('========================================');
END;
/



-- TASK G1: SQL Equivalent of E2

SELECT COUNT(*) AS total_employees,
       SUM(salary) AS total_salary_bill,
       ROUND(AVG(salary), 2) AS average_salary,
       SUM(CASE WHEN salary > 75000 THEN 1 ELSE 0 END) AS high_earners,
       SUM(CASE WHEN salary < 65000 THEN 1 ELSE 0 END) AS low_earners,
       (SELECT first_name || ' ' || last_name FROM employees
        WHERE department = 'Computer Science'
        ORDER BY salary DESC FETCH FIRST 1 ROW ONLY)    AS highest_paid_name,
       (SELECT MAX(salary) FROM employees
        WHERE department = 'Computer Science')          AS highest_paid_salary
FROM   employees
WHERE  department = 'Computer Science';

