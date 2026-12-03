-- ============================================================================
-- SCRIPT  : 06_trigger_test_suite.sql
-- Purpose : Phase 5 - Automated test suite verifying Rules R1 through R11
-- Author  : Kelly Tuyisenge | ID: 28417
-- ============================================================================
set serveroutput on size unlimited
set linesize 220
set define off

rollback;

declare
    v_passed      pls_integer := 0;
    v_failed      pls_integer := 0;
    v_sid         students.student_id%type;
    v_cid         courses.course_id%type;
    v_eid         enrollments.enrollment_id%type;
    v_fname       students.first_name%type;
    v_lname       students.last_name%type;
    v_email       students.email%type;
    v_status      varchar2(30);
    v_edate       date;
    v_score       enrollments.score%type;
    v_grade       enrollments.grade%type;
    v_audit_cnt   pls_integer;

    procedure assert_true(p_name in varchar2, p_cond in boolean, p_detail in varchar2 default null) is
    begin
        if p_cond then
            v_passed := v_passed + 1;
            dbms_output.put_line('[PASS] ' || p_name || case when p_detail is not null then ' -> ' || p_detail end);
        else
            v_failed := v_failed + 1;
            dbms_output.put_line('[FAIL] ' || p_name || case when p_detail is not null then ' -> ' || p_detail end);
        end if;
    end assert_true;
begin
    savepoint sp_suite_start;

    -- ------------------------------------------------------------------------
    -- Test R1: Student name/email normalization + invalid email rejection
    -- ------------------------------------------------------------------------
    select nvl(max(student_id), 1000) + 1 into v_sid from students;
    insert into students (student_id, first_name, last_name, email, gpa, status)
    values (v_sid, '  jOHN ', ' dOE ', '  JOHN.DOE.TEST@EXAMPLE.COM ', 3.50, null);

    select first_name, last_name, email, status
      into v_fname, v_lname, v_email, v_status
      from students where student_id = v_sid;

    assert_true('R1a: Normalize names/email and default status',
        v_fname = 'John' and v_lname = 'Doe' and v_email = 'john.doe.test@example.com' and v_status = 'Active',
        v_fname || ' ' || v_lname || ' <' || v_email || '> (' || v_status || ')');

    begin
        update students set email = 'invalid-email' where student_id = v_sid;
        assert_true('R1b: Reject malformed email', false, 'Update unexpectedly succeeded');
    exception
        when others then
            assert_true('R1b: Reject malformed email', sqlcode = -20101, 'SQLCODE=' || sqlcode);
    end;

    -- ------------------------------------------------------------------------
    -- Test R2 & R5: Enrollment defaults + score rounding & grade derivation
    -- ------------------------------------------------------------------------
    select c.course_id into v_cid
      from courses c
     where not regexp_like(upper(trim(c.course_code)), '^[A-Z]+5[0-9]{2}$')
       and c.max_students - (select count(*) from enrollments e where e.course_id = c.course_id and e.status = 'Active') >= 3
       and rownum = 1;

    select enrollment_seq.nextval into v_eid from dual;
    insert into enrollments (enrollment_id, student_id, course_id, score)
    values (v_eid, v_sid, v_cid, 87.3);

    select enrollment_date, status, score, grade
      into v_edate, v_status, v_score, v_grade
      from enrollments where enrollment_id = v_eid;

    assert_true('R2 and R5a: Default date/status and round 87.3 -> 87.5 (B)',
        v_edate is not null and v_status = 'Active' and v_score = 87.5 and v_grade = 'B',
        'score=' || v_score || ', grade=' || v_grade);

    -- ------------------------------------------------------------------------
    -- Test R5b & R6: Reject out-of-range score (-20104) & direct grade edit (-20105)
    -- ------------------------------------------------------------------------
    begin
        update enrollments set score = 105 where enrollment_id = v_eid;
        assert_true('R5b: Reject score > 100', false, 'Update unexpectedly succeeded');
    exception
        when others then
            assert_true('R5b: Reject score > 100', sqlcode = -20104, 'SQLCODE=' || sqlcode);
    end;

    begin
        update enrollments set grade = 'A' where enrollment_id = v_eid;
        assert_true('R6: Reject direct grade update without score change', false, 'Update unexpectedly succeeded');
    exception
        when others then
            assert_true('R6: Reject direct grade update without score change', sqlcode = -20105, 'SQLCODE=' || sqlcode);
    end;

    -- ------------------------------------------------------------------------
    -- Test R7: Audit trail captured I and U actions in ENROLLMENT_AUDIT
    -- ------------------------------------------------------------------------
    update enrollments set score = 92.2 where enrollment_id = v_eid;
    select count(*) into v_audit_cnt from enrollment_audit where enrollment_id = v_eid;
    assert_true('R7: Audit trail recorded INSERT and UPDATE', v_audit_cnt = 2, 'audit_rows=' || v_audit_cnt);

    -- ------------------------------------------------------------------------
    -- Test R8 & R3: Status cascade drops Active enrollments & blocks Inactive enroll
    -- ------------------------------------------------------------------------
    update students set status = 'Suspended' where student_id = v_sid;
    select status into v_status from enrollments where enrollment_id = v_eid;
    assert_true('R8: Student Suspended cascaded Active enrollment to Dropped', v_status = 'Dropped', 'status=' || v_status);

    begin
        insert into enrollments (enrollment_id, student_id, course_id)
        values (enrollment_seq.nextval, v_sid, v_cid);
        assert_true('R3: Reject non-Active student enrollment', false, 'Insert unexpectedly succeeded');
    exception
        when others then
            assert_true('R3: Reject non-Active student enrollment', sqlcode = -20102, 'SQLCODE=' || sqlcode);
    end;

    -- ------------------------------------------------------------------------
    -- Test R11: 500-level course requires GPA >= 3.0 (-20109)
    -- ------------------------------------------------------------------------
    update students set status = 'Active', gpa = 2.40 where student_id = v_sid;
    select course_id into v_cid
      from courses
     where regexp_like(upper(trim(course_code)), '^[A-Z]+5[0-9]{2}$')
       and rownum = 1;

    begin
        insert into enrollments (enrollment_id, student_id, course_id)
        values (enrollment_seq.nextval, v_sid, v_cid);
        assert_true('R11: Reject GPA < 3.0 on 500-level course', false, 'Insert unexpectedly succeeded');
    exception
        when others then
            assert_true('R11: Reject GPA < 3.0 on 500-level course', sqlcode = -20109, 'SQLCODE=' || sqlcode);
    end;

    -- ------------------------------------------------------------------------
    -- Test R9: Block deleting course in use (-20106) & lowering capacity (-20107)
    -- ------------------------------------------------------------------------
    select course_id into v_cid
      from (
          select course_id
            from enrollments
           where status = 'Active'
           group by course_id
          having count(*) >= 2
      )
     where rownum = 1;

    begin
        delete from courses where course_id = v_cid;
        assert_true('R9a: Block deleting course with enrollments', false, 'Delete unexpectedly succeeded');
    exception
        when others then
            assert_true('R9a: Block deleting course with enrollments', sqlcode = -20106, 'SQLCODE=' || sqlcode);
    end;

    begin
        update courses set max_students = 1 where course_id = v_cid;
        assert_true('R9b: Block lowering max_students below active count', false, 'Update unexpectedly succeeded');
    exception
        when others then
            assert_true('R9b: Block lowering max_students below active count', sqlcode = -20107, 'SQLCODE=' || sqlcode);
    end;

    -- ------------------------------------------------------------------------
    -- Test R10: Maintenance mode blocks enrollment DML (-20108)
    -- ------------------------------------------------------------------------
    trg_support_pkg.set_maintenance_mode(true);
    begin
        delete from enrollments where enrollment_id = v_eid;
        assert_true('R10: Maintenance mode blocks enrollment DML', false, 'Delete unexpectedly succeeded');
    exception
        when others then
            assert_true('R10: Maintenance mode blocks enrollment DML', sqlcode = -20108, 'SQLCODE=' || sqlcode);
    end;
    trg_support_pkg.set_maintenance_mode(false);

    rollback to sp_suite_start;
    dbms_output.put_line('--------------------------------------------------------------------');
    dbms_output.put_line('TEST SUITE SUMMARY: PASSED = ' || v_passed || ' | FAILED = ' || v_failed);
end;
/
