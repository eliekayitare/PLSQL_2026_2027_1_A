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
    
    SELECT  
        e.first_name || ' ' || e.last_name AS employee_name,
        CASE 
            WHEN e.manager_id IS NULL THEN 'No Manager'
            ELSE m.first_name || ' ' || m.last_name
            END AS manager_name
        FROM 
            employees e
        LEFT JOIN 
            employees m ON e.manager_id = m.employee_id;


    

    
