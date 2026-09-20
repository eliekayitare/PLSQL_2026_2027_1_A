--Section A: Filtering, Sorting, and Expressions (15 pts)*/
--A1
select first_name,last_name,email from students where gpa=3.5 order by gpa desc;
--A2
select course_name,course_code,instructor from courses where department= 'Computer Science' and credits=4;
--A3
select first_name, last_name,
       case
           when gpa >= 3.7 then 'honors'
           when gpa >= 3.0 then 'good'
           else 'probation'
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
select e.first_name || ' ' || e.last_name as employee_name, nvl(m.first_name || ' ' || m.last_name, 'No Manager') as manager_name from employees e left join employees m on e.manager_id = m.employee_id;

--C4

/*Section E: Data Definition & Manipulation (15 pts)*/
/*Section F: Bonus (up to 5 pts extra credit)*/


