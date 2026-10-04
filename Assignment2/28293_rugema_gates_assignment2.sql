-- INSY 8311 - Assignment 2: PL/SQL Fundamentals
-- schema: XEPDB1, user LECTURER
-- student: RUGEMA Bill Gates | ID: 28293

set serveroutput on;

-- ===========================================
-- TASK A1: SQL Recap
-- Student: RUGEMA Bill Gates | ID: 28293
-- ===========================================

-- a) department summary - left join for employees so depts with 0 staff still
-- show up, correlated subquery counts courses per department the same way
select d.department_name,
       d.location,
       count(e.employee_id) as num_employees,
       nvl(sum(e.salary),0) as total_salary_bill,
       nvl(round(avg(e.salary),2),0) as avg_salary,
       (select count(*) from courses c where c.department = d.department_name) as num_courses
from departments d
left join employees e on e.department = d.department_name
group by d.department_id, d.department_name, d.location
order by total_salary_bill desc;

-- b) departments spending more than their budget
select d.department_name,
       d.budget,
       sum(e.salary) as total_salary_bill,
       sum(e.salary) - d.budget as amount_over_budget
from departments d
join employees e on e.department = d.department_name
group by d.department_id, d.department_name, d.budget
having sum(e.salary) > d.budget
order by amount_over_budget desc;


-- ===========================================
-- TASK B1: Variables and DBMS_OUTPUT
-- Student: RUGEMA Bill Gates | ID: 28293
-- ===========================================
declare
  v_course_name varchar2(100) := 'Database Management Systems';
  v_credits     number(1) := 4;
  v_sem_start   date := date '2024-09-01';
  v_heavy       boolean;
  v_heavy_text  varchar2(5);
begin
  v_heavy := v_credits >= 3;
  -- dbms_output can't print a boolean directly, so convert it first
  v_heavy_text := case when v_heavy then 'TRUE' else 'FALSE' end;

  dbms_output.put_line('Course: ' || v_course_name);
  dbms_output.put_line('Credits: ' || v_credits);
  dbms_output.put_line('Semester Start: ' || to_char(v_sem_start, 'DD-MON-YY'));
  dbms_output.put_line('Heavy Course: ' || v_heavy_text);
end;
/


-- ===========================================
-- TASK B2: SELECT INTO with %TYPE
-- Student: RUGEMA Bill Gates | ID: 28293
-- ===========================================
declare
  v_course_name  courses.course_name%type;
  v_instructor   courses.instructor%type;
  v_credits      courses.credits%type;
  v_max_students courses.max_students%type;
begin
  select course_name, instructor, credits, max_students
  into   v_course_name, v_instructor, v_credits, v_max_students
  from   courses
  where  course_id = 110;

  dbms_output.put_line('Course: ' || v_course_name);
  dbms_output.put_line('Instructor: ' || v_instructor);
  dbms_output.put_line('Credits: ' || v_credits);
  dbms_output.put_line('Max Students: ' || v_max_students);

  if v_max_students <= 25 then
    dbms_output.put_line('Limited seats available!');
  end if;
end;
/


-- ===========================================
-- TASK B3: %ROWTYPE
-- Student: RUGEMA Bill Gates | ID: 28293
-- ===========================================
declare
  v_emp           employees%rowtype;
  v_years_worked  number;
begin
  select * into v_emp from employees where employee_id = 22;

  v_years_worked := trunc(months_between(sysdate, v_emp.hire_date) / 12);

  dbms_output.put_line('Name: ' || v_emp.first_name || ' ' || v_emp.last_name);
  dbms_output.put_line('Department: ' || v_emp.department);
  dbms_output.put_line('Salary: ' || v_emp.salary);
  dbms_output.put_line('Hire Year: ' || extract(year from v_emp.hire_date));
  dbms_output.put_line('Years Worked: ' || v_years_worked);
end;
/


-- ===========================================
-- TASK C1: Employee Commission Checker
-- Student: RUGEMA Bill Gates | ID: 28293
-- ===========================================
declare
  v_emp             employees%rowtype;
  v_total_earnings  number;
begin
  select * into v_emp from employees where employee_id = 1;

  if v_emp.commission_pct is not null and v_emp.salary > 80000 then
    dbms_output.put_line('High-value manager with commission');
  elsif v_emp.commission_pct is not null and v_emp.salary <= 80000 then
    dbms_output.put_line('Manager with commission, standard tier');
  elsif v_emp.commission_pct is null and v_emp.salary > 90000 then
    dbms_output.put_line('Senior employee, consider adding a commission incentive');
  else
    dbms_output.put_line('Standard employee profile');
  end if;

  v_total_earnings := v_emp.salary + (v_emp.salary * nvl(v_emp.commission_pct, 0));
  dbms_output.put_line('Total Potential Earnings: ' || v_total_earnings);
end;
/


-- ===========================================
-- TASK C2: Course Availability Check
-- Student: RUGEMA Bill Gates | ID: 28293
-- ===========================================
declare
  v_course    courses%rowtype;
  v_enrolled  number;
  v_status    varchar2(50);
begin
  select * into v_course from courses where course_id = 103;

  select count(*) into v_enrolled
  from   enrollments
  where  course_id = 103;

  if v_enrolled < v_course.max_students * 0.5 then
    v_status := 'Open, plenty of seats available';
  elsif v_enrolled <= v_course.max_students * 0.8 then
    v_status := 'Filling up, limited seats';
  elsif v_enrolled < v_course.max_students then
    v_status := 'Almost full, enroll soon';
  else
    v_status := 'FULL, enrollment closed';
  end if;

  dbms_output.put_line('Course: ' || v_course.course_name);
  dbms_output.put_line('Max Capacity: ' || v_course.max_students);
  dbms_output.put_line('Current Enrollment: ' || v_enrolled);
  dbms_output.put_line('Status: ' || v_status);
end;
/


-- ===========================================
-- TASK C3: Student Age Check
-- Student: RUGEMA Bill Gates | ID: 28293
-- ===========================================
declare
  v_student  students%rowtype;
  v_age      number;
begin
  select * into v_student from students where student_id = 1020;

  v_age := trunc(months_between(sysdate, v_student.date_of_birth) / 12);

  if v_age < 18 then
    dbms_output.put_line('Minor student, parental consent required');
  elsif v_age <= 25 then
    dbms_output.put_line('Traditional student age');
  else
    dbms_output.put_line('Mature student, eligible for the evening program');
  end if;

  if extract(year from v_student.enrollment_date) = 2023 then
    dbms_output.put_line('First-year cohort (2023)');
  else
    dbms_output.put_line('Joined in ' || extract(year from v_student.enrollment_date));
  end if;
end;
/


-- ===========================================
-- TASK D1: Score to Grade Conversion
-- Student: RUGEMA Bill Gates | ID: 28293
-- ===========================================
declare
  v_score           enrollments.score%type;
  v_stored_grade    enrollments.grade%type;
  v_computed_grade  varchar2(20);
begin
  select score, grade into v_score, v_stored_grade
  from   enrollments
  where  enrollment_id = 5;

  v_computed_grade :=
    case
      when v_score is null  then 'Not yet graded'
      when v_score >= 90    then 'A'
      when v_score >= 80    then 'B'
      when v_score >= 70    then 'C'
      when v_score >= 60    then 'D'
      else 'F'
    end;

  dbms_output.put_line('Score: ' || v_score);
  dbms_output.put_line('Stored Grade: ' || v_stored_grade);
  dbms_output.put_line('Computed Grade: ' || v_computed_grade);

  if v_computed_grade = v_stored_grade then
    dbms_output.put_line('Grade match: YES');
  else
    dbms_output.put_line('Grade match: NO (stored ' || v_stored_grade || ', computed ' || v_computed_grade || ')');
  end if;
end;
/


-- ===========================================
-- TASK D2: Department Building Codes
-- Student: RUGEMA Bill Gates | ID: 28293
-- ===========================================
declare
  v_dept            departments%rowtype;
  v_building_code   varchar2(30);
  v_budget_status   varchar2(30);
begin
  select * into v_dept from departments where department_name = 'Computer Science';

  v_building_code :=
    case v_dept.department_name
      when 'Computer Science' then 'BLD-CS | ICT Wing'
      when 'Mathematics'      then 'BLD-MT | Science Wing'
      when 'Business'         then 'BLD-BS | Commerce Wing'
      when 'Engineering'      then 'BLD-EN | Technical Wing'
      when 'Psychology'       then 'BLD-PS | Humanities Wing'
      else 'BLD-GN | General Wing'
    end;

  v_budget_status :=
    case
      when v_dept.budget > 600000  then 'Well Funded'
      when v_dept.budget >= 400000 then 'Adequately Funded'
      else 'Underfunded'
    end;

  dbms_output.put_line('Department: ' || v_dept.department_name);
  dbms_output.put_line('Building Code: ' || v_building_code);
  dbms_output.put_line('Budget Status: ' || v_budget_status);
end;
/


-- ===========================================
-- TASK D3: Job Title Rank
-- Student: RUGEMA Bill Gates | ID: 28293
-- ===========================================
declare
  v_emp         employees%rowtype;
  v_rank_num    number;
  v_rank_title  varchar2(30);
begin
  select * into v_emp from employees where employee_id = 14;

  case
    when v_emp.job_title = 'Full Professor' then
      v_rank_num := 1; v_rank_title := 'Senior Academic';
    when v_emp.job_title = 'Associate Professor' then
      v_rank_num := 2; v_rank_title := 'Mid Academic';
    when v_emp.job_title = 'Assistant Professor' then
      v_rank_num := 3; v_rank_title := 'Junior Academic';
    when instr(v_emp.job_title, 'Developer') > 0 or instr(v_emp.job_title, 'Engineer') > 0 then
      v_rank_num := 4; v_rank_title := 'Technical Staff';
    when instr(v_emp.job_title, 'Admin') > 0 or instr(v_emp.job_title, 'Coordinator') > 0 then
      v_rank_num := 5; v_rank_title := 'Administrative Staff';
    else
      v_rank_num := 6; v_rank_title := 'General Staff';
  end case;

  dbms_output.put_line('Name: ' || v_emp.first_name || ' ' || v_emp.last_name);
  dbms_output.put_line('Job Title: ' || v_emp.job_title);
  dbms_output.put_line('Rank: ' || v_rank_num || ' - ' || v_rank_title);
  dbms_output.put_line('Salary: ' || v_emp.salary);

  if v_rank_num <= 2 and v_emp.salary < 100000 then
    dbms_output.put_line('Promotion eligible');
  else
    dbms_output.put_line('Not eligible for promotion yet');
  end if;
end;
/


-- ===========================================
-- TASK E1: Tuition Fee Calculator (basic LOOP)
-- Student: RUGEMA Bill Gates | ID: 28293
-- ===========================================
declare
  v_course_id            courses.course_id%type := 101;
  v_course_name          courses.course_name%type;
  v_credits              courses.credits%type;
  v_total_credits        number := 0;
  v_total_tuition        number := 0;
  c_tuition_per_credit   constant number := 150000;
begin
  loop
    -- assumes course_ids run from 101 upward with no gaps; bail out cleanly
    -- if one is missing instead of raising an unhandled exception
    begin
      select course_name, credits into v_course_name, v_credits
      from   courses
      where  course_id = v_course_id;
    exception
      when no_data_found then
        exit;
    end;

    v_total_credits := v_total_credits + v_credits;
    v_total_tuition  := v_total_tuition + (v_credits * c_tuition_per_credit);

    dbms_output.put_line('Added: ' || v_course_name || ' (' || v_credits || ') | Total: ' ||
                          v_total_credits || ' credits | RWF ' || to_char(v_total_tuition, '999,999,999'));

    exit when v_total_credits >= 15;
    v_course_id := v_course_id + 1;
  end loop;

  dbms_output.put_line('Final Total: ' || v_total_credits || ' credits | RWF ' || to_char(v_total_tuition, '999,999,999'));
  dbms_output.put_line('Average Cost per Credit: RWF ' || to_char(round(v_total_tuition / v_total_credits), '999,999'));
end;
/


-- ===========================================
-- TASK E2: Department Salary Report (WHILE loop)
-- Student: RUGEMA Bill Gates | ID: 28293
-- ===========================================
declare
  cursor c_emp is
    select * from employees where department = 'Computer Science';
  v_emp                 c_emp%rowtype;
  v_total_employees     number := 0;
  v_total_salary        number := 0;
  v_high_earners        number := 0;
  v_low_earners         number := 0;
  v_highest_paid_name   varchar2(100);
  v_highest_salary      number := 0;
begin
  open c_emp;
  fetch c_emp into v_emp;

  while c_emp%found loop
    v_total_employees := v_total_employees + 1;
    v_total_salary     := v_total_salary + v_emp.salary;

    if v_emp.salary > 75000 then
      v_high_earners := v_high_earners + 1;
    elsif v_emp.salary < 65000 then
      v_low_earners := v_low_earners + 1;
    end if;

    if v_emp.salary > v_highest_salary then
      v_highest_salary    := v_emp.salary;
      v_highest_paid_name := v_emp.first_name || ' ' || v_emp.last_name;
    end if;

    fetch c_emp into v_emp;
  end loop;
  close c_emp;

  dbms_output.put_line('===== Computer Science Salary Report =====');
  dbms_output.put_line('Total Employees: ' || v_total_employees);
  dbms_output.put_line('Total Salary Bill: RWF ' || to_char(v_total_salary, '999,999,999'));
  dbms_output.put_line('Average Salary: RWF ' || to_char(round(v_total_salary / v_total_employees, 2), '999,999,999.99'));
  dbms_output.put_line('High Earners (>75k): ' || v_high_earners);
  dbms_output.put_line('Low Earners (<65k): ' || v_low_earners);
  dbms_output.put_line('Highest Paid: ' || v_highest_paid_name || ' - RWF ' || to_char(v_highest_salary, '999,999,999'));
  dbms_output.put_line('==========================================');
end;
/


-- ===========================================
-- TASK E3: Academic Performance Table (FOR loop)
-- Student: RUGEMA Bill Gates | ID: 28293
-- ===========================================
declare
  v_first_name      students.first_name%type;
  v_last_name       students.last_name%type;
  v_gpa             students.gpa%type;
  v_enroll_count    number;
  v_perf_label      varchar2(30);
  v_load_label      varchar2(30);
  v_count_summa     number := 0;
  v_count_magna     number := 0;
  v_count_cum       number := 0;
  v_count_sat       number := 0;
  v_count_prob      number := 0;
  v_students_shown  number := 0;
begin
  for v_id in 1001..1010 loop
    begin
      select first_name, last_name, gpa
      into   v_first_name, v_last_name, v_gpa
      from   students
      where  student_id = v_id;
    exception
      when no_data_found then
        continue; -- skip ids that don't exist and move to the next one
    end;

    select count(*) into v_enroll_count
    from   enrollments
    where  student_id = v_id;

    v_perf_label :=
      case
        when v_gpa >= 3.9 then 'Summa Cum Laude'
        when v_gpa >= 3.7 then 'Magna Cum Laude'
        when v_gpa >= 3.5 then 'Cum Laude'
        when v_gpa >= 3.0 then 'Satisfactory'
        else 'Probation'
      end;

    v_load_label :=
      case
        when v_enroll_count <= 1 then 'Under-enrolled'
        when v_enroll_count <= 3 then 'Normal Load'
        else 'Full Load'
      end;

    dbms_output.put_line('ID:' || v_id || ' | ' || v_first_name || ' ' || v_last_name ||
                          ' | GPA:' || v_gpa || ' | ' || v_perf_label || ' | ' || v_load_label);

    v_students_shown := v_students_shown + 1;

    case v_perf_label
      when 'Summa Cum Laude' then v_count_summa := v_count_summa + 1;
      when 'Magna Cum Laude' then v_count_magna := v_count_magna + 1;
      when 'Cum Laude'       then v_count_cum   := v_count_cum + 1;
      when 'Satisfactory'    then v_count_sat   := v_count_sat + 1;
      when 'Probation'       then v_count_prob  := v_count_prob + 1;
    end case;
  end loop;

  dbms_output.put_line('Students Printed: ' || v_students_shown);
  dbms_output.put_line('Summa Cum Laude: ' || v_count_summa);
  dbms_output.put_line('Magna Cum Laude: ' || v_count_magna);
  dbms_output.put_line('Cum Laude: ' || v_count_cum);
  dbms_output.put_line('Satisfactory: ' || v_count_sat);
  dbms_output.put_line('Probation: ' || v_count_prob);
end;
/


-- ===========================================
-- TASK F1: Employee Profile Report (combined)
-- Student: RUGEMA Bill Gates | ID: 28293
-- ===========================================
declare
  v_emp                      employees%rowtype;
  v_years_service            number;
  v_service_status           varchar2(20);
  v_pay_grade                number;
  v_raise_status              varchar2(30);
  v_proposed_salary           number;
  v_colleague_count           number := 0;
  v_dept_highest_salary       number := 0;
  v_colleagues_earning_more   number := 0;
begin
  select * into v_emp from employees where employee_id = 5;

  v_years_service := months_between(sysdate, v_emp.hire_date) / 12;

  if v_years_service < 2 then
    v_service_status := 'Probationary';
  elsif v_years_service <= 5 then
    v_service_status := 'Confirmed';
  else
    v_service_status := 'Senior Staff';
  end if;

  -- pay grade bands I picked for this report:
  -- grade 1: below 50,000 | grade 2: 50,000-69,999 | grade 3: 70,000-89,999
  -- grade 4: 90,000-109,999 | grade 5: 110,000 and up
  v_pay_grade :=
    case
      when v_emp.salary < 50000  then 1
      when v_emp.salary < 70000  then 2
      when v_emp.salary < 90000  then 3
      when v_emp.salary < 110000 then 4
      else 5
    end;

  if v_years_service > 3 and v_emp.salary < 85000 then
    v_raise_status    := 'Raise recommended';
    v_proposed_salary := v_emp.salary * 1.10;
  else
    v_raise_status    := 'No raise due';
    v_proposed_salary := v_emp.salary;
  end if;

  for c_rec in (select * from employees
                where department = v_emp.department
                and employee_id != v_emp.employee_id) loop
    v_colleague_count := v_colleague_count + 1;

    if c_rec.salary > v_dept_highest_salary then
      v_dept_highest_salary := c_rec.salary;
    end if;

    if c_rec.salary > v_emp.salary then
      v_colleagues_earning_more := v_colleagues_earning_more + 1;
    end if;
  end loop;

  -- Tom himself might be the top earner in the department
  if v_emp.salary > v_dept_highest_salary then
    v_dept_highest_salary := v_emp.salary;
  end if;

  dbms_output.put_line('========================================');
  dbms_output.put_line(' EMPLOYEE PROFILE REPORT');
  dbms_output.put_line(' AUCA Staff Records System');
  dbms_output.put_line('========================================');
  dbms_output.put_line('Employee: ' || v_emp.first_name || ' ' || v_emp.last_name || ' (ID: ' || v_emp.employee_id || ')');
  dbms_output.put_line('Department: ' || v_emp.department);
  dbms_output.put_line('Job Title: ' || v_emp.job_title);
  dbms_output.put_line('Hire Date: ' || to_char(v_emp.hire_date, 'DD-MON-YY') || ' | Years of Service: ' || round(v_years_service, 1));
  dbms_output.put_line('Service Status: ' || v_service_status);
  dbms_output.put_line('----------------------------------------');
  dbms_output.put_line('Salary: RWF ' || to_char(v_emp.salary, '999,999') || ' | Pay Grade: ' || v_pay_grade);
  dbms_output.put_line('Raise Status: ' || v_raise_status);
  dbms_output.put_line('Proposed Salary: RWF ' || to_char(v_proposed_salary, '999,999'));
  dbms_output.put_line('----------------------------------------');
  dbms_output.put_line('Dept. Colleagues: ' || v_colleague_count);
  dbms_output.put_line('Dept. Highest Salary: RWF ' || to_char(v_dept_highest_salary, '999,999'));
  dbms_output.put_line('Colleagues Earning More: ' || v_colleagues_earning_more);
  dbms_output.put_line('========================================');
end;
/


-- ===========================================
-- TASK G1: Same report, plain SQL
-- Student: RUGEMA Bill Gates | ID: 28293
-- ===========================================

-- summary figures
select count(*) as total_employees,
       sum(salary) as total_salary_bill,
       round(avg(salary), 2) as average_salary,
       sum(case when salary > 75000 then 1 else 0 end) as high_earners,
       sum(case when salary < 65000 then 1 else 0 end) as low_earners,
       max(salary) as highest_salary
from   employees
where  department = 'Computer Science';

-- name of the highest-paid employee (needs its own query since the row
-- holding that name doesn't line up with the aggregate query above)
select first_name || ' ' || last_name as highest_paid_name, salary
from   employees
where  department = 'Computer Science'
and    salary = (select max(salary) from employees where department = 'Computer Science');
