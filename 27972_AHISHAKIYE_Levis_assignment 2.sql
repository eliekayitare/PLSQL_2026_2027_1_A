Task A1 a
select 
    d.department_name,
    d.location,count(e.employee_id) as number_of_employees,coalesce(sum(e.salary), 0) as total_salary_bill,round(coalesce(avg(e.salary), 0), 2) as average_salary,
(select count(*) from courses c where c.department = d.department_name
) as
number_of_courses
from departments d
left join  employees e on e.department = d.department_name
group by d.department_name,d.location
order by total_salary_bill desc;



Task A1 b

select d.department_name,d.budget,sum(e.salary) as total_salary_bill,(sum(e.salary) - d.budget) as amount_over_budget
from departments d join employees e on e.department = d.department_name
group by d.department_name, d.budget
having sum(e.salary) > d.budget;



Task B1

set serveroutput on;

declare
    v_course_name varchar2(100):='database management systems';
    v_credits number(1):= 4;
    v_start_date date:= date '2024-09-01';
    v_heavy_course boolean:= (v_credits >= 3);
    v_heavy_text varchar2(5);
begin
    if v_heavy_course then
        v_heavy_text := 'true';
    else
        v_heavy_text := 'false';
    end if;
    dbms_output.put_line('course: ' || v_course_name);
    dbms_output.put_line('credits: ' || v_credits);
    dbms_output.put_line('semester start: ' || to_char(v_start_date, 'dd-mon-yy'));
    dbms_output.put_line('heavy course: ' || v_heavy_text);
end;
/

task B2

set serveroutput on;

declare
    v_course_name courses.course_name%type;
    v_instructor courses.instructor%type;
    v_credits courses.credits%type;
    v_max_students courses.max_students%type;
begin
    select course_name, instructor, credits, max_students
    into v_course_name, v_instructor, v_credits, v_max_students
    from courses
    where course_id = 110;

    dbms_output.put_line('course: ' || v_course_name);
    dbms_output.put_line('instructor: ' || v_instructor);
    dbms_output.put_line('credits: ' || v_credits);
    dbms_output.put_line('max students: ' || v_max_students);

    if v_max_students <= 25 then
        dbms_output.put_line('limited seats available!');
    end if;
end;
/

Task B3

set serveroutput on;

declare
    v_emp employees%rowtype;
    v_hire_year number;
    v_years_worked number;
begin
    select *
    into v_emp
    from employees
    where employee_id = 22;

    v_hire_year := extract(year from v_emp.hire_date);
    v_years_worked := floor(months_between(sysdate, v_emp.hire_date) / 12);

    dbms_output.put_line('name: ' || v_emp.first_name || ' ' || v_emp.last_name);
    dbms_output.put_line('department: ' || v_emp.department);
    dbms_output.put_line('salary: ' || v_emp.salary);
    dbms_output.put_line('hire year: ' || v_hire_year);
    dbms_output.put_line('years worked: ' || v_years_worked);
end;
/

Task C1


set serveroutput on;

declare
    v_emp employees%rowtype;
    v_total_earnings number;
begin
    select *
    into v_emp
    from employees
    where employee_id = 1;
v_total_earnings := v_emp.salary + (v_emp.salary * nvl(v_emp.commission_pct, 0));
 if v_emp.commission_pct is not null and v_emp.salary > 80000 then
        dbms_output.put_line('high-value manager with commission');
    elsif v_emp.commission_pct is not null and v_emp.salary <= 80000 then
        dbms_output.put_line('manager with commission, standard tier');
    elsif v_emp.commission_pct is null and v_emp.salary > 90000 then
        dbms_output.put_line('senior employee, consider adding a commission incentive');
    else
        dbms_output.put_line('standard employee profile');
    end if;

    dbms_output.put_line('total potential earnings: ' || v_total_earnings);
end;
/

Task C2

set serveroutput on;

declare
    v_course_id courses.course_id%type := 103;
    v_course_name courses.course_name%type;
    v_max_students courses.max_students%type;
    v_enrolled_count number;
    v_status varchar2(50);
begin
    
    select course_name, max_students
    into v_course_name, v_max_students
    from courses
    where course_id = v_course_id;

    
    select count(*)
    into v_enrolled_count
    from enrollments
    where course_id = v_course_id;

   
    if v_enrolled_count < (v_max_students * 0.5) then
        v_status := 'Open, plenty of seats available';
    elsif v_enrolled_count between (v_max_students * 0.5) and (v_max_students * 0.8) then
        v_status := 'Filling up, limited seats';
    elsif v_enrolled_count > (v_max_students * 0.8) and v_enrolled_count < v_max_students then
        v_status := 'Almost full, enroll soon';
    else
        v_status := 'FULL, enrollment closed';
    end if;

    
    dbms_output.put_line('Course Name:         ' || v_course_name);
    dbms_output.put_line('Maximum Capacity:    ' || v_max_students);
    dbms_output.put_line('Current Enrollment:  ' || v_enrolled_count);
    dbms_output.put_line('Availability Status: ' || v_status);
    
exception
    when no_data_found then
        dbms_output.put_line('Error: Course ID ' || v_course_id || ' does not exist.');
    when others then
        dbms_output.put_line('An unexpected error occurred: ' || sqlerrm);
end;
/

Task C3

set serveroutput on;

declare
    v_student_id students.student_id%type := 1020;
    v_first_name students.first_name%type;
    v_last_name students.last_name%type;
    v_dob students.date_of_birth%type;
    v_enroll_date students.enrollment_date%type;
    v_age number;
    v_enroll_year varchar2(4);
begin
    
    select first_name, last_name, date_of_birth, enrollment_date
    into v_first_name, v_last_name, v_dob, v_enroll_date
    from students
    where student_id = v_student_id;

    
    v_age := trunc(months_between(sysdate, v_dob) / 12);
    
   
    v_enroll_year := to_char(v_enroll_date, 'yyyy');

   
    dbms_output.put_line('Student Name:    ' || v_first_name || ' ' || v_last_name);
    dbms_output.put_line('Age:             ' || v_age);

    
    if v_age < 18 then
        dbms_output.put_line('Age Status: Minor student, parental consent required');
    elsif v_age >= 18 and v_age <= 25 then
        dbms_output.put_line('Age Status: Traditional student age');
    else
        dbms_output.put_line('Age Status: Mature student, eligible for the evening program');
    end if;

    
    if v_enroll_year = '2023' then
        dbms_output.put_line('Enrollment Note: First-year cohort (2023)');
    else
        dbms_output.put_line('Enrollment Note: Joined in [' || v_enroll_year || ']');
    end if;

exception
    when no_data_found then
        dbms_output.put_line('Error: Student ID ' || v_student_id || ' does not exist.');
    when others then
        dbms_output.put_line('An unexpected error occurred: ' || sqlerrm);
end;
/

Task D1

set serveroutput on;

declare
    v_enrollment_id enrollments.enrollment_id%type := 5;
    v_score enrollments.score%type;
    v_stored_grade enrollments.grade%type;
    v_computed_grade varchar2(20);
begin
    
    select score, grade
    into v_score, v_stored_grade
    from enrollments
    where enrollment_id = v_enrollment_id;

    
    case 
        when v_score is null then 
            v_computed_grade := 'Not yet graded';
        when v_score >= 90 then 
            v_computed_grade := 'A';
        when v_score >= 80 and v_score < 90 then 
            v_computed_grade := 'B';
        when v_score >= 70 and v_score < 80 then 
            v_computed_grade := 'C';
        when v_score >= 60 and v_score < 70 then 
            v_computed_grade := 'D';
        else 
            v_computed_grade := 'F';
    end case;

    
    dbms_output.put_line('Enrollment ID:  ' || v_enrollment_id);
    dbms_output.put_line('Score:          ' || nvl(to_char(v_score), 'NULL'));

   
    if (v_stored_grade is null and v_computed_grade = 'Not yet graded') or (v_stored_grade = v_computed_grade) then
        dbms_output.put_line('Grade match:    YES');
    else
        dbms_output.put_line('Grade match:    NO (stored ' || nvl(v_stored_grade, 'NULL') || ', computed ' || v_computed_grade || ')');
    end if;

exception
    when no_data_found then
        dbms_output.put_line('error: enrollment id ' || v_enrollment_id || ' does not exist.');
    when others then
        dbms_output.put_line('an unexpected error occurred: ' || sqlerrm);
end;
/

Task D2

set serveroutput on;

declare
    v_dept_name departments.department_name%type := 'Computer Science';
    v_budget departments.budget%type;
    v_building_code varchar2(50);
    v_budget_status varchar2(30);
begin
   
    select budget
    into v_budget
    from departments
    where department_name = v_dept_name;
 case v_dept_name
        when 'Computer Science' then v_building_code := 'BLD-CS | ICT Wing';
        when 'Mathematics' then v_building_code := 'BLD-MT | Science Wing';
        when 'Business' then v_building_code := 'BLD-BS | Commerce Wing';
        when 'Engineering' then v_building_code := 'BLD-EN | Technical Wing';
        when 'Psychology' then v_building_code := 'BLD-PS | Humanities Wing';
        else     v_building_code := 'BLD-GN | General Wing';
    end case;

    
    v_budget_status := case 
        when v_budget > 600000 then 'Well Funded'
        when v_budget >= 400000 and v_budget <= 600000 then 'Adequately Funded'
        else 'Underfunded'
    end;

   
    dbms_output.put_line('Department:    ' || v_dept_name);
    dbms_output.put_line('Building Code: ' || v_building_code);
    dbms_output.put_line('Budget:        ' || to_char(v_budget, '999,999,999.00'));
    dbms_output.put_line('Budget Status: ' || v_budget_status);

exception
    when no_data_found then
        dbms_output.put_line('error: department ' || v_dept_name || ' does not exist.');
    when others then
        dbms_output.put_line('an unexpected error occurred: ' || sqlerrm);
end;
/

Task D3

set serveroutput on;

declare
    v_employee_id employees.employee_id%type := 14;
    v_first_name employees.first_name%type;
    v_last_name  employees.last_name%type;
    v_job_title employees.job_title%type;
    v_salary employees.salary%type;
    v_rank_num number;
    v_rank_title varchar2(30);
begin
    
    select first_name, last_name, job_title, salary
    into v_first_name, v_last_name, v_job_title, v_salary
    from employees
    where employee_id = v_employee_id;

    
    case 
        when v_job_title = 'Full Professor' then
            v_rank_num   := 1;
            v_rank_title := 'Senior Academic';
        when v_job_title = 'Associate Professor' then
            v_rank_num   := 2;
            v_rank_title := 'Mid Academic';
        when v_job_title = 'Assistant Professor' then
            v_rank_num   := 3;
            v_rank_title := 'Junior Academic';
        when v_job_title like '%Developer%' or v_job_title like '%Engineer%' then
            v_rank_num   := 4;
            v_rank_title := 'Technical Staff';
        when v_job_title like '%Admin%' or v_job_title like '%Coordinator%' then
            v_rank_num   := 5;
            v_rank_title := 'Administrative Staff';
        else
            v_rank_num   := 6;
            v_rank_title := 'General Staff';
    end case;

    
    dbms_output.put_line('Employee Name:    ' || v_first_name || ' ' || v_last_name);
    dbms_output.put_line('Job Title:        ' || v_job_title);
    dbms_output.put_line('Rank Number:      ' || v_rank_num);
    dbms_output.put_line('Rank Title:       ' || v_rank_title);
    dbms_output.put_line('Salary:           ' || to_char(v_salary, '999,999.00'));

    
    if v_rank_num <= 2 and v_salary < 100000 then
        dbms_output.put_line('Promotion Status: Promotion eligible');
    else
        dbms_output.put_line('Promotion Status: Not eligible for promotion yet');
    end if;

exception
    when no_data_found then
        dbms_output.put_line('error: employee id ' || v_employee_id || ' does not exist.');
    when others then
        dbms_output.put_line('an unexpected error occurred: ' || sqlerrm);
end;
/

Task E1

set serveroutput on;

declare
    v_current_id courses.course_id%type := 101;
    v_course_name courses.course_name%type;
    v_credits courses.credits%type;
    v_total_credits number := 0;
    v_total_tuition number := 0;
    v_avg_cost number := 0;
    c_cost_per_credit constant number := 150000;
begin
   
    loop
       begin
 select course_name, credits
 into v_course_name, v_credits
 from courses
where course_id = v_current_id;
v_total_credits := v_total_credits + v_credits;
v_total_tuition := v_total_tuition + (v_credits * c_cost_per_credit);
dbms_output.put_line('Added: ' || v_course_name || ' (' || v_credits || ') | Total: ' || v_total_credits || ' credits | RWF ' || to_char(v_credits * c_cost_per_credit, '999,999,999'));
            exception
            when no_data_found then
               
                null;
        end;
 exit when v_total_credits >= 15;
         v_current_id := v_current_id + 1;
    end loop;
 if v_total_credits > 0 then
        v_avg_cost := v_total_tuition / v_total_credits;
    end if;
dbms_output.put_line('------------------------------------------------------------');
dbms_output.put_line('Final Total Credits:  ' || v_total_credits);
dbms_output.put_line('Final Total Tuition:  RWF ' || to_char(v_total_tuition, '999,999,999'));
dbms_output.put_line('Average Cost/Credit: RWF ' || to_char(v_avg_cost, '999,999,999.99'));

exception
    when others then
        dbms_output.put_line('an unexpected error occurred: ' || sqlerrm);
end;
/

Task E2

set serveroutput on;
declare
    
    cursor c_cs_employees is
        select first_name, last_name, salary
        from employees
        where department = 'Computer Science';
        
    v_emp_rec          c_cs_employees%rowtype;
    
   
    v_total_employees number := 0;
    v_total_salary number := 0;
    v_avg_salary number := 0;
    v_high_earners number := 0;
    v_low_earners number := 0;
    v_max_salary number := -1;
    v_max_emp_name varchar2(100) := 'None';
begin
    
    open c_cs_employees;
    fetch c_cs_employees into v_emp_rec;
     while c_cs_employees%found loop
        
        v_total_employees := v_total_employees + 1;
        v_total_salary    := v_total_salary + v_emp_rec.salary;
           if v_emp_rec.salary > 75000 then
            v_high_earners := v_high_earners + 1;
        elsif v_emp_rec.salary < 65000 then
            v_low_earners := v_low_earners + 1;
        end if;
                if v_emp_rec.salary > v_max_salary then
            v_max_salary   := v_emp_rec.salary;
            v_max_emp_name := v_emp_rec.first_name || ' ' || v_emp_rec.last_name;
        end if;
              fetch c_cs_employees into v_emp_rec;
    end loop;
       close c_cs_employees;
    if v_total_employees > 0 then
        v_avg_salary := v_total_salary / v_total_employees;
    end if;
    dbms_output.put_line('===== Computer Science Salary Report =====');
    dbms_output.put_line('Total Employees: ' || trim(to_char(v_total_employees)));
    dbms_output.put_line('Total Salary Bill: RWF ' || trim(to_char(v_total_salary, '999,999,999')));
    dbms_output.put_line('Average Salary: RWF ' || trim(to_char(v_avg_salary, '999,999,999')));
    dbms_output.put_line('High Earners (>75k): ' || trim(to_char(v_high_earners)));
    dbms_output.put_line('Low Earners (<65k): ' || trim(to_char(v_low_earners)));
    
    if v_total_employees > 0 then
        dbms_output.put_line('Highest Paid: ' || v_max_emp_name || ' - RWF ' || trim(to_char(v_max_salary, '999,999,999')));
    else
        dbms_output.put_line('Highest Paid: None - RWF 0');
    end if;
    exception
    when others then
        
        if c_cs_employees%isopen then
            close c_cs_employees;
        end if;
        dbms_output.put_line('an unexpected error occurred: ' || sqlerrm);
end;
/

Task E3

set serveroutput on;
declare
    v_first_name students.first_name%type;
    v_last_name students.last_name%type;
    v_gpa students.gpa%type;
    v_enroll_count number;
    v_perf_label varchar2(30);
    v_load_label varchar2(30);
    
    
    v_total_printed number := 0;
    v_cnt_summa number := 0;
    v_cnt_magna number := 0;
    v_cnt_cum number := 0;
    v_cnt_satisfactory number := 0;
    v_cnt_probation number := 0;
begin
      for i in 1001 .. 1010 loop
        begin
                     select first_name, last_name, gpa
            into v_first_name, v_last_name, v_gpa
            from students
            where student_id = i;
                  select count(*)
            into v_enroll_count
            from enrollments
            where student_id = i;
               
            case 
                when v_gpa >= 3.9 then 
                    v_perf_label := 'Summa Cum Laude';
                    v_cnt_summa  := v_cnt_summa + 1;
                when v_gpa >= 3.7 and v_gpa < 3.9 then 
                    v_perf_label := 'Magna Cum Laude';
                    v_cnt_magna  := v_cnt_magna + 1;
                when v_gpa >= 3.5 and v_gpa < 3.7 then 
                    v_perf_label := 'Cum Laude';
                    v_cnt_cum    := v_cnt_cum + 1;
                when v_gpa >= 3.0 and v_gpa < 3.5 then 
                    v_perf_label := 'Satisfactory';
                    v_cnt_satisfactory := v_cnt_satisfactory + 1;
                else 
                    v_perf_label := 'Probation';
                    v_cnt_probation := v_cnt_probation + 1;
            end case;
                       case 
                when v_enroll_count <= 1 then 
                    v_load_label := 'Under-enrolled';
                when v_enroll_count >= 2 and v_enroll_count <= 3 then 
                    v_load_label := 'Normal Load';
                else 
                    v_load_label := 'Full Load';
            end case;

                      dbms_output.put_line('ID:' || i || ' | ' || rpad(v_first_name || ' ' || v_last_name, 15) || ' | GPA:' || trim(to_char(v_gpa, '0.0')) || ' | ' || v_perf_label);
                      v_total_printed := v_total_printed + 1;
            
        exception
            when no_data_found then
                
                null;
        end;
    end loop;
      dbms_output.put_line('------------------------------------------------------------');
    dbms_output.put_line('Total Students Printed: ' || v_total_printed);
    dbms_output.put_line('Summa Cum Laude:        ' || v_cnt_summa);
    dbms_output.put_line('Magna Cum Laude:        ' || v_cnt_magna);
    dbms_output.put_line('Cum Laude:              ' || v_cnt_cum);
    dbms_output.put_line('Satisfactory:           ' || v_cnt_satisfactory);
    dbms_output.put_line('Probation:              ' || v_cnt_probation);

exception
    when others then
        dbms_output.put_line('an unexpected error occurred: ' || sqlerrm);
end;
/

Task F1

set serveroutput on;
declare
    
    v_emp_id employees.employee_id%type := 5;
    v_emp_rec employees%rowtype;
    v_years_service  number;
    v_service_status varchar2(30);
    
   
    v_pay_grade number;
    v_raise_status varchar2(30);
    v_proposed_sal number := 0;
     v_colleague_count  number := 0;
    v_max_dept_salary  number := 0;
    v_earns_more_count number := 0;
begin
        select *
    into v_emp_rec
    from employees
    where employee_id = v_emp_id;
    v_years_service := months_between(sysdate, v_emp_rec.hire_date) / 12;
    if v_years_service < 2 then
        v_service_status := 'Probationary';
    elsif v_years_service >= 2 and v_years_service <= 5 then
        v_service_status := 'Confirmed';
    else
        v_service_status := 'Senior Staff';
    end if;
    case 
        when v_emp_rec.salary < 40000 then v_pay_grade := 1;
        when v_emp_rec.salary >= 40000 and v_emp_rec.salary < 60000 then v_pay_grade := 2;
        when v_emp_rec.salary >= 60000 and v_emp_rec.salary < 80000 then v_pay_grade := 3;
        when v_emp_rec.salary >= 80000 and v_emp_rec.salary < 100000 then v_pay_grade := 4;
        else v_pay_grade := 5;
    end case;

    if v_years_service > 3 and v_emp_rec.salary < 85000 then
        v_raise_status := 'Raise recommended';
        v_proposed_sal := v_emp_rec.salary * 1.10;
    else
        v_raise_status := 'No raise due';
        v_proposed_sal := v_emp_rec.salary; 
    end if;
    for r_colleague in (
        select employee_id, salary 
        from employees 
        where department = v_emp_rec.department
    ) loop
             if r_colleague.employee_id != v_emp_id then
            
            v_colleague_count := v_colleague_count + 1;
            
                     if r_colleague.salary > v_emp_rec.salary then
                v_earns_more_count := v_earns_more_count + 1;
            end if;
        end if;
        
              if r_colleague.salary > v_max_dept_salary then
            v_max_dept_salary := r_colleague.salary;
        end if;
    end loop;
    
    dbms_output.put_line('EMPLOYEE PROFILE REPORT');
    dbms_output.put_line('AUCA Staff Records System');
        dbms_output.put_line('Employee: ' || v_emp_rec.first_name || ' ' || v_emp_rec.last_name || ' (ID: ' || trim(to_char(v_emp_id)) || ')');
    dbms_output.put_line('Department: ' || v_emp_rec.department);
    dbms_output.put_line('Job Title: ' || v_emp_rec.job_title);
    dbms_output.put_line('Hire Date: ' || upper(to_char(v_emp_rec.hire_date, 'DD-MON-YY')) || ' | Years of Service: ' || trim(to_char(v_years_service, '999,990.0')));
    dbms_output.put_line('Service Status: ' || v_service_status);
    dbms_output.put_line('----------------------------------------');
    dbms_output.put_line('Salary: RWF ' || trim(to_char(v_emp_rec.salary, '999,999,999')) || ' | Pay Grade: ' || trim(to_char(v_pay_grade)));
    dbms_output.put_line('Raise Status: ' || v_raise_status);
    dbms_output.put_line('Proposed Salary: RWF ' || trim(to_char(v_proposed_sal, '999,999,999')));
    dbms_output.put_line('----------------------------------------');
    dbms_output.put_line('Dept. Colleagues: ' || trim(to_char(v_colleague_count)));
    dbms_output.put_line('Dept. Highest Salary: RWF ' || trim(to_char(v_max_dept_salary, '999,999,999')));
    dbms_output.put_line('Colleagues Earning More: ' || trim(to_char(v_earns_more_count)));
    
exception
    when no_data_found then
        dbms_output.put_line('error: employee id ' || v_emp_id || ' does not exist.');
    when others then
        dbms_output.put_line('an unexpected error occurred: ' || sqlerrm);
end;
/

Task G1

select 
    count(*) as total_employees,
    sum(salary) as total_salary_bill,
    avg(salary) as average_salary,
    sum(case when salary > 75000 then 1 else 0 end) as high_earners,
    sum(case when salary < 65000 then 1 else 0 end) as low_earners,
    max(first_name || ' ' || last_name) keep (dense_rank last order by salary) as highest_paid_name,
    max(salary) as highest_paid_salary
from employees
where department = 'Computer Science';






