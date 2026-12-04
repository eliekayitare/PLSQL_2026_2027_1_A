-- ===========================================
-- Package : registrar_pkg
-- Purpose : enrollment, scores and GPA (R1-R9)
-- Public  : enroll_student (2 versions), record_score,
--           recalculate_gpa, print_session_summary,
--           reset_session
-- Author  : Merveille Kabisuba Sekya | ID: 27849
-- ===========================================
create or replace package registrar_pkg is
    procedure enroll_student(
        p_student_id in number,
        p_course_id  in number,
        p_message    out varchar2
    );

    procedure enroll_student(
        p_student_id  in number,
        p_course_code in varchar2,
        p_message     out varchar2
    );

    procedure record_score(
        p_enrollment_id in number,
        p_score         in number,
        p_message       out varchar2
    );

    procedure recalculate_gpa(
        p_student_id in number,
        p_old_gpa    out number,
        p_new_gpa    out number
    );

    procedure print_session_summary;
    procedure reset_session;
end registrar_pkg;
/

create or replace package body registrar_pkg is

    g_start_time       timestamp;
    g_semester         courses.semester%type;
    g_enrolled_cnt     number := 0;
    g_rejected_cnt     number := 0;
    g_scores_saved_cnt number := 0;
    g_scores_rej_cnt   number := 0;
    g_gpa_updated_cnt  number := 0;

    -- Purpose : Inserts an audit record into REGISTRAR_LOG
    -- Params  : p_action IN, p_student_id IN, p_course_id IN DEFAULT NULL, p_details IN DEFAULT NULL
    -- Rules   : R8, R9
    procedure log_action(
        p_action     in registrar_log.action%type,
        p_student_id in registrar_log.student_id%type,
        p_course_id  in registrar_log.course_id%type default null,
        p_details    in registrar_log.details%type default null
    ) is
    begin
        insert into registrar_log (
            log_id, action, student_id, course_id, details
        ) values (
            registrar_log_seq.nextval, p_action, p_student_id, p_course_id, p_details
        );
    end log_action;

    -- Purpose : Validates enrollment eligibility in strict rule order
    -- Params  : p_student_id IN NUMBER, p_course_id IN NUMBER
    -- Rules   : R1, R2, R3, R4
    function can_enroll(
        p_student_id in number,
        p_course_id  in number
    ) return varchar2 is
        v_status      students.status%type;
        v_gpa         students.gpa%type;
        v_course_code courses.course_code%type;
        v_dup_cnt     number;
        v_seats       number;
        v_num_pos     number;
        v_level_char  varchar2(1);
    begin
        begin
            select status, nvl(gpa, 0)
            into v_status, v_gpa
            from students
            where student_id = p_student_id;
        exception
            when no_data_found then
                return 'STUDENT NOT FOUND';
        end;

        if v_status != reg_constants_pkg.c_status_active then
            return 'STUDENT NOT ACTIVE';
        end if;

        begin
            select course_code
            into v_course_code
            from courses
            where course_id = p_course_id;
        exception
            when no_data_found then
                return 'COURSE NOT FOUND';
        end;

        select count(*)
        into v_dup_cnt
        from enrollments
        where student_id = p_student_id
          and course_id = p_course_id;

        if v_dup_cnt > 0 then
            return 'ALREADY ENROLLED';
        end if;

        v_seats := reg_util_pkg.seats_left(p_course_id);
        if v_seats is not null and v_seats <= 0 then
            return 'COURSE FULL';
        end if;

        v_num_pos := regexp_instr(v_course_code, '[0-9]');
        if v_num_pos > 0 then
            v_level_char := substr(v_course_code, v_num_pos, 1);
            if v_level_char = '5' and v_gpa < reg_constants_pkg.c_min_500_gpa then
                return 'GPA TOO LOW';
            end if;
        end if;

        return 'OK';
    end can_enroll;

    -- Purpose : Enrolls a student in a course by course ID if eligible
    -- Params  : p_student_id IN NUMBER, p_course_id IN NUMBER, p_message OUT VARCHAR2
    -- Rules   : R1, R2, R3, R4, R8, R9
    procedure enroll_student(
        p_student_id in number,
        p_course_id  in number,
        p_message    out varchar2
    ) is
        v_check varchar2(100);
        v_name  varchar2(120);
        v_code  courses.course_code%type;
    begin
        v_check := can_enroll(p_student_id, p_course_id);

        if v_check = 'OK' then
            insert into enrollments (
                enrollment_id, student_id, course_id, enrollment_date, status
            ) values (
                enrollment_seq.nextval, p_student_id, p_course_id, sysdate, reg_constants_pkg.c_status_active
            );

            select course_code into v_code
            from courses
            where course_id = p_course_id;

            v_name := reg_util_pkg.student_name(p_student_id);
            g_enrolled_cnt := g_enrolled_cnt + 1;

            log_action(
                reg_constants_pkg.c_action_enroll,
                p_student_id,
                p_course_id,
                'Enrolled in ' || v_code || ' (' || g_semester || ')'
            );

            p_message := 'Enrolled: ' || v_name || ' in ' || v_code || ' (' || g_semester || ')';
        else
            g_rejected_cnt := g_rejected_cnt + 1;
            log_action(
                reg_constants_pkg.c_action_enroll_rejected,
                p_student_id,
                p_course_id,
                v_check
            );
            p_message := 'Rejected: ' || v_check;
        end if;
    end enroll_student;

    -- Purpose : Enrolls a student by course code by resolving course ID and delegating
    -- Params  : p_student_id IN NUMBER, p_course_code IN VARCHAR2, p_message OUT VARCHAR2
    -- Rules   : R1, R2, R3, R4, R8, R9
    procedure enroll_student(
        p_student_id  in number,
        p_course_code in varchar2,
        p_message     out varchar2
    ) is
        v_course_id courses.course_id%type;
    begin
        begin
            select course_id
            into v_course_id
            from courses
            where course_code = p_course_code;
        exception
            when no_data_found then
                g_rejected_cnt := g_rejected_cnt + 1;
                log_action(
                    reg_constants_pkg.c_action_enroll_rejected,
                    p_student_id,
                    null,
                    'COURSE NOT FOUND'
                );
                p_message := 'Rejected: COURSE NOT FOUND';
                return;
        end;

        enroll_student(p_student_id, v_course_id, p_message);
    end enroll_student;

    -- Purpose : Validates, rounds, and stores an enrollment score and letter grade
    -- Params  : p_enrollment_id IN NUMBER, p_score IN NUMBER, p_message OUT VARCHAR2
    -- Rules   : R5, R6, R8, R9
    procedure record_score(
        p_enrollment_id in number,
        p_score         in number,
        p_message       out varchar2
    ) is
        v_s_id     students.student_id%type;
        v_c_id     courses.course_id%type;
        v_rounded  number;
        v_grade    varchar2(2);
    begin
        if p_score is null
           or p_score < reg_constants_pkg.c_min_score
           or p_score > reg_constants_pkg.c_max_score then
            begin
                select student_id, course_id
                into v_s_id, v_c_id
                from enrollments
                where enrollment_id = p_enrollment_id;
            exception
                when no_data_found then
                    v_s_id := null;
                    v_c_id := null;
            end;

            g_scores_rej_cnt := g_scores_rej_cnt + 1;
            log_action(
                reg_constants_pkg.c_action_score_rejected,
                v_s_id,
                v_c_id,
                'Score out of range: ' || nvl(to_char(p_score), 'NULL')
            );
            p_message := 'Rejected, score unchanged';
            return;
        end if;

        v_rounded := reg_util_pkg.round_score(p_score);
        v_grade   := reg_util_pkg.letter_grade(v_rounded);

        update enrollments
        set score = v_rounded,
            grade = v_grade
        where enrollment_id = p_enrollment_id;

        if sql%rowcount = 0 then
            g_scores_rej_cnt := g_scores_rej_cnt + 1;
            log_action(
                reg_constants_pkg.c_action_score_rejected,
                null,
                null,
                'Enrollment ID not found: ' || p_enrollment_id
            );
            p_message := 'Rejected, enrollment not found';
        else
            select student_id, course_id
            into v_s_id, v_c_id
            from enrollments
            where enrollment_id = p_enrollment_id;

            g_scores_saved_cnt := g_scores_saved_cnt + 1;
            log_action(
                reg_constants_pkg.c_action_score,
                v_s_id,
                v_c_id,
                'Score saved: ' || v_rounded || ' (' || v_grade || ')'
            );
            p_message := 'Score saved: ' || v_rounded || ' (' || v_grade || ')';
        end if;
    end record_score;

    -- Purpose : Recalculates a student's GPA from graded courses and logs updates
    -- Params  : p_student_id IN NUMBER, p_old_gpa OUT NUMBER, p_new_gpa OUT NUMBER
    -- Rules   : R7, R8, R9
    procedure recalculate_gpa(
        p_student_id in number,
        p_old_gpa    out number,
        p_new_gpa    out number
    ) is
        v_avg number;
    begin
        select nvl(gpa, 0)
        into p_old_gpa
        from students
        where student_id = p_student_id;

        select avg(score)
        into v_avg
        from enrollments
        where student_id = p_student_id
          and score is not null;

        if v_avg is null then
            p_new_gpa := p_old_gpa;
            return;
        end if;

        p_new_gpa := round(
            least(v_avg / reg_constants_pkg.c_gpa_divisor, reg_constants_pkg.c_max_gpa),
            2
        );

        if p_old_gpa != p_new_gpa then
            update students
            set gpa = p_new_gpa
            where student_id = p_student_id;

            g_gpa_updated_cnt := g_gpa_updated_cnt + 1;
            log_action(
                reg_constants_pkg.c_action_gpa_update,
                p_student_id,
                null,
                'GPA changed from ' || p_old_gpa || ' to ' || p_new_gpa
            );
        end if;
    exception
        when no_data_found then
            p_old_gpa := null;
            p_new_gpa := null;
    end recalculate_gpa;

    -- Purpose : Displays session start timestamp and current activity counters
    -- Params  : None
    -- Rules   : Session state reporting
    procedure print_session_summary is
    begin
        dbms_output.put_line(
            'Session started: ' || to_char(g_start_time, 'YYYY-MM-DD HH24:MI:SS.FF3')
        );
        dbms_output.put_line(
            'Enrolled ' || g_enrolled_cnt ||
            ', Rejected ' || g_rejected_cnt ||
            ', Scores saved ' || g_scores_saved_cnt ||
            ', Scores rejected ' || g_scores_rej_cnt ||
            ', GPA updates ' || g_gpa_updated_cnt
        );
    end print_session_summary;

    -- Purpose : Resets all session activity counters to zero
    -- Params  : None
    -- Rules   : Session state management
    procedure reset_session is
    begin
        g_enrolled_cnt     := 0;
        g_rejected_cnt     := 0;
        g_scores_saved_cnt := 0;
        g_scores_rej_cnt   := 0;
        g_gpa_updated_cnt  := 0;
    end reset_session;

begin
    g_start_time := systimestamp;

    begin
        select semester
        into g_semester
        from courses
        where semester is not null
          and rownum = 1;
    exception
        when no_data_found then
            g_semester := 'Unknown';
    end;

    dbms_output.put_line('registrar_pkg loaded for ' || g_semester);
end registrar_pkg;
/