-- ===========================================
-- script : 05_registration_day_test.sql
-- purpose : phase 4 - registration day integration test
-- ===========================================

set serveroutput on;
set define off;

-- To Initialize the test output
begin
    dbms_output.put_line('=== starting registration day integration test ===');
end;
/

-- Step 1: Set test conditions (suspend a student and cap course capacity)
update students set status = 'Suspended' where student_id = 1049;
update courses set max_students = 3 where course_id = 115;
commit; 

-- Step 2: Test enrollment requests (active, already enrolled, suspended, full, non-existent)
declare
    type t_num_list is table of number;
    v_students t_num_list := t_num_list(1010, 1001, 1016, 1049, 1020, 9999, 1030);
    v_courses  t_num_list := t_num_list(103,  101,  110,  104,  115,  101,  999);
    v_msg      varchar2(200);
begin
    dbms_output.put_line('--- step 2: processing enrollment requests ---');
    
    for i in 1..v_students.count loop
        pr_enroll_student(v_students(i), v_courses(i), v_msg);
        dbms_output.put_line(v_msg);
    end loop;
end;
/

-- Step 3: Test score recording and validation (T8 to T11)
declare
    v_enr_id number;
    v_msg varchar2(200);
begin
    dbms_output.put_line('--- step 3: recording scores ---');
    
    -- T8: Test saving a valid score
    begin
        select enrollment_id into v_enr_id
        from enrollments
        where student_id = 1010 and course_id = 103;
        
        pr_record_score(v_enr_id, 87.3, v_msg);
        dbms_output.put_line(v_msg);
    exception
        when no_data_found then
            dbms_output.put_line('Enrollment not found for student 1010 in course 103');
    end;
    
    -- T9: Test saving a valid score (91.2) for enrollment 3
    pr_record_score(3, 91.2, v_msg);
    dbms_output.put_line(v_msg);
    
    -- T10: Test rejecting an out-of-range score 
    pr_record_score(5, 105, v_msg);
    dbms_output.put_line(v_msg);
    
    -- T11: Test rejecting a score update for a non-existent enrollment
    pr_record_score(9999, 80, v_msg);
    dbms_output.put_line(v_msg);
end;
/

-- Step 4: Test GPA recalculations (T12 and T13)
declare
    v_old number;
    v_new number;
begin
    dbms_output.put_line('--- step 4: recalculating gpas ---');
    
    -- T12: Recalculate GPA for student 1001
    pr_recalculate_gpa(1001, v_old, v_new);
    dbms_output.put_line('student 1001 gpa: ' || v_old || ' -> ' || v_new);
    
    -- T13: Recalculate GPA for student 1010
    pr_recalculate_gpa(1010, v_old, v_new);
    dbms_output.put_line('student 1010 gpa: ' || v_old || ' -> ' || v_new);
end;
/

-- Step 5: Test course report generation for Computer Science
begin
    dbms_output.put_line('--- step 5: course report ---');
    pr_course_report('Computer Science');
end;
/

-- Step 6: Verify audit logs and object validity (T14)
begin
    dbms_output.put_line('--- step 6: verification ---');
end;
/

-- T14: Check log counts by action type
select action, count(*) as row_count
from registrar_log
group by action;

-- Verify database object statuses
select object_name, object_type, status
from user_objects
where object_type in ('FUNCTION', 'PROCEDURE')
order by object_name;

-- Step 7: Clean up test modifications via rollback
rollback;

-- Final row count checks after rollback
select count(*) as enrollments_count from enrollments;
select count(*) as log_count from registrar_log;