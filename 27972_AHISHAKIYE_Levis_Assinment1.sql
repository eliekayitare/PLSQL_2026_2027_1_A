 SQL Assignment 1: SQL Mastery

 TASK A1
select first_name, last_name, email
from students
where gpa >= 3.5
order by gpa desc;

 TASK A2
select course_name, course_code, instructor
from courses
where department = 'Computer Science'
and credits = 4;

 TASK A3
select first_name || ' ' || last_name as student_name,
       case
           when gpa >= 3.7 then 'Honors'
           when gpa between 3.0 and 3.69 then 'Good'
           else 'Probation'
       end as standing
from students;

 TASK A4
select first_name,
       last_name as student_name,
       enrollment_date
from students
where email like '%@email.com'
and enrollment_date >= date '2024-01-01'
order by enrollment_date asc;

 TASK B1
select department,
       round(avg(salary), 2) as average_salary
from employees
group by department
order by average_salary desc;

 TASK B2
select c.course_name,
       count(e.course_id) as enrollment_count
from courses c
left join enrollments e
on c.course_id = e.course_id
group by c.course_id, c.course_name
order by enrollment_count desc;

 TASK B3
select course_id,
       count(*) as enrollment_count
from enrollments
group by course_id
having count(*) > 5;

 TASK B4
select s.first_name || ' ' || s.last_name as student_name,
       round(avg(e.score), 1) as average_score
from students s
inner join enrollments e
on s.student_id = e.student_id
where e.score is not null
group by s.student_id, s.first_name, s.last_name;

 TASK B5
select max(gpa) as highest_gpa,
       min(gpa) as lowest_gpa,
       avg(gpa) as average_gpa
from students;

 TASK C1
select s.first_name || ' ' || s.last_name as student_name,
       c.course_name,
       e.grade
from enrollments e
inner join students s
on e.student_id = s.student_id
inner join courses c
on e.course_id = c.course_id;

 TASK C2
select c.course_name,
       d.budget
from courses c
left join departments d
on c.department = d.department_name;

 TASK C3
select e.first_name || ' ' || e.last_name as employee_name,
       coalesce(m.first_name || ' ' || m.last_name, 'No Manager') as manager_name
from employees e
left join employees m
on e.manager_id = m.employee_id;

 TASK C4
select s.first_name || ' ' || s.last_name as student_name
from students s
left join enrollments e
on s.student_id = e.student_id
where e.enrollment_id is null;

 TASK C5
select d.department_name,
       e.first_name || ' ' || e.last_name as manager_name,
       (select count(*)
        from employees emp
        where emp.department = d.department_name) as employee_count
from departments d
inner join employees e
on d.manager_id = e.employee_id;

 TASK D1
select first_name,
       last_name as student_name
from students
where student_id in
(
    select student_id
    from enrollments
    where course_id =
    (
        select course_id
        from courses
        where course_code = 'CS202'
    )
);

 TASK D2
select c.course_name
from courses c
where
(
    select avg(e.score)
    from enrollments e
    where e.course_id = c.course_id
)
>
(
    select avg(score)
    from enrollments
);

 TASK D3
select e.first_name,
       e.last_name as employee_name,
       e.department,
       e.salary
from employees e
where e.salary =
(
    select max(emp.salary)
    from employees emp
    where emp.department = e.department
);

 TASK D4
select course_name
from courses
where course_id not in
(
    select distinct course_id
    from enrollments
    where course_id is not null
);

 TASK E1
alter table students
add advisor_id number references employees(employee_id);

 TASK E2
update employees
set salary = salary * 1.05
where department = 'Engineering';

 TASK E3
select enrollment_id, student_id, course_id, grade, score, status
from enrollments
where status = 'Active'
and grade = 'C'
and score < 73;

delete from enrollments
where status = 'Active'
and grade = 'C'
and score < 73;

 TASK E4
create or replace view honor_roll as
select first_name || ' ' || last_name as full_name,
       gpa,
       enrollment_date
from students
where gpa >= 3.7;

select *
from honor_roll
order by gpa desc;

 TASK F1
select first_name || ' ' || last_name as student_name,
       enrollment_date,
       gpa,
       dense_rank() over (
           partition by enrollment_date
           order by gpa desc
       ) as cohort_rank
from students;
