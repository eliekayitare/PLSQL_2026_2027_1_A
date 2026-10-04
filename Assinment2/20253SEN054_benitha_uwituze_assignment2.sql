set serveroutput on

-- Section A

-- ===========================================
-- TASK A1: SQL Recap (Department Reports)
-- Student: Benitha Uwituze Rutagengwa | ID: 20253SEN054
-- ===========================================
-- A1 (a)
-- left join keeps depts with no emps, and the subquery counts courses separately
select d.department_name,
       d.location,
       count(e.employee_id) as num_employees,
       nvl(sum(e.salary), 0) as total_salary,
       nvl(round(avg(e.salary), 2), 0) as avg_salary,
       (select count(*) from courses c where c.department = d.department_name) as num_courses
from departments d
left join employees e on e.department = d.department_name
group by d.department_name, d.location
order by total_salary desc;

-- A1 (b)
-- having filters the groups where salary bill is more than the budget
select d.department_name,
       d.budget,
       sum(e.salary) as total_salary,
       sum(e.salary) - d.budget as over_budget
from departments d
join employees e on e.department = d.department_name
group by d.department_name, d.budget
having sum(e.salary) > d.budget;


-- Section B

-- ===========================================
-- TASK B1: Variables and DBMS_OUTPUT
-- Student: Benitha Uwituze Rutagengwa | ID: 20253SEN054
-- ===========================================
declare
  -- the 4 vars from the task
  v_course_name varchar2(100) := 'Database Management Systems';
  v_credits number(1) := 4;
  v_sem_start date := date '2024-09-01';
  v_heavy boolean;
  v_heavy_text varchar2(5);
begin
  -- heavy is true when credits are 3 or more
  v_heavy := v_credits >= 3;

  -- boolean cant print so i turn it into text first
  if v_heavy then
    v_heavy_text := 'TRUE';
  else
    v_heavy_text := 'FALSE';
  end if;

  dbms_output.put_line('Course: ' || v_course_name);
  dbms_output.put_line('Credits: ' || v_credits);
  dbms_output.put_line('Semester Start: ' || to_char(v_sem_start, 'DD-MON-YY'));
  dbms_output.put_line('Heavy Course: ' || v_heavy_text);
end;
/

-- ===========================================
-- TASK B2: SELECT INTO with %TYPE
-- Student: Benitha Uwituze Rutagengwa | ID: 20253SEN054
-- ===========================================
declare
  -- %type so the vars copy the column types
  v_name courses.course_name%type;
  v_instructor courses.instructor%type;
  v_credits courses.credits%type;
  v_max courses.max_students%type;
begin
  -- getting the row of course 110 into the vars
  select course_name, instructor, credits, max_students
  into v_name, v_instructor, v_credits, v_max
  from courses
  where course_id = 110;

  dbms_output.put_line('Course: ' || v_name);
  dbms_output.put_line('Instructor: ' || v_instructor);
  dbms_output.put_line('Credits: ' || v_credits);
  dbms_output.put_line('Max Students: ' || v_max);

  -- warning when seats are 25 or less
  if v_max <= 25 then
    dbms_output.put_line('Limited seats available!');
  end if;
end;
/

-- ===========================================
-- TASK B3: %ROWTYPE and Years of Service
-- Student: Benitha Uwituze Rutagengwa | ID: 20253SEN054
-- ===========================================
declare
  -- one var that holds the whole employee row
  v_emp employees%rowtype;
  v_years number;
begin
  select * into v_emp from employees where employee_id = 22;

  -- complete years = months between divided by 12 then cut the decimals
  v_years := trunc(months_between(sysdate, v_emp.hire_date) / 12);

  dbms_output.put_line('Name: ' || v_emp.first_name || ' ' || v_emp.last_name);
  dbms_output.put_line('Department: ' || v_emp.department);
  dbms_output.put_line('Salary: ' || v_emp.salary);
  dbms_output.put_line('Hire Year: ' || extract(year from v_emp.hire_date));
  dbms_output.put_line('Complete Years Worked: ' || v_years);
end;
/


-- Section C

-- ===========================================
-- TASK C1: Employee Commission Checker
-- Student: Benitha Uwituze Rutagengwa | ID: 20253SEN054
-- ===========================================
declare
  v_emp employees%rowtype;
  v_total number;
begin
  select * into v_emp from employees where employee_id = 1;

  -- only one message prints because of the elsif chain
  if v_emp.commission_pct is not null and v_emp.salary > 80000 then
    dbms_output.put_line('High-value manager with commission');
  elsif v_emp.commission_pct is not null and v_emp.salary <= 80000 then
    dbms_output.put_line('Manager with commission, standard tier');
  elsif v_emp.commission_pct is null and v_emp.salary > 90000 then
    dbms_output.put_line('Senior employee, consider adding a commission incentive');
  else
    dbms_output.put_line('Standard employee profile');
  end if;

  -- nvl makes null commission become 0
  v_total := v_emp.salary + (v_emp.salary * nvl(v_emp.commission_pct, 0));
  dbms_output.put_line('Total potential earnings: ' || v_total);
end;
/

-- ===========================================
-- TASK C2: Course Availability Check
-- Student: Benitha Uwituze Rutagengwa | ID: 20253SEN054
-- ===========================================
declare
  v_name courses.course_name%type;
  v_max courses.max_students%type;
  v_enrolled number;
  v_status varchar2(50);
begin
  select course_name, max_students into v_name, v_max
  from courses
  where course_id = 103;

  -- counting the students in this course
  select count(*) into v_enrolled
  from enrollments
  where course_id = 103;

  -- checking from the smallest range to the biggest
  if v_enrolled < v_max * 0.5 then
    v_status := 'Open, plenty of seats available';
  elsif v_enrolled <= v_max * 0.8 then
    v_status := 'Filling up, limited seats';
  elsif v_enrolled < v_max then
    v_status := 'Almost full, enroll soon';
  else
    v_status := 'FULL, enrollment closed';
  end if;

  dbms_output.put_line('Course: ' || v_name);
  dbms_output.put_line('Maximum Capacity: ' || v_max);
  dbms_output.put_line('Current Enrollment: ' || v_enrolled);
  dbms_output.put_line('Status: ' || v_status);
end;
/

-- ===========================================
-- TASK C3: Student Age Check
-- Student: Benitha Uwituze Rutagengwa | ID: 20253SEN054
-- ===========================================
declare
  v_stu students%rowtype;
  v_age number;
begin
  select * into v_stu from students where student_id = 1020;

  -- age in whole years
  v_age := trunc(months_between(sysdate, v_stu.date_of_birth) / 12);

  dbms_output.put_line('Student: ' || v_stu.first_name || ' ' || v_stu.last_name);
  dbms_output.put_line('Age: ' || v_age);

  if v_age < 18 then
    dbms_output.put_line('Minor student, parental consent required');
  elsif v_age <= 25 then
    dbms_output.put_line('Traditional student age');
  else
    dbms_output.put_line('Mature student, eligible for the evening program');
  end if;

  -- separate if for the cohort note
  if extract(year from v_stu.enrollment_date) = 2023 then
    dbms_output.put_line('First-year cohort (2023)');
  else
    dbms_output.put_line('Joined in ' || extract(year from v_stu.enrollment_date));
  end if;
end;
/


-- Section D

-- ===========================================
-- TASK D1: Score to Grade Conversion
-- Student: Benitha Uwituze Rutagengwa | ID: 20253SEN054
-- ===========================================
declare
  v_score enrollments.score%type;
  v_stored enrollments.grade%type;
  v_computed varchar2(20);
begin
  select score, grade into v_score, v_stored
  from enrollments
  where enrollment_id = 5;

  -- searched case, null check goes first
  case
    when v_score is null then v_computed := 'Not yet graded';
    when v_score >= 90 then v_computed := 'A';
    when v_score >= 80 then v_computed := 'B';
    when v_score >= 70 then v_computed := 'C';
    when v_score >= 60 then v_computed := 'D';
    else v_computed := 'F';
  end case;

  dbms_output.put_line('Score: ' || v_score);
  dbms_output.put_line('Computed grade: ' || v_computed);

  -- comparing the stored grade with my computed one
  if v_stored = v_computed then
    dbms_output.put_line('Grade match: YES');
  else
    dbms_output.put_line('Grade match: NO (stored ' || v_stored || ', computed ' || v_computed || ')');
  end if;
end;
/

-- ===========================================
-- TASK D2: Department Building Codes
-- Student: Benitha Uwituze Rutagengwa | ID: 20253SEN054
-- ===========================================
declare
  v_dept departments%rowtype;
  v_code varchar2(50);
begin
  select * into v_dept from departments where department_name = 'Computer Science';

  -- simple case because im only checking one column for exact values
  case v_dept.department_name
    when 'Computer Science' then v_code := 'BLD-CS | ICT Wing';
    when 'Mathematics' then v_code := 'BLD-MT | Science Wing';
    when 'Business' then v_code := 'BLD-BS | Commerce Wing';
    when 'Engineering' then v_code := 'BLD-EN | Technical Wing';
    when 'Psychology' then v_code := 'BLD-PS | Humanities Wing';
    else v_code := 'BLD-GN | General Wing';
  end case;

  dbms_output.put_line('Department: ' || v_dept.department_name);
  dbms_output.put_line('Building Code: ' || v_code);

  -- case expression inside the put_line for the budget status
  dbms_output.put_line('Budget Status: ' ||
    case
      when v_dept.budget > 600000 then 'Well Funded'
      when v_dept.budget >= 400000 then 'Adequately Funded'
      else 'Underfunded'
    end);
end;
/

-- ===========================================
-- TASK D3: Job Title Rank
-- Student: Benitha Uwituze Rutagengwa | ID: 20253SEN054
-- ===========================================
declare
  v_emp employees%rowtype;
  v_rank number;
  v_rank_title varchar2(30);
begin
  select * into v_emp from employees where employee_id = 14;

  -- searched case on job title, like is used for the "contains" ones
  case
    when v_emp.job_title = 'Full Professor' then
      v_rank := 1;
      v_rank_title := 'Senior Academic';
    when v_emp.job_title = 'Associate Professor' then
      v_rank := 2;
      v_rank_title := 'Mid Academic';
    when v_emp.job_title = 'Assistant Professor' then
      v_rank := 3;
      v_rank_title := 'Junior Academic';
    when v_emp.job_title like '%Developer%' or v_emp.job_title like '%Engineer%' then
      v_rank := 4;
      v_rank_title := 'Technical Staff';
    when v_emp.job_title like '%Admin%' or v_emp.job_title like '%Coordinator%' then
      v_rank := 5;
      v_rank_title := 'Administrative Staff';
    else
      v_rank := 6;
      v_rank_title := 'General Staff';
  end case;

  dbms_output.put_line('Employee: ' || v_emp.first_name || ' ' || v_emp.last_name);
  dbms_output.put_line('Job Title: ' || v_emp.job_title);
  dbms_output.put_line('Rank: ' || v_rank || ' (' || v_rank_title || ')');
  dbms_output.put_line('Salary: ' || v_emp.salary);

  -- rank 2 or better means 1 or 2
  if v_rank <= 2 and v_emp.salary < 100000 then
    dbms_output.put_line('Promotion eligible');
  else
    dbms_output.put_line('Not eligible for promotion yet');
  end if;
end;
/


-- Section E

-- ===========================================
-- TASK E1: Basic LOOP: Tuition Fee Calculator
-- Student: Benitha Uwituze Rutagengwa | ID: 20253SEN054
-- ===========================================
declare
  v_rate constant number := 150000;
  v_id courses.course_id%type := 101;
  v_name courses.course_name%type;
  v_credits courses.credits%type;
  v_total_credits number := 0;
  v_total_fee number := 0;
begin
  -- basic loop, keeps adding courses till credits reach 15
  loop
    select course_name, credits into v_name, v_credits
    from courses
    where course_id = v_id;

    v_total_credits := v_total_credits + v_credits;
    v_total_fee := v_total_credits * v_rate;

    dbms_output.put_line('Added: ' || v_name || ' (' || v_credits || ') | Total: '
      || v_total_credits || ' credits | RWF ' || to_char(v_total_fee, 'fm999,999,999'));

    -- move to next course id
    v_id := v_id + 1;

    exit when v_total_credits >= 15;
  end loop;

  dbms_output.put_line('Final total: ' || v_total_credits || ' credits | RWF ' || to_char(v_total_fee, 'fm999,999,999'));
  dbms_output.put_line('Average cost per credit: RWF ' || to_char(v_total_fee / v_total_credits, 'fm999,999,999'));
end;
/

-- ===========================================
-- TASK E2: WHILE Loop: Department Salary Report
-- Student: Benitha Uwituze Rutagengwa | ID: 20253SEN054
-- ===========================================
declare
  -- cursor gets all the cs employees
  cursor c_cs is
    select first_name, last_name, salary
    from employees
    where department = 'Computer Science';

  v_first employees.first_name%type;
  v_last employees.last_name%type;
  v_salary employees.salary%type;

  v_count number := 0;
  v_total number := 0;
  v_high number := 0;
  v_low number := 0;
  v_top_name varchar2(100);
  v_top_salary employees.salary%type := 0;
begin
  open c_cs;
  fetch c_cs into v_first, v_last, v_salary;

  -- while loop runs as long as the fetch found a row
  while c_cs%found loop
    v_count := v_count + 1;
    v_total := v_total + v_salary;

    if v_salary > 75000 then
      v_high := v_high + 1;
    end if;

    if v_salary < 65000 then
      v_low := v_low + 1;
    end if;

    -- keeping the highest paid so far
    if v_salary > v_top_salary then
      v_top_salary := v_salary;
      v_top_name := v_first || ' ' || v_last;
    end if;

    -- fetch the next row at the end or the loop never ends
    fetch c_cs into v_first, v_last, v_salary;
  end loop;
  close c_cs;

  dbms_output.put_line('===== Computer Science Salary Report =====');
  dbms_output.put_line('Total Employees: ' || v_count);
  dbms_output.put_line('Total Salary Bill: RWF ' || to_char(v_total, 'fm999,999,999'));
  dbms_output.put_line('Average Salary: RWF ' || to_char(round(v_total / v_count, 2), 'fm999,999,990.00'));
  dbms_output.put_line('High Earners (>75k): ' || v_high);
  dbms_output.put_line('Low Earners (<65k): ' || v_low);
  dbms_output.put_line('Highest Paid: ' || v_top_name || ' - RWF ' || to_char(v_top_salary, 'fm999,999,999'));
  dbms_output.put_line('==========================================');
end;
/

-- ===========================================
-- TASK E3: FOR Loop: Academic Performance Table
-- Student: Benitha Uwituze Rutagengwa | ID: 20253SEN054
-- ===========================================
declare
  v_first students.first_name%type;
  v_last students.last_name%type;
  v_gpa students.gpa%type;
  v_enr number;
  v_perf varchar2(30);
  v_load varchar2(30);

  -- counters for the summary
  v_printed number := 0;
  v_summa number := 0;
  v_magna number := 0;
  v_cum number := 0;
  v_sat number := 0;
  v_prob number := 0;
begin
  -- numeric for loop from 1001 to 1010
  for v_id in 1001..1010 loop
    select first_name, last_name, gpa into v_first, v_last, v_gpa
    from students
    where student_id = v_id;

    select count(*) into v_enr
    from enrollments
    where student_id = v_id;

    -- performance label and the count of each one
    case
      when v_gpa >= 3.9 then
        v_perf := 'Summa Cum Laude';
        v_summa := v_summa + 1;
      when v_gpa >= 3.7 then
        v_perf := 'Magna Cum Laude';
        v_magna := v_magna + 1;
      when v_gpa >= 3.5 then
        v_perf := 'Cum Laude';
        v_cum := v_cum + 1;
      when v_gpa >= 3.0 then
        v_perf := 'Satisfactory';
        v_sat := v_sat + 1;
      else
        v_perf := 'Probation';
        v_prob := v_prob + 1;
    end case;

    -- course load label
    case
      when v_enr <= 1 then v_load := 'Under-enrolled';
      when v_enr <= 3 then v_load := 'Normal Load';
      else v_load := 'Full Load';
    end case;

    dbms_output.put_line('ID:' || v_id || ' | ' || v_first || ' ' || v_last
      || ' | GPA:' || to_char(v_gpa, 'fm0.0') || ' | ' || v_perf || ' | ' || v_load);

    v_printed := v_printed + 1;
  end loop;

  dbms_output.put_line('Students printed: ' || v_printed);
  dbms_output.put_line('Summa Cum Laude: ' || v_summa);
  dbms_output.put_line('Magna Cum Laude: ' || v_magna);
  dbms_output.put_line('Cum Laude: ' || v_cum);
  dbms_output.put_line('Satisfactory: ' || v_sat);
  dbms_output.put_line('Probation: ' || v_prob);
end;
/


-- Section F

-- ===========================================
-- TASK F1: Combined Challenge: Employee Profile Report
-- Student: Benitha Uwituze Rutagengwa | ID: 20253SEN054
-- ===========================================
declare
  v_emp employees%rowtype;
  v_years number;
  v_service varchar2(20);
  v_grade number;
  v_raise varchar2(30);
  v_proposed number;

  v_colleagues number := 0;
  v_max_salary employees.salary%type := 0;
  v_earn_more number := 0;
begin
  -- step 1: profile
  select * into v_emp from employees where employee_id = 5;

  v_years := months_between(sysdate, v_emp.hire_date) / 12;

  if v_years < 2 then
    v_service := 'Probationary';
  elsif v_years <= 5 then
    v_service := 'Confirmed';
  else
    v_service := 'Senior Staff';
  end if;

  -- step 2: salary analysis
  -- my pay grade ranges: below 60000 = 1, 60000-69999 = 2, 70000-79999 = 3, 80000-89999 = 4, 90000 and above = 5
  case
    when v_emp.salary < 60000 then v_grade := 1;
    when v_emp.salary < 70000 then v_grade := 2;
    when v_emp.salary < 80000 then v_grade := 3;
    when v_emp.salary < 90000 then v_grade := 4;
    else v_grade := 5;
  end case;

  -- raise only if more than 3 years and salary under 85000
  if v_years > 3 and v_emp.salary < 85000 then
    v_raise := 'Raise recommended';
    v_proposed := v_emp.salary * 1.10;
  else
    v_raise := 'No raise due';
    v_proposed := v_emp.salary;
  end if;

  -- step 3: dept summary, looping over everyone in tom's dept
  for r in (select employee_id, salary from employees where department = v_emp.department) loop
    -- skip tom when counting colleagues
    if r.employee_id <> v_emp.employee_id then
      v_colleagues := v_colleagues + 1;

      if r.salary > v_emp.salary then
        v_earn_more := v_earn_more + 1;
      end if;
    end if;

    if r.salary > v_max_salary then
      v_max_salary := r.salary;
    end if;
  end loop;

  -- step 4: report
  dbms_output.put_line('========================================');
  dbms_output.put_line('        EMPLOYEE PROFILE REPORT');
  dbms_output.put_line('        AUCA Staff Records System');
  dbms_output.put_line('========================================');
  dbms_output.put_line('Employee: ' || v_emp.first_name || ' ' || v_emp.last_name || ' (ID: ' || v_emp.employee_id || ')');
  dbms_output.put_line('Department: ' || v_emp.department);
  dbms_output.put_line('Job Title: ' || v_emp.job_title);
  dbms_output.put_line('Hire Date: ' || to_char(v_emp.hire_date, 'DD-MON-YY') || ' | Years of Service: ' || to_char(v_years, 'fm990.0'));
  dbms_output.put_line('Service Status: ' || v_service);
  dbms_output.put_line('----------------------------------------');
  dbms_output.put_line('Salary: RWF ' || to_char(v_emp.salary, 'fm999,999') || ' | Pay Grade: ' || v_grade);
  dbms_output.put_line('Raise Status: ' || v_raise);
  dbms_output.put_line('Proposed Salary: RWF ' || to_char(v_proposed, 'fm999,999'));
  dbms_output.put_line('----------------------------------------');
  dbms_output.put_line('Dept. Colleagues: ' || v_colleagues);
  dbms_output.put_line('Dept. Highest Salary: RWF ' || to_char(v_max_salary, 'fm999,999'));
  dbms_output.put_line('Colleagues Earning More: ' || v_earn_more);
  dbms_output.put_line('========================================');
end;
/


-- Section G

-- ===========================================
-- TASK G1: Plain SQL Version of the E2 Report
-- Student: Benitha Uwituze Rutagengwa | ID: 20253SEN054
-- ===========================================
-- same numbers as E2 but in 1 plain sql query, case inside sum is used to count the earners
select s.total_employees,
       s.total_salary,
       s.avg_salary,
       s.high_earners,
       s.low_earners,
       e.first_name || ' ' || e.last_name as highest_paid,
       e.salary as highest_salary
from (select count(*) as total_employees,
             sum(salary) as total_salary,
             round(avg(salary), 2) as avg_salary,
             sum(case when salary > 75000 then 1 else 0 end) as high_earners,
             sum(case when salary < 65000 then 1 else 0 end) as low_earners
      from employees
      where department = 'Computer Science') s
cross join employees e
where e.department = 'Computer Science'
and e.salary = (select max(salary) from employees where department = 'Computer Science');