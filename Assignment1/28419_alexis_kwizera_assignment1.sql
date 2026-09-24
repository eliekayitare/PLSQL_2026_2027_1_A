--Section A: Filtering, Sorting, and Expressions (15 pts)*/
--A1
select first_name,last_name,email from students where gpa>=3.5 order by gpa desc;
--A2
select course_name,course_code,instructor from courses where department= 'Computer Science' and credits=4;
--A3
select first_name, last_name,
       case
           when gpa >= 3.7 then 'Honors'
           when gpa >= 3.0 then 'Good'
           else 'Probation'
       end as standing
from students;
--A4
select first_name,last_name,enrollment_date from students where email like '%email.com' and enrollment_date>=date'2024-01-01' order by enrollment_date;

/*Section B: Aggregation and Grouping (20 pts)*/
--B1
select department,round(avg(salary), 2) as average_salary from employees group by department order by average_salary desc;

--B2
select c.course_name, count(e.course_id) as enrollments from courses c join enrollments e on c.course_id = e.course_id group by c.course_name order by enrollments desc;
--B3
select course_id, count(*) as enrollments from enrollments group by course_id having count(*) > 5;

--B4
select s.first_name || ' ' || s.last_name as full_name, round(avg(e.score), 1) as average_score from students s join enrollments e on s.student_id = e.student_id where e.score is not null group by s.first_name, s.last_name;

--B5
select max(gpa) as highest_gpa, min(gpa) as lowest_gpa, avg(gpa) as average_gpa from students;

/*Section C: Joins (25 pts)*/
--C1
select s.first_name || ' ' || s.last_name as full_name, c.course_name, e.grade from students s join enrollments e on s.student_id = e.student_id join courses c on e.course_id = c.course_id;

--C2
select c.course_name, d.budget from courses c left join departments d on c.department = d.department_name;

--C3
select e.first_name || ' ' || e.last_name as employee_name, case when m.employee_id is null then 'No Manager' else m.first_name || ' ' || m.last_name end as manager_name from employees e left join employees m on e.manager_id = m.employee_id;

-- C4
select s.first_name, s.last_name from students s left join enrollments e on s.student_id = e.student_id where e.student_id is null;

-- C5
select d.department_name, m.first_name || ' ' || m.last_name as manager_name, count(e.employee_id) as employees from departments d left join employees m on d.manager_id = m.employee_id left join employees e on d.department_name = e.department group by d.department_name, m.first_name, m.last_name;

-- SECTION D: SUBQUERIES

-- D1
select first_name, last_name from students where student_id in (select student_id from enrollments where course_id = (select course_id from courses where course_code = 'CS202'));

-- D2
select c.course_name from courses c where (select avg(e.score) from enrollments e where e.course_id = c.course_id) > (select avg(score) from enrollments);

-- D3
select e.first_name, e.last_name, e.salary from employees e where e.salary = (select max(e2.salary) from employees e2 where e2.department = e.department);

-- D4
select course_name from courses where course_id not in (select course_id from enrollments);

-- SECTION E: DATA DEFINITION & MANIPULATION

-- E1
alter table students add advisor_id number references employees(employee_id);

-- E2
update employees set salary = salary * 1.05 where department = 'Engineering';

-- E3
select * from enrollments where status = 'Active' and grade = 'C' and score < 73;
delete from enrollments where status = 'Active' and grade = 'C' and score < 73;

-- E4
create or replace view honor_roll as select first_name || ' ' || last_name as full_name, gpa, enrollment_date from students where gpa >= 3.7 order by gpa desc;
select * from honor_roll;

-- SECTION F: BONUS

-- F1
select first_name || ' ' || last_name as full_name, enrollment_date, gpa, rank() over (partition by enrollment_date order by gpa desc) as rank from students;

