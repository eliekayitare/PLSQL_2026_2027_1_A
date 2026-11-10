set serveroutput on
set linesize 200

declare
    v_msg   varchar2(400);
    v_old   number;
    v_new   number;
    v_score number;
    v_cnt   number;
begin
    -----------------------------------------------------------
    dbms_output.put_line('===== 2.1 pr_log_action =====');
    select count(*) into v_cnt from registrar_log;
    dbms_output.put_line('rows before: ' || v_cnt);
    pr_log_action('ENROLL', 1001, 101, 'direct test of pr_log_action');
    pr_log_action('ENROLL', 1002);                 -- defaults: course and details null
    select count(*) into v_cnt from registrar_log;
    dbms_output.put_line('rows after 2 calls: ' || v_cnt);

    -----------------------------------------------------------
    dbms_output.put_line('===== 2.2 pr_round_score =====');
    v_score := 87.3;
    dbms_output.put_line('before: ' || v_score);
    pr_round_score(v_score);
    dbms_output.put_line('after : ' || v_score);   -- 87.5

    -----------------------------------------------------------
    dbms_output.put_line('===== 2.3 pr_enroll_student =====');
    pr_enroll_student(1001, 101, v_msg);  dbms_output.put_line('1001/101: ' || v_msg);  -- already enrolled
    pr_enroll_student(1001, 104, v_msg);  dbms_output.put_line('1001/104: ' || v_msg);  -- new enrollment

    -----------------------------------------------------------
    dbms_output.put_line('===== 2.4 pr_record_score =====');
    pr_record_score(98,   87.3, v_msg);   dbms_output.put_line('98 / 87.3 : ' || v_msg);  -- saved, 87.5
    pr_record_score(98,   105,  v_msg);   dbms_output.put_line('98 / 105  : ' || v_msg);  -- out of range
    pr_record_score(9999, 80,   v_msg);   dbms_output.put_line('9999 / 80 : ' || v_msg);  -- not found
    pr_record_score(102,  91.2, v_msg);   dbms_output.put_line('102 / 91.2: ' || v_msg);  -- saved

    -----------------------------------------------------------
    dbms_output.put_line('===== 2.5 pr_recalculate_gpa =====');
    pr_recalculate_gpa(1001, v_old, v_new);
    dbms_output.put_line('1001: old = ' || v_old || ', new = ' || v_new);
    pr_recalculate_gpa(1003, v_old, v_new);
    dbms_output.put_line('1003: old = ' || v_old || ', new = ' || v_new);
    pr_recalculate_gpa(1001, v_old, v_new);                 -- second run, no change
    dbms_output.put_line('1001 again: old = ' || v_old || ', new = ' || v_new);
end;
/

prompt ===== registrar_log =====
select log_id, action, student_id, course_id, details from registrar_log order by log_id;

prompt ===== enrollments changed by the test =====
select enrollment_id, student_id, course_id, score, grade, status
from   enrollments
where  enrollment_id in (98, 102) or (student_id = 1001 and course_id = 104);

prompt ===== students gpa =====
select student_id, gpa from students where student_id in (1001, 1003);

-- rollback;   -- undo the test data