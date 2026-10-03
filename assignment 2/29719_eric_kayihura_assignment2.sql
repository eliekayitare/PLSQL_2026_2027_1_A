/* =======================================
   Section A. Sql recap
   Name: Eric Kayihura  Id: 29719
   =======================================*/
   
   --Task A1.
   
   --(a) Department summary showing employee count, salary matrics, and course counts using left join and correlated subquery
   
   SELECT d.department_name, d.location, count(e.employee_id) as number_of_employees, NVL(SUM(salary), 0) as total_salary_bill,
   ROUND(NVL(AVG(e.salary), 0),2) as average_salary, (SELECT count(*) from courses c where c.department = d.department_name)
   as number_of_courses from departments d left join employees e on e.department = d.department_name group by d.department_name,
   d.location order by total_salary_bill desc;
  
  --(b) Departments exceeding their budget using Group BY and HAVING
  
    SELECT d.department_name, d.budget, SUM(e.salary) as total_salary_bill, (SUM(e.salary)-d.budget) as amount_over_budget
    from departments d inner join employees e on d.department_name = e.department
    GROUP BY d.department_name, d.budget HAVING SUM(e.salary) > d.budget;
    
    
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
    
        select * into v_emp from employees where employee_id = 22;
        v_hire_year := EXTRACT(YEAR FROM v_emp.hire_date);
        v_years_worked := TRUNC(MONTHS_BETWEEN(SYSDATE, v_emp.hire_date) / 12);
        
        dbms_output.put_line('Full Name: ' || v_emp.first_name || ' ' || v_emp.last_name);
        dbms_output.put_line('Department: ' || v_emp.department);
        dbms_output.put_line('Salary: ' || v_emp.salary);
        dbms_output.put_line('Hire Year: ' || v_hire_year);
        dbms_output.put_line('Years Worked: ' || v_years_worked);
        
    END;
    /
 
 -- Section C: IF / ELSIF / ELSE Conditions
 
    
    /* =======================================
   Task C1. Employee commission check
   Name: Eric Kayihura  Id: 29719
   =======================================*/ 
   
   SET SERVEROUTPUT ON;
   
   DECLARE
   
       v_salary number;
       v_commission_pct number;
       v_total_earnings number;
       v_profile_msg varchar2(50);
   
   BEGIN
       select salary, commission_pct into v_salary, v_commission_pct from employees
       where employee_id = 1;
       
        if v_commission_pct is not null and v_salary > 80000 then
            v_profile_msg:= 'High-value manager with commission';
        elsif v_commission_pct is not null and v_salary <= 80000 then
            v_profile_msg:='Manager with commission, standard tier';
        elsif v_commission_pct is not null and v_salary > 90000 then
            v_profile_msg:='Senior employee, consider adding a commission incentive';
        else
            v_profile_msg:='Standard employee profile';
        end if;
        v_total_earnings:= v_salary + (v_salary * nvl(v_commission_pct, 0));
        
        dbms_output.put_line('Profile: ' || v_profile_msg);
        dbms_output.put_line('Total potential Earnings: ' || v_total_earnings);
    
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
    
    
    