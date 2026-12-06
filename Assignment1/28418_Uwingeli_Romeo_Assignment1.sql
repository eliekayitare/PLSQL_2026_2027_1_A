-- A1: List students with a GPA of 3.5 or higher, showing the highest GPAs first.
SELECT first_name, last_name, email FROM students WHERE gpa >= 3.5 ORDER BY gpa DESC;

-- A2: Find 4-credit courses offered by the Computer Science department.
SELECT course_name, course_code, instructor FROM courses WHERE department = 'Computer Science' and credits = 4;

-- A3: Label each student's academic standing based on their GPA.
SELECT first_name || ' ' || last_name AS student_name,
       case
           when gpa >= 3.7 then 'Honors'
           when gpa >= 3.0 then 'Good'
           when gpa < 3.0  then 'Probation'
       END AS standing
FROM students;

-- A4: List students who signed up on or after Jan 1, 2024 using an @email.com address,
--     ordered by enrollment date.
SELECT first_name || ' ' || last_name AS student_name, enrollment_date
from students
where lower(email) like '%@email.com' AND enrollment_date >= DATE '2024-01-01'
ORDER BY enrollment_date;-- B1: show the average salary for each department, rounded to 2 decimals; with the highest-paying departments listed first.
SELECT department, round(avg(salary), 2) as average_salary
from employees

group by department
order by average_salary desc;

-- B2: count students enrolled in each course, including courses that have
SELECT c.course_name,
       count(e.enrollment_id) as total_students
from courses c
left join enrollments e on c.course_id = e.course_id
group by c.course_id, c.course_name
order by total_students desc;

-- B3: list only the courses with more than 5 students enrolled,
SELECT c.course_name, count(e.enrollment_id) as total_students
from courses c
join enrollments e on c.course_id = e.course_id
group by c.course_id, c.course_name
having count(e.enrollment_id) > 5
order by total_students desc;

-- B4: show each student's average score, rounded to 1 decimal, skipping
SELECT s.first_name || ' ' || s.last_name as student_name, round(avg(e.score), 1) as average_score
from students s
join enrollments e on s.student_id = e.student_id
group by s.student_id, s.first_name, s.last_name
having count(e.score) > 0;

-- B5: overall gpa summary — the highest, lowest, and average gpa across all students.
SELECT max(gpa) as highest_gpa, min(gpa) as lowest_gpa, round(avg(gpa), 2) as average_gpa
from students;-- C1: Combine enrollments with student and course details, showing who took what and their grade.
SELECT s.first_name || ' ' || s.last_name As student_name, c.course_name, e.grade
From enrollments e Join students s On e.student_id = s.student_id
Join courses c On e.course_id = c.course_id;

-- C2: List every course alongside its department's budget, keeping courses even when no matching department exists.
Select c.course_name, c.department, d.budget From courses c
Left Join departments d On c.department = d.department_name;

-- C3: Pair each employee with their manager's name, labeling anyone without a manager as "No Manager".
Select e.first_name || ' ' || e.last_name As employee_name,
    Case When m.employee_id Is Null Then 'No Manager'
         Else m.first_name || ' ' || m.last_name End As manager_name
From employees e Left Join employees m On e.manager_id = m.employee_id
Order By e.employee_id;

-- C4: Find students who haven't enrolled in any course yet.
Select s.student_id, s.first_name || ' ' || s.last_name As student_name
From students s Left Join enrollments e On s.student_id = e.student_id
Where e.enrollment_id Is Null;

-- C5: Show each department with its manager and total employee count, keeping departments that have no manager or no employees.

Select d.department_name,
    Case When m.employee_id Is Null Then 'No Manager'
         Else m.first_name || ' ' || m.last_name End As manager_name,
    Count(e.employee_id) As total_employees
From departments d Left Join employees m On d.manager_id = m.employee_id
Left Join employees e On d.department_name = e.department
Group By d.department_id, d.department_name, m.employee_id, m.first_name, m.last_name;
-- D1: Who's taking CS202? We look up the course code, find its ID,
Select first_name || ' ' || last_name As student_name From students
Where student_id In (Select student_id From enrollments Where course_id In
    (Select course_id From courses Where course_code = 'CS202'));

-- D2: For each course, show its average score — but only keep courses
--     whose average is higher than the overall average across all enrollments.
Select c.course_name, (Select round(avg(e.score), 2) 
From enrollments e Where e.course_id = c.course_id) As average_score
From courses c Where (Select avg(e.score) From enrollments e Where e.course_id = c.course_id)
    > (Select avg(score) From enrollments);

-- D3: Find the top earner in each department , the employee whose salary, matches the highest salary in their own department.
Select e.first_name || ' ' || e.last_name As employee_name, e.department, e.salary
From employees e Where e.salary = (Select max(e2.salary) From employees e2
Where e2.department = e.department);

-- D4: Which courses have never had anyone enroll? We list every course whose ID never appears in the enrollments table, ignoring any null IDs.
Select course_name From courses Where course_id Not In
    (Select course_id From enrollments Where course_id Is Not Null);-- E1: Add the advisor foreign key (fresh schema only), then verify it exists.
-- Alter Table students Add advisor_id Number Constraint fk_students_advisor References employees(employee_id);
Select c.constraint_name, cc.column_name, r.table_name As referenced_table
From user_constraints c Join user_cons_columns cc On c.constraint_name = cc.constraint_name
Join user_constraints r On c.r_constraint_name = r.constraint_name
Where c.table_name = 'STUDENTS' And c.constraint_type = 'R' And cc.column_name = 'ADVISOR_ID';

-- E2: Preview Engineering salaries, give a 5% raise, then roll it back.
Select first_name, last_name, salary From employees Where department = 'Engineering';
Savepoint before_salary_update;
Update employees Set salary = salary * 1.05 Where department = 'Engineering';
Select first_name, last_name, salary From employees Where department = 'Engineering';
Rollback To before_salary_update;


-- E3: Preview matching enrollments, delete them, then roll back.
Select enrollment_id, student_id, course_id, status, grade, score From enrollments
Where status = 'Active' And grade = 'C' And score < 73;
Savepoint before_enrollment_delete;
Delete From enrollments Where status = 'Active' And grade = 'C' And score < 73;
Select count(*) As total_enrollments From enrollments;
Rollback To before_enrollment_delete;




-- E4: Create the honor roll view and check its contents.
Create Or Replace View honor_roll As
Select first_name || ' ' || last_name As full_name, gpa, enrollment_date
From students Where gpa >= 3.7 Order By gpa desc;
Select * From honor_roll;-- F1: rank GPA separately for each enrollment date.
select first_name || ' ' || last_name as student_name, enrollment_date, gpa, rank() over (partition by enrollment_date order by gpa desc) as gpa_rank
from students order by enrollment_date, gpa_rank;
