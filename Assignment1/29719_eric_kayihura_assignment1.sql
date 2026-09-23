/*Section A: Filtering, Sorting, and Expressions
================================================ */

-- A1. Show first name, last name, and email of all students with a GPA of 3.5 or higher,
--ordered from highest to lowest GPA.

    select first_name, last_name, email, gpa from students where gpa>=3.5 order by gpa desc;

-- A2. List all courses in the "Computer Science" department that carry 4 credits, showing
--course name, course code, and instructor

    select course_name, course_code, instructor from courses where credits = 4 and department = 'Computer Science';

-- A3. Using CASE, produce a report of every student's name and a new column standing that shows 'Honors' for GPA ? 3.7, 
--'Good' for GPA between 3.0 and 3.69, and 'Probation' for anything below 3

    select first_name || ' ' || last_name as Student_name,
    case
    when gpa >= 3.7 then 'Honors'
    when gpa>=3 and gpa<=3.69 then 'Good'
    else 'Probation'
    end as Standing
    from students;
    
/* A4. List all students whose email domain is email.com and who enrolled on or after 1-JAN-2024, 
showing name and enrollment date, sorted by enrollment date. (Use enrollment_date
from STUDENTS, not ENROLLMENTS.)*/

    select first_name || ' ' || last_name as student_name, enrollment_date from students 
    where enrollment_date >= date '2024-01-01' and email like '%email.com' order by enrollment_date; 

/* Section B: Aggregation and Grouping
======================================*/

--B1. For each department, show the department name and the average salary of its
--employees, rounded to 2 decimal places. Order by average salary descending.

    select department, round(avg(salary),2) as Average_salary from employees group by department order by average_salary desc;

--B2. Show each course's course name and how many students are enrolled in it (count of
--rows in ENROLLMENTS per course_id), including courses with zero enrollments. Order by
--enrollment count descending.
    
    select COUNT(*) as Total_students ,e.course_id, c.course_name from enrollments e inner join
    courses c on e.course_id = c.course_id group by e.course_id, c.course_name;
    
--B3. Using HAVING, list only the courses that have more than 5 enrollments

    select count(enrollment_id) as enrollments, e.course_id, c.course_name from enrollments e inner join
    courses c on e.course_id = c.course_id group by e.course_id, c.course_name having count(enrollment_id) > 5;
    
--B4. For each student, show their full name and their average score across all their
--enrollments, but only include students who have at least one enrollment with a non-NULL score.
--Round the average to 1 decimal place.

    select first_name || ' ' || last_name as Full_name, round(avg(e.score), 1) as average_score from students s  inner join
    enrollments e on s.student_id = e.student_id where e.score IS NOT NULL group by s.first_name, s.last_name;
    
--B5. Find the highest, lowest, and average GPA across all students in a single query, each in its own labeled column.

    select max(gpa) as Highest_gpa, min(gpa) as Lowest_gpa, avg(gpa) as Average_gpa from students;
    
/*Section C: Joins
================== */

--C1. List each enrollment as: student full name, course name, and grade. 
--For all enrollments,using an inner join across the three relevant tables.

    select s.first_name || ' ' || s.last_name as Full_name, c.course_name, e.grade from enrollments e inner join students s 
    on e.student_id = s.student_id inner join courses c on e.course_id = c.course_id;
    
--C2. List every course together with the department's budget for the department that offers
--it (match on courses.department to departments.department_name). Include courses even if nomatching department budget is found.

    select c.course_name, d.budget from courses c left join departments d on c.department = d.department_name; 
    
--C3. Using a self-join on EMPLOYEES, list every employee's name next to their manager's
--name. For employees with no manager, show 'No Manager' instead of NULL.
    
    select e.first_name || ' ' || e.last_name as Employee_name,
    CASE
    when e.manager_id is null then 'No manager'
    else m.first_name || '' || M.last_name
    end as Manager_name
    from employees e
    left join
    employees m
    on e.manager_id = m.employee_id;
    
--C4. We perform a LEFT OUTER JOIN from STUDENTS to ENROLLMENTS, keeping all students,
-- and then use the WHERE clause to check for NULL on the ENROLLMENTS side.
    
    select first_name || '' || last_name as student_name from students s
    left join enrollments e on s.student_id = e.student_id
    where e.enrollment_id is null;
--C5. We join DEPARTMENTS to EMPLOYEES (m) to look up the manager's name, 
-- and perform a LEFT JOIN to EMPLOYEES (e) on department name to count all members of that department.

    select d.department_name, m.first_name || '' || m.last_name as Manager, count(e.employee_id) as Employee_count from 
    departments d left join employees m on d.manager_id = m.manager_id
    left join employees e on d.department_name = e.department
    group by m.first_name, m.last_name, d.department_id, d.department_name; 
    
/*Section D: subqueries
 ====================== */
 
 --D1. Using a subquery (not a join), list the names of students who are enrolled in "PL/SQL Programming" (course code CS202).
 
    select first_name || '' || last_name as Student_name from students where student_id in
    (select student_id from enrollments where course_id =
    (select course_id from courses where course_name = 'PL/SQL Programming'));
    
--D2. Using a correlated subquery, list every course whose average enrollment score is above the overall average score across all enrollments.

    select c.course_name from courses c where (select AVG(e.score) from enrollments e where c.course_id = e.course_id)>
    (select AVG(score) from enrollments);
    
--D3. Find the employee(s) with the highest salary in their own department, using a correlated
--subquery (i.e., the employee's salary equals the max salary among employees in the same department).

    select e1.first_name || ' ' || e1.last_name  as employee_name , e1.salary, e1.department from employees e1 where 
    e1.salary = (select MAX(e2.salary) from employees e2 where e1.department = e2.department);
    
--D4. Using IN with a subquery, list the names of courses that have never had a single enrollment.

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
  
        



