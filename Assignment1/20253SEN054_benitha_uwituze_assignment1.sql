-- section a: filtering, sorting, and expressions

-- a1: getting students with gpa 3.5 or higher and sorting from top gpa down
select first_name, last_name, email
from students
where gpa >= 3.5
order by gpa desc;

-- a2: picking 4-credit comp sci courses
select course_name, course_code, instructor
from courses
where department = 'Computer Science' and credits = 4;

-- a3: using case statement to give standing based on gpa ranges
select first_name, last_name,
    case 
        when gpa >= 3.7 then 'Honors'
        when gpa >= 3.0 then 'Good'
        else 'Probation'
    end as standing
from students;

-- a4: filtering students with email.com domain who joined from jan 2024
select first_name, last_name, enrollment_date
from students
where email like '%email.com' 
  and enrollment_date >= to_date('2024-01-01', 'YYYY-MM-DD')
order by enrollment_date asc;


-- section b: aggregation and grouping

-- b1: avg salary per dept rounded to 2 decimal places sorted highest first
select department as department_name, round(avg(salary), 2) as avg_salary
from employees
group by department
order by avg_salary desc;

-- b2: counting student enrollments per course including ones with 0 using left join
select c.course_name, count(e.enrollment_id) as total_students
from courses c
left join enrollments e on c.course_id = e.course_id
group by c.course_id, c.course_name
order by total_students desc;

-- b3: using having to keep only courses with more than 5 students
select c.course_name, count(e.enrollment_id) as total_students
from courses c
join enrollments e on c.course_id = e.course_id
group by c.course_id, c.course_name
having count(e.enrollment_id) > 5;

-- b4: getting average score per student for non-null scores rounded to 1 decimal
select s.first_name || ' ' || s.last_name as full_name, 
       round(avg(e.score), 1) as avg_score
from students s
join enrollments e on s.student_id = e.student_id
where e.score is not null
group by s.student_id, s.first_name, s.last_name;

-- b5: max min and average gpa across all students in one query
select max(gpa) as highest_gpa, 
       min(gpa) as lowest_gpa, 
       round(avg(gpa), 2) as average_gpa
from students;


-- section c: joins

-- c1: inner join across students, enrollments, and courses to show student grades
select s.first_name || ' ' || s.last_name as student_name, 
       c.course_name, 
       e.grade
from enrollments e
join students s on e.student_id = s.student_id
join courses c on e.course_id = c.course_id;

-- c2: left join courses to dept budget so courses show even if dept budget is missing
select c.course_name, d.budget
from courses c
left join departments d on c.department = d.department_name;

-- c3: self join on employees table to match employee with manager name
select e.first_name || ' ' || e.last_name as employee_name,
       nvl(m.first_name || ' ' || m.last_name, 'No Manager') as manager_name
from employees e
left join employees m on e.manager_id = m.employee_id;

-- c4: left join to find students without any enrollments
select s.first_name, s.last_name
from students s
left join enrollments e on s.student_id = e.student_id
where e.enrollment_id is null;

-- c5: join depts with manager name and total employees count per dept
select d.department_name,
       nvl(m.first_name || ' ' || m.last_name, 'No Manager') as manager_name,
       count(e.employee_id) as total_employees
from departments d
left join employees m on d.manager_id = m.employee_id
left join employees e on d.department_name = e.department
group by d.department_name, m.first_name, m.last_name;


-- section d: subqueries

-- d1: nested subquery to find students in course code cs202 without using join
select first_name, last_name
from students
where student_id in (
    select student_id 
    from enrollments 
    where course_id = (
        select course_id 
        from courses 
        where course_code = 'CS202'
    )
);

-- d2: correlated subquery comparing course avg score against overall avg score
select course_name
from courses c
where (
    select avg(score) 
    from enrollments e 
    where e.course_id = c.course_id
) > (
    select avg(score) 
    from enrollments
);

-- d3: correlated subquery to find highest paid employee per dept
select e.first_name, e.last_name, e.department, e.salary
from employees e
where e.salary = (
    select max(salary)
    from employees m
    where m.department = e.department
);

-- d4: subquery with in to get courses with no enrollments
select course_name
from courses
where course_id not in (
    select distinct course_id
    from enrollments
    where course_id is not null
);


-- section e: data definition & manipulation

-- e1: adding advisor_id column referencing employees table
alter table students
add advisor_id number references employees(employee_id);

-- e2: updating engineering employee salaries with 5% bump
update employees
set salary = salary * 1.05
where department = 'Engineering';

-- e3: select query to check rows before running delete
select * 
from enrollments 
where status = 'Active' 
  and grade = 'C' 
  and score < 73;

-- e3: deleting specific active enrollments with low c grade
delete from enrollments
where status = 'Active' 
  and grade = 'C' 
  and score < 73;

-- e4: creating view for honor roll students with gpa 3.7 or higher
create view honor_roll as
select first_name || ' ' || last_name as full_name, gpa, enrollment_date
from students
where gpa >= 3.7
order by gpa desc;

-- e4: testing view output
select * from honor_roll;


-- section f: bonus

-- f1: using dense_rank window func to rank students by gpa per enrollment date cohort
select first_name || ' ' || last_name as student_name,
       enrollment_date,
       gpa,
       dense_rank() over (partition by enrollment_date order by gpa desc) as cohort_rank
from students;