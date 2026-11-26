-- ===========================================
-- SCRIPT  : 06_integration_test.sql
-- Purpose : Phase 5 - integration test of the four packages
--           (one transaction, rolled back at the end)
-- Author  : Kelly Tuyisenge | ID: 28417
-- ===========================================
set serveroutput on size unlimited
set linesize 220

declare
    v_msg          varchar2(300);
    v_enr          number;
    v_s1           number;
    v_s2           number;
    v_score_before number;
    v_score_after  number;
    v_old          number;
    v_new          number;
    v_enr_before   number;
    v_log_before   number;
    v_enr_after    number;
    v_log_after    number;

    procedure report_line (p_test     in varchar2,
                           p_expected in varchar2,
                           p_actual   in varchar2)
    is
    begin
        dbms_output.put_line(rpad(p_test, 4) || ' | expected: '
                             || rpad(p_expected, 36) || ' | actual: ' || p_actual);
    end report_line;
begin
    select count(*) into v_enr_before from enrollments;
    select count(*) into v_log_before from registrar_log;
    dbms_output.put_line('before test: enrollments = ' || v_enr_before
                         || ', log rows = ' || v_log_before);

    -- test conditions
    update students set status = 'Suspended' where student_id = 1049;
    update courses  set max_students = 3     where course_id = 115;

    -- P1
    registrar_pkg.enroll_student(1010, 103, v_msg);
    report_line('P1', 'Enrolled', v_msg);

    -- find the enrollment created in P1 with SQL
    select max(enrollment_id) into v_enr
    from enrollments
    where student_id = 1010 and course_id = 103;

    -- P2 to P6
    registrar_pkg.enroll_student(1001, 'CS101', v_msg);
    report_line('P2', 'Rejected: ALREADY ENROLLED', v_msg);

    registrar_pkg.enroll_student(1016, 'CS501', v_msg);
    report_line('P3', 'Rejected: GPA TOO LOW', v_msg);

    registrar_pkg.enroll_student(1049, 104, v_msg);
    report_line('P4', 'Rejected: STUDENT NOT ACTIVE', v_msg);

    registrar_pkg.enroll_student(1020, 'ENG101', v_msg);
    report_line('P5', 'Rejected: COURSE FULL', v_msg);

    registrar_pkg.enroll_student(1030, 'XX999', v_msg);
    report_line('P6', 'Rejected: COURSE NOT FOUND', v_msg);

    -- P7
    v_s1 := reg_util_pkg.seats_left(103);
    v_s2 := reg_util_pkg.seats_left('CS202');
    report_line('P7', 'both return 14 (brief)', v_s1 || ' and ' || v_s2);

    -- P8
    registrar_pkg.record_score(v_enr, 87.3, v_msg);
    report_line('P8', 'Score saved: 87.5 (B)', v_msg);

    -- P9
    select score into v_score_before from enrollments where enrollment_id = 5;
    registrar_pkg.record_score(5, 105, v_msg);
    select score into v_score_after from enrollments where enrollment_id = 5;
    report_line('P9', 'Rejected, score unchanged',
                v_msg || ' | score ' || nvl(to_char(v_score_before), 'null')
                || ' -> ' || nvl(to_char(v_score_after), 'null'));

    -- P10
    registrar_pkg.recalculate_gpa(1010, v_old, v_new);
    report_line('P10', '2.80 -> 3.05 (brief)',
                to_char(v_old, 'FM0.00') || ' -> ' || to_char(v_new, 'FM0.00'));

    -- P11
    report_line('P11', 'RWF 2,100,000 and RWF 1,500,000 (brief)',
                reg_util_pkg.format_rwf(report_pkg.tuition_for_student(1001))
                || ' and '
                || reg_util_pkg.format_rwf(report_pkg.tuition_for_student(1010)));

    -- P12
    dbms_output.put_line('P12 | expected: Enrolled 1, Rejected 5, Scores saved 1, '
                         || 'Scores rejected 1, GPA updates 1');
    registrar_pkg.print_session_summary;

    -- the test ends here: undo everything (done by the caller, not a package)
    rollback;

    -- P15: proof after the rollback
    select count(*) into v_enr_after from enrollments;
    select count(*) into v_log_after from registrar_log;
    dbms_output.put_line('P15 | enrollments before ' || v_enr_before
                         || ', after ' || v_enr_after
                         || ' | log rows before ' || v_log_before
                         || ', after ' || v_log_after
                         || ' | ' || case when v_enr_before = v_enr_after
                                           and v_log_before = v_log_after
                                         then 'PASS' else 'FAIL' end);
end;
/

prompt
prompt README question 3: summary after the rollback, before reset_session
begin
    registrar_pkg.print_session_summary;
end;
/

prompt
prompt P13: reset_session, then print_session_summary
begin
    registrar_pkg.reset_session;
    registrar_pkg.print_session_summary;
end;
/

-- P14: a private routine cannot be called from outside the package.
-- To run it: remove the two dashes at the start of each line below, run only
-- this block, take the screenshot of the PLS-00302 error, then comment it out.
-- declare
--     v_result varchar2(40);
-- begin
--     v_result := registrar_pkg.can_enroll(1010, 103);
-- end;
-- /

prompt
prompt P15 proof with plain sql, after the rollback
select (select count(*) from enrollments)  as enrollments_now,
       (select count(*) from registrar_log) as log_rows_now,
       (select status from students where student_id = 1049) as status_1049,
       (select max_students from courses where course_id = 115) as max_students_115
from dual;
