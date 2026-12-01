-- ===========================================
-- script  : go_live_test
-- purpose : test trigger and audit integration before go-live
-- rules   : go-live tests g1-g18
-- public  : g1-g18 test cases
-- author  : irakoze kabera bruno 
-- id: 20251sen296
-- ===========================================

set serveroutput on;

declare
    v_g5_enrollment_id number;
    v_existing_scored_id number;
    v_rows number;
    v_mismatches number;
    v_enrollment_date date;
    v_enrollment_status varchar2(30);
    v_audit_i_before number;
    v_audit_u_before number;
    v_audit_d_before number;
    v_i number;
    v_u number;
    v_d number;
begin
    select sum(case when action='I' then 1 else 0 end),
           sum(case when action='U' then 1 else 0 end),
           sum(case when action='D' then 1 else 0 end)
    into v_audit_i_before, v_audit_u_before, v_audit_d_before
    from enrollment_audit;

    -- G1: re-derive grades for every scored row; record row count and mismatch count.
    begin
        update enrollments
        set score = score
        where score is not null;
        v_rows := sql%rowcount;
        select count(*) into v_mismatches
        from enrollments
        where score is not null
          and nvl(grade, '#') <> case
                when score >= 90 then 'A'
                when score >= 80 then 'B'
                when score >= 70 then 'C'
                when score >= 60 then 'D'
                else 'F'
            end;
        dbms_output.put_line('G1 rows updated=' || v_rows || '; grade mismatches=' || v_mismatches);
    end;

    -- G2: normalization and default status.
    begin
        insert into students (student_id, first_name, last_name, email, gpa)
        values (student_seq.nextval, '   jane ', ' DOE', 'Jane.Doe@Email.com', 0);
        dbms_output.put_line('G2 inserted normalized student (inspect the inserted row)');
    end;

    -- G3: invalid email should raise -20101.
    begin
        insert into students (student_id, first_name, last_name, email, gpa)
        values (student_seq.nextval, 'Jane', 'Doe', 'jane.doe-at-email', 0);
        dbms_output.put_line('G3 FAIL: invalid email was accepted');
    exception
        when others then
            if sqlcode = trg_support_pkg.c_err_invalid_student then
                dbms_output.put_line('G3 PASS');
            else
                dbms_output.put_line('G3 FAIL: ' || sqlerrm);
            end if;
    end;

    -- G4: invalid status should raise -20101.
    begin
        update students set status = 'Expelled' where student_id = 1001;
        dbms_output.put_line('G4 FAIL: invalid status was accepted');
    exception
        when others then
            if sqlcode = trg_support_pkg.c_err_invalid_student then
                dbms_output.put_line('G4 PASS');
            else
                dbms_output.put_line('G4 FAIL: ' || sqlerrm);
            end if;
    end;

    -- G5: default date/status on insert; capture generated enrollment id.
    begin
        insert into enrollments (enrollment_id, student_id, course_id)
        values (enrollment_seq.nextval, 1010, 103)
        returning enrollment_id into v_g5_enrollment_id;
        dbms_output.put_line('G5 enrollment_id=' || v_g5_enrollment_id);
        select enrollment_date, status into v_enrollment_date, v_enrollment_status
        from enrollments where enrollment_id = v_g5_enrollment_id;
        dbms_output.put_line('G5 date=' || to_char(v_enrollment_date, 'YYYY-MM-DD') || ' status=' || v_enrollment_status);
    end;

    -- G6: 500-level GPA failure.
    begin
        insert into enrollments (enrollment_id, student_id, course_id)
        values (enrollment_seq.nextval, 1016, 110);
        dbms_output.put_line('G6 FAIL: low-GPA enrollment accepted');
    exception
        when others then
            if sqlcode = trg_support_pkg.c_err_gpa_too_low then
                dbms_output.put_line('G6 PASS');
            else
                dbms_output.put_line('G6 FAIL: ' || sqlerrm);
            end if;
    end;

    -- G7: status transition should cascade Active enrollments to Dropped.
    begin
        update students set status = 'Suspended' where student_id = 1049;
        dbms_output.put_line('G7 updated student 1049; inspect cascade output');
    end;

    -- G8: the now-inactive student cannot enroll.
    begin
        insert into enrollments (enrollment_id, student_id, course_id)
        values (enrollment_seq.nextval, 1049, 105);
        dbms_output.put_line('G8 FAIL: inactive student enrolled');
    exception
        when others then
            if sqlcode = trg_support_pkg.c_err_student_not_active then
                dbms_output.put_line('G8 PASS');
            else
                dbms_output.put_line('G8 FAIL: ' || sqlerrm);
            end if;
    end;

    -- G9: capacity 3 is allowed when there are exactly 3 Active enrollments.
    begin
        update courses set max_students = 3 where course_id = 115;
        dbms_output.put_line('G9 allowed capacity update to 3');
    end;

    -- G10: next Active enrollment exceeds capacity.
    begin
        insert into enrollments (enrollment_id, student_id, course_id)
        values (enrollment_seq.nextval, 1020, 115);
        dbms_output.put_line('G10 FAIL: over-capacity enrollment accepted');
    exception
        when others then
            if sqlcode = trg_support_pkg.c_err_course_full then
                dbms_output.put_line('G10 PASS');
            else
                dbms_output.put_line('G10 FAIL: ' || sqlerrm);
            end if;
    end;

    -- G11: capacity cannot be reduced below current Active count.
    begin
        update courses set max_students = 2 where course_id = 115;
        dbms_output.put_line('G11 FAIL: capacity reduced below Active count');
    exception
        when others then
            if sqlcode = trg_support_pkg.c_err_capacity_too_low then
                dbms_output.put_line('G11 PASS');
            else
                dbms_output.put_line('G11 FAIL: ' || sqlerrm);
            end if;
    end;

    -- G12: score is rounded and grade derived.
    begin
        update enrollments set score = 87.3 where enrollment_id = v_g5_enrollment_id;
        dbms_output.put_line('G12 changed score on G5 row; expected score 87.5 / grade B');
    end;

    -- Select a real scored enrollment dynamically for G13 and G14.
    select enrollment_id into v_existing_scored_id
    from enrollments where score is not null and enrollment_id <> v_g5_enrollment_id
    and rownum = 1;

    -- G13: invalid score.
    begin
        update enrollments set score = 105 where enrollment_id = v_existing_scored_id;
        dbms_output.put_line('G13 FAIL: invalid score accepted');
    exception
        when others then
            if sqlcode = trg_support_pkg.c_err_invalid_score then
                dbms_output.put_line('G13 PASS');
            else
                dbms_output.put_line('G13 FAIL: ' || sqlerrm);
            end if;
    end;

    -- G14: grade-only change is rejected.
    begin
        update enrollments set grade = 'A' where enrollment_id = v_existing_scored_id;
        dbms_output.put_line('G14 FAIL: grade-only change accepted');
    exception
        when others then
            if sqlcode = trg_support_pkg.c_err_grade_change then
                dbms_output.put_line('G14 PASS');
            else
                dbms_output.put_line('G14 FAIL: ' || sqlerrm);
            end if;
    end;

    -- G15: a course with enrollment rows cannot be deleted.
    begin
        delete from courses where course_id = 101;
        dbms_output.put_line('G15 FAIL: course with enrollments deleted');
    exception
        when others then
            if sqlcode = trg_support_pkg.c_err_course_in_use then
                dbms_output.put_line('G15 PASS');
            else
                dbms_output.put_line('G15 FAIL: ' || sqlerrm);
            end if;
    end;

    -- G16: maintenance mode blocks enrollment DML.
    begin
        trg_support_pkg.set_maintenance_mode(true);
        begin
            delete from enrollments where enrollment_id = 75;
            dbms_output.put_line('G16 FAIL: DML allowed in maintenance mode');
        exception
            when others then
                if sqlcode = trg_support_pkg.c_err_maintenance_mode then
                    dbms_output.put_line('G16 PASS');
                else
                    dbms_output.put_line('G16 FAIL: ' || sqlerrm);
                end if;
        end;
        trg_support_pkg.set_maintenance_mode(false);
    end;

    -- G17: report audit totals for this transaction.
    begin
        select sum(case when action = 'I' then 1 else 0 end),
               sum(case when action = 'U' then 1 else 0 end),
               sum(case when action = 'D' then 1 else 0 end)
        into v_i, v_u, v_d
        from enrollment_audit;
        dbms_output.put_line('G17 audit totals this run I=' || (nvl(v_i,0)-nvl(v_audit_i_before,0)) || ' U=' || (nvl(v_u,0)-nvl(v_audit_u_before,0)) || ' D=' || (nvl(v_d,0)-nvl(v_audit_d_before,0)));
        report_pkg.audit_report(systimestamp - interval '1' hour);
    end;

    -- G18: caller rolls back; package/trigger code must not commit.
    rollback;
    trg_support_pkg.set_maintenance_mode(false);
    dbms_output.put_line('G18 caller rollback complete');
end;
/

-- Verify rollback restored baseline state.
select count(*) enrollments_after_rollback from enrollments;
select count(*) students_after_rollback from students;
select max_students from courses where course_id = 115;
select count(*) audit_rows_after_rollback from enrollment_audit;
