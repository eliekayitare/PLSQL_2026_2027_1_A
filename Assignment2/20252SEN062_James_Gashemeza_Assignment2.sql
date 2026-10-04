----Names:Gashemeza James
---ID:20252SEN062
 ---Database development pl/sql Assignment2

---Section A:SQL Recap
---A
--Answer
SELECT d.department_name,
       d.location,
       COUNT(e.employee_id) AS employee_count,
       NVL(SUM(e.salary), 0) AS total_salary_bill,
       NVL(ROUND(AVG(e.salary), 2), 0) AS average_salary,
       ( SELECT COUNT(*) FROM courses c
     WHERE c.department = d.department_name   ) AS course_count FROM departments d
LEFT JOIN employees e
    ON e.department = d.department_name
GROUP BY d.department_name, d.location ORDER BY total_salary_bill DESC;

--B:Answer
select d.department_name,d.budget,sum(e.salary)as total_salary_bill from
 departments d join employees e on e.department=d.department_name
group by d.department_name,d.budget having total_salary_bill>d.budget;

----Section B:Variables, %TYPE, %ROWTYPE and DBMS_OUTPUT 
--  B1:Answer  
SET SERVEROUTPUT ON;

DECLARE
    v_course_name VARCHAR2(100) := 'Database Management Systems';
    v_credits NUMBER(1) := 4;
    v_semester_start DATE := DATE '2024-09-01';
    v_heavy_course BOOLEAN;
BEGIN
    IF v_credits >= 3 THEN
        v_heavy_course := TRUE;
    ELSE
        v_heavy_course := FALSE;
    END IF;
    DBMS_OUTPUT.PUT_LINE('Course: ' || v_course_name);
    DBMS_OUTPUT.PUT_LINE('Credits: ' || v_credits);
    DBMS_OUTPUT.PUT_LINE('Semester Start: ' ||
                         TO_CHAR(v_semester_start, 'DD-MON-RR'));
    IF v_heavy_course THEN
        DBMS_OUTPUT.PUT_LINE('Heavy Course: TRUE');
    ELSE
        DBMS_OUTPUT.PUT_LINE('Heavy Course: FALSE');
    END IF;
END;
/

---B2 Answer
set serveroutput on
accept cid number prompt'enter the cid'
declare
v_cid number:=&cid;
v_course_name courses.course_name%type;
v_instructor courses.instructor%type;
v_credits courses.credits%type;
v_max_students courses.max_students%type;
begin
select  course_name,instructor,credits,
max_students  into v_course_name,v_instructor,v_credits,v_max_students
from courses where course_id=v_cid;
if v_max_students<=25 then
dbms_output.put_line('limited seats available!');
end if;
dbms_output.put_line(v_course_name);
dbms_output.put_line(v_instructor);
dbms_output.put_line(v_credits);
dbms_output.put_line(v_max_students);
exception
when no_data_found then
dbms_output.put_line('no course matching' ||v_cid || 'found');
end;
/

---B3 Answer:
SET SERVEROUTPUT ON;

DECLARE
    v_employee employees%ROWTYPE;
    v_years_worked NUMBER;
BEGIN
    SELECT *
    INTO v_employee
    FROM employees
    WHERE employee_id = 22;
    DBMS_OUTPUT.PUT_LINE('Full Name: ' ||
v_employee.first_name || ' ' ||v_employee.last_name);
    DBMS_OUTPUT.PUT_LINE('Department: ' ||
                         v_employee.department);

    DBMS_OUTPUT.PUT_LINE('Salary: ' || v_employee.salary);
 DBMS_OUTPUT.PUT_LINE('Hire Year: ' || EXTRACT(YEAR FROM v_employee.hire_date));
 v_years_worked :=
        TRUNC(MONTHS_BETWEEN(SYSDATE, v_employee.hire_date) / 12);
 DBMS_OUTPUT.PUT_LINE('Complete Years Worked: ' ||
                         v_years_worked);
END;
/


--section c
--C2:Answer
set serveroutput on
declare
v_course_name varchar2(50);
v_max_students number;
v_max_message varchar2(100);
v_enrolled number;
begin
select c.course_name,c.max_students,count(e.student_id) as student_count
INTO v_course_name,
     v_max_students,
     v_enrolled
FROM enrollments e
LEFT JOIN courses c
    ON c.course_id = e.course_id
WHERE c.course_id = 103
GROUP BY c.course_name, c.max_students;
IF v_enrolled < v_max_students * 0.5 THEN
        v_max_message := 'Open, plenty of seats available';

    ELSIF v_enrolled <= v_max_students * 0.8 THEN
        v_max_message := 'Filling up, limited seats';

    ELSIF v_enrolled < v_max_students THEN
        v_max_message := 'Almost full, enroll soon';

    ELSE
        v_max_message := 'FULL, enrollment closed';
    END IF;

    DBMS_OUTPUT.PUT_LINE(v_course_name);
    DBMS_OUTPUT.PUT_LINE('Maximum Capacity: ' || v_max_students);
    DBMS_OUTPUT.PUT_LINE('Current Enrollment: ' || v_enrolled);
    DBMS_OUTPUT.PUT_LINE('Availability Status: ' || v_max_message);

END;
/

--C3 Answer
set serveroutput on
declare
v_student students%rowtype;
v_age number;
v_age_message varchar2(100);
v_age_cohort varchar(50);
begin
select * into v_student from students where student_id=1020;
v_age:=trunc(months_between(sysdate, v_student.date_of_birth)/12);
if v_age<18 then
v_age_message:='Minor student, parental consent required' ;
elsif v_age>=18 and v_age<=25 then
v_age_message:='Traditional student age' ;
else
v_age_message:= 'Mature student, eligible for the evening program' ;
end if;
if extract(year from v_student.enrollment_date)=2023 then
v_age_cohort:= 'First-year cohort (2023)';
else 
v_age_cohort:= 'First-year cohort (2023)';
end if;
dbms_output.put_line('v_age:'|| v_age );
dbms_output.put_line('v_age_message:' || v_age_message);
dbms_output.put_line(v_age_cohort);
end;
/

--SECTION D:CASE Statements and Expressions
--D1
SET SERVEROUTPUT ON;
DECLARE
    v_score          NUMBER;
    v_stored_grade   VARCHAR2(20);
    v_computed_grade VARCHAR2(20);
BEGIN
    SELECT score, grade
    INTO v_score, v_stored_grade
    FROM enrollments
    WHERE enrollment_id = 5;
    CASE
        WHEN v_score IS NULL THEN
            v_computed_grade := 'Not yet graded';
        WHEN v_score >= 90 THEN
            v_computed_grade := 'A';
        WHEN v_score >= 80 THEN
            v_computed_grade := 'B';
        WHEN v_score >= 70 THEN
            v_computed_grade := 'C';
        WHEN v_score >= 60 THEN
            v_computed_grade := 'D';
        ELSE
            v_computed_grade := 'F';
    END CASE;
    IF v_stored_grade = v_computed_grade THEN
        DBMS_OUTPUT.PUT_LINE('Grade match: YES');
    ELSE
        DBMS_OUTPUT.PUT_LINE(
            'Grade match: NO (stored ' ||
            v_stored_grade ||
            ', computed ' ||
            v_computed_grade || ')'
        );
    END IF;
END;
/

--D2:Answer
set serveroutput on
declare
v_department_name varchar2(50);
v_building_code varchar2(30);
v_budget number;
v_budget_status varchar2(50);
begin
select department_name,budget into v_department_name, 
v_budget from departments where department_name='Computer Science';
case
when v_department_name='Computer Science' then
v_building_code:='BLD-CS | ICT Wing';
when v_department_name='Mathematics'  then
v_building_code:='BLD-MT | Science Wing';
when v_department_name='Business'  then
v_building_code:='BLD-BS | Commerce Wing';
when v_department_name='Engineering' then
v_building_code:='BLD-EN | Technical Wing';
when v_department_name='Psychology'  then
v_building_code:='BLD-PS | Humanities Wing';
else
v_building_code:='BLD-GN | General Wing';
end case;

 case 
when v_budget>600000 then
v_budget_status:='Well Funded';
when v_budget>=400000 and v_budget<=600000 then
v_budget_status:='Adequately Funded';
else  
v_budget_status:='Underfunded';
end case;
dbms_output.put_line('department:' || v_department_name);
dbms_output.put_line('building code:' || v_building_code);
dbms_output.put_line('budget:' || v_budget);
dbms_output.put_line('budget status:' || v_budget_status);
end;
/

---D3 Answer
set serveroutput on
declare
v_first_name varchar2(50);
v_last_name varchar2(50);
v_salary number;
v_job_title varchar2(50);
v_rank number ;
v_rank_title varchar2(20);
begin
select first_name,last_name,job_title,salary into v_first_name,v_last_name,v_job_title,
 v_salary from employees where employee_id=14;
case 
when v_job_title='full professor' then
v_rank :=1;
v_rank_title:='Senior Academic';
when v_job_title='Associate professor' then
v_rank :=2;
v_rank_title:='Mid Academic';
when v_job_title='Assistant professor' then
v_rank :=3;
v_rank_title:='junior Academic';
when v_job_title like '%Developer' or v_job_title like '%Engineer' then
v_rank :=4;
v_rank_title:='Technician Staff';
when v_job_title like '%Adimn' or v_job_title like '%Coordinator' then
v_rank :=5;
v_rank_title:='Administrative Staff';
else
v_rank :=6;
v_rank_title:='General Staff';
end case;
dbms_output.put_line('first name is:' || v_first_name);
dbms_output.put_line('last name is:' || v_last_name);
dbms_output.put_line(' job title is:' || v_job_title);
dbms_output.put_line('rank is:'|| v_rank);
dbms_output.put_line('rank tile is:' || v_rank_title);
if v_rank>=2 and v_salary<100000 then
dbms_output.put_line('promotion eligible');
else
dbms_output.put_line('not eligible for promotion');
end if;
end;
/ 

--Section E: Loops
E1

SET SERVEROUTPUT ON;
DECLARE
    v_course_id       NUMBER := 101;
    v_course_name     VARCHAR2(100);
    v_credits         NUMBER;
    v_total_credits   NUMBER := 0;
    v_total_tuition   NUMBER := 0;
BEGIN

    LOOP

        SELECT course_name, credits
        INTO v_course_name, v_credits
        FROM courses
        WHERE course_id = v_course_id;

        v_total_credits := v_total_credits + v_credits;

        v_total_tuition := v_total_tuition + (v_credits * 150000);

        DBMS_OUTPUT.PUT_LINE(
            'Added: ' || v_course_name || ' (' || v_credits || ') | Total: ' ||
 v_total_credits || ' credits | RWF ' ||v_total_tuition
        );
        EXIT WHEN v_total_credits >= 15;
        v_course_id := v_course_id + 1;
    END LOOP;

    DBMS_OUTPUT.PUT_LINE('Final Total: ' || v_total_credits || ' credits');
    
    DBMS_OUTPUT.PUT_LINE('Final Tuition: RWF ' || v_total_tuition);

    DBMS_OUTPUT.PUT_LINE('Average Cost per Credit: RWF ' || (v_total_tuition / v_total_credits));
END;
/ 

----E2

SET SERVEROUTPUT ON;

DECLARE
    CURSOR emp_cursor IS
        SELECT first_name, last_name, salary
FROM employees WHERE department = 'Computer Science';
 v_first_name      VARCHAR2(50);
 v_last_name       VARCHAR2(50);
    v_salary          NUMBER;

    v_total_employees NUMBER := 0;
    v_total_salary    NUMBER := 0;
    v_high_earners    NUMBER := 0;
    v_low_earners     NUMBER := 0;

    v_highest_salary  NUMBER := 0;
    v_highest_name    VARCHAR2(100);

BEGIN
    OPEN emp_cursor;

    FETCH emp_cursor INTO v_first_name, v_last_name, v_salary;

    WHILE emp_cursor%FOUND LOOP

        v_total_employees := v_total_employees + 1;

        v_total_salary := v_total_salary + v_salary;

        IF v_salary > 75000 THEN
            v_high_earners := v_high_earners + 1;
        END IF;

        IF v_salary < 65000 THEN
            v_low_earners := v_low_earners + 1;
        END IF;

        IF v_salary > v_highest_salary THEN
            v_highest_salary := v_salary;
            v_highest_name := v_first_name || ' ' || v_last_name;
        END IF;
FETCH emp_cursor INTO v_first_name, v_last_name, v_salary;
 END LOOP;
 CLOSE emp_cursor;

    DBMS_OUTPUT.PUT_LINE('===== Computer Science Salary Report =====');
    DBMS_OUTPUT.PUT_LINE('Total Employees: ' || v_total_employees);
    DBMS_OUTPUT.PUT_LINE('Total Salary Bill: RWF ' || v_total_salary);
    DBMS_OUTPUT.PUT_LINE('Average Salary: RWF ' ||
                         (v_total_salary / v_total_employees));
    DBMS_OUTPUT.PUT_LINE('High Earners (>75k): ' || v_high_earners);
    DBMS_OUTPUT.PUT_LINE('Low Earners (<65k): ' || v_low_earners);
    DBMS_OUTPUT.PUT_LINE('Highest Paid: ' ||
                         v_highest_name || ' - RWF ' ||
                         v_highest_salary);
    DBMS_OUTPUT.PUT_LINE('==========================================');
END;
/

---E3
SET SERVEROUTPUT ON;

DECLARE
    v_first_name       VARCHAR2(50);
    v_last_name        VARCHAR2(50);
    v_gpa              NUMBER;
    v_enrollments      NUMBER;

    v_performance      VARCHAR2(30);
    v_course_load      VARCHAR2(30);

    v_students_printed NUMBER := 0;

    v_summa            NUMBER := 0;
    v_magna             NUMBER := 0;
    v_cum               NUMBER := 0;
    v_satisfactory      NUMBER := 0;
    v_probation         NUMBER := 0;

BEGIN

    FOR i IN 1001..1010 LOOP

 SELECT first_name, last_name, gpa
INTO v_first_name, v_last_name, v_gpa
 FROM students WHERE student_id = i;

SELECT COUNT(*)
INTO v_enrollments FROM enrollments WHERE student_id = i;

        CASE
WHEN v_gpa >= 3.9 THEN
v_performance := 'Summa Cum Laude';
v_summa := v_summa + 1;

WHEN v_gpa >= 3.7 THEN
 v_performance := 'Magna Cum Laude';
v_magna := v_magna + 1;
 WHEN v_gpa >= 3.5 THEN
v_performance := 'Cum Laude';
 v_cum := v_cum + 1;

            WHEN v_gpa >= 3.0 THEN
v_performance := 'Satisfactory';
 v_satisfactory := v_satisfactory + 1;
            ELSE
 v_performance := 'Probation';
 v_probation := v_probation + 1;
        END CASE;

        CASE
WHEN v_enrollments <= 1 THEN
v_course_load := 'Under-enrolled';
 WHEN v_enrollments <= 3 THEN
v_course_load := 'Normal Load';

            ELSE
 v_course_load := 'Full Load';
        END CASE;


        v_students_printed := v_students_printed + 1;

        DBMS_OUTPUT.PUT_LINE(
            'ID:' || i ||
            ' | ' || v_first_name || ' ' || v_last_name ||
            ' | GPA:' || v_gpa ||
            ' | ' || v_performance ||
            ' | ' || v_course_load
        );

    END LOOP;

    DBMS_OUTPUT.PUT_LINE('');
    DBMS_OUTPUT.PUT_LINE('Students Printed: ' || v_students_printed);

    DBMS_OUTPUT.PUT_LINE('Performance Counts:');
    DBMS_OUTPUT.PUT_LINE('Summa Cum Laude: ' || v_summa);
    DBMS_OUTPUT.PUT_LINE('Magna Cum Laude: ' || v_magna);
    DBMS_OUTPUT.PUT_LINE('Cum Laude: ' || v_cum);
    DBMS_OUTPUT.PUT_LINE('Satisfactory: ' || v_satisfactory);
    DBMS_OUTPUT.PUT_LINE('Probation: ' || v_probation);

END;
/

---SECTION F:

--F1

set serveroutput on 
declare
v_employee employees%rowtype;
v_years_service number;
v_service varchar2(40);
v_pay_grade NUMBER;
v_raise_status VARCHAR2(30);
v_proposed_salary NUMBER;
v_emp             employees%ROWTYPE;
v_colleagues      NUMBER := 0;
v_highest_salary  NUMBER := 0;
v_earning_more    NUMBER := 0;
begin 
select * into v_employee from employees where employee_id=5;
v_years_service:=trunc(months_between(sysdate,v_employee.hire_date)/12);
if v_years_service < 2 then
v_service:='Probationary'; 
elsif v_years_service >=2 and v_years_service <= 5 then 
v_service:='Confirmed';
else
v_service:='Senior Staff';
end if;
 CASE
WHEN v_employee.salary < 60000 THEN
v_pay_grade := 1;

 WHEN v_employee.salary < 70000 THEN
v_pay_grade := 2;

 WHEN v_employee.salary < 80000 THEN
 v_pay_grade := 3;

WHEN v_employee.salary < 90000 THEN
v_pay_grade := 4;

ELSE v_pay_grade := 5;
    END CASE;
    
 IF v_years_service > 3 AND v_employee.salary < 85000 THEN
v_raise_status := 'Raise recommended';
 v_proposed_salary := v_employee.salary * 1.10;
    ELSE
 v_raise_status := 'No raise due';
 v_proposed_salary := v_employee.salary;
    END IF;

FOR emp IN (
 SELECT employee_id, salary
 FROM employees
 WHERE department = v_employee.department
    ) LOOP

IF emp.employee_id <> v_employee.employee_id THEN
v_colleagues := v_colleagues + 1;
        END IF;
        
IF emp.salary > v_highest_salary THEN
v_highest_salary := emp.salary;
        END IF;

IF emp.employee_id <> v_employee.employee_id
 AND emp.salary > v_employee.salary THEN
v_earning_more := v_earning_more + 1;
        END IF;

    END LOOP;    
dbms_output.put_line(v_employee.hire_date);
dbms_output.put_line(v_years_service);
dbms_output.put_line(v_service);
DBMS_OUTPUT.PUT_LINE(v_pay_grade);
DBMS_OUTPUT.PUT_LINE(v_raise_status);
DBMS_OUTPUT.PUT_LINE(v_proposed_salary);
DBMS_OUTPUT.PUT_LINE('Colleagues: ' || v_colleagues);
DBMS_OUTPUT.PUT_LINE('Highest Salary: ' || v_highest_salary);
DBMS_OUTPUT.PUT_LINE('Earning More: ' || v_earning_more);
end;
/

---SECTINN G:

---ANSWER
SELECT department,
       COUNT(*) AS total_employees,
       SUM(salary) AS total_salary_bill,
       AVG(salary) AS average_salary,
       SUM(CASE WHEN salary > 75000 THEN 1 ELSE 0 END) AS high_earners,
       SUM(CASE WHEN salary < 65000 THEN 1 ELSE 0 END) AS low_earners,
       MAX(salary) AS highest_salary
FROM employees
WHERE department = 'Computer Science'
GROUP BY department;
