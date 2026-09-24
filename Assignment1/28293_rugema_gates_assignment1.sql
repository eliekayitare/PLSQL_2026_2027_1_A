-- INSY 8311 - Assignment 1: SQL Mastery
-- schema: XEPDB1, user LECTURER

-- Section A: filtering, sorting, expressions

-- A1
select first_name, last_name, email
from students
where gpa >= 3.5
order by gpa desc;

-- A2
select course_name, course_code, instructor
from courses
where department = 'Computer Science' and credits = 4;

-- A3 - case stops at first match so order matters here
select first_name || ' ' || last_name as student_name,
  case
    when gpa >= 3.7 then 'Honors'
    when gpa >= 3.0 then 'Good'
    else 'Probation'
  end as standing
from students;

-- A4
select first_name || ' ' || last_name as student_name, enrollment_date
from students
where lower(email) like '%@email.com'
  and enrollment_date >= date '2024-01-01'
order by enrollment_date;


-- Section B: aggregation and grouping

-- B1
select d.department_name, round(avg(e.salary),2) as avg_salary
from departments d
left join employees e on e.department = d.department_name
group by d.department_name
order by avg_salary desc nulls last;

-- B2 - count(e.enrollment_id) not count(*), otherwise courses with 0 enrollments show as 1
select
  c.course_name,
  count(e.enrollment_id) as enrollment_count
from courses c
left join enrollments e on e.course_id = c.course_id
group by c.course_id, c.course_name
order by enrollment_count desc;

-- B3
select c.course_name, count(e.enrollment_id) as enrollment_count
from courses c
join enrollments e on e.course_id = c.course_id
group by c.course_id, c.course_name
having count(e.enrollment_id) > 5
order by enrollment_count desc;

-- B4
select s.first_name ||' '|| s.last_name as full_name, round(avg(e.score),1) as avg_score
from students s
join enrollments e on e.student_id = s.student_id
where e.score is not null
group by s.student_id, s.first_name, s.last_name;

-- B5
select max(gpa) as highest_gpa, min(gpa) as lowest_gpa, round(avg(gpa),2) as average_gpa
from students;


-- Section C: joins

-- C1
select s.first_name || ' ' || s.last_name as student_name, c.course_name, e.grade
from enrollments e
join students s on s.student_id = e.student_id
join courses c on c.course_id = e.course_id;

-- C2
select c.course_name, c.department, d.budget as department_budget
from courses c
left join departments d on c.department = d.department_name;

-- C3 - using case instead of nvl, since null || ' ' || null gives a space not null
select
  e.first_name || ' ' || e.last_name as employee_name,
  case when m.employee_id is null then 'No Manager' else m.first_name || ' ' || m.last_name end as manager_name
from employees e
left join employees m on e.manager_id = m.employee_id;

-- C4
select s.student_id, s.first_name || ' ' || s.last_name as student_name
from students s
left join enrollments e on e.student_id = s.student_id
where e.enrollment_id is null;

-- C5
select
  d.department_name,
  case when m.employee_id is null then 'No Manager' else m.first_name || ' ' || m.last_name end as manager_name,
  count(e.employee_id) as employee_count
from departments d
left join employees m on d.manager_id = m.employee_id
left join employees e on e.department = d.department_name
group by d.department_id, d.department_name, m.employee_id, m.first_name, m.last_name;


-- Section D: subqueries

-- D1
select s.first_name || ' ' || s.last_name as student_name
from students s
where s.student_id in (
  select e.student_id from enrollments e
  where e.course_id = (select c.course_id from courses c where c.course_code = 'CS202')
);

-- D2
select c.course_name
from courses c
where (select avg(e.score) from enrollments e where e.course_id = c.course_id)
    > (select avg(score) from enrollments);

-- D3
select e.first_name, e.last_name, e.department, e.salary
from employees e
where e.salary = (
  select max(e2.salary) from employees e2 where e2.department = e.department
);

-- D4 - is not null here so a single null in the list doesn't break not in
select c.course_name
from courses c
where c.course_id not in (
  select e.course_id from enrollments e where e.course_id is not null
);


-- Section E: ddl / dml

-- E1
alter table students add advisor_id number
  constraint fk_students_advisor references employees(employee_id);

-- E2
update employees set salary = salary * 1.05 where department = 'Engineering';

-- E3 - checking what this would delete before running the delete
select * from enrollments
where status = 'Active' and grade = 'C' and score < 73;

delete from enrollments
where status = 'Active' and grade = 'C' and score < 73;

-- E4
create or replace view honor_roll as
select first_name || ' ' || last_name as full_name, gpa, enrollment_date
from students
where gpa >= 3.7
order by gpa desc;

select * from honor_roll;


-- Section F: bonus

-- F1
select
  first_name || ' ' || last_name as student_name,
  enrollment_date,
  gpa,
  rank() over (partition by enrollment_date order by gpa desc) as gpa_rank
from students
order by enrollment_date, gpa_rank;
