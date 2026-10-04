-- =========================================================
-- SECTION A: Plain SQL 
-- STUDENT: MUGISHA DAVID ID:28351
-- =========================================================

-- A1 (a) For every department: name, location, #employees, total salary bill, average salary,courses offered.

SELECT
    d.department_name,
    d.location,
    COUNT(e.employee_id)  AS num_employees,
    NVL(SUM(e.salary), 0) AS total_salary_bill,
    NVL(ROUND(AVG(e.salary), 2), 0) AS avg_salary,
    (SELECT COUNT(*)
     FROM courses c
     WHERE c.department = d.department_name) AS num_courses
FROM departments d
LEFT JOIN employees e
       ON e.department = d.department_name
GROUP BY d.department_name, d.location
ORDER BY total_salary_bill DESC;

-- A1 (b)
-- Departments whose total salary bill exceeds their budget.

SELECT
    d.department_name,
    d.budget,
    SUM(e.salary)              AS total_salary_bill,
    SUM(e.salary) - d.budget   AS amount_over_budget
FROM departments d
JOIN employees e
  ON e.department = d.department_name
GROUP BY d.department_name, d.budget
HAVING SUM(e.salary) > d.budget;

-- =========================================================
-- SECTION B: Variables, %TYPE, %ROWTYPE, DBMS_OUTPUT
-- =========================================================

-- B1
DECLARE
    v_course_name    VARCHAR2(100);
    v_credits        NUMBER(1) := 4;
    v_semester_start DATE := DATE '2024-09-01';
    v_heavy_course   BOOLEAN;
    v_heavy_text     VARCHAR2(5);
BEGIN
    SELECT course_name
      INTO v_course_name
      FROM courses
     WHERE course_id = 102;  -- Database Management Systems

    v_heavy_course := (v_credits >= 3);
    v_heavy_text   := CASE WHEN v_heavy_course THEN 'TRUE' ELSE 'FALSE' END;

    DBMS_OUTPUT.PUT_LINE('Course: ' || v_course_name);
    DBMS_OUTPUT.PUT_LINE('Credits: ' || v_credits);
    DBMS_OUTPUT.PUT_LINE('Semester Start: ' || TO_CHAR(v_semester_start, 'DD-MON-YY'));
    DBMS_OUTPUT.PUT_LINE('Heavy Course: ' || v_heavy_text);
END;
/

-- B2
DECLARE
    v_course_name  courses.course_name%TYPE;
    v_instructor   courses.instructor%TYPE;
    v_credits      courses.credits%TYPE;
    v_max_students courses.max_students%TYPE;
BEGIN
    SELECT course_name, instructor, credits, max_students
      INTO v_course_name, v_instructor, v_credits, v_max_students
      FROM courses
     WHERE course_id = 110;  -- Machine Learning

    DBMS_OUTPUT.PUT_LINE('Course: ' || v_course_name);
    DBMS_OUTPUT.PUT_LINE('Instructor: ' || v_instructor);
    DBMS_OUTPUT.PUT_LINE('Credits: ' || v_credits);
    DBMS_OUTPUT.PUT_LINE('Max Students: ' || v_max_students);

    IF v_max_students <= 25 THEN
        DBMS_OUTPUT.PUT_LINE('Limited seats available!');
    END IF;
END;
/

-- B3
DECLARE
    v_emp           employees%ROWTYPE;
    v_hire_year     NUMBER;
    v_years_worked  NUMBER;
BEGIN
    SELECT * INTO v_emp FROM employees WHERE employee_id = 22;  -- Amy, Full Professor

    v_hire_year    := EXTRACT(YEAR FROM v_emp.hire_date);
    v_years_worked := TRUNC(MONTHS_BETWEEN(SYSDATE, v_emp.hire_date) / 12);

    DBMS_OUTPUT.PUT_LINE('Full Name: ' || v_emp.first_name || ' ' || v_emp.last_name);
    DBMS_OUTPUT.PUT_LINE('Department: ' || v_emp.department);
    DBMS_OUTPUT.PUT_LINE('Salary: ' || v_emp.salary);
    DBMS_OUTPUT.PUT_LINE('Hire Year: ' || v_hire_year);
    DBMS_OUTPUT.PUT_LINE('Years Worked: ' || v_years_worked);
END;
/


-- =========================================================
-- SECTION C: IF / ELSIF / ELSE
-- =========================================================

-- C1
DECLARE
    v_emp             employees%ROWTYPE;
    v_message         VARCHAR2(100);
    v_total_earnings  NUMBER;
BEGIN
    SELECT * INTO v_emp FROM employees WHERE employee_id = 1;  -- John Manager

    IF v_emp.commission_pct IS NOT NULL AND v_emp.salary > 80000 THEN
        v_message := 'High-value manager with commission';
    ELSIF v_emp.commission_pct IS NOT NULL AND v_emp.salary <= 80000 THEN
        v_message := 'Manager with commission, standard tier';
    ELSIF v_emp.commission_pct IS NULL AND v_emp.salary > 90000 THEN
        v_message := 'Senior employee, consider adding a commission incentive';
    ELSE
        v_message := 'Standard employee profile';
    END IF;

    v_total_earnings := v_emp.salary + (v_emp.salary * NVL(v_emp.commission_pct, 0));

    DBMS_OUTPUT.PUT_LINE('Employee: ' || v_emp.first_name || ' ' || v_emp.last_name);
    DBMS_OUTPUT.PUT_LINE('Profile: ' || v_message);
    DBMS_OUTPUT.PUT_LINE('Total Potential Earnings: RWF ' || TO_CHAR(v_total_earnings, '999,999.99'));
END;
/

-- C2
DECLARE
    v_course_name   courses.course_name%TYPE;
    v_max_students  courses.max_students%TYPE;
    v_enrolled      NUMBER;
    v_status        VARCHAR2(50);
BEGIN
    SELECT course_name, max_students
      INTO v_course_name, v_max_students
      FROM courses
     WHERE course_id = 103;  -- PL/SQL Programming

    SELECT COUNT(*) INTO v_enrolled
      FROM enrollments
     WHERE course_id = 103
       AND status = 'Active';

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
    DBMS_OUTPUT.PUT_LINE('Max Capacity: ' || v_max_students);
    DBMS_OUTPUT.PUT_LINE('Current Enrollment: ' || v_enrolled);
    DBMS_OUTPUT.PUT_LINE('Availability Status: ' || v_status);
END;
/

-- C3
DECLARE
    v_stu           students%ROWTYPE;
    v_age           NUMBER;
    v_age_category  VARCHAR2(60);
    v_cohort_note   VARCHAR2(60);
BEGIN
    SELECT * INTO v_stu FROM students WHERE student_id = 1020;  -- Tom Clark

    v_age := TRUNC(MONTHS_BETWEEN(SYSDATE, v_stu.date_of_birth) / 12);

    IF v_age < 18 THEN
        v_age_category := 'Minor student, parental consent required';
    ELSIF v_age <= 25 THEN
        v_age_category := 'Traditional student age';
    ELSE
        v_age_category := 'Mature student, eligible for the evening program';
    END IF;

    IF EXTRACT(YEAR FROM v_stu.enrollment_date) = 2023 THEN
        v_cohort_note := 'First-year cohort (2023)';
    ELSE
        v_cohort_note := 'Joined in ' || EXTRACT(YEAR FROM v_stu.enrollment_date);
    END IF;

    DBMS_OUTPUT.PUT_LINE('Student: ' || v_stu.first_name || ' ' || v_stu.last_name);
    DBMS_OUTPUT.PUT_LINE('Age: ' || v_age);
    DBMS_OUTPUT.PUT_LINE('Category: ' || v_age_category);
    DBMS_OUTPUT.PUT_LINE('Cohort Note: ' || v_cohort_note);
END;
/


-- =========================================================
-- SECTION D: CASE Statements and Expressions
-- =========================================================

-- D1
DECLARE
    v_score           enrollments.score%TYPE;
    v_stored_grade    enrollments.grade%TYPE;
    v_computed_grade  VARCHAR2(20);
BEGIN
    SELECT score, grade
      INTO v_score, v_stored_grade
      FROM enrollments
     WHERE enrollment_id = 5;

    v_computed_grade := CASE
        WHEN v_score IS NULL THEN 'Not yet graded'
        WHEN v_score >= 90   THEN 'A'
        WHEN v_score >= 80   THEN 'B'
        WHEN v_score >= 70   THEN 'C'
        WHEN v_score >= 60   THEN 'D'
        ELSE 'F'
    END;

    DBMS_OUTPUT.PUT_LINE('Score: ' || NVL(TO_CHAR(v_score), 'NULL'));
    DBMS_OUTPUT.PUT_LINE('Stored Grade: ' || v_stored_grade);
    DBMS_OUTPUT.PUT_LINE('Computed Grade: ' || v_computed_grade);

    IF v_stored_grade = v_computed_grade THEN
        DBMS_OUTPUT.PUT_LINE('Grade match: YES');
    ELSE
        DBMS_OUTPUT.PUT_LINE('Grade match: NO (stored ' || v_stored_grade ||
                              ', computed ' || v_computed_grade || ')');
    END IF;
END;
/

-- D2
DECLARE
    v_dept           departments%ROWTYPE;
    v_building_code  VARCHAR2(40);
BEGIN
    SELECT * INTO v_dept FROM departments WHERE department_name = 'Computer Science';

    -- simple CASE on department_name
    v_building_code := CASE v_dept.department_name
        WHEN 'Computer Science' THEN 'BLD-CS | ICT Wing'
        WHEN 'Mathematics'      THEN 'BLD-MT | Science Wing'
        WHEN 'Business'         THEN 'BLD-BS | Commerce Wing'
        WHEN 'Engineering'      THEN 'BLD-EN | Technical Wing'
        WHEN 'Psychology'       THEN 'BLD-PS | Humanities Wing'
        ELSE 'BLD-GN | General Wing'
    END;

    DBMS_OUTPUT.PUT_LINE('Department: ' || v_dept.department_name);
    DBMS_OUTPUT.PUT_LINE('Building Code: ' || v_building_code);
    DBMS_OUTPUT.PUT_LINE('Budget: RWF ' || TO_CHAR(v_dept.budget, '999,999.99'));

    -- CASE expression inside PUT_LINE for budget status
    DBMS_OUTPUT.PUT_LINE('Budget Status: ' ||
        CASE
            WHEN v_dept.budget > 600000 THEN 'Well Funded'
            WHEN v_dept.budget >= 400000 THEN 'Adequately Funded'
            ELSE 'Underfunded'
        END);
END;
/

-- D3
DECLARE
    v_emp         employees%ROWTYPE;
    v_rank_num    NUMBER;
    v_rank_title  VARCHAR2(30);
BEGIN
    SELECT * INTO v_emp FROM employees WHERE employee_id = 14;  -- Nina, Assistant Professor

    v_rank_num := CASE
        WHEN v_emp.job_title = 'Full Professor'      THEN 1
        WHEN v_emp.job_title = 'Associate Professor' THEN 2
        WHEN v_emp.job_title = 'Assistant Professor' THEN 3
        WHEN v_emp.job_title LIKE '%Developer%' OR v_emp.job_title LIKE '%Engineer%' THEN 4
        WHEN v_emp.job_title LIKE '%Admin%' OR v_emp.job_title LIKE '%Coordinator%' THEN 5
        ELSE 6
    END;

    v_rank_title := CASE
        WHEN v_emp.job_title = 'Full Professor'      THEN 'Senior Academic'
        WHEN v_emp.job_title = 'Associate Professor' THEN 'Mid Academic'
        WHEN v_emp.job_title = 'Assistant Professor' THEN 'Junior Academic'
        WHEN v_emp.job_title LIKE '%Developer%' OR v_emp.job_title LIKE '%Engineer%' THEN 'Technical Staff'
        WHEN v_emp.job_title LIKE '%Admin%' OR v_emp.job_title LIKE '%Coordinator%' THEN 'Administrative Staff'
        ELSE 'General Staff'
    END;

    DBMS_OUTPUT.PUT_LINE('Employee: ' || v_emp.first_name || ' ' || v_emp.last_name);
    DBMS_OUTPUT.PUT_LINE('Job Title: ' || v_emp.job_title);
    DBMS_OUTPUT.PUT_LINE('Rank Number: ' || v_rank_num);
    DBMS_OUTPUT.PUT_LINE('Rank Title: ' || v_rank_title);
    DBMS_OUTPUT.PUT_LINE('Salary: RWF ' || TO_CHAR(v_emp.salary, '999,999.99'));

    IF v_rank_num <= 2 AND v_emp.salary < 100000 THEN
        DBMS_OUTPUT.PUT_LINE('Promotion eligible');
    ELSE
        DBMS_OUTPUT.PUT_LINE('Not eligible for promotion yet');
    END IF;
END;
/


-- =========================================================
-- SECTION E: Loops
-- =========================================================

-- E1
DECLARE
    CURSOR c_courses IS
        SELECT course_id, course_name, credits
          FROM courses
         ORDER BY course_id;

    v_course_id      courses.course_id%TYPE;
    v_course_name    courses.course_name%TYPE;
    v_credits        courses.credits%TYPE;
    v_total_credits  NUMBER := 0;
    v_total_tuition  NUMBER := 0;
    c_rate CONSTANT  NUMBER := 150000;
BEGIN
    OPEN c_courses;
    LOOP
        FETCH c_courses INTO v_course_id, v_course_name, v_credits;
        EXIT WHEN c_courses%NOTFOUND;

        v_total_credits := v_total_credits + v_credits;
        v_total_tuition := v_total_tuition + (v_credits * c_rate);

        DBMS_OUTPUT.PUT_LINE('Added: ' || v_course_name || ' (' || v_credits ||
                              ') | Total: ' || v_total_credits || ' credits | RWF ' ||
                              TO_CHAR(v_total_tuition, '999,999,999'));

        EXIT WHEN v_total_credits >= 15;
    END LOOP;
    CLOSE c_courses;

    DBMS_OUTPUT.PUT_LINE('Final Total Credits: ' || v_total_credits);
    DBMS_OUTPUT.PUT_LINE('Final Total Tuition: RWF ' || TO_CHAR(v_total_tuition, '999,999,999'));
    DBMS_OUTPUT.PUT_LINE('Average Cost per Credit: RWF ' ||
        TO_CHAR(ROUND(v_total_tuition / v_total_credits, 2), '999,999.99'));
END;
/

-- E2
DECLARE
    CURSOR c_emp IS
        SELECT employee_id, first_name, last_name, salary
          FROM employees
         WHERE department = 'Computer Science';

    v_emp_id          employees.employee_id%TYPE;
    v_first_name      employees.first_name%TYPE;
    v_last_name       employees.last_name%TYPE;
    v_salary          employees.salary%TYPE;

    v_total_employees NUMBER := 0;
    v_total_salary    NUMBER := 0;
    v_high_earners    NUMBER := 0;
    v_low_earners     NUMBER := 0;
    v_highest_salary  NUMBER := 0;
    v_highest_name    VARCHAR2(100);
BEGIN
    OPEN c_emp;
    FETCH c_emp INTO v_emp_id, v_first_name, v_last_name, v_salary;

    WHILE c_emp%FOUND LOOP
        v_total_employees := v_total_employees + 1;
        v_total_salary    := v_total_salary + v_salary;

        IF v_salary > 75000 THEN
            v_high_earners := v_high_earners + 1;
        END IF;

        IF v_salary < 65000 THEN
            v_low_earners := v_low_earners + 1;
        END IF;

        IF v_salary > v_highest_salary THEN
            v_highest_salary := v_salary;
            v_highest_name   := v_first_name || ' ' || v_last_name;
        END IF;

        FETCH c_emp INTO v_emp_id, v_first_name, v_last_name, v_salary;
    END LOOP;
    CLOSE c_emp;

    DBMS_OUTPUT.PUT_LINE('===== Computer Science Salary Report =====');
    DBMS_OUTPUT.PUT_LINE('Total Employees: ' || v_total_employees);
    DBMS_OUTPUT.PUT_LINE('Total Salary Bill: RWF ' || TO_CHAR(v_total_salary, '999,999,999'));
    DBMS_OUTPUT.PUT_LINE('Average Salary: RWF ' ||
        TO_CHAR(ROUND(v_total_salary / v_total_employees, 2), '999,999.99'));
    DBMS_OUTPUT.PUT_LINE('High Earners (>75k): ' || v_high_earners);
    DBMS_OUTPUT.PUT_LINE('Low Earners (<65k): ' || v_low_earners);
    DBMS_OUTPUT.PUT_LINE('Highest Paid: ' || v_highest_name || ' - RWF ' ||
        TO_CHAR(v_highest_salary, '999,999,999'));
    DBMS_OUTPUT.PUT_LINE('===========================================');
END;
/

-- E3
DECLARE
    v_first_name       students.first_name%TYPE;
    v_last_name        students.last_name%TYPE;
    v_gpa              students.gpa%TYPE;
    v_enroll_count     NUMBER;
    v_performance      VARCHAR2(30);
    v_load             VARCHAR2(30);

    v_students_printed NUMBER := 0;
    v_summa            NUMBER := 0;
    v_magna            NUMBER := 0;
    v_cum              NUMBER := 0;
    v_satisfactory     NUMBER := 0;
    v_probation        NUMBER := 0;
BEGIN
    FOR v_id IN 1001..1010 LOOP
        SELECT first_name, last_name, gpa
          INTO v_first_name, v_last_name, v_gpa
          FROM students
         WHERE student_id = v_id;

        SELECT COUNT(*) INTO v_enroll_count
          FROM enrollments
         WHERE student_id = v_id
           AND status = 'Active';

        v_performance := CASE
            WHEN v_gpa >= 3.9 THEN 'Summa Cum Laude'
            WHEN v_gpa >= 3.7 THEN 'Magna Cum Laude'
            WHEN v_gpa >= 3.5 THEN 'Cum Laude'
            WHEN v_gpa >= 3.0 THEN 'Satisfactory'
            ELSE 'Probation'
        END;

        v_load := CASE
            WHEN v_enroll_count <= 1 THEN 'Under-enrolled'
            WHEN v_enroll_count <= 3 THEN 'Normal Load'
            ELSE 'Full Load'
        END;

        DBMS_OUTPUT.PUT_LINE('ID:' || v_id || ' | ' || v_first_name || ' ' || v_last_name ||
                              ' | GPA:' || v_gpa || ' | ' || RPAD(v_performance, 16) ||
                              ' | ' || v_load);

        v_students_printed := v_students_printed + 1;

        CASE v_performance
            WHEN 'Summa Cum Laude' THEN v_summa        := v_summa + 1;
            WHEN 'Magna Cum Laude' THEN v_magna        := v_magna + 1;
            WHEN 'Cum Laude'       THEN v_cum          := v_cum + 1;
            WHEN 'Satisfactory'    THEN v_satisfactory := v_satisfactory + 1;
            WHEN 'Probation'       THEN v_probation    := v_probation + 1;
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


-- =========================================================
-- SECTION F: Combined Challenge
-- =========================================================

-- F1
DECLARE
    v_emp                     employees%ROWTYPE;
    v_years_service           NUMBER;
    v_service_status          VARCHAR2(20);
    v_pay_grade               NUMBER;
    v_raise_status            VARCHAR2(20);
    v_proposed_salary         NUMBER;
    v_colleague_count         NUMBER := 0;
    v_dept_highest_salary     NUMBER := 0;
    v_colleagues_earning_more NUMBER := 0;
BEGIN
    ----------------------------------------------------------------
    -- STEP 1: Profile
    ----------------------------------------------------------------
    SELECT * INTO v_emp FROM employees WHERE employee_id = 5;  -- Tom Engineer

    v_years_service := MONTHS_BETWEEN(SYSDATE, v_emp.hire_date) / 12;

    IF v_years_service < 2 THEN
        v_service_status := 'Probationary';
    ELSIF v_years_service <= 5 THEN
        v_service_status := 'Confirmed';
    ELSE
        v_service_status := 'Senior Staff';
    END IF;

    ----------------------------------------------------------------
    -- STEP 2: Salary Analysis
    -- Pay grade ranges (designed for this report):
    --   Grade 1: salary <  55,000
    --   Grade 2: salary  55,000 - 64,999
    --   Grade 3: salary  65,000 - 74,999
    --   Grade 4: salary  75,000 - 89,999
    --   Grade 5: salary >= 90,000
    ----------------------------------------------------------------
    v_pay_grade := CASE
        WHEN v_emp.salary < 55000 THEN 1
        WHEN v_emp.salary < 65000 THEN 2
        WHEN v_emp.salary < 75000 THEN 3
        WHEN v_emp.salary < 90000 THEN 4
        ELSE 5
    END;

    IF v_years_service > 3 AND v_emp.salary < 85000 THEN
        v_raise_status    := 'Raise recommended';
        v_proposed_salary := v_emp.salary * 1.10;
    ELSE
        v_raise_status    := 'No raise due';
        v_proposed_salary := v_emp.salary;
    END IF;

    ----------------------------------------------------------------
    -- STEP 3: Department Summary
    ----------------------------------------------------------------
    FOR r_colleague IN (SELECT employee_id, salary
                           FROM employees
                          WHERE department = v_emp.department
                            AND employee_id != v_emp.employee_id) LOOP
        v_colleague_count := v_colleague_count + 1;

        IF r_colleague.salary > v_dept_highest_salary THEN
            v_dept_highest_salary := r_colleague.salary;
        END IF;

        IF r_colleague.salary > v_emp.salary THEN
            v_colleagues_earning_more := v_colleagues_earning_more + 1;
        END IF;
    END LOOP;

    IF v_emp.salary > v_dept_highest_salary THEN
        v_dept_highest_salary := v_emp.salary;
    END IF;

    ----------------------------------------------------------------
    -- STEP 4: Report
    ----------------------------------------------------------------
    DBMS_OUTPUT.PUT_LINE('===========================================');
    DBMS_OUTPUT.PUT_LINE('   EMPLOYEE PROFILE REPORT');
    DBMS_OUTPUT.PUT_LINE('   AUCA Staff Records System');
    DBMS_OUTPUT.PUT_LINE('===========================================');
    DBMS_OUTPUT.PUT_LINE('Employee: ' || v_emp.first_name || ' ' || v_emp.last_name ||
                          ' (ID: ' || v_emp.employee_id || ')');
    DBMS_OUTPUT.PUT_LINE('Department: ' || v_emp.department);
    DBMS_OUTPUT.PUT_LINE('Job Title: ' || v_emp.job_title);
    DBMS_OUTPUT.PUT_LINE('Hire Date: ' || TO_CHAR(v_emp.hire_date, 'DD-MON-YY') ||
                          ' | Years of Service: ' || TO_CHAR(ROUND(v_years_service, 1)));
    DBMS_OUTPUT.PUT_LINE('Service Status: ' || v_service_status);
    DBMS_OUTPUT.PUT_LINE('-------------------------------------------');
    DBMS_OUTPUT.PUT_LINE('Salary: RWF ' || TO_CHAR(v_emp.salary, '999,999') ||
                          ' | Pay Grade: ' || v_pay_grade);
    DBMS_OUTPUT.PUT_LINE('Raise Status: ' || v_raise_status);
    DBMS_OUTPUT.PUT_LINE('Proposed Salary: RWF ' || TO_CHAR(v_proposed_salary, '999,999'));
    DBMS_OUTPUT.PUT_LINE('-------------------------------------------');
    DBMS_OUTPUT.PUT_LINE('Dept. Colleagues: ' || v_colleague_count);
    DBMS_OUTPUT.PUT_LINE('Dept. Highest Salary: RWF ' || TO_CHAR(v_dept_highest_salary, '999,999'));
    DBMS_OUTPUT.PUT_LINE('Colleagues Earning More: ' || v_colleagues_earning_more);
    DBMS_OUTPUT.PUT_LINE('===========================================');
END;
/


-- =========================================================
-- SECTION G: SQL
-- =========================================================

-- G1
-- One plain SQL query returning the same figures as the E2 report:total employees, total salary bill, average salary, number of high earners, number of low earners, and the name/salary of the highest-paid employee in Computer Science.

SELECT
    COUNT(*)  AS total_employees,
    SUM(salary) AS total_salary_bill,
    ROUND(AVG(salary), 2) AS average_salary,
    SUM(CASE WHEN salary > 75000 THEN 1 ELSE 0 END) AS high_earners,
    SUM(CASE WHEN salary < 65000 THEN 1 ELSE 0 END) AS low_earners,
    (SELECT first_name || ' ' || last_name
       FROM employees
      WHERE department = 'Computer Science'
      ORDER BY salary DESC
      FETCH FIRST 1 ROW ONLY)AS highest_paid_name,
    (SELECT MAX(salary)
       FROM employees
      WHERE department = 'Computer Science')AS highest_paid_salary
FROM employees
WHERE department = 'Computer Science';