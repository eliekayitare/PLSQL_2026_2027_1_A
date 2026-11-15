-- purpose: save an activity into the registrar log
-- p_action: in, type of activity
-- p_student_id: in, student involved
-- p_course_id: in, course involved (optional)
-- p_details: in, additional information (optional)
-- rules: r8, r9

create or replace procedure pr_log_action (
    p_action in varchar2,
    p_student_id in number,
    p_course_id in number default null,
    p_details in varchar2 default null
)

AS
BEGIN
    insert into registrar_log (
        log_id, action, student_id, course_id, details, logged_by, logged_at
    ) values (
        registrar_log_seq.nextval, p_action, p_student_id, p_course_id,
        p_details, user, sysdate
    );
END;
/


create or replace procedure pr_round_score (
    p_score in out number
)
as
BEGIN
    p_score := round(p_score * 2) / 2;
END;
/
create or replace procedure pr_enroll_student (
    p_student_id in number,
    p_course_id in number,
    p_message out varchar2
)
as
    v_result varchar2(100);
    v_course_code courses.course_code%type;
BEGIN
    v_result := fn_can_enroll(p_student_id, p_course_id);

    if v_result = 'OK' then
        select course_code
        into v_course_code
        from courses
        where course_id = p_course_id;

        insert into enrollments (
            enrollment_id, student_id, course_id, enrollment_date,
            grade, score, status
        ) values (
            enrollment_seq.nextval, p_student_id, p_course_id,
            sysdate, null, null, 'Active'
        );

        pr_log_action('ENROLL', p_student_id, p_course_id,
                      'Enrollment created');
        p_message := 'Enrolled: ' || fn_student_name(p_student_id)
                     || ' in ' || v_course_code;
    else
        pr_log_action('ENROLL_REJECTED', p_student_id, p_course_id, v_result);
        p_message := 'Rejected: ' || v_result;
    end if;
END;
/


create or replace procedure pr_record_score (
    p_enrollment_id in number,
    p_score in number,
    p_message out varchar2
)
as
    v_student_id enrollments.student_id%type;
    v_course_id enrollments.course_id%type;
    v_old_score enrollments.score%type;
    v_score number;
    v_grade varchar2(2);
BEGIN
    BEGIN
        select student_id, course_id, score
        into v_student_id, v_course_id, v_old_score
        from enrollments
        where enrollment_id = p_enrollment_id;
    exception
        when no_data_found then
            pr_log_action('SCORE_REJECTED', null, null,
                          'Enrollment ' || p_enrollment_id || ' not found');
            p_message := 'Rejected: enrollment not found';
            return;
    END;

    if p_score is null or p_score < 0 or p_score > 100 then
        pr_log_action('SCORE_REJECTED', v_student_id, v_course_id,
                      'Invalid score for enrollment ' || p_enrollment_id);
        p_message := 'Rejected: score must be between 0 and 100';
        return;
    end if;

    v_score := p_score;
    pr_round_score(v_score);
    v_grade := fn_letter_grade(v_score);

    update enrollments
    set score = v_score,
        grade = v_grade
    where enrollment_id = p_enrollment_id;

    if sql%rowcount = 0 then
        pr_log_action('SCORE_REJECTED', v_student_id, v_course_id,
                      'Enrollment ' || p_enrollment_id || ' not found');
        p_message := 'Rejected: enrollment not found';
    else
        pr_log_action('SCORE', v_student_id, v_course_id,
                      'Enrollment ' || p_enrollment_id
                      || ': old=' || nvl(to_char(v_old_score), 'null')
                      || ', new=' || to_char(v_score));
        p_message := 'Score saved: ' || to_char(v_score)
                     || ' (' || v_grade || ')';
    end if;
end;
/

create or replace procedure pr_recalculate_gpa (
    p_student_id in number,
    p_old_gpa out number,
    p_new_gpa out number
)
as
    v_average number;
begin
    select gpa
    into p_old_gpa
    from students
    where student_id = p_student_id;

    v_average := fn_student_average(p_student_id);

    if v_average is null then
        p_new_gpa := p_old_gpa;
        return;
    end if;

    p_new_gpa := round(least(v_average / 25, 4), 2);

    if p_old_gpa is null or p_old_gpa <> p_new_gpa then
        update students
        set gpa = p_new_gpa
        where student_id = p_student_id;

        pr_log_action('GPA_UPDATE', p_student_id, null,
                      'Old GPA: ' || nvl(to_char(p_old_gpa), 'null')
                      || ', New GPA: ' || to_char(p_new_gpa));
    end if;
end;
/
select object_name, status
from user_objects
where object_type = 'PROCEDURE'
  and object_name in (
      'PR_LOG_ACTION', 'PR_ROUND_SCORE', 'PR_ENROLL_STUDENT',
      'PR_RECORD_SCORE', 'PR_RECALCULATE_GPA'
  )
order by object_name;
