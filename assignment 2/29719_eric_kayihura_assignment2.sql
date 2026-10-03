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
    declare
    v_course varchar2(100):='Database management system';
    v_credits number:= 4;
    v_semster_start DATE:=DATE'2024-09-01';
    v_heavy_course BOOLEAN;
    v_heavy_text varchar2(30);
    begin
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
    end;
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
    
    begin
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
    end;
    /
  /* =======================================
   Task B3. Record variable with %ROWTYPE
   Name: Eric Kayihura  Id: 29719
   Fetches employee 22 into a %ROWTYPE record, displays details, and calculates completed service years
   =======================================*/ 
   
    SET SERVEROUTPUT ON;
    
    declare
    v_emp employees%ROWTYPE;
    v_hire_year NUMBER;
    v_years_worked NUMBER;
    
    begin
    select * into v_emp from employees where employee_id = 22;
    v_hire_year := EXTRACT(YEAR FROM v_emp.hire_date);
    v_years_worked := TRUNC(MONTHS_BETWEEN(SYSDATE, v_emp.hire_date) / 12);
    
    dbms_output.put_line('Full Name: ' || v_emp.first_name || ' ' || v_emp.last_name);
    dbms_output.put_line('Department: ' || v_emp.department);
    dbms_output.put_line('Salary: ' || v_emp.salary);
    dbms_output.put_line('Hire Year: ' || v_hire_year);
    dbms_output.put_line('Years Worked: ' || v_years_worked);
    end;
    /