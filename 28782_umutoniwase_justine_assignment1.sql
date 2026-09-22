task A1
select first_name, last_name, email
from students
where gpa >= 3.5
order by gpa desc;

task A2

select course_name, course_code, instructor
from courses
where department = 'Computer Science'
  and credits = 4;

task A3

select 
    first_name ,last_name as student_name,
    case 
        when gpa >= 3.7 then 'Honors'
        when gpa between 3.0 and 3.69 then 'Good'
        else 'Probation'
    end as standing
from students;

task A4

select first_name ,last_name as student_name, enrollment_date
from students
where email like '%@email.com'
  and enrollment_date >= date '2024-01-01'
order by enrollment_date asc;

task B1

select department,round(avg(salary), 2) as average_salary
from employees
group by department
order by average_salary desc;

task B2


task B3

select course_id, count(*) as enrollment_count
from enrollments
group by course_id
having count(*) > 5;

task B4

select 
    s.first_name ,s.last_name as student_name, 
   round(avg(e.score), 1) as average_score
from students s
inner join enrollments e on s.student_id = e.student_id
where e.score is not null
group by s.student_id, s.first_name, s.last_name;

task B5

select 
   max(gpa) as highest_gpa, 
   min(gpa) as lowest_gpa, 
   avg(gpa) as average_gpa
from students;

task C1

select 
    s.first_name ,s.last_name AS student_name,
    c.course_name,
    e.grade
from enrollments e
inner join students s on e.student_id = s.student_id
inner join courses c on e.course_id = c.course_id;

task C2
select  c.course_name, d.budget
from courses c
left join departments d on c.department = d.department_name;

task C3

select 
    e.first_name ,e.last_name as employee_name,
    NVL(m.first_name||' '||m.last_name, 'No Manager') as manager_name
from employees e
left join employees m on e.manager_id = m.employee_id;

task C4

select s.first_name ,s.last_name as student_name
from students s
left join enrollments e on s.student_id = e.student_id
where e.enrollment_id is null;

task C5

select 
    d.department_name,
    e.first_name ,e.last_name AS manager_name,
    (SELECT COUNT(*) FROM employees emp WHERE emp.department = d.department_name) AS employee_count
from departments d
inner join employees e on d.manager_id = e.employee_id;

task D1

select first_name ,last_name as student_name
from students
where student_id in (
    select student_id 
    from enrollments 
    where course_id = (
       select  course_id 
        from courses 
       where course_code = 'CS202'
    )
);

task D2

select c.course_name
from courses c
where (
   select AVG(e.score) 
    from enrollments e 
    where e.course_id = c.course_id
) > (select AVG(score) from enrollments);

task D3

select e.first_name ,e.last_name as employee_name, e.department, e.salary
from employees e
where e.salary = (
    select max(emp.salary) 
   from employees emp 
  where emp.department = e.department
);

task D4

select course_name
from courses
where course_id not in (
    select distinct course_id 
   from enrollments 
    where course_id is not null
);

task E1

alter table students 
add advisor_id number references employees(employee_id);

task E2

update employees
set salary = salary * 1.05
where department = 'Engineering';

task E3

select enrollment_id, student_id, course_id, grade, score, status 
from enrollments 
where status = 'Active' and grade = 'C' and score < 73;

delete from enrollments
where status = 'Active' and grade = 'C' and score < 73;

task E4 

create or replace view honor_roll as
select first_name ,last_name as full_name, gpa, enrollment_date
from students
where gpa >= 3.7
order by gpa desc;

select * from honor_roll;

task F1

select 
    first_name ,last_name as student_name,
    enrollment_date,
    gpa,
    dense_rank() over (partition by enrollment_date order by gpa desc) as cohort_rank
from students;
commit;









