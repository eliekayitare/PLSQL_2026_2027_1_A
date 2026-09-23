AUCA: INSY 8311: Database Development with
PL/SQL
assignment 1: SQL
Student: AHISHAKIYE Levis
CLasS ID 27972
dep:  IT
README AND REPORT
This document into two part sql query and how to use it
A1
Use: Find students with gpa 3.5 or higher and sort by gpa from highest to
lowest.
select first_name, last_name, email
from students
where gpa >= 3.5
order by gpa desc;
A2
Use: Find Computer Science courses with 4 credits.
select course_name, course_code, instructor
from courses
where department = 'Computer Science'
and credits = 4;
A3
Use: Use CasE to classify each student as Honors, Good, or Probation.
select first_name ||' ' || last_name as student_name,
CasE
when gpa >= 3.7 then 'Honors'
when gpa between 3.0 and 3.69 then 'Good'
else 'Probation'
end as standing
from students;
A4
Use: Find students using the email.com domain who enrolled on or after
1-Jan-2024.
1
select first_name ||' ' || last_name as student_name,
enrollment_date
from students
where email LIKE '%@email.com'
and enrollment_date >= DATE '2024-01-01'
order by enrollment_date asc;
B1
Use: Calculate average salary for each department and sort it descending.
select department,
round(AVG(salary), 2) as average_salary
from employees
group by department
order by average_salary desc;
B2
Use: count students enrolled in each course, including courses with zero enroll-
ments.
select c.course_name,
count(e.course_id) as enrollment_count
from courses c
left join enrollments e on c.course_id = e.course_id
group by c.course_id, c.course_name
order by enrollment_count desc;
B3
Use: Show courses having more than 5 enrollments using having.
select course_id, count(*) as enrollment_count
from enrollments
group by course_id
having count(*) > 5;
B4
Use: Find each student’s average non-null score, rounded to one decimal
place.
select s.first_name ||' ' || s.last_name as student_name,
round(AVG(e.score), 1) as average_score
from students s
inner join enrollments e on s.student_id = e.student_id
2
where e.score IS NOT null
group by s.student_id, s.first_name, s.last_name;
B5
Use: Find the highest, lowest, and average GPA.
select MAX(gpa) as highest_gpa,
MIN(gpa) as lowest_gpa,
AVG(gpa) as average_gpa
from students;
C1
Use: List every enrollment with student name, course name, and grade using
inner joins.
select s.first_name ||' ' || s.last_name as student_name,
c.course_name,
e.grade
from enrollments e
inner join students s on e.student_id = s.student_id
inner join courses c on e.course_id = c.course_id;
C2
Use: Show every course and its department budget, including courses without a
matching department.
select c.course_name, d.budget
from courses c
left join departments d on c.department = d.department_name;
C3
Use: Use a self-join to show each employee and manager; show No Manager
when needed.
select e.first_name ||' ' || e.last_name as employee_name,
COALESCE(m.first_name ||' ' || m.last_name,'No Manager') as manager_name
from employees e
left join employees m on e.manager_id = m.employee_id;
C4
Use: Find students who have no enrollments using a left join.
select s.first_name ||' ' || s.last_name as student_name
from students s
3
left join enrollments e on s.student_id = e.student_id
where e.enrollment_id IS null;
C5
Use: Show each department, its manager, and employee count.
select d.department_name,
e.first_name ||' ' || e.last_name as manager_name,
(select count(*)
from employees emp
where emp.department = d.department_name) as employee_count
from departments d
inner join employees e on d.manager_id = e.employee_id;
D1
Use: Using subqueries, list students enrolled in course code CS202.
select first_name ||' ' || last_name as student_name
from students
where student_id IN (
select student_id
from enrollments
where course_id = (
select course_id
from courses
where course_code = 'CS202'
)
);
D2
Use: Using a correlated subquery, find courses whose average score is above the
overall average.
select c.course_name
from courses c
where (
select AVG(e.score)
from enrollments e
where e.course_id = c.course_id
) > (select AVG(score) from enrollments);
D3
Use: Find the employee(s) with the highest salary in their department.
4
select e.first_name ||' ' || e.last_name as employee_name,
e.department, e.salary
from employees e
where e.salary = (
select MAX(emp.salary)
from employees emp
where emp.department = e.department
);
D4
Use: Find courses that have never had an enrollment using IN with a subquery.
select course_name
from courses
where course_id NOT IN (
select DISTINCT course_id
from enrollments
where course_id IS NOT null
);
E1
Use: Add advisor_id to STUDENTS as a foreign key to EMPLOYEES.
alter table students
ADD advisor_id NUMBER REFERENCES employees(employee_id);
E2
Use: Increase Engineering employee salaries by 5%.
update employees
SET salary = salary * 1.05
where department = 'Engineering';
E3
Use: First check, then delete active C-grade enrollments with score below 73.
select enrollment_id, student_id, course_id, grade, score, status
from enrollments
where status = 'Active' and grade = 'C' and score < 73;
delete from enrollments
where status = 'Active' and grade = 'C' and score < 73;
5
E4
Use: create honor_roll for students with GPA 3.7 or above and check the view.
create OR REPLACE VIEW honor_roll as
select first_name ||' ' || last_name as full_name,
gpa, enrollment_date
from students
where gpa >= 3.7;
select * from honor_roll
order by gpa desc;
F1
Use: Rank students by GPA within each enrollment-date cohort.
select first_name ||' ' || last_name as student_name,
enrollment_date, gpa,
dense_rank() OVER (
PARTITIon BY enrollment_date
order by gpa desc
) as cohort_rank
from students;
Testing and Verification
I should run each query in the XEPDB1 database and check that it executes
without errors and returns the columns requested in the assignment. For E3,
the select is used first to confirm the rows before running the delete.
Main SQL Concepts
select, where, order by, case, aggregate functions, group by,
having,inner join,left join,self-join, subqueries, correlatedsubqueries,
alter table, update, delete, create view, and dense_rank().
Submission
The assignment requires an assignment1 folder containing the SQL file,
README.md, and PDF report. Each SQL query should have a comment
explaining the code used. The README/report should describe the student’s
own testing and verification.
6