-- ===========================================
-- TASK A1: Department sorting
-- Student: [Merveille Kabisuba Sekya | ID: 27849
-- ===========================================
-- Explanation: 
-- Uses a left join and a subquery to count the courses per department.
set serveroutput on 
select 
    d.department_name,
    d.location,
    count(distinct e.employee_id) as employee_count,
    nvl(sum(e.salary), 0) as total_salary_bill,
    round(nvl(avg(e.salary), 0), 2) as average_salary,
    (
        select count(*) 
        from courses c 
        where c.department = d.department_name
    ) as course_count
from departments d
left join employees e 
    on e.department = d.department_name
group by 
    d.department_name, 
    d.location
order by 
    total_salary_bill desc;

-- ===========================================
-- TASK A2: Salary Departments Subquery
-- Student: Merveille Kabisuba Sekya | ID: 27849
-- ===========================================
-- Explanation: 
-- It Calculates total salary per department and it filters using HAVING.
set serveroutput on 
select 
    department,
    sum(salary) as total_salary_bill
from employees
group by department
having sum(salary) > (
    select avg(total_dept_salary)
    from (
        select sum(salary) as total_dept_salary
        from employees
        group by department
    )
);

-- ===========================================
-- TASK B1: Variables, Types, and DBMS_OUTPUT
-- Student: Merveille Kabisuba Sekya | ID: 27849
-- ===========================================
-- Explanation: 
-- It displays basic PL/SQL variable declarations like VARCHAR2, NUMBER, DATE, BOOLEAN,
set serveroutput on
declare
   v_course          varchar2(100) := 'Database Management System';
   v_credits         number(1) := 4;
   v_semester_start  date := date '2024-09-01';
   v_heavy_course    boolean;
begin
   if v_credits >= 3 then
      v_heavy_course := true;
   else
      v_heavy_course := false;
   end if;

   dbms_output.put_line('course: ' || v_course);
   dbms_output.put_line('credits: ' || v_credits);
   dbms_output.put_line('semester start: ' || to_char(v_semester_start, 'yyyy-mm-dd'));

   if v_heavy_course then
      dbms_output.put_line('heavy course: true');
   else
      dbms_output.put_line('heavy course: false');
   end if;
end;
/

-- ===========================================
-- TASK B2: %type Attributes 
-- Student: Merveille Kabisuba Sekya | ID: 27849
-- ===========================================
-- Explanation: 
-- It uses table column anchor %types join data types, it also fetches the course details into the variables and prints a warning message.
set serveroutput on
declare
   v_course_name  courses.course_name%type;
   v_course_id    courses.course_id%type := 101;
   v_instructor   courses.instructor%type;
   v_credits      courses.credits%type;
   v_max_students courses.max_students%type;
begin
   select course_name, instructor, credits, max_students
   into v_course_name, v_instructor, v_credits, v_max_students
   from courses
   where course_id = v_course_id;

   dbms_output.put_line('course id: ' || v_course_id);
   dbms_output.put_line('course name: ' || v_course_name);
   dbms_output.put_line('instructor: ' || v_instructor);
   dbms_output.put_line('credits: ' || v_credits);
   dbms_output.put_line('max students: ' || v_max_students);

   if v_max_students <= 25 then
      dbms_output.put_line('limited seats available');
   end if;
end;
/

-- ===========================================
-- TASK B3: %rowtype Attributes 
-- Student: Merveille Kabisuba Sekya | ID: 27849
-- ===========================================
-- Explanation: 
-- It displays an entire record into a %rowtype variable, it also calculates the employees service years using the built-in functions.
set serveroutput on 
declare
   v_hire_year       number;
   v_employee        employees%rowtype;
   v_completed_years number;
begin
   select *
   into v_employee
   from employees
   where employee_id = 22;

   v_hire_year := extract(year from v_employee.hire_date);
   v_completed_years := trunc(months_between(sysdate, v_employee.hire_date) / 12);

   dbms_output.put_line('employee: ' || v_employee.first_name || ' ' || v_employee.last_name);
   dbms_output.put_line('department: ' || v_employee.department);
   dbms_output.put_line('salary: rwf ' || v_employee.salary);
   dbms_output.put_line('hire year: ' || v_hire_year);
   dbms_output.put_line('completed years: ' || v_completed_years || ' years');
end;
/

-- ===========================================
-- TASK C1: if | elseif |else  Logic
-- Student: Merveille Kabisuba Sekya | ID: 27849
-- ===========================================
-- Explanation: 
--  Employee salary and commission status was evaluated to categorize their managerial tier 
-- and compute potential earnings using NVL.
set serveroutput on
declare
   v_employee_id    number := 1;
   v_commission_pct employees.commission_pct%type;
   v_salary         employees.salary%type;
   v_potential_earnings number(10,2);
begin
   select commission_pct, salary
   into v_commission_pct, v_salary
   from employees
   where employee_id = v_employee_id;

   v_potential_earnings := v_salary + (v_salary * nvl(v_commission_pct, 0));

   if v_commission_pct is not null and v_salary > 80000 then
      dbms_output.put_line('high value manager with commission');
   elsif v_commission_pct is not null and v_salary <= 80000 then
      dbms_output.put_line('manager with commission, standard tier');
   elsif v_commission_pct is null and v_salary > 90000 then
      dbms_output.put_line('senior employee, consider adding a commission incentive');
   else
      dbms_output.put_line('standard employee profile');
   end if;

   dbms_output.put_line('potential earnings:   ' || v_potential_earnings);
end;
/

-- ===========================================
-- TASK C2:Course Capacity Evaluation
-- Student: Merveille Kabisuba Sekya | ID: 27849
-- ===========================================
-- Explanation: 
-- Current enrollment vs maximum capacity in order to check availability status.
set serveroutput on
declare
   v_course_id     courses.course_id%type := 103;
   v_enrolled      number;
   v_course_name   courses.course_name%type;
   v_max_students  courses.max_students%type;
begin
   select count(*)
   into v_enrolled
   from enrollments
   where course_id = v_course_id;

   select course_name, max_students
   into v_course_name, v_max_students
   from courses
   where course_id = v_course_id;

   dbms_output.put_line('course name: ' || v_course_name);
   dbms_output.put_line('maximum capacity: ' || v_max_students);
   dbms_output.put_line('enrolled: ' || v_enrolled);

   if v_enrolled < v_max_students * 0.5 then
      dbms_output.put_line('open, plenty of seats available');
   elsif v_enrolled >= v_max_students * 0.5 and v_enrolled <= v_max_students * 0.8 then
      dbms_output.put_line('filling up, limited seats');
   elsif v_enrolled > v_max_students * 0.8 and v_enrolled < v_max_students then
      dbms_output.put_line('almost full, enroll soon');
   else
      dbms_output.put_line('enrollment closed');
   end if;
end;
/

-- ===========================================
-- TASK C3: Student Age Calculation Logic
-- Student: Merveille Kabisuba Sekya | ID: 27849
-- ===========================================
-- Explanation: 
-- It calculates the student ages from date of birth, and evaluates maturity status, and it checks cohort year.
set serveroutput on 
declare
   v_student_id    students.student_id%type := 1020;
   v_age           number;
   v_enrollment_date students.enrollment_date%type;
   v_date_of_birth students.date_of_birth%type;
begin
   select enrollment_date, date_of_birth
   into v_enrollment_date, v_date_of_birth
   from students
   where student_id = v_student_id;

   v_age := trunc(months_between(sysdate, v_date_of_birth) / 12);

   if v_age < 18 then
      dbms_output.put_line('minor student, parental consent required');
   elsif v_age >= 18 and v_age <= 25 then
      dbms_output.put_line('traditional student age');
   else
      dbms_output.put_line('mature student, eligible for evening program');
   end if;

   if extract(year from v_enrollment_date) = 2023 then
      dbms_output.put_line('first-year cohort (2023)');
   else
      dbms_output.put_line('joined in ' || extract(year from v_enrollment_date));
   end if;
end;
/

-- ===========================================
-- TASK D1: Searched Case Expression
-- Student: Merveille Kabisuba Sekya | ID: 27849
-- ===========================================
-- Explanation: 
-- It uses Case block to convert the numeric scores to letter grades and it also compares the outcome with the database record.
set serveroutput on
declare
   v_grade          enrollments.grade%type;
   v_score          enrollments.score%type;
   v_enrollment_id  enrollments.enrollment_id%type := 5;
   v_computed_grade varchar2(20);
begin
   select grade, score
   into v_grade, v_score
   from enrollments
   where enrollment_id = v_enrollment_id;

   case
      when v_score >= 90 then
         v_computed_grade := 'A';
      when v_score >= 80 and v_score < 90 then
         v_computed_grade := 'B';
      when v_score >= 70 and v_score < 80 then
         v_computed_grade := 'C';
      when v_score >= 60 and v_score < 70 then
         v_computed_grade := 'D';
      when v_score < 60 then
         v_computed_grade := 'F';
      else
         v_computed_grade := 'not yet graded';
   end case;

   if v_grade = v_computed_grade or (v_grade is null and v_computed_grade = 'not yet graded') then
      dbms_output.put_line('grade match: yes');
   else
      dbms_output.put_line('grade match: no (stored: ' || nvl(v_grade, 'none') || ', computed: ' || v_computed_grade || ')');
   end if;
end;
/

-- ===========================================
-- TASK D2: Switch Case Mix
-- Student: Merveille Kabisuba Sekya | ID: 27849
-- ===========================================
-- Explanation: 
-- It takes the department name to building locations using a simple CASE statement.
set serveroutput on
declare
   v_department departments%rowtype;
   v_building_code varchar2(30);
   v_budget_status varchar2(30);
begin
   select * into v_department from departments where department_name = 'Computer Science';

   case v_department.department_name
      when 'Computer Science' then v_building_code := 'BLD-CS | ICT Wing';
      when 'Mathematics'      then v_building_code := 'BLD-MT | Science Wing';
      when 'Business'         then v_building_code := 'BLD-BS | Commerce Wing';
      when 'Engineering'      then v_building_code := 'BLD-EN | Technical Wing';
      when 'Psychology'       then v_building_code := 'BLD-PS | Humanities Wing';
      else                         v_building_code := 'BLD-GN | General Wing';
   end case;

   v_budget_status := case
      when v_department.budget > 600000 then 'Well Funded'
      when v_department.budget >= 400000 and v_department.budget <= 600000 then 'Adequately Funded'
      else 'Underfunded'
   end;

   dbms_output.put_line('Department: ' || v_department.department_name);
   dbms_output.put_line('Building: ' || v_building_code);
   dbms_output.put_line('Budget Status: ' || v_budget_status);
end;
/

-- ===========================================
-- TASK D3: Ranking job titles
-- Student: Merveille Kabisuba Sekya | ID: 27849
-- ===========================================
-- Explanation: 
-- It assigns rank numbers and titles based on job titles, and then calculates promotion eligibility.
set serveroutput on
declare
   v_emp_id     employees.employee_id%type := 14;
   v_emp_name   employees.first_name%type;
   v_job_title  employees.job_title%type;
   v_salary     employees.salary%type;
   v_rank_title varchar2(30);
   v_promo_stat varchar2(40);
   v_rank_num   number;
begin
   select first_name || ' ' || last_name, job_title, salary
   into v_emp_name, v_job_title, v_salary
   from employees
   where employee_id = v_emp_id;

   case
      when v_job_title = 'Full Professor' then
         v_rank_num := 1; v_rank_title := 'Senior Academic';
      when v_job_title = 'Associate Professor' then
         v_rank_num := 2; v_rank_title := 'Mid Academic';
      when v_job_title = 'Assistant Professor' then
         v_rank_num := 3; v_rank_title := 'Junior Academic';
      when v_job_title = 'Software Developer' or v_job_title = 'Database Engineer' then
         v_rank_num := 4; v_rank_title := 'Technical Staff';
      when v_job_title = 'System Admin' or v_job_title = 'Academic Coordinator' then
         v_rank_num := 5; v_rank_title := 'Administrative Staff';
      else
         v_rank_num := 6; v_rank_title := 'General Staff';
   end case;

   if v_rank_num <= 2 and v_salary < 100000 then
      v_promo_stat := 'Promotion eligible';
   else
      v_promo_stat := 'Not eligible for promotion yet';
   end if;

   dbms_output.put_line('Employee: ' || v_emp_name);
   dbms_output.put_line('Job Title: ' || v_job_title);
   dbms_output.put_line('Rank: ' || v_rank_num || ' (' || v_rank_title || ')');
   dbms_output.put_line('Salary: RWF ' || v_salary);
   dbms_output.put_line('Promotion Status: ' || v_promo_stat);
end;
/

-- ===========================================
-- TASK E1: Basic loop with exit
-- Student: Merveille Kabisuba Sekya | ID: 27849
-- ===========================================
-- Explanation: 
-- Iterates through the course IDs in a sequential order.
set serveroutput on
declare
   v_course_id     courses.course_id%type := 101;
   v_credits       courses.credits%type;
   v_course_name   courses.course_name%type;
   v_total_credits  number := 0;
   v_total_tuition  number := 0;
   c_rate          constant number := 150000;
begin
   loop
      select course_name, credits
      into v_course_name, v_credits
      from courses
      where course_id = v_course_id;

      v_total_credits := v_total_credits + v_credits;
      v_total_tuition := v_total_credits * c_rate;

      dbms_output.put_line('Added: ' || v_course_name || ' (' || v_credits || 
                           ') | Total: ' || v_total_credits || ' credits | RWF ' || v_total_tuition);

      exit when v_total_credits >= 15;

      v_course_id := v_course_id + 1;
   end loop;

   dbms_output.put_line('-------------------------------------------');
   dbms_output.put_line('Final Total Credits: ' || v_total_credits);
   dbms_output.put_line('Final Total Tuition: RWF ' || v_total_tuition);
   dbms_output.put_line('Average Cost per Credit: RWF ' || round(v_total_tuition / v_total_credits, 2));
end;
/

-- ===========================================
-- TASK E2:  Cursor and while Loop
-- Student: Merveille Kabisuba Sekya | ID: 27849
-- ===========================================
-- Explanation: 
-- It declares an explicit cursor for CS department salaries, and processes records through the while loop.
set serveroutput on
declare
   cursor cs_emp_cur is
      select first_name || ' ' || last_name as name, salary
      from employees
      where department = 'Computer Science';

   v_rec          cs_emp_cur%rowtype;
   v_emp_count    number := 0;
   v_total_salary   number := 0;
   v_high_count   number := 0;
   v_low_count    number := 0;
   v_top_salary   number := 0;
   v_top_name     varchar2(100);
begin
   open cs_emp_cur;
   fetch cs_emp_cur into v_rec;

   while cs_emp_cur%found loop
      v_emp_count := v_emp_count + 1;
      v_total_salary := v_total_salary + v_rec.salary;

      if v_rec.salary > 75000 then
         v_high_count := v_high_count + 1;
      elsif v_rec.salary < 65000 then
         v_low_count := v_low_count + 1;
      end if;

      if v_rec.salary > v_top_salary then
         v_top_salary := v_rec.salary;
         v_top_name := v_rec.name;
      end if;

      fetch cs_emp_cur into v_rec;
   end loop;
   close cs_emp_cur;

   dbms_output.put_line('===== Computer Science Salary Report =====');
   dbms_output.put_line('Total Employees: ' || v_emp_count);
   dbms_output.put_line('Total Salary Bill: RWF ' || v_total_salary);
   dbms_output.put_line('Average Salary: RWF ' || round(v_total_salary / v_emp_count, 2));
   dbms_output.put_line('High Earners (>75k): ' || v_high_count);
   dbms_output.put_line('Low Earners (<65k): ' || v_low_count);
   dbms_output.put_line('Highest Paid: ' || v_top_name || ' - RWF ' || v_top_salary);
   dbms_output.put_line('==========================================');
end;
/

-- ===========================================
-- TASK E3: For Loop with Range Iteration
-- Student: Merveille Kabisuba Sekya | ID: 27849
-- ===========================================
-- Explanation: 
-- It iterates over the student ID's using a numeric For loop, which evaluates GPA honors categories.
set serveroutput on
declare
   v_name       students.first_name%type;
   v_gpa        students.gpa%type;
   v_enrolled   number;
   v_perf       varchar2(30);
   v_load       varchar2(30);
   
   v_printed    number := 0;
   v_summa      number := 0;
   v_magna      number := 0;
   v_cum        number := 0;
   v_sat        number := 0;
   v_prob       number := 0;
begin
   for i in 1001..1010 loop
      select first_name || ' ' || last_name, gpa
      into v_name, v_gpa
      from students
      where student_id = i;

      select count(*)
      into v_enrolled
      from enrollments
      where student_id = i;

      v_perf := case
         when v_gpa >= 3.9 then 'Summa Cum Laude'
         when v_gpa >= 3.7 then 'Magna Cum Laude'
         when v_gpa >= 3.5 then 'Cum Laude'
         when v_gpa >= 3.0 then 'Satisfactory'
         else 'Probation'
      end;

      v_load := case
         when v_enrolled <= 1 then 'Under-enrolled'
         when v_enrolled <= 3 then 'Normal Load'
         else 'Full Load'
      end;

      v_printed := v_printed + 1;
      if v_perf = 'Summa Cum Laude' then v_summa := v_summa + 1;
      elsif v_perf = 'Magna Cum Laude' then v_magna := v_magna + 1;
      elsif v_perf = 'Cum Laude' then v_cum := v_cum + 1;
      elsif v_perf = 'Satisfactory' then v_sat := v_sat + 1;
      else v_prob := v_prob + 1;
      end if;

      dbms_output.put_line('ID:' || i || ' | ' || v_name || ' | GPA:' || v_gpa || 
                           ' | ' || v_perf || ' | ' || v_load);
   end loop;

   dbms_output.put_line('--------------------------------------------------');
   dbms_output.put_line('Total Students Processed: ' || v_printed);
   dbms_output.put_line('Summa Cum Laude: ' || v_summa || ' | Magna Cum Laude: ' || v_magna || 
                        ' | Cum Laude: ' || v_cum || ' | Satisfactory: ' || v_sat || 
                        ' | Probation: ' || v_prob);
end;
/

-- ===========================================
-- TASK F1: Staff Analysis
-- Student: Merveille Kabisuba Sekya | ID: 27849
-- ===========================================
-- Explanation: 
-- Combines record fetching, salary grading, proposed raise evaluation, and department colleague comparison.
set serveroutput on
declare
   v_emp          employees%rowtype;
   v_svc_status   varchar2(30);
   v_years        number;
   v_pay_grade    number;
   v_prop_salary  number;
   v_raise_status varchar2(30);
   v_max_sal      number := 0;
   v_colleagues   number := 0;
   v_higher_paid  number := 0;
begin
   select * into v_emp from employees where employee_id = 5;
   v_years := round(months_between(sysdate, v_emp.hire_date) / 12, 1);

   if v_years < 2 then
      v_svc_status := 'Probationary';
   elsif v_years >= 2 and v_years <= 5 then
      v_svc_status := 'Confirmed';
   else
      v_svc_status := 'Senior Staff';
   end if;

   v_pay_grade := case
      when v_emp.salary < 50000 then 1
      when v_emp.salary <= 70000 then 2
      when v_emp.salary <= 90000 then 3
      when v_emp.salary <= 120000 then 4
      else 5
   end;

   if v_years > 3 and v_emp.salary < 85000 then
      v_raise_status := 'Raise recommended';
      v_prop_salary := v_emp.salary * 1.10;
   else
      v_raise_status := 'No raise due';
      v_prop_salary := v_emp.salary;
   end if;

   for rec in (select employee_id, salary from employees where department = v_emp.department) loop
      if rec.employee_id != v_emp.employee_id then
         v_colleagues := v_colleagues + 1;
         if rec.salary > v_emp.salary then
            v_higher_paid := v_higher_paid + 1;
         end if;
      end if;

      if rec.salary > v_max_sal then
         v_max_sal := rec.salary;
      end if;
   end loop;

   dbms_output.put_line('========================================');
   dbms_output.put_line(' EMPLOYEE PROFILE REPORT');
   dbms_output.put_line(' AUCA Staff Records System');
   dbms_output.put_line('========================================');
   dbms_output.put_line('Employee: ' || v_emp.first_name || ' ' || v_emp.last_name || ' (ID: ' || v_emp.employee_id || ')');
   dbms_output.put_line('Department: ' || v_emp.department);
   dbms_output.put_line('Job Title: ' || v_emp.job_title);
   dbms_output.put_line('Hire Date: ' || to_char(v_emp.hire_date, 'DD-MON-YY') || ' | Years of Service: ' || v_years);
   dbms_output.put_line('Service Status: ' || v_svc_status);
   dbms_output.put_line('----------------------------------------');
   dbms_output.put_line('Salary: RWF ' || to_char(v_emp.salary, '999,999') || ' | Pay Grade: ' || v_pay_grade);
   dbms_output.put_line('Raise Status: ' || v_raise_status);
   dbms_output.put_line('Proposed Salary: RWF ' || to_char(v_prop_salary, '999,999'));
   dbms_output.put_line('----------------------------------------');
   dbms_output.put_line('Dept. Colleagues: ' || v_colleagues);
   dbms_output.put_line('Dept. Highest Salary: RWF ' || to_char(v_max_sal, '999,999'));
   dbms_output.put_line('Colleagues Earning More: ' || v_higher_paid);
   dbms_output.put_line('========================================');
end;
/

-- ===========================================
-- TASK G1: Aggregation Query
-- Student: Merveille Kabisuba Sekya | ID: 27849
-- ===========================================
-- Explanation: 
-- Pure SQL aggregate query using conditional COUNT(CASE) and analytical KEEP (DENSE_RANK LAST)  inorder to identify top earner details without PL/SQL loops.
set serveroutput on
select 
    count(*) as total_employees,
    sum(salary) as total_salary_bill,
    round(avg(salary), 2) as average_salary,
    count(case when salary > 75000 then 1 end) as high_earners,
    count(case when salary < 65000 then 1 end) as low_earners,
    max(first_name || ' ' || last_name) keep (dense_rank last order by salary) as highest_paid_name,
    max(salary) as highest_paid_salary
from employees
where department = 'Computer Science';