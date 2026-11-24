

create or replace package registrar_pkg as

    procedure enroll_student(
        p_student_id in number,
        p_course_id in number,
        p_message out varchar2
    );

    procedure enroll_student(
        p_student_id in number,
        p_course_code in varchar2,
        p_message out varchar2
    );


    procedure record_score(
        p_enrollment_id in number,
        p_score in number,
        p_message out varchar2
    );

    procedure recalculate_gpa(
        p_student_id in number,
        p_old_gpa out number,
        p_new_gpa out number
    );



    procedure print_session_summary;

    procedure reset_session;

end registrar_pkg;
/

-- package body
create or replace package body registrar_pkg as

    -- session variables
    v_enrolled number := 0;
    v_rejected number := 0;
    v_scores_saved number := 0;
    v_scores_rejected number := 0;
    v_gpa_updated number := 0;

    v_session_start timestamp;
    v_semester varchar2(50);

    -- private logging procedure
    procedure log_action(
        p_action in varchar2,
        p_student_id in number,
        p_course_id in number,
        p_details in varchar2
    )
    is
    begin
        insert into registrar_log (
            log_id,
            action,
            student_id,
            course_id,
            details,
            logged_by,
            logged_at
        )
        values (
            registrar_log_seq.nextval,
            p_action,
            p_student_id,
            p_course_id,
            substr(p_details, 1, 400),
            user,
            sysdate
        );
    end log_action;


    -- private enrollment validation function
    function can_enroll(
        p_student_id in number,
        p_course_id in number
    ) return varchar2
    is
        v_status students.status%type;
        v_gpa students.gpa%type;
        v_course_code courses.course_code%type;
        v_max_students courses.max_students%type;
        v_count number;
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
           or v_status <> reg_constants_pkg.c_status_active then
            return 'STUDENT NOT ACTIVE';
        end if;

        begin
            select course_code, max_students
            into v_course_code, v_max_students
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
          and course_id = p_course_id
          and status = reg_constants_pkg.c_status_active;

        if v_count > 0 then
            return 'ALREADY ENROLLED';
        end if;

        select count(*)
        into v_count
        from enrollments
        where course_id = p_course_id
          and status = reg_constants_pkg.c_status_active;

        if v_count >= v_max_students then
            return 'COURSE FULL';
        end if;

        if regexp_like(v_course_code, '5[0-9][0-9]')
           and nvl(v_gpa, 0) < reg_constants_pkg.c_min_gpa_500 then
            return 'GPA TOO LOW';
        end if;

        return 'OK';
    end can_enroll;


    -- enrollment using course ID
    procedure enroll_student(
        p_student_id in number,
        p_course_id in number,
        p_message out varchar2
    )
    is
        v_result varchar2(100);
    begin
        v_result := can_enroll(p_student_id, p_course_id);

        if v_result <> 'OK' then
            p_message := v_result;
            v_rejected := v_rejected + 1;

            log_action(
                reg_constants_pkg.c_action_enroll_rejected,
                p_student_id,
                p_course_id,
                p_message
            );

            return;
        end if;

        insert into enrollments (
            enrollment_id,
            student_id,
            course_id,
            enrollment_date,
            status
        )
        values (
            enrollment_seq.nextval,
            p_student_id,
            p_course_id,
            sysdate,
            reg_constants_pkg.c_status_active
        );

        p_message := 'ENROLLED';
        v_enrolled := v_enrolled + 1;

        log_action(
            reg_constants_pkg.c_action_enroll,
            p_student_id,
            p_course_id,
            p_message
        );
    end enroll_student;


    -- enrollment using course code
    procedure enroll_student(
        p_student_id in number,
        p_course_code in varchar2,
        p_message out varchar2
    )
    is
        v_course_id courses.course_id%type;
    begin
        begin
            select course_id
            into v_course_id
            from courses
            where upper(course_code) = upper(trim(p_course_code));
        exception
            when no_data_found then
                p_message := 'COURSE NOT FOUND';
                v_rejected := v_rejected + 1;

                log_action(
                    reg_constants_pkg.c_action_enroll_rejected,
                    p_student_id,
                    null,
                    p_message
                );

                return;
        end;

        enroll_student(p_student_id, v_course_id, p_message);
    end enroll_student;


    -- record student score
    procedure record_score(
        p_enrollment_id in number,
        p_score in number,
        p_message out varchar2
    )
    is
        v_student_id enrollments.student_id%type;
        v_course_id enrollments.course_id%type;
        v_score number;
        v_grade varchar2(2);
    begin
        begin
            select student_id, course_id
            into v_student_id, v_course_id
            from enrollments
            where enrollment_id = p_enrollment_id;
        exception
            when no_data_found then
                p_message := 'ENROLLMENT NOT FOUND';
                v_scores_rejected := v_scores_rejected + 1;

                log_action(
                    reg_constants_pkg.c_action_score_rejected,
                    null,
                    null,
                    p_message
                );

                return;
        end;

        if p_score is null
           or p_score < reg_constants_pkg.c_min_score
           or p_score > reg_constants_pkg.c_max_score then

            p_message := 'SCORE REJECTED';
            v_scores_rejected := v_scores_rejected + 1;

            log_action(
                reg_constants_pkg.c_action_score_rejected,
                v_student_id,
                v_course_id,
                'Invalid score'
            );

            return;
        end if;

        v_score := reg_util_pkg.round_score(p_score);
        v_grade := reg_util_pkg.letter_grade(v_score);

        update enrollments
        set score = v_score,
            grade = v_grade
        where enrollment_id = p_enrollment_id;

        p_message := 'SCORE SAVED: ' ||
                     v_score || ' (' || v_grade || ')';

        v_scores_saved := v_scores_saved + 1;

        log_action(
            reg_constants_pkg.c_action_score,
            v_student_id,
            v_course_id,
            p_message
        );
    end record_score;


    -- recalculate student GPA
    procedure recalculate_gpa(
        p_student_id in number,
        p_old_gpa out number,
        p_new_gpa out number
    )
    is
        v_average number;
    begin
        select gpa
        into p_old_gpa
        from students
        where student_id = p_student_id;

        select avg(score)
        into v_average
        from enrollments
        where student_id = p_student_id
          and status = reg_constants_pkg.c_status_active
          and score is not null;

        if v_average is null then
            p_new_gpa := p_old_gpa;
        else
            p_new_gpa := least(
                round(
                    v_average / reg_constants_pkg.c_gpa_divisor,
                    2
                ),
                reg_constants_pkg.c_max_gpa
            );
        end if;

        update students
        set gpa = p_new_gpa
        where student_id = p_student_id;

        v_gpa_updated := v_gpa_updated + 1;

        log_action(
            reg_constants_pkg.c_action_gpa_update,
            p_student_id,
            null,
            'Old GPA: ' || p_old_gpa ||
            ', New GPA: ' || p_new_gpa
        );
    end recalculate_gpa;


    -- print session activity
    procedure print_session_summary
    is
    begin
        dbms_output.put_line('REGISTRAR SESSION SUMMARY');
        dbms_output.put_line('Semester: ' || v_semester);
        dbms_output.put_line('Session started: ' ||
            to_char(v_session_start, 'YYYY-MM-DD HH24:MI:SS'));
        dbms_output.put_line('Enrolled: ' || v_enrolled);
        dbms_output.put_line('Rejected: ' || v_rejected);
        dbms_output.put_line('Scores saved: ' || v_scores_saved);
        dbms_output.put_line('Scores rejected: ' || v_scores_rejected);
        dbms_output.put_line('GPA updated: ' || v_gpa_updated);
    end print_session_summary;


    -- reset session counters
    procedure reset_session
    is
    begin
        v_enrolled := 0;
        v_rejected := 0;
        v_scores_saved := 0;
        v_scores_rejected := 0;
        v_gpa_updated := 0;

        dbms_output.put_line('Session counters reset.');
    end reset_session;
begin
    v_session_start := systimestamp;

    select max(semester)
    into v_semester
    from courses;

    dbms_output.put_line('Registrar package initialized.');

end registrar_pkg;
/
