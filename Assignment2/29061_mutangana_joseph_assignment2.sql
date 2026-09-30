-- ===========================================
-- TASK A: SQL Recap
-- Student: MUTANGANA Joseph | ID: 29061
-- ===========================================

/*Firstly, in this task, I have used different sql commands and functions combined together to acomplish the task.
For example, to get summaation salary I used sum() with nvl() to replace null values by 0, I also used count to show me the number of items.
Secondary, I also used Group by clause to make grouped result.
Morever, I used the having clause to filter the groups.
Then, correlated subqueries used to exapand logic so results comes accurately.

*/

--A1 a:

select d.department_name, d.location, nvl(count(e.employee_id),0) as number_of_employees,
nvl(sum(e.salary),0) as total_salary_bill,
round(nvl(avg(e.salary),0), 2) as average_salary, (select nvl(count(c.course_id),0)  from courses c where c.department = d.department_name) as total_courses
from departments d
left join
employees e on e.department = d.department_name
group by d.department_name, d.location
order by nvl(sum(e.salary),0) desc ;


--A1 b:
select d.department_name, d.budget, (select sum(e.salary) from employees e where e.department = d.department_name) as total_salary_bill,
(select sum(e.salary) from employees e where e.department = d.department_name)- d.budget as Amount_over_budget
from departments d
group by d.department_name, d.budget
having (select sum(e.salary) from employees e where e.department = d.department_name) > d.budget ;



-- ===========================================
-- TASK B: Variables, %TYPE, %ROWTYPE and DBMS_OUTPU
-- Student: MUTANGANA Joseph | ID: 29061
-- ===========================================

/*I declared variables under `DECLARE` section, those variables included v_c_name, for course name wit data type 
of VARCHAR2(100) and i used `BOOLEAN` variable to retrun `TRUE` or `FALSE`. For displaying output, 
the DBMBS_OUTPUT.PUT_LINE() helped to displaye output.
For Boolean Values, I used an `IF ELSE` constion to decide whether it saty true of false.
Here I declare variables which will follow the data type of the columns in the tables i was dealing with by using `%TYPE` under declare function.
Then in `BEGIN` and `END` section I seleted required feild into the specified variables.
And again DBMBS_OUTPUT.PUT_LINE() helped to displaye output.
Here I used the `%ROWTYPE` to declare a variable which will correspond too entire row from the table v_employee employees%ROWTYPE;.

Then later to get specific value I use that variable.value i want example employee.first_name.

I also used EXTRACT () function to get only year from hired date, and TRUNC () function to remove decimal numbers after the 
point when I was calculating the years of employee with 22 id worked.
*/

--B1
set SERVEROUTPUT on

declare 
v_c_name varchar2(100) :='PL/SQL Programming';
v_cr number(1) :=3;
v_date date :=date'2024-09-01';
is_heavy boolean :=TRUE;
v_check varchar2(5);

begin
dbms_output.put_line('Course: '||v_c_name);
dbms_output.put_line('Credits: '||v_cr);
dbms_output.put_line('Semester Start: '||v_date);

if v_cr >=3 then
is_heavy := TRUE;
v_check :='TRUE';
else
is_heavy := FALSE;
v_check :='FALSE';
end if;
dbms_output.put_line('Heavy Course: ' || v_check);

end;
/


--B2
set SERVEROUTPUT on

declare 
v_course_id number :=110;
v_course_name courses.course_name%TYPE;
v_cr courses.credits%TYPE;
v_instructor courses.instructor%TYPE;
v_max courses.max_students%TYPE;

begin
select course_name,credits, instructor, max_students into
 v_course_name,v_cr, v_instructor, v_max
from courses where course_id = v_course_id;

dbms_output.put_line('Course Name: '||v_course_name);
dbms_output.put_line('Credits: '||v_cr);
dbms_output.put_line('Instructor: '||v_instructor);
dbms_output.put_line('Max_students: '||v_max);
if v_max <=25 then
dbms_output.put_line('Limited seats available!');
end if;
end;
/

-- B3
set SERVEROUTPUT on

declare 
v_employee employees%ROWTYPE;
v_hire_year     NUMBER;
v_years_worked  NUMBER;

begin
select *  into v_employee from employees where employee_id = 22;
v_hire_year := extract(year from v_employee.hire_date);
v_years_worked := trunc(months_between(sysdate, v_employee.hire_date) / 12);
dbms_output.put_line('Full Name: '||v_employee.first_name || ' ' || v_employee.last_name);
dbms_output.put_line('Department: '||v_employee.department);
dbms_output.put_line('Salary: '||v_employee.salary);
dbms_output.put_line('Hire Year: '||v_hire_year);
dbms_output.put_line('Years Worked: '||v_years_worked);
end;
/



-- ===========================================
-- TASK C: IF / ELSIF / ELSE Conditions
-- Student: MUTANGANA Joseph | ID: 29061
-- ===========================================

/*

In this task, the code I used were more about making decisions by using IF/ELSIF and ELSE.
But, To make a better decisions, I use included some variables which helped me to decide
because that had values decision depends on.

I also used dmbs_output.put_line() function to orint the output mostly the desion from code I wrote.
Lastly, the exeption to handle no data found error or others when unexpected error happens.
*/
--C1 :


declare

v_employee_id number :=1;
v_commission_pct number;
v_salary number;
v_potential_earning number;

begin
select commission_pct, salary into v_commission_pct, v_salary
from employees where employee_id = v_employee_id;

if v_commission_pct is not NULL and v_salary >80000 then
dbms_output.put_line('High-value manager with commission');
elsif v_commission_pct is not NULL and v_salary <=80000 then
dbms_output.put_line('Manager with commission, standard
tier');
elsif v_commission_pct is NULL and v_salary >90000 then
dbms_output.put_line('Senior employee, consider adding a
commission incentive');
else
dbms_output.put_line('Standard employee profile');
end if;
v_potential_earning :=  v_salary + (v_salary * NVL(v_commission_pct, 0));
dbms_output.put_line('Total potential earnings: '|| v_potential_earning);

EXCEPTION
when no_data_found then
dbms_output.put_line('No data found matching the '|| v_employee_id);

when others then
dbms_output.put_line('Unexpected error');

end;
/


--C2 :


declare

v_course_id number :=103;
v_c_name varchar2(50);
v_enrolled number;
v_max_students number;
v_availability_status varchar(100);


begin
select count(*) into v_enrolled from enrollments
where course_id = v_course_id;

select course_name, max_students into v_c_name, v_max_students from courses
where course_id = v_course_id;

dbms_output.put_line('Course Name: '|| v_c_name);
dbms_output.put_line('Maximum Capacity: '|| v_max_students);
dbms_output.put_line('Current Enrollment: '|| v_enrolled);
if v_enrolled < (v_max_students * 0.5) then
v_availability_status :='Open, plenty of seats available';

elsif v_enrolled BETWEEN (v_max_students * 0.5) and (v_max_students * 0.8)then
v_availability_status :='Filling up, limited seats';

elsif v_enrolled > (v_max_students * 0.8) and v_enrolled < v_max_students  then

v_availability_status :='Almost full, enroll soon';

elsif v_enrolled >= v_max_students then
v_availability_status :='FULL, enrollment closed';
end if;
dbms_output.put_line('Availability Status: '||v_availability_status);

EXCEPTION
when no_data_found then
dbms_output.put_line('No data found matching the '|| v_course_id);

when others then
dbms_output.put_line('Unexpected error');

end;
/

--C3 :


declare

v_student_id number :=1020;
v_dob date;
v_years number;
v_age number;
v_enrollment_date date;
v_enrollment_year number;


begin
select date_of_birth, enrollment_date into v_dob, v_enrollment_date
from students
where student_id = v_student_id;

v_years := trunc(months_between(sysdate, v_dob) / 12);
v_enrollment_year := extract(year from v_enrollment_date);

if v_years <18 then
dbms_output.put_line('Minor student, parental consent required');
elsif v_years >=18 and v_years <=25 then
dbms_output.put_line('Traditional student age');
elsif v_years > 25  then
dbms_output.put_line('Mature student, eligible for the evening program');
end if;

if v_enrollment_year = 2023 then
dbms_output.put_line('First-year cohort (2023)');
else
dbms_output.put_line('Joined in ['||v_enrollment_year||']');
end if;
EXCEPTION
when no_data_found then
dbms_output.put_line('No data found matching the '|| v_student_id);

when others then
dbms_output.put_line('Unexpected error');

end;
/


-- ===========================================
-- TASK D: CASE Statements and Expressions 
-- Student: MUTANGANA Joseph | ID: 29061
-- ===========================================

/*

In this task, it was more about making decisions, but using case condition rather than IF, ELSIF and ELSE
The code I wrote, I mostly declared variables which facilitated me while working with case condition
For example: having v_score in task D1 some variables like v_grade, v_score, v_stored_grade,

Helped me to compute the garde of score, and after computing the grade, the v_stored_grade helped me to compare what it
to what i ccmputed mathes the stored grade



*/

--D1 :


SET SERVEROUTPUT ON

declare

v_enrollment_id number :=5;
v_grade varchar2(25);
v_stored_grade varchar2(25);
v_score number;

begin
select score, grade into v_score, v_stored_grade from enrollments 
where enrollment_id = v_enrollment_id;



case
    when v_score is null then
        v_grade := 'Not yet graded';
    when v_score >= 90 then
        v_grade := 'A';
    when v_score >= 80 then
        v_grade := 'B';
    when v_score >= 70 then
        v_grade := 'C';
    when v_score >= 60 then
        v_grade := 'D';
    else
        v_grade := 'F';
end case;


if v_grade = v_stored_grade then
dbms_output.put_line('Grade match: YES');
else
dbms_output.put_line(
    'Grade match: NO (stored ' || v_stored_grade ||
    ', computed ' || v_grade || ')'
);
end if;

EXCEPTION

when no_data_found then
dbms_output.put_line('No data found matching the '|| v_enrollment_id);
when others then
dbms_output.put_line('Unexpected error');

end;
/



--D2 :


SET SERVEROUTPUT ON

declare

v_department varchar2(100) := 'Computer Science';
v_dep_id number :=10;
v_building_code varchar2(50);
v_budget number;
v_budget_status varchar2(50);



begin
select department_name, budget into v_department, v_budget from departments
where department_id = v_dep_id;



case
    when v_department = 'Computer Science' then
        v_building_code := 'BLD-CS | ICT Wing';
        
     when v_department = 'Mathematics' then
        v_building_code := 'BLD-MT | Science Wing';
    when v_department = 'Business' then
        v_building_code := 'BLD-BS | Commerce Wing';
    when v_department = 'Engineering' then
        v_building_code := 'BLD-EN | Technical Wing';
    when v_department = 'Psychology' then
        v_building_code := 'BLD-PS | Humanities Wing';
    else
    v_building_code := 'BLD-GN | General Wing';
end case;

v_budget_status := CASE
    WHEN v_budget > 600000 THEN 'Well Funded'
    WHEN v_budget >= 400000 THEN 'Adequately Funded'
    ELSE 'Underfunded'
END;
dbms_output.put_line('Building Code: '||v_building_code);
dbms_output.put_line('Budget Status: '||v_budget_status);



EXCEPTION

when no_data_found then
dbms_output.put_line('No data found matching the '|| v_department);
when others then
dbms_output.put_line('Unexpected error');

end;
/



--D3 :


SET SERVEROUTPUT ON

declare


v_emp_id number :=14;
v_name varchar2(50);
V_salary number;
v_job_title varchar2(50);
v_rank number;
v_rank_title varchar2(50);




begin
select first_name||' '|| last_name, salary, job_title into v_name, v_salary, v_job_title from employees
where employee_id = v_emp_id;


case
    when v_job_title = 'Full Professor' then
        v_rank :=1;
        v_rank_title := 'Senior Academic';
        
     when v_job_title = 'Associate Professor' then
        v_rank :=2;
        v_rank_title := 'Mid Academic';
    when v_job_title = 'Assistant Professor' then
        v_rank :=3;
        v_rank_title := 'Junior Academic';
    when v_job_title like '%Developer%' or v_job_title like '%Engineer%' then
        v_rank :=4;
        v_rank_title := 'Technical Staff';
    when v_job_title like '%Admin%' or v_job_title like '%Coordinator%' then
        v_rank :=5;
        v_rank_title := 'Administrative Staff';
    else
    v_rank :=6;
        v_rank_title := 'General Staff';
end case;

dbms_output.put_line('Name: '|| v_name);
dbms_output.put_line('Job Title: '|| v_job_title);
dbms_output.put_line('Rank Number: '|| v_rank);
dbms_output.put_line('Rank Title: '|| v_rank_title);
dbms_output.put_line('Salary: '|| v_salary);

if v_rank <= 2 and v_salary < 100000 then
dbms_output.put_line('Promotion eligible');
else
dbms_output.put_line('Not eligible for promotion yet');
end if;




EXCEPTION

when no_data_found then
dbms_output.put_line('No data found matching the '|| v_emp_id);
when others then
dbms_output.put_line('Unexpected error');

end;
/
