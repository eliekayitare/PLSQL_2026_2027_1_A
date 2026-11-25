-- ===========================================
-- PACKAGE : registrar_pkg
-- Purpose : enrollment, scores and GPA (R1-R9)
-- Public  : enroll_student (2 versions), record_score,
--           recalculate_gpa, print_session_summary,
--           reset_session
-- Author  : Justine Umutoniwase | ID: 28782
-- ===========================================
create or replace package registrar_pkg
is
    procedure enroll_student(p_student_id in number,
                             p_course_id  in number,
                             p_message    out varchar2);

    procedure enroll_student(p_student_id  in number,
                             p_course_code in varchar2,
                             p_message     out varchar2);

    procedure record_score(p_enrollment_id in number,
                           p_score         in number,
                           p_message       out varchar2);

    procedure recalculate_gpa(p_student_id in number,
                              p_old_gpa    out number,
                              p_new_gpa    out number);

    procedure print_session_summary;

    procedure reset_session;
end registrar_pkg;
/

create or replace package body registrar_pkg
is
    g_enrolled        number := 0;
    g_rejected        number := 0;
    g_scores_saved    number := 0;
    g_scores_rejected number := 0;
    g_gpa_updated     number := 0;
    g_session_start   timestamp;
    g_semester        COURSES.semester%type;

    -- -------------------------------------------
    -- PROCEDURE : log_action (private)
    -- Purpose   : writes one row to REGISTRAR_LOG
    -- Params    : p_action, p_student_id, p_course_id, p_details (all IN)
    -- Rules     : R8, R9
    -- -------------------------------------------
    procedure log_action(p_action     in REGISTRAR_LOG.action%type,
                         p_student_id in REGISTRAR_LOG.student_id%type,
                         p_course_id  in REGISTRAR_LOG.course_id%type,
                         p_details    in REGISTRAR_LOG.details%type)
    is
    begin
        insert into REGISTRAR_LOG (log_id, action, student_id, course_id, details)
        values (REGISTRAR_LOG_SEQ.nextval, p_action, p_student_id, p_course_id, p_details);
    end log_action;

    -- -------------------------------------------
    -- FUNCTION : can_enroll (private)
    -- Purpose  : 'OK' or the first failing rule
    -- Params   : p_student_id (IN), p_course_id (IN)
    -- Rules    : R1, R2, R3, R4
    -- -------------------------------------------
    function can_enroll(p_student_id in number,
                        p_course_id  in number) return varchar2
    is
        v_status      STUDENTS.status%type;
        v_gpa         STUDENTS.gpa%type;
        v_course_code COURSES.course_code%type;
        v_count       number;
    begin
        begin
            select status, gpa
            into v_status, v_gpa
            from STUDENTS
            where student_id = p_student_id;
        exception
            when no_data_found then
                return 'STUDENT NOT FOUND';
        end;

        if v_status is null or v_status <> reg_constants_pkg.c_student_active then
            return 'STUDENT NOT ACTIVE';
        end if;

        begin
            select course_code
            into v_course_code
            from COURSES
            where course_id = p_course_id;
        exception
            when no_data_found then
                return 'COURSE NOT FOUND';
        end;

        select count(*)
        into v_count
        from ENROLLMENTS
        where student_id = p_student_id
        and course_id = p_course_id;

        if v_count > 0 then
            return 'ALREADY ENROLLED';
        end if;

        if reg_util_pkg.seats_left(p_course_id) <= 0 then
            return 'COURSE FULL';
        end if;

        if regexp_substr(v_course_code, '[0-9]') = reg_constants_pkg.c_level_500
           and (v_gpa is null or v_gpa < reg_constants_pkg.c_min_gpa_500) then
            return 'GPA TOO LOW';
        end if;

        return 'OK';
    end can_enroll;

    -- -------------------------------------------
    -- PROCEDURE : enroll_student (version 1, by course ID)
    -- Purpose   : enrolls a student or rejects with the reason
    -- Params    : p_student_id (IN), p_course_id (IN), p_message (OUT)
    -- Rules     : R1-R4 (through can_enroll), R8, R9
    -- -------------------------------------------
    procedure enroll_student(p_student_id in number,
                             p_course_id  in number,
                             p_message    out varchar2)
    is
        v_result      varchar2(30);
        v_course_code COURSES.course_code%type;
    begin
        v_result := can_enroll(p_student_id, p_course_id);

        if v_result = 'OK' then
            select course_code
            into v_course_code
            from COURSES
            where course_id = p_course_id;

            insert into ENROLLMENTS (enrollment_id, student_id, course_id, enrollment_date, status)
            values (enrollment_seq.nextval, p_student_id, p_course_id, sysdate, reg_constants_pkg.c_enrollment_active);

            log_action(reg_constants_pkg.c_action_enroll, p_student_id, p_course_id,
                       'Enrolled in ' || v_course_code);
            g_enrolled := g_enrolled + 1;

            p_message := 'Enrolled: ' || reg_util_pkg.student_name(p_student_id)
                         || ' in ' || v_course_code || ' (' || g_semester || ')';
        else
            log_action(reg_constants_pkg.c_action_enroll_rejected, p_student_id, p_course_id, v_result);
            g_rejected := g_rejected + 1;

            p_message := 'Rejected: ' || v_result;
        end if;
    end enroll_student;

    -- -------------------------------------------
    -- PROCEDURE : enroll_student (version 2, by course code)
    -- Purpose   : finds the course ID and calls version 1
    -- Params    : p_student_id (IN), p_course_code (IN), p_message (OUT)
    -- Rules     : R1-R4 and R8 (through version 1), R9
    -- -------------------------------------------
    procedure enroll_student(p_student_id  in number,
                             p_course_code in varchar2,
                             p_message     out varchar2)
    is
        v_course_id COURSES.course_id%type;
    begin
        begin
            select course_id
            into v_course_id
            from COURSES
            where course_code = p_course_code;
        exception
            when no_data_found then
                v_course_id := null;
        end;

        if v_course_id is null then
            log_action(reg_constants_pkg.c_action_enroll_rejected, p_student_id, null,
                       'COURSE NOT FOUND: ' || p_course_code);
            g_rejected := g_rejected + 1;

            p_message := 'Rejected: COURSE NOT FOUND';
        else
            enroll_student(p_student_id, v_course_id, p_message);
        end if;
    end enroll_student;

    -- -------------------------------------------
    -- PROCEDURE : record_score
    -- Purpose   : validates, rounds and saves a score with its grade
    -- Params    : p_enrollment_id (IN), p_score (IN), p_message (OUT)
    -- Rules     : R5, R6, R8, R9
    -- -------------------------------------------
    procedure record_score(p_enrollment_id in number,
                           p_score         in number,
                           p_message       out varchar2)
    is
        v_rounded    ENROLLMENTS.score%type;
        v_grade      ENROLLMENTS.grade%type;
        v_student_id ENROLLMENTS.student_id%type;
        v_course_id  ENROLLMENTS.course_id%type;
        v_old_score  ENROLLMENTS.score%type;
    begin
        begin
            select student_id, course_id, score
            into v_student_id, v_course_id, v_old_score
            from ENROLLMENTS
            where enrollment_id = p_enrollment_id;
        exception
            when no_data_found then
                v_student_id := null;
                v_course_id := null;
                v_old_score := null;
        end;

        if p_score is null
           or p_score < reg_constants_pkg.c_score_min
           or p_score > reg_constants_pkg.c_score_max then
            log_action(reg_constants_pkg.c_action_score_rejected, v_student_id, v_course_id,
                       'Score out of range: ' || nvl(to_char(p_score), 'none'));
            g_scores_rejected := g_scores_rejected + 1;

            p_message := 'Rejected, score unchanged';
            return;
        end if;

        v_rounded := reg_util_pkg.round_score(p_score);
        v_grade := reg_util_pkg.letter_grade(v_rounded);

        update ENROLLMENTS
        set score = v_rounded,
            grade = v_grade
        where enrollment_id = p_enrollment_id;

        if sql%rowcount = 0 then
            log_action(reg_constants_pkg.c_action_score_rejected, null, null,
                       'Enrollment ID not found: ' || p_enrollment_id);
            g_scores_rejected := g_scores_rejected + 1;

            p_message := 'Rejected, enrollment not found';
        else
            log_action(reg_constants_pkg.c_action_score, v_student_id, v_course_id,
                       'Old: ' || nvl(to_char(v_old_score), 'none') || ', New: ' || v_rounded);
            g_scores_saved := g_scores_saved + 1;

            p_message := 'Score saved: ' || v_rounded || ' (' || v_grade || ')';
        end if;
    end record_score;

    -- -------------------------------------------
    -- PROCEDURE : recalculate_gpa
    -- Purpose   : recalculates and saves a student's GPA
    -- Params    : p_student_id (IN), p_old_gpa (OUT), p_new_gpa (OUT)
    -- Rules     : R7, R8, R9
    -- -------------------------------------------
    procedure recalculate_gpa(p_student_id in number,
                              p_old_gpa    out number,
                              p_new_gpa    out number)
    is
        v_average number;
        v_graded  number;
    begin
        select gpa
        into p_old_gpa
        from STUDENTS
        where student_id = p_student_id;

        select avg(score), count(score)
        into v_average, v_graded
        from ENROLLMENTS
        where student_id = p_student_id
        and score is not null;

        if v_graded = 0 then
            p_new_gpa := p_old_gpa;
            return;
        end if;

        p_new_gpa := round(least(v_average / reg_constants_pkg.c_gpa_divisor,
                                 reg_constants_pkg.c_gpa_max),
                           reg_constants_pkg.c_gpa_decimals);

        if p_old_gpa is null or p_old_gpa <> p_new_gpa then
            update STUDENTS
            set gpa = p_new_gpa
            where student_id = p_student_id;

            log_action(reg_constants_pkg.c_action_gpa_update, p_student_id, null,
                       'Old GPA: ' || nvl(to_char(p_old_gpa), 'none') || ', New GPA: ' || p_new_gpa);
            g_gpa_updated := g_gpa_updated + 1;
        end if;
    exception
        when no_data_found then
            p_old_gpa := null;
            p_new_gpa := null;
    end recalculate_gpa;

    -- -------------------------------------------
    -- PROCEDURE : print_session_summary
    -- Purpose   : prints the session counters and start time
    -- Params    : none
    -- Rules     : none (reads package state only)
    -- -------------------------------------------
    procedure print_session_summary
    is
    begin
        dbms_output.put_line('Session started : ' || to_char(g_session_start, 'dd-mon-yyyy hh24:mi:ss'));
        dbms_output.put_line('Enrolled        : ' || g_enrolled);
        dbms_output.put_line('Rejected        : ' || g_rejected);
        dbms_output.put_line('Scores saved    : ' || g_scores_saved);
        dbms_output.put_line('Scores rejected : ' || g_scores_rejected);
        dbms_output.put_line('GPA updates     : ' || g_gpa_updated);
    end print_session_summary;

    -- -------------------------------------------
    -- PROCEDURE : reset_session
    -- Purpose   : sets all session counters back to zero
    -- Params    : none
    -- Rules     : none (changes package state only)
    -- -------------------------------------------
    procedure reset_session
    is
    begin
        g_enrolled := 0;
        g_rejected := 0;
        g_scores_saved := 0;
        g_scores_rejected := 0;
        g_gpa_updated := 0;
    end reset_session;
begin
    g_session_start := systimestamp;

    select max(semester)
    into g_semester
    from COURSES;

    dbms_output.put_line('registrar_pkg loaded for ' || g_semester);
end registrar_pkg;
/

set serveroutput on

select object_name, object_type, status
from user_objects
where object_name = 'REGISTRAR_PKG'
order by object_type;

begin
    registrar_pkg.print_session_summary;
end;
/

begin
    registrar_pkg.print_session_summary;
end;
/

declare
    v_message varchar2(400);
begin
    registrar_pkg.enroll_student(1010, 'CS202', v_message);
    dbms_output.put_line(v_message);

    registrar_pkg.enroll_student(1001, 101, v_message);
    dbms_output.put_line(v_message);

    registrar_pkg.print_session_summary;

    rollback;
    registrar_pkg.reset_session;
end;
/
