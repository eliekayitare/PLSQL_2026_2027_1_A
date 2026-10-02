-- ============================================================
-- Database Development with PL/SQL - Assignment 2
-- PL/SQL Fundamentals (Variables, Conditions and Loops)
-- Student Name: Cedrick Rukundo | ID: 27946
-- ============================================================

-- I turn this on first, otherwise none of my DBMS_OUTPUT lines show up.
set serveroutput on


-- ===========================================
-- TASK A1(a): Department Overview (plain SQL)
-- Student: Cedrick Rukundo | ID: 27946
-- ===========================================
-- I start from DEPARTMENTS so every department shows up, even English,
-- which has no employees. That is why I use a LEFT JOIN to EMPLOYEES.
-- I count e.employee_id and not *, so a department with nobody gets 0 and not 1.
-- SUM and AVG give NULL for English, so I wrap them in NVL to show 0 instead.
-- For the number of courses I use a correlated subquery instead of joining COURSES.
-- If I joined COURSES too, every employee row would be repeated once per course,
-- and my employee counts and salary totals would come out too big.
select d.department_name,
d.location,
count(e.employee_id) as num_employees,
nvl(sum(e.salary), 0) as total_salary_bill,
nvl(round(avg(e.salary), 2), 0) as avg_salary,
(select count(*)
from courses c
where c.department = d.department_name) as num_courses
from departments d
left join employees e on e.department = d.department_name
group by d.department_id, d.department_name, d.location
order by total_salary_bill desc;


-- ===========================================
-- TASK A1(b): Departments Over Budget (plain SQL)
-- Student: Cedrick Rukundo | ID: 27946
-- ===========================================
-- I group the employees by department to get each total salary bill.
-- The condition is on a total, so it has to go in HAVING, because WHERE runs
-- before the grouping and cannot see SUM().
-- A normal JOIN is enough here: a department with no employees has no salary bill,
-- so it can never be over budget anyway.
-- budget is in the SELECT and in HAVING, so it also has to be in GROUP BY.
select d.department_name,
d.budget,
sum(e.salary) as total_salary_bill,
sum(e.salary) - d.budget as amount_over_budget
from departments d
join employees e on e.department = d.department_name
group by d.department_name, d.budget
having sum(e.salary) > d.budget;


-- ===========================================
-- TASK B1: Variables and DBMS_OUTPUT
-- Student: Cedrick Rukundo | ID: 27946
-- ===========================================
-- I declare the four variables with the exact types the task asks for.
-- The course name and credits come straight from the COURSES table (course CS201),
-- and the date is set with a date literal when I declare it.
-- The boolean is TRUE when the credits are 3 or more.
-- DBMS_OUTPUT cannot print a boolean, so I use an IF to print it as text.
declare
v_course_name varchar2(100);
v_credits     number(1);
v_sem_start   date := date '2024-09-01';
v_heavy       boolean;
begin
select course_name, credits
into v_course_name, v_credits
from courses
where course_code = 'CS201';

-- the comparison itself gives TRUE or FALSE, so I store it directly
v_heavy := (v_credits >= 3);

dbms_output.put_line('Course: ' || v_course_name);
dbms_output.put_line('Credits: ' || v_credits);
dbms_output.put_line('Semester Start: ' || to_char(v_sem_start, 'DD-MON-YY'));

if v_heavy then
dbms_output.put_line('Heavy Course: TRUE');
else dbms_output.put_line('Heavy Course: FALSE');
end if;
end;
/


-- ===========================================
-- TASK B2: SELECT INTO with %TYPE
-- Student: Cedrick Rukundo | ID: 27946
-- ===========================================
-- All four variables use %TYPE, so they always match the real column types
-- and I don't have to guess the sizes.
-- SELECT INTO puts the values of course 110 (Machine Learning) into my variables.
-- If the course has 25 seats or fewer, I print an extra warning line.
-- The exception is there in case the course ID does not exist.
declare
v_name    courses.course_name%type;
v_instr   courses.instructor%type;
v_credits courses.credits%type;
v_max     courses.max_students%type;
begin
select course_name, instructor, credits, max_students
into v_name, v_instr, v_credits, v_max
from courses
where course_id = 110;

dbms_output.put_line('Course: ' || v_name);
dbms_output.put_line('Instructor: ' || v_instr);
dbms_output.put_line('Credits: ' || v_credits);
dbms_output.put_line('Max Students: ' || v_max);

if v_max <= 25 then
dbms_output.put_line('Limited seats available!');
end if;
exception
when no_data_found then
dbms_output.put_line('No course found with that ID');
end;
/

-- ===========================================
-- TASK B3: %ROWTYPE
-- Student: Cedrick Rukundo | ID: 27946
-- ===========================================
-- v_emp is declared as employees%ROWTYPE, so it can hold a whole employee row.
-- SELECT * INTO fills it with employee 22 (Amy), and I read each field with a dot,
-- like v_emp.salary.
-- EXTRACT gives me just the year she was hired.
-- For complete years of service I divide the months by 12 and use TRUNC,
-- so a year she has not finished yet is not counted.
declare
v_emp   employees%rowtype;
v_years number;
begin
select *
into v_emp
from employees
where employee_id = 22;

v_years := trunc(months_between(sysdate, v_emp.hire_date) / 12);

dbms_output.put_line('Name: ' || v_emp.first_name || ' ' || v_emp.last_name);
dbms_output.put_line('Department: ' || v_emp.department);
dbms_output.put_line('Salary: ' || v_emp.salary);
dbms_output.put_line('Hire Year: ' || extract(year from v_emp.hire_date));
dbms_output.put_line('Years of Service: ' || v_years);
exception
when no_data_found then
dbms_output.put_line('No employee found with that ID');
end;
/



-- ===========================================
-- TASK C1: Employee Commission Checker (IF / ELSIF / ELSE)
-- Student: Cedrick Rukundo | ID: 27946
-- ===========================================
-- I fetch employee 1 (John Manager) into a %ROWTYPE variable.
-- The IF/ELSIF/ELSE checks the four cases from the task in order, and only the
-- first one that is true runs, so exactly one message is printed.
-- For the earnings I use NVL(commission_pct, 0): without it, a NULL commission
-- would make the whole calculation NULL.
declare
v_emp   employees%rowtype;
v_total number;
begin
select *
into v_emp
from employees
where employee_id = 1;

dbms_output.put_line('Employee: ' || v_emp.first_name || ' ' || v_emp.last_name);

if v_emp.commission_pct is not null and v_emp.salary > 80000 then
dbms_output.put_line('High-value manager with commission');
elsif v_emp.commission_pct is not null and v_emp.salary <= 80000 then
dbms_output.put_line('Manager with commission, standard tier');
elsif v_emp.commission_pct is null and v_emp.salary > 90000 then
dbms_output.put_line('Senior employee, consider adding a commission incentive');
else
dbms_output.put_line('Standard employee profile');
end if;

v_total := v_emp.salary + (v_emp.salary * nvl(v_emp.commission_pct, 0));
dbms_output.put_line('Total potential earnings: ' || v_total);
exception
when no_data_found then
dbms_output.put_line('No employee found with that ID');
end;
/


-- ===========================================
-- TASK C2: Course Availability Check (IF / ELSIF)
-- Student: Cedrick Rukundo | ID: 27946
-- ===========================================
-- First I get the name and capacity of course 103 (PL/SQL Programming),
-- then I count its rows in ENROLLMENTS to know how many students are in it.
-- The IF/ELSIF compares that number with 50% and 80% of the capacity.
-- Because the checks go from smallest to biggest, each ELSIF only needs its upper
-- limit: anything that reaches it has already failed the checks above it.
declare
v_name     courses.course_name%type;
v_max      courses.max_students%type;
v_enrolled number;
v_status   varchar2(50);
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
v_status := 'Open, plenty of seats available';
elsif v_enrolled <= v_max * 0.8 then
v_status := 'Filling up, limited seats';
elsif v_enrolled < v_max then
v_status := 'Almost full, enroll soon';
else
v_status := 'FULL, enrollment closed';
end if;

dbms_output.put_line('Course: ' || v_name);
dbms_output.put_line('Max Capacity: ' || v_max);
dbms_output.put_line('Current Enrollment: ' || v_enrolled);
dbms_output.put_line('Status: ' || v_status);
end;
/


-- ===========================================
-- TASK C3: Student Age Check (IF / ELSIF / ELSE)
-- Student: Cedrick Rukundo | ID: 27946
-- ===========================================
-- I fetch student 1020 (Tom Clark) into a students%ROWTYPE variable.
-- His age is the months since his birthday divided by 12, with TRUNC so only
-- whole years count, exactly as the task says.
-- The first IF/ELSIF/ELSE decides his age group.
-- The second IF is separate on purpose: it checks the year he enrolled,
-- which has nothing to do with his age.
declare
v_stud students%rowtype;
v_age  number;
v_year number;
begin
select *
into v_stud
from students
where student_id = 1020;

v_age  := trunc(months_between(sysdate, v_stud.date_of_birth) / 12);
v_year := extract(year from v_stud.enrollment_date);

dbms_output.put_line('Student: ' || v_stud.first_name || ' ' || v_stud.last_name || ' | Age: ' || v_age);

if v_age < 18 then
dbms_output.put_line('Minor student, parental consent required');
elsif v_age <= 25 then
dbms_output.put_line('Traditional student age');
else
dbms_output.put_line('Mature student, eligible for the evening program');
end if;

if v_year = 2023 then
dbms_output.put_line('First-year cohort (2023)');
else
dbms_output.put_line('Joined in ' || v_year);
end if;
exception
when no_data_found then
dbms_output.put_line('No student found with that ID');
end;
/



-- ===========================================
-- TASK D1: Score to Grade Conversion (searched CASE)
-- Student: Cedrick Rukundo | ID: 27946
-- ===========================================
-- I fetch the score and the stored grade of enrollment 5.
-- The searched CASE checks the NULL score first. If I put it last, a NULL score
-- would fail every comparison and end up in the ELSE as an 'F' by mistake.
-- After that, the ranges go from the top down, so each WHEN only needs its lower limit.
-- Then I compare my computed grade with the grade stored in the table.
declare
v_score    enrollments.score%type;
v_stored   enrollments.grade%type;
v_computed varchar2(20);
begin
select score, grade
into v_score, v_stored
from enrollments
where enrollment_id = 5;

case
when v_score is null then v_computed := 'Not yet graded';
when v_score >= 90 then v_computed := 'A';
when v_score >= 80 then v_computed := 'B';
when v_score >= 70 then v_computed := 'C';
when v_score >= 60 then v_computed := 'D';
else v_computed := 'F';
end case;

dbms_output.put_line('Score: ' || v_score || ' | Stored Grade: ' || v_stored);
dbms_output.put_line('Computed Grade: ' || v_computed);

if v_computed = v_stored then
dbms_output.put_line('Grade match: YES');
else
dbms_output.put_line('Grade match: NO (stored ' || v_stored || ', computed ' || v_computed || ')');
end if;
end;
/


-- ===========================================
-- TASK D2: Department Building Codes (simple CASE + CASE expression)
-- Student: Cedrick Rukundo | ID: 27946
-- ===========================================
-- I fetch the Computer Science row into a departments%ROWTYPE variable.
-- The building code uses a simple CASE: I write department_name once at the top,
-- and each WHEN just gives a value to compare with it.
-- The budget status uses a CASE expression right inside the PUT_LINE.
-- An expression gives back a value instead of running statements, so it can sit
-- in the middle of the text I am printing.
declare
v_dept departments%rowtype;
v_code varchar2(50);
begin
select *
into v_dept
from departments
where department_name = 'Computer Science';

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
dbms_output.put_line('Budget: RWF ' || to_char(v_dept.budget, 'FM9,999,999'));
dbms_output.put_line('Budget Status: ' ||
case
when v_dept.budget > 600000  then 'Well Funded'
when v_dept.budget >= 400000 then 'Adequately Funded'
else 'Underfunded'
end);
end;
/


-- ===========================================
-- TASK D3: Job Title Rank (searched CASE + IF)
-- Student: Cedrick Rukundo | ID: 27946
-- ===========================================
-- I fetch employee 14 (Nina) into a %ROWTYPE variable.
-- The searched CASE sets both the rank number and the rank title in each WHEN.
-- I check the three exact professor titles first, then use LIKE '%...%' for the
-- titles that only need to contain a word such as 'Developer' or 'Admin'.
-- After the CASE, an IF decides if she can be promoted:
-- rank 2 or better (so 1 or 2) and a salary below 100,000.
declare
v_emp employees%rowtype;
v_rank number;
v_rank_title varchar2(30);
begin
select *
into v_emp
from employees
where employee_id = 14;

case
when v_emp.job_title = 'Full Professor' then
v_rank := 1; v_rank_title := 'Senior Academic';
when v_emp.job_title = 'Associate Professor' then
v_rank := 2; v_rank_title := 'Mid Academic';
when v_emp.job_title = 'Assistant Professor' then
v_rank := 3; v_rank_title := 'Junior Academic';
when v_emp.job_title like '%Developer%' or v_emp.job_title like '%Engineer%' then
v_rank := 4; v_rank_title := 'Technical Staff';
when v_emp.job_title like '%Admin%' or v_emp.job_title like '%Coordinator%' then
v_rank := 5; v_rank_title := 'Administrative Staff';
else
v_rank := 6; v_rank_title := 'General Staff';
end case;

dbms_output.put_line('Employee: ' || v_emp.first_name || ' ' || v_emp.last_name);
dbms_output.put_line('Job Title: ' || v_emp.job_title);
dbms_output.put_line('Rank: ' || v_rank || ' (' || v_rank_title || ')');
dbms_output.put_line('Salary: ' || v_emp.salary);

if v_rank <= 2 and v_emp.salary < 100000 then
dbms_output.put_line('Promotion eligible');
else
dbms_output.put_line('Not eligible for promotion yet');
end if;
end;
/


-- ===========================================
-- TASK E1: Basic LOOP - Tuition Fee Calculator
-- Student: Cedrick Rukundo | ID: 27946
-- ===========================================
-- I start at course 101 and use a basic LOOP to add one course at a time.
-- Each time round, I fetch the course, add its credits to my running total,
-- and work out the tuition so far (total credits x RWF 150,000).
-- EXIT WHEN comes after the print line, so the course that takes me to
-- 15 credits or more is still shown before the loop stops.
-- TO_CHAR with 'FM9,999,999' adds the thousands commas, and FM removes
-- the extra space Oracle normally puts in front of the number.
declare
v_rate          number := 150000;
v_id            courses.course_id%type := 101;
v_name          courses.course_name%type;
v_credits       courses.credits%type;
v_total_credits number := 0;
v_total_tuition number := 0;
begin
loop
select course_name, credits
into v_name, v_credits
from courses
where course_id = v_id;

v_total_credits := v_total_credits + v_credits;
v_total_tuition := v_total_credits * v_rate;

dbms_output.put_line('Added: ' || v_name || ' (' || v_credits || ') | Total: ' ||
v_total_credits || ' credits | RWF ' ||
to_char(v_total_tuition, 'FM9,999,999'));

exit when v_total_credits >= 15;
v_id := v_id + 1;
end loop;

dbms_output.put_line('Final total credits: ' || v_total_credits);
dbms_output.put_line('Final tuition: RWF ' || to_char(v_total_tuition, 'FM9,999,999'));
dbms_output.put_line('Average cost per credit: RWF ' ||
                       to_char(round(v_total_tuition / v_total_credits, 2), 'FM9,999,999'));
exception
when no_data_found then
dbms_output.put_line('Ran out of courses before reaching 15 credits');
end;
/


-- ===========================================
-- TASK E2: WHILE Loop - Department Salary Report
-- Student: Cedrick Rukundo | ID: 27946
-- ===========================================
-- My cursor holds all the Computer Science employees.
-- I fetch the first row before the loop, so WHILE c_cs%FOUND has something to check.
-- Inside the loop I add to the total, count high and low earners, and keep the
-- highest salary seen so far. The next fetch is the last line inside the loop:
-- when there are no rows left, %FOUND becomes FALSE and the loop stops.
-- Nothing is typed in by hand: the count, total and top earner all come from the data.
-- My totals match the Computer Science row of A1(a).
declare
cursor c_cs is
select first_name, last_name, salary
from employees
where department = 'Computer Science'
order by employee_id;

v_rec        c_cs%rowtype;
v_count      number := 0;
v_total      number := 0;
v_high       number := 0;
v_low        number := 0;
v_max_salary employees.salary%type := -1;
v_max_name   varchar2(101);
begin
open c_cs;
fetch c_cs into v_rec;

while c_cs%found loop
v_count := v_count + 1;
v_total := v_total + v_rec.salary;

if v_rec.salary > 75000 then
v_high := v_high + 1;
end if;

if v_rec.salary < 65000 then
v_low := v_low + 1;
end if;

if v_rec.salary > v_max_salary then
v_max_salary := v_rec.salary;
v_max_name   := v_rec.first_name || ' ' || v_rec.last_name;
end if;

fetch c_cs into v_rec;
end loop;
close c_cs;

dbms_output.put_line('===== Computer Science Salary Report =====');
dbms_output.put_line('Total Employees: ' || v_count);
dbms_output.put_line('Total Salary Bill: RWF ' || to_char(v_total, 'FM9,999,999'));
dbms_output.put_line('Average Salary: RWF ' || to_char(round(v_total / v_count, 2), 'FM9,999,990.00'));
dbms_output.put_line('High Earners (>75k): ' || v_high);
dbms_output.put_line('Low Earners (<65k): ' || v_low);
dbms_output.put_line('Highest Paid: ' || v_max_name || ' - RWF ' || to_char(v_max_salary, 'FM9,999,999'));
dbms_output.put_line('==========================================');
end;
/


-- ===========================================
-- TASK E3: FOR Loop - Academic Performance Table
-- Student: Cedrick Rukundo | ID: 27946
-- ===========================================
-- The numeric FOR loop goes through student IDs 1001 to 1010 by itself,
-- so I don't need to declare or increase a counter.
-- For each student I fetch the name and GPA, then count their enrollments.
-- The first CASE gives the performance label and adds 1 to that label's counter.
-- The second CASE gives the course load from the number of enrollments.
-- After the loop I print how many students I printed and the count per label.
declare
v_name    varchar2(101);
v_gpa     students.gpa%type;
v_enr     number;
v_label   varchar2(20);
v_load    varchar2(20);
v_printed number := 0;
v_summa   number := 0;
v_magna   number := 0;
v_cum     number := 0;
v_satis   number := 0;
v_prob    number := 0;
begin
for i in 1001 .. 1010 loop
select first_name || ' ' || last_name, gpa
into v_name, v_gpa
from students
where student_id = i;

select count(*)
into v_enr
from enrollments
where student_id = i;

-- first CASE: performance label
case
when v_gpa >= 3.9 then v_label := 'Summa Cum Laude'; v_summa := v_summa + 1;
when v_gpa >= 3.7 then v_label := 'Magna Cum Laude'; v_magna := v_magna + 1;
when v_gpa >= 3.5 then v_label := 'Cum Laude';       v_cum   := v_cum + 1;
when v_gpa >= 3.0 then v_label := 'Satisfactory';    v_satis := v_satis + 1;
else  v_label := 'Probation';       v_prob  := v_prob + 1;
end case;

-- second CASE: course load
case
  when v_enr <= 1 then v_load := 'Under-enrolled';
  when v_enr <= 3 then v_load := 'Normal Load';
  else v_load := 'Full Load';
  end case;

v_printed := v_printed + 1;

dbms_output.put_line('ID:' || i || ' | ' || v_name || ' | GPA:' || v_gpa ||
                         ' | ' || v_label || ' | ' || v_load);
  end loop;

dbms_output.put_line('Students printed: ' || v_printed);
dbms_output.put_line('Summa Cum Laude: ' || v_summa);
dbms_output.put_line('Magna Cum Laude: ' || v_magna);
dbms_output.put_line('Cum Laude: ' || v_cum);
dbms_output.put_line('Satisfactory: ' || v_satis);
dbms_output.put_line('Probation: ' || v_prob);
end;
/


-- ===========================================
-- TASK F1: Employee Profile Report (combined challenge)
-- Student: Cedrick Rukundo | ID: 27946
-- ===========================================
-- This block puts everything from Sections B to E together for employee 5 (Tom Engineer).
--
-- Step 1: I fetch his full row with %ROWTYPE, work out his years of service with
--         MONTHS_BETWEEN / 12, and use IF/ELSIF/ELSE to give his service status.
-- Step 2: A CASE gives his pay grade. These are the salary ranges I chose:
--           grade 1: below 50,000
--           grade 2: 50,000 to 59,999
--           grade 3: 60,000 to 74,999
--           grade 4: 75,000 to 89,999
--           grade 5: 90,000 and above
--         If he has more than 3 years of service and earns below 85,000,
--         I recommend a raise of 10% (salary x 1.10).
-- Step 3: A FOR loop goes through everyone in his department. I skip Tom himself
--         when counting colleagues and who earns more, but I still include him
--         when looking for the highest salary, because the task asks for the
--         highest salary in the whole department.
-- Step 4: I print the report in the layout from the task, with TO_CHAR adding
--         the thousands commas and 'FM990.0' showing the years with one decimal.
declare
  v_emp          employees%rowtype;
  v_years        number;
  v_status       varchar2(20);
  v_grade        number;
  v_raise_status varchar2(30);
  v_proposed     varchar2(20);
  v_colleagues   number := 0;
  v_dept_max     employees.salary%type := 0;
  v_earn_more    number := 0;
begin
  -- step 1: profile
  select *
    into v_emp
    from employees
   where employee_id = 5;

  v_years := months_between(sysdate, v_emp.hire_date) / 12;

  if v_years < 2 then
    v_status := 'Probationary';
  elsif v_years <= 5 then
    v_status := 'Confirmed';
  else
    v_status := 'Senior Staff';
  end if;

  -- step 2: salary analysis
  case
    when v_emp.salary < 50000 then v_grade := 1;
    when v_emp.salary < 60000 then v_grade := 2;
    when v_emp.salary < 75000 then v_grade := 3;
    when v_emp.salary < 90000 then v_grade := 4;
    else                           v_grade := 5;
  end case;

  if v_years > 3 and v_emp.salary < 85000 then
    v_raise_status := 'Raise recommended';
    v_proposed     := 'RWF ' || to_char(v_emp.salary * 1.10, 'FM999,999');
  else
    v_raise_status := 'No raise due';
    v_proposed     := 'N/A';
  end if;

  -- step 3: department summary
  for r in (select employee_id, salary
              from employees
             where department = v_emp.department) loop
    if r.employee_id <> v_emp.employee_id then
      v_colleagues := v_colleagues + 1;
      if r.salary > v_emp.salary then
        v_earn_more := v_earn_more + 1;
      end if;
    end if;

    if r.salary > v_dept_max then
      v_dept_max := r.salary;
    end if;
  end loop;

  -- step 4: report
  dbms_output.put_line('========================================');
  dbms_output.put_line(' EMPLOYEE PROFILE REPORT');
  dbms_output.put_line(' AUCA Staff Records System');
  dbms_output.put_line('========================================');
  dbms_output.put_line('Employee: ' || v_emp.first_name || ' ' || v_emp.last_name ||
                       ' (ID: ' || v_emp.employee_id || ')');
  dbms_output.put_line('Department: ' || v_emp.department);
  dbms_output.put_line('Job Title: ' || v_emp.job_title);
  dbms_output.put_line('Hire Date: ' || to_char(v_emp.hire_date, 'DD-MON-YY') ||
                       ' | Years of Service: ' || to_char(v_years, 'FM990.0'));
  dbms_output.put_line('Service Status: ' || v_status);
  dbms_output.put_line('----------------------------------------');
  dbms_output.put_line('Salary: RWF ' || to_char(v_emp.salary, 'FM999,999') ||
                       ' | Pay Grade: ' || v_grade);
  dbms_output.put_line('Raise Status: ' || v_raise_status);
  dbms_output.put_line('Proposed Salary: ' || v_proposed);
  dbms_output.put_line('----------------------------------------');
  dbms_output.put_line('Dept. Colleagues: ' || v_colleagues);
  dbms_output.put_line('Dept. Highest Salary: RWF ' || to_char(v_dept_max, 'FM999,999'));
  dbms_output.put_line('Colleagues Earning More: ' || v_earn_more);
  dbms_output.put_line('========================================');
exception
  when no_data_found then
    dbms_output.put_line('No employee found with that ID');
end;
/




-- ===========================================
-- TASK G1: Plain SQL Version of the E2 Report
-- Student: Cedrick Rukundo | ID: 27946
-- ===========================================
-- This one query gives the same figures as my E2 block, with no loop at all.
-- COUNT, SUM and AVG work on all the Computer Science employees at once.
-- COUNT(CASE WHEN ... THEN 1 END) only counts the rows where the condition is true,
-- because the CASE gives NULL for the others and COUNT skips NULLs.
-- For the name of the highest-paid person I use KEEP (DENSE_RANK LAST ORDER BY salary).
-- It tells Oracle: sort the employees by salary, keep only the last one
-- (the highest salary), and give me the name from that row.
-- I used it because a normal column like first_name is not allowed next to
-- COUNT or SUM without a GROUP BY (Oracle gives error ORA-00937).
select count(*) as total_employees,
       sum(salary) as total_salary_bill,
       round(avg(salary), 2) as average_salary,
       count(case when salary > 75000 then 1 end) as high_earners,
       count(case when salary < 65000 then 1 end) as low_earners,
       max(first_name || ' ' || last_name) keep (dense_rank last order by salary) as highest_paid_name,
       max(salary) as highest_salary
from employees
where department = 'Computer Science';