SET SERVEROUTPUT ON;

-- ===========================================
-- TASK A1(a): Department Summary
-- Student: Muhirwa Evase / ID: 27957
-- ===========================================

SELECT
    d.department_name,
    d.location,
    COUNT(e.employee_id) AS number_of_employees,
    NVL(SUM(e.salary), 0) AS total_salary_bill,
    NVL(ROUND(AVG(e.salary), 2), 0) AS average_salary,
    (
        SELECT COUNT(*)
        FROM courses c
        WHERE c.department = d.department_name
    ) AS number_of_courses
FROM departments d
LEFT JOIN employees e
    ON e.department = d.department_name
GROUP BY
    d.department_name,
    d.location
ORDER BY
    NVL(SUM(e.salary), 0) DESC;
    
    
    -- ===========================================
-- TASK A1(b): Departments Over Budget
-- Student: Muhirwa Evase / ID: 27957
-- ===========================================

SELECT
    d.department_name,
    d.budget,
    SUM(e.salary) AS total_salary_bill,
    SUM(e.salary) - d.budget AS amount_over_budget
FROM departments d
JOIN employees e
    ON e.department = d.department_name
GROUP BY
    d.department_name,
    d.budget
HAVING
    SUM(e.salary) > d.budget;
    
    
    
-- ===========================================
-- TASK B1: Variables and DBMS_OUTPUT
-- Student: Muhirwa Evase / ID: 27957
-- ===========================================

SET SERVEROUTPUT ON;

DECLARE
    v_course VARCHAR2(100);
    v_credits NUMBER(1);
    v_semester_start DATE;
    v_heavy_course BOOLEAN;
BEGIN
    v_course := 'Database Management Systems';
    v_credits := 4;
    v_semester_start := DATE '2024-09-01';

    IF v_credits >= 3 THEN
        v_heavy_course := TRUE;
    ELSE
        v_heavy_course := FALSE;
    END IF;

    DBMS_OUTPUT.PUT_LINE('Course: ' || v_course);
    DBMS_OUTPUT.PUT_LINE('Credits: ' || v_credits);
    DBMS_OUTPUT.PUT_LINE(
        'Semester Start: ' ||
        TO_CHAR(v_semester_start, 'DD-MON-YY')
    );

    IF v_heavy_course THEN
        DBMS_OUTPUT.PUT_LINE('Heavy Course: TRUE');
    ELSE
        DBMS_OUTPUT.PUT_LINE('Heavy Course: FALSE');
    END IF;
END;
/


-- ===========================================
-- TASK B2: SELECT INTO and %TYPE
-- Student: Muhirwa Evase / ID: 27957
-- ===========================================

DECLARE
v_course_name   courses.course_name%TYPE;
v_instructor    courses.instructor%TYPE;
v_credits       courses.credits%TYPE;
v_max_students  courses.max_students%TYPE;
BEGIN

SELECT
 course_name,
 instructor,
credits,
 max_students
INTO
v_course_name,
v_instructor,
 v_credits,
v_max_students
FROM courses
WHERE course_id = 110;

DBMS_OUTPUT.PUT_LINE('Course: ' || v_course_name);
DBMS_OUTPUT.PUT_LINE('Instructor: ' || v_instructor);
DBMS_OUTPUT.PUT_LINE('Credits: ' || v_credits);
DBMS_OUTPUT.PUT_LINE('Maximum Students: ' || v_max_students);

IF v_max_students <= 25 THEN
DBMS_OUTPUT.PUT_LINE('Limited seats available!');
 END IF;

END;
/



-- ===========================================
-- TASK B3: %ROWTYPE AND YEARS OF SERVICE
-- Student: Muhirwa Evase / ID: 27957
-- ===========================================

SET SERVEROUTPUT ON;

DECLARE
-- Store the complete employee row.
v_employee employees%ROWTYPE;

-- Store the number of complete years worked.
 v_years_worked NUMBER;

BEGIN
    -- Fetch employee 22 into the %ROWTYPE variable.
SELECT *
INTO v_employee
FROM employees
WHERE employee_id = 22;

    -- Calculate complete years of service.
    v_years_worked :=
        TRUNC(MONTHS_BETWEEN(SYSDATE, v_employee.hire_date) / 12);

    -- Display the required employee information.
 DBMS_OUTPUT.PUT_LINE(
 'Full Name: ' ||
v_employee.first_name || ' ' ||
 v_employee.last_name
 );

DBMS_OUTPUT.PUT_LINE(
'Department: ' || v_employee.department
);

 DBMS_OUTPUT.PUT_LINE(
 'Salary: RWF ' || v_employee.salary
);

DBMS_OUTPUT.PUT_LINE(
'Hire Year: ' ||
EXTRACT(YEAR FROM v_employee.hire_date)
    );

DBMS_OUTPUT.PUT_LINE(
'Complete Years Worked: ' || v_years_worked
    );

END;
/


-- ===========================================
-- TASK C1: Employee Commission Checker
-- Student: Muhirwa Evase / ID: 27957
-- ===========================================

SET SERVEROUTPUT ON;

DECLARE
-- Store the complete employee record.
v_employee employees%ROWTYPE;

-- Store the employee's total potential earnings.
v_total_earnings NUMBER;

BEGIN
-- Fetch employee_id 1 (John Manager).
 SELECT *
INTO v_employee
FROM employees
 WHERE employee_id = 1;

-- Calculate salary plus possible commission.
v_total_earnings :=
v_employee.salary +
(v_employee.salary * NVL(v_employee.commission_pct, 0));

-- Check the employee's commission and salary category.
IF v_employee.commission_pct IS NOT NULL
AND v_employee.salary > 80000 THEN

 DBMS_OUTPUT.PUT_LINE(
'High-value manager with commission'
);

ELSIF v_employee.commission_pct IS NOT NULL
    AND v_employee.salary <= 80000 THEN

DBMS_OUTPUT.PUT_LINE(
'Manager with commission, standard tier'
 );

 ELSIF v_employee.commission_pct IS NULL
AND v_employee.salary > 90000 THEN

DBMS_OUTPUT.PUT_LINE(
'Senior employee, consider adding a commission incentive'
    );

 ELSE

DBMS_OUTPUT.PUT_LINE(
'Standard employee profile'
);

 END IF;

 -- Display the employee's total potential earnings.
DBMS_OUTPUT.PUT_LINE(
'Total Potential Earnings: RWF ' || v_total_earnings
    );

END;
/


-- ===========================================
-- TASK C2: Course Availability Check
-- Student: Muhirwa Evase / ID: 27957
-- ===========================================

SET SERVEROUTPUT ON;

DECLARE
 -- Store the complete course record.
v_course courses%ROWTYPE;

-- Store the number of students currently enrolled.
v_enrolled NUMBER;

BEGIN
-- Fetch course_id 103 (PL/SQL Programming).
SELECT *
INTO v_course
FROM courses
 WHERE course_id = 103;

-- Count students enrolled in course 103.
SELECT COUNT(*)
INTO v_enrolled
FROM enrollments
WHERE course_id = 103;

-- Display the course information.
DBMS_OUTPUT.PUT_LINE(
'Course: ' || v_course.course_name
);

 DBMS_OUTPUT.PUT_LINE(
'Maximum Capacity: ' || v_course.max_students
);

DBMS_OUTPUT.PUT_LINE(
'Current Enrollment: ' || v_enrolled
);

-- Determine the availability status.
IF v_enrolled < v_course.max_students * 0.5 THEN

DBMS_OUTPUT.PUT_LINE(
'Availability Status: Open, plenty of seats available'
 );

ELSIF v_enrolled <= v_course.max_students * 0.8 THEN

DBMS_OUTPUT.PUT_LINE(
'Availability Status: Filling up, limited seats'
);

 ELSIF v_enrolled < v_course.max_students THEN

DBMS_OUTPUT.PUT_LINE(
 'Availability Status: Almost full, enroll soon'
 );

 ELSE

 DBMS_OUTPUT.PUT_LINE(
'Availability Status: FULL, enrollment closed'
 );

END IF;

END;
/


-- ===========================================
-- TASK C3: Student Age Check
-- Student: Muhirwa Evase / ID: 27957
-- ===========================================

SET SERVEROUTPUT ON;

DECLARE
-- Store the complete student record.
v_student students%ROWTYPE;
 -- Store the student's age in complete years.
 v_age NUMBER;
BEGIN
-- Fetch student_id 1020 (Tom Clark).
SELECT *
INTO v_student
FROM students
WHERE student_id = 1020;
-- Calculate the student's age in complete years.
v_age :=
TRUNC(
 MONTHS_BETWEEN(SYSDATE, v_student.date_of_birth) / 12
 );
-- Display the student's name and age.
 DBMS_OUTPUT.PUT_LINE(
'Student: ' ||
v_student.first_name || ' ' ||
 v_student.last_name
);

 DBMS_OUTPUT.PUT_LINE(
'Age: ' || v_age
);
-- Check the student's age category.
IF v_age < 18 THEN
DBMS_OUTPUT.PUT_LINE(
'Minor student, parental consent required'
);
ELSIF v_age BETWEEN 18 AND 25 THEN

DBMS_OUTPUT.PUT_LINE(
'Traditional student age'
 );

 ELSE
DBMS_OUTPUT.PUT_LINE(
'Mature student, eligible for the evening program'
);
END IF;
-- Check the student's enrollment year separately.
IF EXTRACT(YEAR FROM v_student.enrollment_date) = 2023 THEN
DBMS_OUTPUT.PUT_LINE(
'First-year cohort (2023)'
);
ELSE
DBMS_OUTPUT.PUT_LINE(
 'Joined in ' ||
 EXTRACT(YEAR FROM v_student.enrollment_date)
);
 END IF;
END;
/


-- ===========================================
-- TASK D1: Score to Grade Conversion
-- Student: Muhirwa Evase / ID: 27957
-- ===========================================

SET SERVEROUTPUT ON;

DECLARE
 -- Store the score and stored grade from enrollment 5.
v_score enrollments.score%TYPE;
v_stored_grade enrollments.grade%TYPE;

-- Store the grade calculated by the CASE statement.
v_computed_grade VARCHAR2(20);

BEGIN
-- Fetch the score and stored grade for enrollment_id 5.
SELECT score, grade
INTO v_score, v_stored_grade
FROM enrollments
WHERE enrollment_id = 5;

-- Convert the score into a letter grade using a searched CASE.
v_computed_grade :=
CASE
WHEN v_score IS NULL THEN 'Not yet graded'
WHEN v_score >= 90 THEN 'A'
WHEN v_score >= 80 THEN 'B'
WHEN v_score >= 70 THEN 'C'
WHEN v_score >= 60 THEN 'D'
ELSE 'F'
END;
-- Compare the computed grade with the stored grade.
IF v_stored_grade = v_computed_grade THEN

DBMS_OUTPUT.PUT_LINE(
'Grade match: YES'
);
 ELSE
DBMS_OUTPUT.PUT_LINE(
'Grade match: NO (stored ' ||
 v_stored_grade ||
 ', computed ' ||
v_computed_grade ||
')'
);

END IF;

END;
/



-- ===========================================
-- TASK D2: Department Building Codes
-- Student: Muhirwa Evase / ID: 27957
-- ===========================================

SET SERVEROUTPUT ON;

DECLARE
-- Store the complete Computer Science department record.
v_department departments%ROWTYPE;
 -- Store the building code assigned by the simple CASE.
 v_building_code VARCHAR2(50);
 -- Store the budget status assigned by the CASE expression.
 v_budget_status VARCHAR2(30);
BEGIN
-- Fetch the Computer Science department.
SELECT *
INTO v_department
FROM departments
WHERE department_name = 'Computer Science';
-- Use a simple CASE to assign the building code.
v_building_code :=
CASE v_department.department_name
WHEN 'Computer Science' THEN 'BLD-CS | ICT Wing'
WHEN 'Mathematics' THEN 'BLD-MT | Science Wing'
WHEN 'Business' THEN 'BLD-BS | Commerce Wing'
WHEN 'Engineering' THEN 'BLD-EN | Technical Wing'
WHEN 'Psychology' THEN 'BLD-PS | Humanities Wing'
ELSE 'BLD-GN | General Wing'
END;
-- Use a CASE expression to determine the budget status.
v_budget_status :=
CASE
WHEN v_department.budget > 600000 THEN 'Well Funded'
WHEN v_department.budget >= 400000 THEN 'Adequately Funded'
ELSE 'Underfunded'
END;
-- Display the department information.
DBMS_OUTPUT.PUT_LINE(
'Department: ' || v_department.department_name
);
 DBMS_OUTPUT.PUT_LINE(
'Building Code: ' || v_building_code
);
DBMS_OUTPUT.PUT_LINE(
'Budget: RWF ' || v_department.budget
    );
DBMS_OUTPUT.PUT_LINE(
'Budget Status: ' || v_budget_status
);

END;
/

-- ===========================================
-- TASK D3: Job Title Rank
-- Student: Muhirwa Evase / ID: 27957
-- ===========================================

SET SERVEROUTPUT ON;

DECLARE
-- Store the complete employee record.
v_employee employees%ROWTYPE;
 -- Store the rank number assigned by the searched CASE.
 v_rank_number NUMBER;
 -- Store the rank title assigned by the searched CASE.
 v_rank_title VARCHAR2(50);
BEGIN
-- Fetch employee_id 14 (Nina).
SELECT *
INTO v_employee
FROM employees
WHERE employee_id = 14;
-- Assign the rank number and rank title using a searched CASE.
CASE
 WHEN v_employee.job_title = 'Full Professor' THEN
v_rank_number := 1;
v_rank_title := 'Senior Academic';
 WHEN v_employee.job_title = 'Associate Professor' THEN
v_rank_number := 2;
v_rank_title := 'Mid Academic';
WHEN v_employee.job_title = 'Assistant Professor' THEN
 v_rank_number := 3;
 v_rank_title := 'Junior Academic';
 WHEN v_employee.job_title LIKE '%Developer%'
 OR v_employee.job_title LIKE '%Engineer%' THEN
v_rank_number := 4;
v_rank_title := 'Technical Staff';
 WHEN v_employee.job_title LIKE '%Admin%'
 OR v_employee.job_title LIKE '%Coordinator%' THEN
v_rank_number := 5;
v_rank_title := 'Administrative Staff';
 ELSE
 v_rank_number := 6;
 v_rank_title := 'General Staff';
 END CASE;
-- Display the employee information.
DBMS_OUTPUT.PUT_LINE(
'Employee: ' ||
 v_employee.first_name || ' ' ||
 v_employee.last_name
    );
DBMS_OUTPUT.PUT_LINE(
'Job Title: ' || v_employee.job_title
 );
DBMS_OUTPUT.PUT_LINE(
'Rank Number: ' || v_rank_number
 );
DBMS_OUTPUT.PUT_LINE(
'Rank Title: ' || v_rank_title
);
DBMS_OUTPUT.PUT_LINE(
'Salary: RWF ' || v_employee.salary
);
-- Check promotion eligibility.
IF v_rank_number <= 2
AND v_employee.salary < 100000 THEN
DBMS_OUTPUT.PUT_LINE(
 'Promotion eligible'
 );
 ELSE
 DBMS_OUTPUT.PUT_LINE(
 'Not eligible for promotion yet'
);
 END IF;
END;
/


-- ===========================================
-- TASK E1: Tuition Fee Calculator
-- Student: Muhirwa Evase / ID: 27957
-- ===========================================

SET SERVEROUTPUT ON;

DECLARE
-- Store the current course information.
v_course_name courses.course_name%TYPE;
v_credits courses.credits%TYPE;
-- Store the current course ID.
v_course_id courses.course_id%TYPE := 101;
-- Store the running totals.
v_total_credits NUMBER := 0;
v_total_tuition NUMBER := 0;
-- Tuition charged per credit.
v_tuition_per_credit NUMBER := 150000;
BEGIN
-- Continue adding courses until total credits reach 15 or more.
LOOP
 -- Fetch the current course in course_id order.
SELECT course_name, credits
INTO v_course_name, v_credits
FROM courses
WHERE course_id = v_course_id;
 -- Add the current course credits and tuition.
v_total_credits := v_total_credits + v_credits;
v_total_tuition :=
v_total_tuition +
(v_credits * v_tuition_per_credit);
-- Display the current course and running totals.
DBMS_OUTPUT.PUT_LINE(
'Added: ' || v_course_name ||
' (' || v_credits || ')' ||
' | Total: ' || v_total_credits ||
' credits | RWF ' ||
TO_CHAR(v_total_tuition, '999,999,999')
);
-- Stop when the total reaches 15 credits or more.
EXIT WHEN v_total_credits >= 15;
-- Move to the next course ID.
 v_course_id := v_course_id + 1;
END LOOP;
-- Display the final total credits.
DBMS_OUTPUT.PUT_LINE(
'Final Total Credits: ' || v_total_credits
 );
-- Display the final total tuition.
DBMS_OUTPUT.PUT_LINE(
'Final Total Tuition: RWF ' ||
TO_CHAR(v_total_tuition, '999,999,999')
);
-- Display the average cost per credit.
DBMS_OUTPUT.PUT_LINE(
'Average Cost per Credit: RWF ' ||
 TO_CHAR(
 v_total_tuition / v_total_credits,
 '999,999,999'
)
);
END;
/


-- ===========================================
-- task e2: while loop - department salary report
-- student: muhirwa evase | id: 27957
-- ===========================================

set serveroutput on;

declare

 cursor employee_cursor is
select first_name, last_name, salary
from employees
where department = 'Computer Science';
v_first_name employees.first_name%type;
v_last_name employees.last_name%type;
v_salary employees.salary%type;
v_total_employees number := 0;
v_total_salary number := 0;
v_high_earners number := 0;
v_low_earners number := 0;
v_highest_salary employees.salary%type := 0;
v_highest_name varchar2(100);

begin

open employee_cursor;
fetch employee_cursor into v_first_name, v_last_name, v_salary;
while employee_cursor%found loop
-- count the employee
v_total_employees := v_total_employees + 1;
-- add salary to the total
 v_total_salary := v_total_salary + v_salary;
-- count high earners
if v_salary > 75000 then
v_high_earners := v_high_earners + 1;
 end if;
 -- count low earners
 if v_salary < 65000 then
v_low_earners := v_low_earners + 1;
end if;
 -- find the highest-paid employee
 if v_salary > v_highest_salary then
 v_highest_salary := v_salary;
v_highest_name := v_first_name || ' ' || v_last_name;
 end if;
-- fetch the next employee
fetch employee_cursor into v_first_name, v_last_name, v_salary;
 end loop;
 close employee_cursor;
 -- print the final report
 dbms_output.put_line('===== Computer Science Salary Report =====');
 dbms_output.put_line('Total Employees: ' || v_total_employees);
dbms_output.put_line('Total Salary Bill: RWF ' ||
 to_char(v_total_salary, '999,999,999'));
dbms_output.put_line('Average Salary: RWF ' ||
to_char(v_total_salary / v_total_employees, '999,999.00'));
 dbms_output.put_line('High Earners (>75k): ' || v_high_earners);
 dbms_output.put_line('Low Earners (<65k): ' || v_low_earners);
 dbms_output.put_line('Highest Paid: ' || v_highest_name ||
    ' - RWF ' ||
to_char(v_highest_salary, '999,999'));
 dbms_output.put_line('==========================================');
end;
/


-- ===========================================
-- task e3: for loop - academic performance table
-- student: muhirwa evase | id: 27957
-- ===========================================

set serveroutput on;

declare
 v_first_name students.first_name%type;
 v_last_name students.last_name%type;
 v_gpa students.gpa%type;
v_enrollments number;
 v_performance varchar2(30);
v_course_load varchar2(20);
v_students_printed number := 0;
v_summa number := 0;
v_magna number := 0;
v_cum number := 0;
v_satisfactory number := 0;
v_probation number := 0;

begin

for i in 1001..1010 loop
-- fetch the student's name and gpa
select first_name, last_name, gpa
into v_first_name, v_last_name, v_gpa
from students
where student_id = i;
-- count the student's enrollments
 select count(*)
 into v_enrollments
from enrollments
where student_id = i;
 -- assign performance label using a searched case
 case
when v_gpa >= 3.9 then
v_performance := 'Summa Cum Laude';
when v_gpa >= 3.7 then
v_performance := 'Magna Cum Laude';
when v_gpa >= 3.5 then
 v_performance := 'Cum Laude';
 when v_gpa >= 3.0 then
v_performance := 'Satisfactory';
else
v_performance := 'Probation';
end case;
-- assign course load using a second case
case
 when v_enrollments <= 1 then
v_course_load := 'Under-enrolled';
when v_enrollments <= 3 then
v_course_load := 'Normal Load';
 else
v_course_load := 'Full Load';
end case;
-- count students printed
v_students_printed := v_students_printed + 1;
 -- count students in each performance category
case v_performance
 when 'Summa Cum Laude' then
 v_summa := v_summa + 1;
 when 'Magna Cum Laude' then
v_magna := v_magna + 1;
when 'Cum Laude' then
 v_cum := v_cum + 1;
 when 'Satisfactory' then
 v_satisfactory := v_satisfactory + 1;
when 'Probation' then
v_probation := v_probation + 1;
 end case;
-- print one row for the student
dbms_output.put_line(
 'ID:' || i ||
' | ' || v_first_name || ' ' || v_last_name ||
 ' | GPA:' || v_gpa ||
 ' | ' || v_performance ||
 ' | ' || v_course_load
 );
    end loop;

    -- print summary
dbms_output.put_line('------------------------------------------');
dbms_output.put_line('Students Printed: ' || v_students_printed);
dbms_output.put_line('Summa Cum Laude: ' || v_summa);
dbms_output.put_line('Magna Cum Laude: ' || v_magna);
dbms_output.put_line('Cum Laude: ' || v_cum);
dbms_output.put_line('Satisfactory: ' || v_satisfactory);
dbms_output.put_line('Probation: ' || v_probation);
dbms_output.put_line('------------------------------------------');

end;
/


-- ===========================================
-- task f1: combined challenge - employee profile report
-- student: muhirwa evase | id: 27957
-- ===========================================

set serveroutput on;

declare

-- full employee record using %rowtype
v_employee employees%rowtype;
-- service information
v_years_service number;
v_service_status varchar2(30);
-- salary analysis
v_pay_grade number;
v_raise_status varchar2(30);
v_proposed_salary number := 0;
-- department summary
v_colleagues number := 0;
v_highest_salary employees.salary%type := 0;
v_colleagues_more number := 0;

begin

-- step 1: fetch tom's complete employee record
select *
into v_employee
from employees
where employee_id = 5;
-- calculate years of service
v_years_service :=
months_between(sysdate, v_employee.hire_date) / 12;
 -- classify service status
if v_years_service < 2 then
v_service_status := 'Probationary';
 elsif v_years_service <= 5 then
v_service_status := 'Confirmed';
 else
 v_service_status := 'Senior Staff';
end if;
    -- step 2: assign pay grade
    -- pay grade ranges:
    -- grade 1: salary >= 100,000
    -- grade 2: salary 90,000 - 99,999
    -- grade 3: salary 80,000 - 89,999
    -- grade 4: salary 70,000 - 79,999
    -- grade 5: salary < 70,000

case
when v_employee.salary >= 100000 then
 v_pay_grade := 1;
 when v_employee.salary >= 90000 then
v_pay_grade := 2;
when v_employee.salary >= 80000 then
v_pay_grade := 3;
when v_employee.salary >= 70000 then
 v_pay_grade := 4;
else
 v_pay_grade := 5;
end case;
-- check whether a raise is recommended
if v_years_service > 3
and v_employee.salary < 85000 then
 v_raise_status := 'Raise recommended';
v_proposed_salary := v_employee.salary * 1.10;
 else
v_raise_status := 'No raise due';
 v_proposed_salary := v_employee.salary;
 end if;

 -- step 3: department summary
for emp in (
 select *
 from employees
 where department = v_employee.department
    )
loop

 -- find highest salary in the department
if emp.salary > v_highest_salary then
v_highest_salary := emp.salary;
 end if;
-- process colleagues only
if emp.employee_id <> v_employee.employee_id then
v_colleagues := v_colleagues + 1;
-- count colleagues earning more than tom
if emp.salary > v_employee.salary then
 v_colleagues_more := v_colleagues_more + 1;
 end if;
end if;
end loop;
-- step 4: employee profile report
dbms_output.put_line('========================================');
dbms_output.put_line(' EMPLOYEE PROFILE REPORT');
dbms_output.put_line(' AUCA Staff Records System');
dbms_output.put_line('========================================');
dbms_output.put_line(
'Employee: ' ||
v_employee.first_name || ' ' ||
v_employee.last_name ||
' (ID: ' || v_employee.employee_id || ')'
);
dbms_output.put_line(
'Department: ' || v_employee.department
);
dbms_output.put_line(
'Job Title: ' || v_employee.job_title
);
dbms_output.put_line(
'Hire Date: ' ||
to_char(v_employee.hire_date, 'DD-MON-YY') ||
' | Years of Service: ' ||
to_char(v_years_service, '0.0')
);

dbms_output.put_line(
'Service Status: ' || v_service_status
);
dbms_output.put_line('----------------------------------------');
dbms_output.put_line(
'Salary: RWF ' ||
to_char(v_employee.salary, '999,999') ||
' | Pay Grade: ' || v_pay_grade
);
dbms_output.put_line(
'Raise Status: ' || v_raise_status
 );

 dbms_output.put_line(
'Proposed Salary: RWF ' ||
to_char(v_proposed_salary, '999,999')
 );
dbms_output.put_line('----------------------------------------');
 dbms_output.put_line(
'Dept. Colleagues: ' || v_colleagues
);
dbms_output.put_line(
'Dept. Highest Salary: RWF ' ||
to_char(v_highest_salary, '999,999')
    );
dbms_output.put_line(
'Colleagues Earning More: ' ||
 v_colleagues_more
 );
dbms_output.put_line('========================================');
end;
/


-- ===========================================
-- task g1: computer science salary report
-- student: muhirwa evase | id: 27957
-- ===========================================

select
count(*) as total_employees,
sum(salary) as total_salary_bill,
round(avg(salary), 2) as average_salary,
sum(
case
when salary > 75000 then 1
 else 0
end
) as high_earners,
 sum(
 case
when salary < 65000 then 1
else 0
 end
) as low_earners,
 max(salary) as highest_salary,
max(first_name || ' ' || last_name)
keep (dense_rank last order by salary) as highest_paid
from employees
where department = 'Computer Science';