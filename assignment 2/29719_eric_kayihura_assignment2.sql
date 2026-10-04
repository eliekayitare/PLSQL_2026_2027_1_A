/* =======================================
   Section A. Sql recap
   Name: Eric Kayihura  Id: 29719
   =======================================*/
   
   --Task A1.
   
   --(a) Department summary showing employee count, salary matrics, and course counts using left join and correlated subquery
   
    SET SERVEROUTPUT ON;
    
    SELECT 
        d.department_name,
        d.location,
        COUNT(e.employee_id) AS number_of_employees,
        NVL(SUM(e.salary), 0) AS total_salary_bill,
        ROUND(NVL(AVG(e.salary), 0), 2) AS average_salary,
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
  
  --(b) Departments exceeding their budget using Group BY and HAVING
    
    SET SERVEROUTPUT ON;
  
    SELECT 
        d.department_name,
        d.budget,
        SUM(e.salary) AS total_salary_bill,
        (SUM(e.salary) - d.budget) AS amount_over_budget
    FROM departments d
    INNER JOIN employees e 
        ON d.department_name = e.department
    GROUP BY 
        d.department_name, 
        d.budget
    HAVING 
        SUM(e.salary) > d.budget;
    
    
/*===================================
  Section B: Variables, %TYPE, %ROWTYPE and DMBS_OUTPUT.PUT_LINE
  Name: Eric Kayihura  Id: 29719
  ===================================*/
  
  -- Task B1. Declare variables, initialize and print them in formated way
  
    SET SERVEROUTPUT ON;
    
    DECLARE
    
        v_course varchar2(100):='Database management system';
        v_credits number:= 4;
        v_semster_start DATE:=DATE'2024-09-01';
        v_heavy_course BOOLEAN;
        v_heavy_text varchar2(30);
    
    BEGIN
    
        if v_credits >= 3 then
            v_heavy_course:=TRUE;
        else
            v_heavy_course:=FALSE;
        end if;
        -- Converting boolean into text
        if v_heavy_course then
            v_heavy_text:='True';
        else
            v_heavy_text:='False';
        end if;
        
        dbms_output.put_line('Course: ' || v_course);
        dbms_output.put_line('cREDITS: ' || v_credits);
        dbms_output.put_line('Semster start: ' || v_semster_start);
        dbms_output.put_line('Heavy Course: ' || v_heavy_text);
        
    END;
    /
    
    /*
    
 /* =======================================
   Task B2. Fetches course 110 details using %TYPE and checks seat availability
   Name: Eric Kayihura  Id: 29719
   =======================================*/ 
   
    SET SERVEROUTPUT ON;
    
    DECLARE
        v_course_name courses.course_name%TYPE;
        v_instructor courses.instructor%TYPE;
        v_credits courses.credits%TYPE;
        v_max_students courses.max_students%TYPE;
    
    BEGIN
        select course_name, instructor, credits, max_students into v_course_name, v_instructor,
        v_credits, v_max_students from courses where course_id = 110;
        dbms_output.put_line('Course: ' || v_course_name);
        dbms_output.put_line('Instructor: ' || v_instructor);
        dbms_output.put_line('Credits: ' || v_credits);
        dbms_output.put_line('Max students: ' || v_max_students);
        
        -- Check if seats are limited
        if v_max_students <= 25 then
        dbms_output.put_line('Limited seats available!');
        end if;
    END;
    /
  /* =======================================
   Task B3. Record variable with %ROWTYPE
   Name: Eric Kayihura  Id: 29719
   =======================================*/ 
   
    SET SERVEROUTPUT ON;
    
    DECLARE
        v_emp employees%ROWTYPE;
        v_hire_year NUMBER;
        v_years_worked NUMBER;
    BEGIN
        SELECT * 
        INTO v_emp 
        FROM employees 
        WHERE employee_id = 22;
    
        v_hire_year    := EXTRACT(YEAR FROM v_emp.hire_date);
        v_years_worked := TRUNC(MONTHS_BETWEEN(SYSDATE, v_emp.hire_date) / 12);
    
        DBMS_OUTPUT.PUT_LINE('Full Name: ' || v_emp.first_name || ' ' || v_emp.last_name);
        DBMS_OUTPUT.PUT_LINE('Department: ' || v_emp.department);
        DBMS_OUTPUT.PUT_LINE('Salary: ' || v_emp.salary);
        DBMS_OUTPUT.PUT_LINE('Hire Year: ' || v_hire_year);
        DBMS_OUTPUT.PUT_LINE('Years Worked: ' || v_years_worked);
    END;
    /
 
 -- Section C: IF / ELSIF / ELSE Conditions
 
    
    /* =======================================
   Task C1. Employee commission check
   Name: Eric Kayihura  Id: 29719
   =======================================*/ 
   
    SET SERVEROUTPUT ON;
    
    DECLARE
        v_salary            employees.salary%TYPE;
        v_commission_pct    employees.commission_pct%TYPE;
        v_total_earnings    NUMBER;
        v_profile_msg       VARCHAR2(100);
    BEGIN
        SELECT salary, commission_pct 
        INTO v_salary, v_commission_pct 
        FROM employees
        WHERE employee_id = 1;
    
        IF v_commission_pct IS NOT NULL AND v_salary > 80000 THEN
            v_profile_msg := 'High-value manager with commission';
        ELSIF v_commission_pct IS NOT NULL AND v_salary <= 80000 THEN
            v_profile_msg := 'Manager with commission, standard tier';
        ELSIF v_commission_pct IS NULL AND v_salary > 90000 THEN
            v_profile_msg := 'Senior employee, consider adding a commission incentive';
        ELSE
            v_profile_msg := 'Standard employee profile';
        END IF;
    
        v_total_earnings := v_salary + (v_salary * NVL(v_commission_pct, 0));
    
        DBMS_OUTPUT.PUT_LINE('Profile: ' || v_profile_msg);
        DBMS_OUTPUT.PUT_LINE('Total Potential Earnings: ' || v_total_earnings);
    END;
    /
    
    /* =======================================
    Task C2. Course availability check
    Name: Eric Kayihura  Id: 29719
    =======================================*/ 
    
    SET SERVEROUTPUT ON;

    DECLARE
        v_course_name courses.course_name%TYPE;
        v_max_students courses.max_students%TYPE;
        v_enrolled number;
        v_status VARCHAR2(50);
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
        ELSIF v_enrolled BETWEEN v_max_students * 0.5 AND v_max_students * 0.8 THEN
            v_status := 'Filling up, limited seats';
        ELSIF v_enrolled > v_max_students * 0.8 AND v_enrolled < v_max_students THEN
            v_status := 'Almost full, enroll soon';
        ELSE
            v_status := 'FULL, enrollment closed';
        END IF;
    
        DBMS_OUTPUT.PUT_LINE('Course Name: ' || v_course_name);
        DBMS_OUTPUT.PUT_LINE('Maximum Capacity: ' || v_max_students);
        DBMS_OUTPUT.PUT_LINE('Current Enrollment: ' || v_enrolled);
        DBMS_OUTPUT.PUT_LINE('Availability Status: ' || v_status);
    END;
    /
    
    /* =======================================
    Task C3. Student Age and Enrollment Cohort Check
    Name: Eric Kayihura  Id: 29719
    =======================================*/ 
    
    SET SERVEROUTPUT ON;

    DECLARE
        v_first_name       students.first_name%TYPE;
        v_last_name        students.last_name%TYPE;
        v_dob              students.date_of_birth%TYPE;
        v_enroll_date      students.enrollment_date%TYPE;
        v_age              NUMBER;
        v_enroll_year      NUMBER;
        v_age_category     VARCHAR2(100);
        v_cohort_note      VARCHAR2(100);
    BEGIN
        SELECT first_name, last_name, date_of_birth, enrollment_date
        INTO v_first_name, v_last_name, v_dob, v_enroll_date
        FROM students
        WHERE student_id = 1020;
    
        v_age := TRUNC(MONTHS_BETWEEN(SYSDATE, v_dob) / 12);
        v_enroll_year := EXTRACT(YEAR FROM v_enroll_date);
    
        IF v_age < 18 THEN
            v_age_category := 'Minor student, parental consent required';
        ELSIF v_age BETWEEN 18 AND 25 THEN
            v_age_category := 'Traditional student age';
        ELSE
            v_age_category := 'Mature student, eligible for the evening program';
        END IF;
    
        IF v_enroll_year = 2023 THEN
            v_cohort_note := 'First-year cohort (2023)';
        ELSE
            v_cohort_note := 'Joined in ' || v_enroll_year;
        END IF;
    
        DBMS_OUTPUT.PUT_LINE('Student Name: ' || v_first_name || ' ' || v_last_name);
        DBMS_OUTPUT.PUT_LINE('Calculated Age: ' || v_age);
        DBMS_OUTPUT.PUT_LINE('Age Category: ' || v_age_category);
        DBMS_OUTPUT.PUT_LINE('Cohort Note: ' || v_cohort_note);
    END;
    /
    
 -- Section D: CASE Statements and Expressions
    
    /* =======================================
    Task D1. Score to grade conversion Using searched case
    Name: Eric Kayihura  Id: 29719
    =======================================*/ 
    
   SET SERVEROUTPUT ON;

    DECLARE
        v_score enrollments.score%TYPE;
        v_stored_grade enrollments.grade%TYPE;
        v_computed_grade VARCHAR2(20);
    BEGIN
        SELECT score, grade
        INTO v_score, v_stored_grade
        FROM enrollments
        WHERE enrollment_id = 5;
    
        CASE
            WHEN v_score IS NULL THEN
                v_computed_grade := 'Not yet graded';
            WHEN v_score >= 90 THEN
                v_computed_grade := 'A';
            WHEN v_score >= 80 THEN
                v_computed_grade := 'B';
            WHEN v_score >= 70 THEN
                v_computed_grade := 'C';
            WHEN v_score >= 60 THEN
                v_computed_grade := 'D';
            ELSE
                v_computed_grade := 'F';
        END CASE;
    
        IF (v_stored_grade IS NULL AND v_computed_grade = 'Not yet graded') OR (v_stored_grade = v_computed_grade) THEN
            DBMS_OUTPUT.PUT_LINE('Grade match: YES');
        ELSE
            DBMS_OUTPUT.PUT_LINE('Grade match: NO (stored ' || NVL(v_stored_grade, 'NULL') || ', computed ' || v_computed_grade || ')');
        END IF;
    END;
    / 
    
    /* =======================================
    Task D2. Department building codes
    Name: Eric Kayihura  Id: 29719
    =======================================*/ 
    
    SET SERVEROUTPUT ON;

    DECLARE
        v_department employees.department%TYPE;
        v_salary employees.salary%TYPE;
        v_building VARCHAR2(50);
    BEGIN
        SELECT department, salary
        INTO v_department, v_salary
        FROM employees
        WHERE employee_id = 15;
    
        CASE v_department
            WHEN 'Computer Science' THEN
                v_building := 'Building A - Tech Wing';
            WHEN 'Mathematics' THEN
                v_building := 'Building B - Science Center';
            WHEN 'Physics' THEN
                v_building := 'Building C - Labs';
            WHEN 'Management' THEN
                v_building := 'Building D - Executive Suites';
            ELSE
                v_building := 'Main Administration Building';
        END CASE;
    
        DBMS_OUTPUT.PUT_LINE('Assigned Building: ' || v_building);
    
        IF v_department = 'Computer Science' AND v_salary < 60000 THEN
            DBMS_OUTPUT.PUT_LINE('Eligible for technical training budget: YES');
        ELSE
            DBMS_OUTPUT.PUT_LINE('Eligible for technical training budget: NO');
        END IF;
    END;
    /
    
    /* =======================================
    Task D3. Job Title Rank
    Name: Eric Kayihura  Id: 29719
    =======================================*/ 
    
    SET SERVEROUTPUT ON;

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
    
        CASE
            WHEN v_job_title = 'Full Professor' THEN
                v_rank_num   := 1;
                v_rank_title := 'Senior Academic';
            WHEN v_job_title = 'Associate Professor' THEN
                v_rank_num   := 2;
                v_rank_title := 'Mid Academic';
            WHEN v_job_title = 'Assistant Professor' THEN
                v_rank_num   := 3;
                v_rank_title := 'Junior Academic';
            WHEN v_job_title LIKE '%Developer%' OR v_job_title LIKE '%Engineer%' THEN
                v_rank_num   := 4;
                v_rank_title := 'Technical Staff';
            WHEN v_job_title LIKE '%Admin%' OR v_job_title LIKE '%Coordinator%' THEN
                v_rank_num   := 5;
                v_rank_title := 'Administrative Staff';
            ELSE
                v_rank_num   := 6;
                v_rank_title := 'General Staff';
        END CASE;
    
        DBMS_OUTPUT.PUT_LINE('Employee: ' || v_first_name || ' ' || v_last_name);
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


-- Section E: loops

    /* =======================================
    Task E1. Basic loop: Tuition Fee Calculator
    Name: Eric Kayihura  Id: 29719
    =======================================*/
    SET SERVEROUTPUT ON;
    
    DECLARE
        v_course_id courses.course_id%TYPE := 101;
        v_course_name courses.course_name%TYPE;
        v_credits courses.credits%TYPE;
        v_total_credits NUMBER := 0;
        v_total_tuition NUMBER := 0;
        v_rate_per_credit NUMBER := 150000;
        v_avg_cost NUMBER;
    BEGIN
        LOOP
            SELECT course_name, credits
            INTO v_course_name, v_credits
            FROM courses
            WHERE course_id = v_course_id;
        
            v_total_credits := v_total_credits + v_credits;
            v_total_tuition := v_total_tuition + (v_credits * v_rate_per_credit);
        
            DBMS_OUTPUT.PUT_LINE('Added: ' || v_course_name || ' (' || v_credits || ') | Total: ' || v_total_credits || ' credits | RWF ' || TO_CHAR(v_total_tuition, 'FM999,999,999'));
        
            EXIT WHEN v_total_credits >= 15;
        
            v_course_id := v_course_id + 1;
        END LOOP;
    
        v_avg_cost := v_total_tuition / v_total_credits;
    
        DBMS_OUTPUT.PUT_LINE('Final Total: ' || v_total_credits || ' credits | RWF ' || TO_CHAR(v_total_tuition, 'FM999,999,999'));
        DBMS_OUTPUT.PUT_LINE('Average Cost per Credit: RWF ' || TO_CHAR(v_avg_cost, 'FM999,999,999'));
    END;
    /
    
    /* =======================================
    Task E2. While loop: Department Salary Report
    Name: Eric Kayihura  Id: 29719
    =======================================*/
    SET SERVEROUTPUT ON;
    
    DECLARE
        CURSOR c_cs_emp IS
            SELECT first_name, last_name, salary
            FROM employees
            WHERE department = 'Computer Science';
    
        v_first_name employees.first_name%TYPE;
        v_last_name employees.last_name%TYPE;
        v_salary employees.salary%TYPE;
        v_total_employees NUMBER := 0;
        v_total_salary NUMBER := 0;
        v_high_earners NUMBER := 0;
        v_low_earners NUMBER := 0;
        v_highest_salary NUMBER := -1;
        v_highest_paid_name VARCHAR2(100);
        v_avg_salary NUMBER := 0;
    BEGIN
        OPEN c_cs_emp;
        FETCH c_cs_emp INTO v_first_name, v_last_name, v_salary;
    
        WHILE c_cs_emp%FOUND LOOP
            v_total_employees := v_total_employees + 1;
            v_total_salary    := v_total_salary + v_salary;
    
            IF v_salary > 75000 THEN
                v_high_earners := v_high_earners + 1;
            ELSIF v_salary < 65000 THEN
                v_low_earners := v_low_earners + 1;
            END IF;
    
            IF v_salary > v_highest_salary THEN
                v_highest_salary    := v_salary;
                v_highest_paid_name := v_first_name || ' ' || v_last_name;
            END IF;
    
            FETCH c_cs_emp INTO v_first_name, v_last_name, v_salary;
        END LOOP;
    
        CLOSE c_cs_emp;
    
        IF v_total_employees > 0 THEN
            v_avg_salary := ROUND(v_total_salary / v_total_employees, 2);
        END IF;
    
        DBMS_OUTPUT.PUT_LINE('===== Computer Science Salary Report =====');
        DBMS_OUTPUT.PUT_LINE('Total Employees: ' || v_total_employees);
        DBMS_OUTPUT.PUT_LINE('Total Salary Bill: RWF ' || TO_CHAR(v_total_salary, 'FM999,999,999'));
        DBMS_OUTPUT.PUT_LINE('Average Salary: RWF ' || TO_CHAR(v_avg_salary, 'FM999,999,999.00'));
        DBMS_OUTPUT.PUT_LINE('High Earners (>75k): ' || v_high_earners);
        DBMS_OUTPUT.PUT_LINE('Low Earners (<65k): ' || v_low_earners);
        DBMS_OUTPUT.PUT_LINE('Highest Paid: ' || v_highest_paid_name || ' RWF ' || TO_CHAR(v_highest_salary, 'FM999,999,999'));
        DBMS_OUTPUT.PUT_LINE('==========================================');
    END;
    /
    
    
    /* =======================================
    Task E3. For loop: Academic Performance Table
    Name: Eric Kayihura  Id: 29719
    =======================================*/
    SET SERVEROUTPUT ON;
    
    DECLARE
        v_first_name students.first_name%TYPE;
        v_last_name students.last_name%TYPE;
        v_gpa students.gpa%TYPE;
        v_enrollment_count NUMBER;
        v_perf_label VARCHAR2(30);
        v_load_label VARCHAR2(30);
        v_total_printed NUMBER := 0;
        v_summa_count NUMBER := 0;
        v_magna_count NUMBER := 0;
        v_cum_count NUMBER := 0;
        v_sat_count NUMBER := 0;
        v_prob_count NUMBER := 0;
    BEGIN
        FOR v_student_id IN 1001..1010 LOOP
            SELECT first_name, last_name, gpa
            INTO v_first_name, v_last_name, v_gpa
            FROM students
            WHERE student_id = v_student_id;
    
            SELECT COUNT(*)
            INTO v_enrollment_count
            FROM enrollments
            WHERE student_id = v_student_id;
    
            v_perf_label := CASE
                WHEN v_gpa >= 3.90 THEN 'Summa Cum Laude'
                WHEN v_gpa >= 3.70 THEN 'Magna Cum Laude'
                WHEN v_gpa >= 3.50 THEN 'Cum Laude'
                WHEN v_gpa >= 3.00 THEN 'Satisfactory'
                ELSE 'Probation'
            END;
    
            v_load_label := CASE
                WHEN v_enrollment_count <= 1 THEN 'Under-enrolled'
                WHEN v_enrollment_count <= 3 THEN 'Normal Load'
                ELSE 'Full Load'
            END;
    
            v_total_printed := v_total_printed + 1;
            CASE v_perf_label
                WHEN 'Summa Cum Laude' THEN v_summa_count := v_summa_count + 1;
                WHEN 'Magna Cum Laude' THEN v_magna_count := v_magna_count + 1;
                WHEN 'Cum Laude'       THEN v_cum_count   := v_cum_count + 1;
                WHEN 'Satisfactory'    THEN v_sat_count   := v_sat_count + 1;
                WHEN 'Probation'       THEN v_prob_count  := v_prob_count + 1;
            END CASE;
    
            DBMS_OUTPUT.PUT_LINE('ID:' || v_student_id || ' | ' || RPAD(v_first_name || ' ' || v_last_name, 18) || 
                                 ' | GPA:' || TO_CHAR(v_gpa, 'FM0.00') || ' | ' || RPAD(v_perf_label, 16) || 
                                 ' | ' || v_load_label);
        END LOOP;
    
        DBMS_OUTPUT.PUT_LINE('------------------------------------------------------------');
        DBMS_OUTPUT.PUT_LINE('Total Students Printed: ' || v_total_printed);
        DBMS_OUTPUT.PUT_LINE('Summa Cum Laude: ' || v_summa_count);
        DBMS_OUTPUT.PUT_LINE('Magna Cum Laude: ' || v_magna_count);
        DBMS_OUTPUT.PUT_LINE('Cum Laude: ' || v_cum_count);
        DBMS_OUTPUT.PUT_LINE('Satisfactory: ' || v_sat_count);
        DBMS_OUTPUT.PUT_LINE('Probation: ' || v_prob_count);
    END;
    /
    
-- Section F: Combined Challenge 

    /* =======================================
    Task F. For loop: Employee Profile Report
    Name: Eric Kayihura  Id: 29719
    =======================================*/
    SET SERVEROUTPUT ON;
    
    DECLARE
    v_emp  employees%ROWTYPE;
    v_years_service  NUMBER;
    v_service_status  VARCHAR2(30);
    v_pay_grade  NUMBER;
    v_raise_status  VARCHAR2(30);
    v_proposed_salary  NUMBER;
    v_colleagues_count  NUMBER := 0;
    v_dept_highest_salary NUMBER := 0;
    v_colleagues_higher  NUMBER := 0;
    BEGIN
        -- Step 1: Profile
        SELECT *
        INTO v_emp
        FROM employees
        WHERE employee_id = 5;
    
        v_years_service := MONTHS_BETWEEN(SYSDATE, v_emp.hire_date) / 12;
    
        IF v_years_service < 2 THEN
            v_service_status := 'Probationary';
        ELSIF v_years_service <= 5 THEN
            v_service_status := 'Confirmed';
        ELSE
            v_service_status := 'Senior Staff';
        END IF;
    
        -- Step 2: Salary Analysis
        v_pay_grade := CASE
            WHEN v_emp.salary < 50000  THEN 1
            WHEN v_emp.salary < 70000  THEN 2
            WHEN v_emp.salary < 90000  THEN 3
            WHEN v_emp.salary < 110000 THEN 4
            ELSE 5
        END;
    
        IF v_years_service > 3 AND v_emp.salary < 85000 THEN
            v_raise_status    := 'Raise recommended';
            v_proposed_salary := v_emp.salary * 1.10;
        ELSE
            v_raise_status    := 'No raise due';
            v_proposed_salary := v_emp.salary;
        END IF;
    
        -- Step 3: Department Summary
        FOR r IN (
            SELECT employee_id, salary
            FROM employees
            WHERE department = v_emp.department
        ) LOOP
            IF r.employee_id != v_emp.employee_id THEN
                v_colleagues_count := v_colleagues_count + 1;
    
                IF r.salary > v_emp.salary THEN
                    v_colleagues_higher := v_colleagues_higher + 1;
                END IF;
            END IF;
    
            IF r.salary > v_dept_highest_salary THEN
                v_dept_highest_salary := r.salary;
            END IF;
        END LOOP;
    
        -- Step 4: Report
        DBMS_OUTPUT.PUT_LINE('========================================');
        DBMS_OUTPUT.PUT_LINE('EMPLOYEE PROFILE REPORT');
        DBMS_OUTPUT.PUT_LINE('AUCA Staff Records System');
        DBMS_OUTPUT.PUT_LINE('========================================');
        DBMS_OUTPUT.PUT_LINE('Employee: ' || v_emp.first_name || ' ' || v_emp.last_name || ' (ID: ' || v_emp.employee_id || ')');
        DBMS_OUTPUT.PUT_LINE('Department: ' || v_emp.department);
        DBMS_OUTPUT.PUT_LINE('Job Title: ' || v_emp.job_title);
        DBMS_OUTPUT.PUT_LINE('Hire Date: ' || TO_CHAR(v_emp.hire_date, 'DD-MON-YY') || ' Years of Service: ' || TO_CHAR(v_years_service, 'FM990.0'));
        DBMS_OUTPUT.PUT_LINE('Service Status: ' || v_service_status);
        DBMS_OUTPUT.PUT_LINE('Salary: RWF ' || TO_CHAR(v_emp.salary, 'FM999,999') || ' | Pay Grade: ' || v_pay_grade);
        DBMS_OUTPUT.PUT_LINE('Raise Status: ' || v_raise_status);
        DBMS_OUTPUT.PUT_LINE('Proposed Salary: RWF ' || TO_CHAR(v_proposed_salary, 'FM999,999'));
        DBMS_OUTPUT.PUT_LINE('Dept. Colleagues: ' || v_colleagues_count);
        DBMS_OUTPUT.PUT_LINE('Dept. Highest Salary: RWF ' || TO_CHAR(v_dept_highest_salary, 'FM999,999'));
        DBMS_OUTPUT.PUT_LINE('Colleagues Earning More: ' || v_colleagues_higher);
        DBMS_OUTPUT.PUT_LINE('========================================');
    END;
    /
    
--Section G: Sql

    /* =======================================
    Task G1. Plain Sql Department Salary figures
    Name: Eric Kayihura  Id: 29719
    =======================================*/
    
    SET SERVEROUTPUT ON;
    
    SELECT 
        COUNT(*) AS total_employees,
        SUM(salary) AS total_salary_bill,
        ROUND(AVG(salary), 2) AS average_salary,
        COUNT(CASE WHEN salary > 75000 THEN 1 END) AS high_earners,
        COUNT(CASE WHEN salary < 65000 THEN 1 END) AS low_earners,
        MAX(first_name || ' ' || last_name) KEEP (DENSE_RANK LAST ORDER BY salary) AS highest_paid_name,
        MAX(salary) AS highest_paid_salary
    FROM employees
    WHERE department = 'Computer Science';

    
    
    
    