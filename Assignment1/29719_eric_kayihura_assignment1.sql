/*Section A: Filtering, Sorting, and Expressions
================================================ */

-- A1. Filter students with GPA >= 3.5 and sort ascending

    select first_name, last_name, email, gpa from students where gpa>=3.5 order by gpa desc;

-- A2. Filter 4-credit courses within the computer Science department

    select course_name, course_code, instructor from courses where credits = 4 and department = 'Computer Science';

-- A3. Categorize Student academic standing based on GPA ranges using Case

    select first_name || ' ' || last_name as Student_name,
    case
    when gpa >= 3.7 then 'Honors'
    when gpa>=3 and gpa<=3.69 then 'Good'
    else 'Probation'
    end as Standing
    from students;
    
-- A4. Filter students by email domain and enrollment date on or after jan 1, 2024

    select first_name || ' ' || last_name as student_name, enrollment_date from students 
    where enrollment_date >= date '2024-01-01' and email like '%email.com' order by enrollment_date; 

/* Section B: Aggregation and Grouping
======================================*/

--B1. Calculate average salary per department rounded to 2 decimals, sorted descending

    select department, round(avg(salary),2) as Average_salary from employees group by department order by average_salary desc;

--B2. Count enrolled students per course using an inner join and group by
    
    select COUNT(*) as Total_students ,e.course_id, c.course_name from enrollments e inner join
    courses c on e.course_id = c.course_id group by e.course_id, c.course_name;
    
--B3. Filter course groups having more than 5 total enrollments

    select count(enrollment_id) as enrollments, e.course_id, c.course_name from enrollments e inner join
    courses c on e.course_id = c.course_id group by e.course_id, c.course_name having count(enrollment_id) > 5;
    
--B4. Calculate student average scores ignoring Nulls, rounded to 1 decimal place

    select first_name || ' ' || last_name as Full_name, round(avg(e.score), 1) as average_score from students s  inner join
    enrollments e on s.student_id = e.student_id where e.score IS NOT NULL group by s.first_name, s.last_name;
    
--B5. Aggregate overall student GPA stats (max, min and average) in a single row

    select max(gpa) as Highest_gpa, min(gpa) as Lowest_gpa, avg(gpa) as Average_gpa from students;
    
/*Section C: Joins
================== */

--C1. Join students, enrollments, and courses to display student name and grade

    select s.first_name || ' ' || s.last_name as Full_name, c.course_name, e.grade from enrollments e inner join students s 
    on e.student_id = s.student_id inner join courses c on e.course_id = c.course_id;
    
--C2. Left join courses to departments to preserve courses without matching department budgets

    select c.course_name, d.budget from courses c left join departments d on c.department = d.department_name; 
    
--C3. Self-join employees on manager_id and use CASE to handle top-level managers without a manager
    select e.first_name || ' ' || e.last_name as Employee_name,
    CASE
    when e.manager_id is null then 'No manager'
    else m.first_name || '' || M.last_name
    end as Manager_name
    from employees e
    left join
    employees m
    on e.manager_id = m.employee_id;
    
--C4.Left join students to enrollments and filter for Null to find students with zero enrollments
    
    select first_name || '' || last_name as student_name from students s
    left join enrollments e on s.student_id = e.student_id
    where e.enrollment_id is null;
--C5. Left join manager details and aggregate department employee counts

    select d.department_name, m.first_name || '' || m.last_name as Manager, count(e.employee_id) as Employee_count from 
    departments d left join employees m on d.manager_id = m.manager_id
    left join employees e on d.department_name = e.department
    group by m.first_name, m.last_name, d.department_id, d.department_name; 
    
/*Section D: subqueries
 ====================== */
 
 --D1. Filter students enrolled in PL/SQL using nested IN subqueries instead of joins
 
    select first_name || '' || last_name as Student_name from students where student_id in
    (select student_id from enrollments where course_id =
    (select course_id from courses where course_name = 'PL/SQL Programming'));
    
--D2. Use a correlated subquery to find courses whose average score exceeds the global average

    select c.course_name from courses c where (select AVG(e.score) from enrollments e where c.course_id = e.course_id)>
    (select AVG(score) from enrollments);
    
--D3. Use a correlated subquery to identify employees earning the top salary in their department

    select e1.first_name || ' ' || e1.last_name  as employee_name , e1.salary, e1.department from employees e1 where 
    e1.salary = (select MAX(e2.salary) from employees e2 where e1.department = e2.department);
    
--D4. Find courses with no enrollment records using NOT IN with a non null subquery filter

    select course_name from courses where course_id not in(select distinct course_id from enrollments where 
    course_id is not null);
    
/*Section E: Data definition and Manipulation
  =========================================== */
  
--E1. Add advisor_id column to students as foreign key referencing employees(employee_id)

    alter table students add advisor_id number references employees(employee_id);   
    
--E2. UPDATE statement that raises the salary of every employee in the "Engineering" department by 5%.

    update employees set salary = salary * 1.05 where department = 'Engineering'; 
    
--E3. 
   --Verification query to inspect rows targeted for deletion
   
        select enrollment_id, student_id, course_id, status, grade, score from enrollments where status = 'Active'
        and grade = 'C' and score < 73;
        
    --Delete 'Active' enrollments with a 'C' grade and score below 73
    
        delete from enrollments where status = 'Active' and grade = 'C' and score < 73;
        
--E4.
    --create the view using standard CREATE VIEW syntax
    
        create view honor_roll as select first_name || ' ' || last_name as Full_name, gpa, enrollment_date
        from students where gpa >= 3.7 order by gpa desc;
    
    -- Verification of Created view honor_roll
    
        select * from honor_roll;
        
/* Section F: Bonus
  =================*/
  
--F1. Rank students by Gpa within their enrollment date cohort
    
    select first_name || ' ' || last_name as Full_name, gpa, enrollment_date,
    RANK() OVER( PARTITION BY enrollment_date order by gpa desc) as Student_rank
    from students order by enrollment_date, Student_rank;
  
        



