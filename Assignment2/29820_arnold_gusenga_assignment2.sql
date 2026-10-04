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

-- ===========================================
-- TASK C1: Employee Commission Checker
-- Student: Arnold Gusenga | ID: 29820
-- ===========================================
SET SERVEROUTPUT ON
declare
v_salary employees.salary%type;
v_commission employees.commission_pct%type;
v_earnings number;
begin
  select salary, commission_pct
    into v_salary, v_commission
    from employees
   where employee_id = 1;

  if v_commission is not null and v_salary > 80000 then
    dbms_output.put_line('High-value manager with commission');
  elsif v_commission is not null and v_salary <= 80000 then
    dbms_output.put_line('Manager with commission, standard tier');
  elsif v_commission is null and v_salary > 90000 then
    dbms_output.put_line('Senior employee, consider adding a commission incentive');
  else
    dbms_output.put_line('Standard employee profile');
  end if;

  v_earnings := v_salary + (v_salary * nvl(v_commission, 0));

  dbms_output.put_line('Total Potential Earnings: RWF ' || v_earnings);
end;
/

-- ===========================================
-- TASK C2: Course Availability Check
-- Student: Arnold Gusenga | ID: 29820
-- ===========================================

declare
  v_name     courses.course_name%type;
  v_max      courses.max_students%type;
  v_enrolled number;
begin
  select course_name, max_students
    into v_name, v_max
    from courses
   where course_id = 103;

  select count(*)
    into v_enrolled
    from enrollments
   where course_id = 103;

  if v_enrolled < v_max * 0.5 then
    dbms_output.put_line('Open, plenty of seats available');
  elsif v_enrolled <= v_max * 0.8 then
    dbms_output.put_line('Filling up, limited seats');
  elsif v_enrolled < v_max then
    dbms_output.put_line('Almost full, enroll soon');
  else
    dbms_output.put_line('FULL, enrollment closed');
  end if;

  dbms_output.put_line('Course: ' || v_name);
  dbms_output.put_line('Maximum Capacity: ' || v_max);
  dbms_output.put_line('Current Enrollment: ' || v_enrolled);
end;
/

-- ===========================================
-- TASK C3: Student Age Check
-- Student: Arnold Gusenga | ID: 29820
-- ===========================================


SET SERVEROUTPUT ON
declare
  v_dob students.date_of_birth%type;
  v_enrollment_date students.enrollment_date%type;
  v_age  number;
  v_year  number;
begin
  select date_of_birth, enrollment_date
    into v_dob, v_enrollment_date
    from students
   where student_id = 1020;

  v_age := trunc(months_between(sysdate, v_dob) / 12);

  dbms_output.put_line('Age: ' || v_age);

  if v_age < 18 then
    dbms_output.put_line('Minor student, parental consent required');
  elsif v_age <= 25 then
    dbms_output.put_line('Traditional student age');
  else
    dbms_output.put_line('Mature student, eligible for the evening program');
  end if;

  if extract(year from v_enrollment_date) = 2023 then
    dbms_output.put_line('First-year cohort (2023)');
  else
    v_year := extract(year from v_enrollment_date);
    dbms_output.put_line('Joined in ' || v_year);
  end if;
end;
/

-- ===========================================
-- TASK D1: Score to Grade Conversion
-- Student: Arnold Gusenga | ID: 29820
-- ===========================================
declare
  v_score          enrollments.score%type;
  v_stored_grade   enrollments.grade%type;
  v_computed_grade varchar2(20);
begin
  select score, grade
    into v_score, v_stored_grade
    from enrollments
   where enrollment_id = 5;

  v_computed_grade :=
    case
      when v_score is null then 'Not yet graded'
      when v_score >= 90 then 'A'
      when v_score >= 80 then 'B'
      when v_score >= 70 then 'C'
      when v_score >= 60 then 'D'
      else 'F'
    end;

  if v_stored_grade = v_computed_grade then
    dbms_output.put_line('Grade match: YES');
  else
    dbms_output.put_line(
      'Grade match: NO (stored ' || v_stored_grade ||
      ', computed ' || v_computed_grade || ')'
    );
  end if;
end;
/

-- ===========================================
-- TASK D2: Department Building Codes
-- Student: Arnold Gusenga | ID: 29820
-- ===========================================
declare
  v_name   departments.department_name%type;
  v_budget departments.budget%type;
begin
  select department_name, budget
    into v_name, v_budget
    from departments
   where department_name = 'Computer Science';

  dbms_output.put_line(
    case v_name
      when 'Computer Science' then 'BLD-CS | ICT Wing'
      when 'Mathematics'      then 'BLD-MT | Science Wing'
      when 'Business'         then 'BLD-BS | Commerce Wing'
      when 'Engineering'      then 'BLD-EN | Technical Wing'
      when 'Psychology'       then 'BLD-PS | Humanities Wing'
      else 'BLD-GN | General Wing'
    end);

  dbms_output.put_line(
    case
      when v_budget > 600000  then 'Well Funded'
      when v_budget >= 400000 then 'Adequately Funded'
      else 'Underfunded'
    end);
end;
/


-- ===========================================
-- TASK D3: Department Building Codes
-- Student: Arnold Gusenga | ID: 29820
-- ===========================================


declare
  v_title      employees.job_title%type;
  v_salary     employees.salary%type;
  v_rank       number;
  v_rank_title varchar2(30);
begin
  select job_title, salary
    into v_title, v_salary
    from employees
   where employee_id = 14;

  case
    when v_title = 'Full Professor' then v_rank := 1; v_rank_title := 'Senior Academic';
    when v_title = 'Associate Professor' then v_rank := 2; v_rank_title := 'Mid Academic';
    when v_title = 'Assistant Professor' then v_rank := 3; v_rank_title := 'Junior Academic';
    when v_title like '%Developer%' or v_title like '%Engineer%'
      then v_rank := 4; v_rank_title := 'Technical Staff';
    when v_title like '%Admin%' or v_title like '%Coordinator%'
      then v_rank := 5; v_rank_title := 'Administrative Staff';
    else v_rank := 6; v_rank_title := 'General Staff';
  end case;

  dbms_output.put_line('Job Title: ' || v_title);
  dbms_output.put_line('Rank: ' || v_rank || ' - ' || v_rank_title);
  dbms_output.put_line('Salary: RWF ' || v_salary);

  if v_rank <= 2 and v_salary < 100000 then
    dbms_output.put_line('Promotion eligible');
  else
    dbms_output.put_line('Not eligible for promotion yet');
  end if;
end;
/

--SECTION E:

-- ===========================================
-- TASK E1: Tuition Fee Calculator
-- Student: Arnold Gusenga | ID: 29820
-- ===========================================


declare
  v_id            number := 101;
  v_name          courses.course_name%type;
  v_credits       courses.credits%type;
  v_total_credits number := 0;
  v_total_fee     number := 0;
begin
  loop
    select course_name, credits
      into v_name, v_credits
      from courses
     where course_id = v_id;

    v_total_credits := v_total_credits + v_credits;
    v_total_fee     := v_total_fee + (v_credits * 150000);

    dbms_output.put_line(
      'Added: ' || v_name || ' (' || v_credits || ')' ||
      ' | Total: ' || v_total_credits ||
      ' credits | RWF ' || v_total_fee);

    exit when v_total_credits >= 15;

    v_id := v_id + 1;
  end loop;

  dbms_output.put_line('Final Total: ' || v_total_credits || ' credits');
  dbms_output.put_line('Total Tuition: RWF ' || v_total_fee);
  dbms_output.put_line(
    'Average Cost per Credit: RWF ' ||
    round(v_total_fee / v_total_credits, 2));
end;
/

-- ===========================================
-- TASK E2: Department Salary Report
-- Student: Arnold Gusenga | ID: 29820
-- ===========================================

declare
  v_count          number := 0;
  v_total_employees number;
  v_total_salary   number := 0;
  v_high           number := 0;
  v_low            number := 0;
  v_highest_salary number := 0;
  v_highest_name   varchar2(100);
  v_name           varchar2(100);
  v_salary         number;
begin
  select count(*) into v_total_employees
    from employees
   where department = 'Computer Science';

  while v_count < v_total_employees loop
    select first_name || ' ' || last_name, salary
      into v_name, v_salary
      from (
        select first_name, last_name, salary,
               row_number() over (order by employee_id) rn
          from employees
         where department = 'Computer Science'
      )
     where rn = v_count + 1;

    v_total_salary := v_total_salary + v_salary;

    if v_salary > 75000 then
      v_high := v_high + 1;
    end if;

    if v_salary < 65000 then
      v_low := v_low + 1;
    end if;

    if v_count = 0 or v_salary > v_highest_salary then
      v_highest_salary := v_salary;
      v_highest_name   := v_name;
    end if;

    v_count := v_count + 1;
  end loop;

  dbms_output.put_line('Department: Computer Science');
  dbms_output.put_line('Total Employees: ' || v_count);
  dbms_output.put_line('Total Salary: RWF ' || v_total_salary);
  dbms_output.put_line('High Earners (>75000): ' || v_high);
  dbms_output.put_line('Low Earners (<65000): ' || v_low);
  dbms_output.put_line('Highest Paid: ' || v_highest_name);
  dbms_output.put_line('Highest Salary: RWF ' || v_highest_salary);
end;
/


-- ===========================================
-- task e3: student performance and course load
-- student: arnold gusenga | id: 29820
-- ===========================================
set serveroutput on

declare
  v_name        students.first_name%type;
  v_gpa         students.gpa%type;
  v_courses     number;
  v_performance varchar2(30);
  v_load        varchar2(30);
  v_count       number := 0;
begin
  for i in 1001..1010 loop

    select first_name || ' ' || last_name, gpa
      into v_name, v_gpa
      from students
     where student_id = i;

    select count(*)
      into v_courses
      from enrollments
     where student_id = i;

    v_performance :=
      case
        when v_gpa >= 3.9 then 'Summa Cum Laude'
        when v_gpa >= 3.7 then 'Magna Cum Laude'
        when v_gpa >= 3.5 then 'Cum Laude'
        when v_gpa >= 3.0 then 'Satisfactory'
        else 'Probation'
      end;

    v_load :=
      case
        when v_courses <= 1 then 'Under-enrolled'
        when v_courses <= 3 then 'Normal Load'
        else 'Full Load'
      end;

    dbms_output.put_line(
      'Student: ' || v_name ||
      ' | GPA: ' || v_gpa ||
      ' | Courses: ' || v_courses ||
      ' | Performance: ' || v_performance ||
      ' | Load: ' || v_load);

    v_count := v_count + 1;

  end loop;

  dbms_output.put_line('Number of Students Printed: ' || v_count);
end;
/

-- ===========================================
-- task f1: combined employee analysis
-- student: arnold gusenga | id: 29820
-- ===========================================
set serveroutput on

declare
  v_emp       employees%rowtype;
  v_years     number;
  v_status    varchar2(30);
  v_grade     number;
  v_raise     number;
  v_colleagues number := 0;
  v_higher    number := 0;
  v_highest   number := 0;
begin
  -- step 1: get employee
  select *
    into v_emp
    from employees
   where employee_id = 5;

  v_years := trunc(months_between(sysdate, v_emp.hire_date) / 12);

  if v_years < 2 then
    v_status := 'Probationary';
  elsif v_years <= 5 then
    v_status := 'Confirmed';
  else
    v_status := 'Senior Staff';
  end if;

  -- step 2: pay grade
  v_grade :=
    case
      when v_emp.salary >= 100000 then 5
      when v_emp.salary >= 90000  then 4
      when v_emp.salary >= 80000  then 3
      when v_emp.salary >= 70000  then 2
      else 1
    end;

  if v_years > 3 and v_emp.salary < 85000 then
    v_raise := v_emp.salary * 1.10;
    dbms_output.put_line('Raise recommended');
    dbms_output.put_line('Proposed Salary: RWF ' || v_raise);
  else
    dbms_output.put_line('No raise due');
  end if;

  -- step 3: analyze colleagues
  for r in (
    select employee_id, salary
      from employees
     where department = v_emp.department
  ) loop

    if r.employee_id <> v_emp.employee_id then
      v_colleagues := v_colleagues + 1;

      if r.salary > v_emp.salary then
        v_higher := v_higher + 1;
      end if;

      if r.salary > v_highest then
        v_highest := r.salary;
      end if;
    end if;

  end loop;

  -- step 4: report
  dbms_output.put_line('Employee: ' ||
    v_emp.first_name || ' ' || v_emp.last_name);
  dbms_output.put_line('Employee ID: ' || v_emp.employee_id);
  dbms_output.put_line('Department: ' || v_emp.department);
  dbms_output.put_line('Job Title: ' || v_emp.job_title);
  dbms_output.put_line('Hire Date: ' ||
    to_char(v_emp.hire_date, 'DD-MON-YY'));
  dbms_output.put_line('Salary: RWF ' || v_emp.salary);
  dbms_output.put_line('Years of Service: ' || v_years);
  dbms_output.put_line('Status: ' || v_status);
  dbms_output.put_line('Pay Grade: ' || v_grade);
  dbms_output.put_line('Colleagues: ' || v_colleagues);
  dbms_output.put_line('Colleagues Earning More: ' || v_higher);
  dbms_output.put_line('Highest Colleague Salary: RWF ' || v_highest);

end;
/

-- ===========================================
-- TASK G1: Computer Science Salary Report
-- Student: Arnold Gusenga | ID: 29820
-- ===========================================

select
  count(*) as total_employees,
  sum(salary) as total_salary_bill,
  round(avg(salary), 2) as average_salary,
  sum(case when salary > 75000 then 1 else 0 end) as high_earners,
  sum(case when salary < 65000 then 1 else 0 end) as low_earners
from employees
where department = 'Computer Science';

select first_name || ' ' || last_name as highest_paid_name,
       salary as highest_paid_salary
from employees
where department = 'Computer Science'
  and salary = (
    select max(salary)
    from employees
    where department = 'Computer Science'
  );