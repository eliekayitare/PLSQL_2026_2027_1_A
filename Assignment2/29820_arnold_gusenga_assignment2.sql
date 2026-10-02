-- ===========================================
-- TASK A1: SQL Recap
-- Student: Arnold Gusenga  ID: 29820

-- SECTION A:
-- (a) LEFT JOIN keeps departments with no employees;
--     correlated subquery counts courses per department.

SELECT d.department_name,d.location,
       COUNT(e.employee_id) AS employees,
       NVL(SUM(e.salary), 0) AS total_salary,
       NVL(ROUND(AVG(e.salary), 2), 0) AS avg_salary,
       (SELECT COUNT(*)
         FROM courses c
         WHERE c.department = d.department_name) AS courses
FROM departments d
    LEFT JOIN employees e
    ON e.department = d.department_name
GROUP BY d.department_name, d.location
ORDER BY total_salary DESC

-- I started with DEPARTMENTS and used a LEFT JOIN to EMPLOYEES 
-- so every department appears, even those with no staff, using
-- COUNT(e.employee_id) and NVL(SUM(e.salary), 0) to avoid counting
-- null rows or showing null totals. 

-- b)This uses GROUP BY and HAVING as required and returns only departments
-- whose total salary bill exceeds their budget.
SELECT department_name,budget,
       SUM(salary) AS total_salary_bill,
       SUM(salary) - budget AS over_budget
FROM departments d
JOIN employees e
  ON e.department = d.department_name
GROUP BY department_name, budget
HAVING SUM(salary) > budget;

SET SERVEROUTPUT ON

-- ===========================================
-- TASK B1: Variables and DBMS_OUTPUT
-- Student: Arnold Gusenga  ID: 29820
SET SERVEROUTPUT ON 
 
DECLARE 
  v_course   VARCHAR2(100) := 'Database Management Systems';
  v_credits  NUMBER(1)     := 4;
  v_start    DATE          := DATE '2024-09-01';
  v_heavy    BOOLEAN; 
BEGIN 
  v_heavy := (v_credits >= 3); 
 
  DBMS_OUTPUT.PUT_LINE('Course: ' || v_course); 
  DBMS_OUTPUT.PUT_LINE('Credits: ' || v_credits); 
  DBMS_OUTPUT.PUT_LINE('Semester Start: ' || TO_CHAR(v_start, 'DD-MON-YY')); 
  DBMS_OUTPUT.PUT_LINE('Heavy Course: ' || 
      CASE WHEN v_heavy THEN 'TRUE' ELSE 'FALSE' END); 
END; 
/

-- ===========================================
-- TASK B2: SELECT INTO with %TYPE
-- Student: Arnold Gusenga | ID: 29820
-- ===========================================

-- fetching one row into variables
-- whose types are copied from the table columns, then using an IF

declare
  v_name       courses.course_name%type;
  v_instructor courses.instructor%type;
  v_credits    courses.credits%type;
  v_max        courses.max_students%type;
begin
  select course_name, instructor, credits, max_students
    into v_name, v_instructor, v_credits, v_max
    from courses
   where course_id = 110;

  dbms_output.put_line('Course: ' || v_name);
  dbms_output.put_line('Instructor: ' || v_instructor);
  dbms_output.put_line('Credits: ' || v_credits);
  dbms_output.put_line('Max Students: ' || v_max);

  if v_max <= 25 then
    dbms_output.put_line('Limited seats available!');
  end if;
end;
/

-- ===========================================
-- TASK B3: %ROWTYPE
-- Student: Arnold Gusenga | ID: 29820
-- ===========================================
-- fetching a whole row into one record variable,
-- reading its fields with dot notation, and calculating from a date.
declare
  v_emp   employees%rowtype;
  v_years number;
begin
  select *
    into v_emp
    from employees
   where employee_id = 22;

  v_years := trunc(months_between(sysdate, v_emp.hire_date) / 12);

  dbms_output.put_line('Name: '        || v_emp.first_name || ' ' || v_emp.last_name);
  dbms_output.put_line('Department: '  || v_emp.department);
  dbms_output.put_line('Salary: RWF '  || v_emp.salary);
  dbms_output.put_line('Hire Year: '   || extract(year from v_emp.hire_date));
  dbms_output.put_line('Years Worked: '|| v_years);
end;
/