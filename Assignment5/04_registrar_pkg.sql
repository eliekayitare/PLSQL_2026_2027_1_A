-- ===========================================
-- PACKAGE : registrar_pkg
-- Purpose : enrollment, scores and GPA (R1-R9)
-- Public  : enroll_student (2 versions), record_score,
--           recalculate_gpa, print_session_summary,
--           reset_session
-- Private : can_enroll, log_action, session counters,
--           session start time, current semester
-- Author  : Kelly Tuyisenge | ID: 28417
-- ===========================================
create or replace package registrar_pkg
is
    procedure enroll_student (p_student_id in number,
                              p_course_id  in number,
                              p_message    out varchar2);

    procedure enroll_student (p_student_id   in number,
                              p_course_code  in varchar2,
                              p_message      out varchar2);

    procedure record_score (p_enrollment_id in number,
                            p_score         in number,
                            p_message       out varchar2);

    procedure recalculate_gpa (p_student_id in number,
                               p_old_gpa    out number,
                               p_new_gpa    out number);

    procedure print_session_summary;

    procedure reset_session;
end registrar_pkg;
/

create or replace package body registrar_pkg
is
    -- private session state (lives for the current database session)
    g_enrolled        number := 0;
    g_enroll_rejected number := 0;
    g_scores_saved    number := 0;
    g_scores_rejected number := 0;
    g_gpa_updates     number := 0;
    g_session_start   timestamp;
    g_semester        courses.semester%type;

    -- -------------------------------------------------
    -- log_action (private)
    -- Purpose : write one row to registrar_log
    -- Params  : p_action, p_student_id, p_course_id, p_details
    -- Rules   : R8 (no commit, R9)
    -- -------------------------------------------------
    procedure log_action (p_action     in varchar2,
                          p_student_id in number,
                          p_course_id  in number,
                          p_details    in varchar2)
    is
    begin
        insert into registrar_log (log_id, action, student_id, course_id, details)
        values (registrar_log_seq.nextval, p_action, p_student_id,
                p_course_id, substr(p_details, 1, 400));
    end log_action;

    -- -------------------------------------------------
    -- can_enroll (private)
    -- Purpose : return 'OK' or the first failing rule
    -- Params  : p_student_id, p_course_id
    -- Rules   : R1, R2, R3, R4
    -- -------------------------------------------------
    function can_enroll (p_student_id in number,
                         p_course_id  in number) return varchar2
    is
        v_status students.status%type;
        v_gpa    students.gpa%type;
        v_code   courses.course_code%type;
        v_count  number;
    begin
        begin
            select status, gpa
            into v_status, v_gpa
            from students
            where student_id = p_student_id;
        exception
            when no_data_found then
                return 'STUDENT NOT FOUND';
        end;

        if v_status is null
           or v_status <> reg_constants_pkg.c_student_status_active then
            return 'STUDENT NOT ACTIVE';
        end if;

        begin
            select course_code
            into v_code
            from courses
            where course_id = p_course_id;
        exception
            when no_data_found then
                return 'COURSE NOT FOUND';
        end;

        select count(*)
        into v_count
        from enrollments
        where student_id = p_student_id
          and course_id  = p_course_id
          and status     = reg_constants_pkg.c_enroll_status_active;

        if v_count > 0 then
            return 'ALREADY ENROLLED';
        end if;

        if reg_util_pkg.seats_left(p_course_id) <= 0 then
            return 'COURSE FULL';
        end if;

        -- 500-level courses: the number inside the code, for example CS501
        if to_number(regexp_substr(v_code, '[0-9]+')) >= reg_constants_pkg.c_level_500_min
           and nvl(v_gpa, 0) < reg_constants_pkg.c_min_gpa_500_level then
            return 'GPA TOO LOW';
        end if;

        return 'OK';
    end can_enroll;

    -- -------------------------------------------------
    -- enroll_student (version 1, by course id)
    -- Purpose : enroll a student after checking every rule
    -- Params  : p_student_id, p_course_id, p_message (out)
    -- Rules   : R1-R4, R8
    -- -------------------------------------------------
    procedure enroll_student (p_student_id in number,
                              p_course_id  in number,
                              p_message    out varchar2)
    is
        v_reason        varchar2(40);
        v_code          courses.course_code%type;
        v_enrollment_id number;
    begin
        v_reason := can_enroll(p_student_id, p_course_id);

        if v_reason = 'OK' then
            select nvl(max(enrollment_id), 0) + 1
            into v_enrollment_id
            from enrollments;

            insert into enrollments (enrollment_id, student_id, course_id,
                                     enrollment_date, status)
            values (v_enrollment_id, p_student_id, p_course_id, sysdate,
                    reg_constants_pkg.c_enroll_status_active);

            select course_code
            into v_code
            from courses
            where course_id = p_course_id;

            p_message := 'Enrolled: ' || reg_util_pkg.student_name(p_student_id)
                         || ' in ' || v_code || ' (' || g_semester || ')';
            g_enrolled := g_enrolled + 1;
            log_action(reg_constants_pkg.c_act_enroll, p_student_id,
                       p_course_id, p_message);
        else
            p_message := 'Rejected: ' || v_reason;
            g_enroll_rejected := g_enroll_rejected + 1;
            log_action(reg_constants_pkg.c_act_enroll_rejected, p_student_id,
                       p_course_id, p_message);
        end if;
    end enroll_student;

    -- -------------------------------------------------
    -- enroll_student (version 2, by course code)
    -- Purpose : find the course id, then call version 1
    -- Params  : p_student_id, p_course_code, p_message (out)
    -- Rules   : an unknown code gives COURSE NOT FOUND from version 1
    -- -------------------------------------------------
    procedure enroll_student (p_student_id  in number,
                              p_course_code in varchar2,
                              p_message     out varchar2)
    is
        v_course_id number;
    begin
        -- max() returns null (not an error) when the code does not exist
        select max(course_id)
        into v_course_id
        from courses
        where upper(course_code) = upper(trim(p_course_code));

        enroll_student(p_student_id, v_course_id, p_message);
    end enroll_student;

    -- -------------------------------------------------
    -- record_score
    -- Purpose : validate, round and save a score and its letter grade
    -- Params  : p_enrollment_id, p_score, p_message (out)
    -- Rules   : R5, R6, R8
    -- -------------------------------------------------
    procedure record_score (p_enrollment_id in number,
                            p_score         in number,
                            p_message       out varchar2)
    is
        v_student_id enrollments.student_id%type;
        v_course_id  enrollments.course_id%type;
        v_old_score  enrollments.score%type;
        v_rounded    number;
        v_letter     varchar2(2);
        v_reason     varchar2(40);
    begin
        begin
            select student_id, course_id, score
            into v_student_id, v_course_id, v_old_score
            from enrollments
            where enrollment_id = p_enrollment_id;
        exception
            when no_data_found then
                v_reason := 'ENROLLMENT NOT FOUND';
        end;

        if v_reason is null then
            if p_score is null then
                v_reason := 'SCORE REQUIRED';
            elsif p_score < reg_constants_pkg.c_score_min
               or p_score > reg_constants_pkg.c_score_max then
                v_reason := 'SCORE OUT OF RANGE';
            end if;
        end if;

        if v_reason is not null then
            p_message := 'Rejected: ' || v_reason;
            g_scores_rejected := g_scores_rejected + 1;
            log_action(reg_constants_pkg.c_act_score_rejected, v_student_id,
                       v_course_id,
                       'enrollment ' || p_enrollment_id || ': ' || p_message);
        else
            v_rounded := reg_util_pkg.round_score(p_score);
            v_letter  := reg_util_pkg.letter_grade(v_rounded);

            update enrollments
            set score = v_rounded,
                grade = v_letter
            where enrollment_id = p_enrollment_id;

            p_message := 'Score saved: ' || to_char(v_rounded, 'FM990.0')
                         || ' (' || v_letter || ')';
            g_scores_saved := g_scores_saved + 1;
            log_action(reg_constants_pkg.c_act_score, v_student_id, v_course_id,
                       'enrollment ' || p_enrollment_id || ': '
                       || nvl(to_char(v_old_score), 'none') || ' -> '
                       || to_char(v_rounded) || ' (' || v_letter || ')');
        end if;
    end record_score;

    -- -------------------------------------------------
    -- recalculate_gpa
    -- Purpose : GPA = average of graded scores / divisor, capped at the maximum
    -- Params  : p_student_id, p_old_gpa (out), p_new_gpa (out)
    -- Rules   : R7 (only when at least one score exists), R8
    -- -------------------------------------------------
    procedure recalculate_gpa (p_student_id in number,
                               p_old_gpa    out number,
                               p_new_gpa    out number)
    is
        v_graded number;
        v_avg    number;
    begin
        begin
            select gpa
            into p_old_gpa
            from students
            where student_id = p_student_id;
        exception
            when no_data_found then
                p_old_gpa := null;
                p_new_gpa := null;
                return;
        end;

        select count(score), avg(score)
        into v_graded, v_avg
        from enrollments
        where student_id = p_student_id;

        if v_graded = 0 then
            p_new_gpa := p_old_gpa;
            return;
        end if;

        p_new_gpa := least(round(v_avg / reg_constants_pkg.c_gpa_divisor, 2),
                           reg_constants_pkg.c_gpa_max);

        update students
        set gpa = p_new_gpa
        where student_id = p_student_id;

        g_gpa_updates := g_gpa_updates + 1;
        log_action(reg_constants_pkg.c_act_gpa_update, p_student_id, null,
                   nvl(to_char(p_old_gpa), 'none') || ' -> ' || to_char(p_new_gpa));
    end recalculate_gpa;

    -- -------------------------------------------------
    -- print_session_summary
    -- Purpose : print the session counters and the session start time
    -- -------------------------------------------------
    procedure print_session_summary
    is
    begin
        dbms_output.put_line('Session started  : '
                             || to_char(g_session_start, 'YYYY-MM-DD HH24:MI:SS'));
        dbms_output.put_line('Enrolled         : ' || g_enrolled);
        dbms_output.put_line('Rejected         : ' || g_enroll_rejected);
        dbms_output.put_line('Scores saved     : ' || g_scores_saved);
        dbms_output.put_line('Scores rejected  : ' || g_scores_rejected);
        dbms_output.put_line('GPA updates      : ' || g_gpa_updates);
    end print_session_summary;

    -- -------------------------------------------------
    -- reset_session
    -- Purpose : set every counter back to zero
    -- -------------------------------------------------
    procedure reset_session
    is
    begin
        g_enrolled        := 0;
        g_enroll_rejected := 0;
        g_scores_saved    := 0;
        g_scores_rejected := 0;
        g_gpa_updates     := 0;
    end reset_session;

begin
    -- initialization section: runs once per session, on first use of the package
    g_session_start := systimestamp;

    select max(semester)
    into g_semester
    from courses;

    dbms_output.put_line('registrar_pkg loaded for ' || g_semester);
end registrar_pkg;
/

show errors package registrar_pkg
show errors package body registrar_pkg

select object_name, object_type, status
from user_objects
where object_name = 'REGISTRAR_PKG'
order by object_type;
