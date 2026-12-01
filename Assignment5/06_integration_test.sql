-- ===========================================
-- script  : integration_test
-- purpose : test registrar package integration and business rules
-- rules   : test coverage r1-r10
-- tests   : p1-p13 integration tests
-- author  : irakoze kabera bruno
-- id      : 20251sen296
-- ===========================================

set serveroutput on

declare
    m varchar2(400);
    eid number;
    invalid_score_eid number;
    oldg number;
    newg number;

begin

    -- ===========================================
    -- prepare test conditions
    -- ===========================================

    update students
    set status = 'Suspended'
    where student_id = 1049;

    update courses
    set max_students = 3
    where course_id = 115;


    -- ===========================================
    -- p1: successful enrollment
    -- ===========================================

    registrar_pkg.enroll_student(1010, 103, m);

    dbms_output.put_line('P1 ' || m);


    -- ===========================================
    -- p2: duplicate enrollment rejection
    -- ===========================================

    registrar_pkg.enroll_student(1001, 'CS101', m);

    dbms_output.put_line('P2 ' || m);


    -- ===========================================
    -- p3: gpa requirement rejection
    -- ===========================================

    registrar_pkg.enroll_student(1016, 'CS501', m);

    dbms_output.put_line('P3 ' || m);


    -- ===========================================
    -- p4: inactive student rejection
    -- ===========================================

    registrar_pkg.enroll_student(1049, 104, m);

    dbms_output.put_line('P4 ' || m);


    -- ===========================================
    -- p5: course capacity rejection
    -- ===========================================

    registrar_pkg.enroll_student(1020, 'ENG101', m);

    dbms_output.put_line('P5 ' || m);


    -- ===========================================
    -- p6: course not found rejection
    -- ===========================================

    registrar_pkg.enroll_student(1030, 'XX999', m);

    dbms_output.put_line('P6 ' || m);


    -- ===========================================
    -- p7: check seats remaining
    -- ===========================================

    dbms_output.put_line(
        'P7 seats=' ||
        reg_util_pkg.seats_left(103) ||
        '/' ||
        reg_util_pkg.seats_left('CS202')
    );


    -- ===========================================
    -- p8: successful score recording
    -- ===========================================

    select enrollment_id
    into eid
    from enrollments
    where student_id = 1010
      and course_id = 103;

    registrar_pkg.record_score(eid, 87.3, m);

    dbms_output.put_line('P8 ' || m);


    -- ===========================================
    -- p9: invalid score rejection
    -- ===========================================

    select enrollment_id
    into invalid_score_eid
    from enrollments
    where score is not null
      and enrollment_id <> eid
      and rownum = 1;

    registrar_pkg.record_score(
        invalid_score_eid,
        105,
        m
    );

    dbms_output.put_line('P9 ' || m);


    -- ===========================================
    -- p10: recalculate student gpa
    -- ===========================================

    registrar_pkg.recalculate_gpa(1010, oldg, newg);

    dbms_output.put_line(
        'P10 GPA ' || oldg || ' -> ' || newg
    );


    -- ===========================================
    -- r7: no graded scores, gpa unchanged
    -- ===========================================

    declare
        v_before number;
        v_after_old number;
        v_after_new number;

    begin

        select gpa
        into v_before
        from students
        where student_id = 1030;

        update enrollments
        set score = null,
            grade = null
        where student_id = 1030;

        registrar_pkg.recalculate_gpa(
            1030,
            v_after_old,
            v_after_new
        );

        dbms_output.put_line(
            'R7 no-graded-score GPA unchanged=' ||
            case
                when v_before = v_after_new then 'YES'
                else 'NO'
            end
        );

    end;


    -- ===========================================
    -- p11: tuition calculation
    -- ===========================================

    dbms_output.put_line(
        'P11 tuition 1001=' ||
        reg_util_pkg.format_rwf(
            report_pkg.tuition_for_student(1001)
        )
    );

    dbms_output.put_line(
        'P11 tuition 1010=' ||
        reg_util_pkg.format_rwf(
            report_pkg.tuition_for_student(1010)
        )
    );


    -- ===========================================
    -- p12: session summary
    -- ===========================================

    dbms_output.put_line('P12');

    registrar_pkg.print_session_summary;


    -- ===========================================
    -- p13: reset session counters
    -- ===========================================

    dbms_output.put_line('P13 reset');

    registrar_pkg.reset_session;

    registrar_pkg.print_session_summary;


    -- ===========================================
    -- p14: private routine test
    -- ===========================================
    -- can_enroll is private to registrar_pkg.
    -- Uncommenting a direct external call should
    -- produce a compilation error.


    rollback;

end;
/

-- ===========================================
-- verify rollback
-- ===========================================

select count(*) as enrollments_after_rollback
from enrollments;

select count(*) as registrar_log_rows_after_rollback
from registrar_log;