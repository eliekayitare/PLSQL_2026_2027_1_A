/* =======================================
   Section A. Sql recap
   Name: Eric Kayihura  Id: 29719
   =======================================*/
   
   --Task A1.
   
   --(a) Department summary showing employee count, salary matrics, and course counts using left join and correlated subquery
   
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
    Task D2. Score to grade conversion Using searched case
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
    Task D2. Job Title Rank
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
    
    
    