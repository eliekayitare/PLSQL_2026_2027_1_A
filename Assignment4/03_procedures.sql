-- phase 3: core procedures

-- ===========================================
-- procedure: pr_log_action
-- purpose : inserts one audit row into registrar_log.
-- params  : p_action in varchar2, p_student_id in number,
--           p_course_id in number default null,
--           p_details in varchar2 default null
-- returns : i write the action details into the registrar_log table.
--           this procedure does not return a value.
-- rules   : r8; deliberately contains no commit/rollback.
-- author  : Irakoze Kabera Bruno | ID: 20251SEN296
-- ===========================================
create or replace procedure pr_log_action (
    p_action     in registrar_log.action%type,
    p_student_id in registrar_log.student_id%type,
    p_course_id  in registrar_log.course_id%type default null,
    p_details    in registrar_log.details%type default null
)
is
begin
    insert into registrar_log
      (log_id, action, student_id, course_id, details, logged_by, logged_at)
    values
      (registrar_log_seq.nextval, p_action, p_student_id, p_course_id,
       p_details, user, sysdate);
end pr_log_action;
/

-- ===========================================
-- procedure: pr_round_score
-- purpose : rounds an input score to the nearest 0.5.
-- params  : p_score in out number
-- returns : i provide the rounded score through the output parameter.
-- rules   : r5
-- author  : Irakoze Kabera Bruno | ID: 20251SEN296
-- ===========================================
create or replace procedure pr_round_score (
    p_score in out number
)
is
begin
    if p_score is not null then
        p_score := round(p_score * 2) / 2;
    end if;
end pr_round_score;
/

declare
    v_score number := 87.3;
begin
    pr_round_score(v_score);
    dbms_output.put_line('rounded score = ' || to_char(v_score));
end;
/

-- ===========================================
-- procedure: pr_enroll_student
-- purpose : applies enrollment rules and inserts/logs the result.
-- params  : p_student_id in students.student_id%type,
--           p_course_id in courses.course_id%type,
--           p_message out varchar2
-- returns : i provide an enrollment result message through
--           the output parameter.
-- rules   : r1, r2, r3, r4, r8, r9
-- author  : Irakoze Kabera Bruno | ID: 20251SEN296
-- ===========================================
create or replace procedure pr_enroll_student (
    p_student_id in students.student_id%type,
    p_course_id in courses.course_id%type,
    p_message out varchar2
)
is
    v_check varchar2(30);
    v_course_code courses.course_code%type;
begin
    v_check := fn_can_enroll(p_student_id, p_course_id);

    if v_check = 'ok' then
        insert into enrollments
        (enrollment_id, student_id, course_id, enrollment_date,
         grade, score, status)
        values
        (enrollment_seq.nextval, p_student_id, p_course_id,
         sysdate, null, null, 'Active');

        select course_code into v_course_code
        from courses
        where course_id = p_course_id;

        pr_log_action('enroll', p_student_id, p_course_id,'enrolled in ' || v_course_code);

        p_message := 'ENROLLED: ' || fn_student_name(p_student_id) || ' in ' || v_course_code;
    else
        pr_log_action('enroll_rejected', p_student_id, p_course_id, v_check);
        p_message := 'REJECTED: ' || v_check;
    end if;

exception
    when dup_val_on_index then
        pr_log_action('enroll_rejected', p_student_id, p_course_id,'already enrolled');
        p_message := 'REJECTED: already enrolled';
end pr_enroll_student;

/

-- ===========================================
-- procedure: pr_record_score
-- purpose : validates, rounds and stores a score and letter grade.
-- params  : p_enrollment_id in enrollments.enrollment_id%type,
--           p_score in number, p_message out varchar2
-- returns : i provide a message indicating whether the score
--           was successfully recorded or rejected.
-- rules   : r5, r6, r8, r9
-- author  : Irakoze Kabera Bruno | ID: 20251SEN296
-- ===========================================
create or replace procedure pr_record_score (
    p_enrollment_id in enrollments.enrollment_id%type,
    p_score         in number,
    p_message       out varchar2
)
is
    v_score number := p_score;
    v_old_score enrollments.score%type;
    v_student_id enrollments.student_id%type;
    v_course_id enrollments.course_id%type;
    v_grade enrollments.grade%type;
begin
    if p_score is null or p_score < 0 or p_score > 100 then
        begin
            select student_id, course_id
              into v_student_id, v_course_id
              from enrollments
             where enrollment_id = p_enrollment_id;
        exception
            when no_data_found then
                v_student_id := null;
                v_course_id := null;
        end;

        pr_log_action('SCORE_REJECTED', v_student_id, v_course_id,
                      'invalid score ' || nvl(to_char(p_score), 'null') ||
                      ' for enrollment ' || p_enrollment_id);

        p_message := 'REJECTED: score must be between 0 and 100';
        return;
    end if;

    begin
        select student_id, course_id, score
          into v_student_id, v_course_id, v_old_score
          from enrollments
         where enrollment_id = p_enrollment_id;
    exception
        when no_data_found then
            pr_log_action('SCORE_REJECTED', null, null,
                          'enrollment not found: ' || p_enrollment_id);
            p_message := 'REJECTED: enrollment not found';
            return;
    end;

    pr_round_score(v_score);
    v_grade := fn_letter_grade(v_score);

    update enrollments
       set score = v_score,
           grade = v_grade
     where enrollment_id = p_enrollment_id;

    if sql%rowcount = 1 then
        pr_log_action('SCORE', v_student_id, v_course_id,
                      'enrollment ' || p_enrollment_id || ': ' ||
                      nvl(to_char(v_old_score), 'null') || ' -> ' || to_char(v_score));

        p_message := 'SCORE SAVED: ' || to_char(v_score) || ' (' || v_grade || ')';
    else
        pr_log_action('SCORE_REJECTED', v_student_id, v_course_id,
                      'enrollment not found: ' || p_enrollment_id);
        p_message := 'REJECTED: enrollment not found';
    end if;
end pr_record_score;
/

-- ===========================================
-- procedure: pr_recalculate_gpa
-- purpose : recalculates a student's gpa from graded scores.
-- params  : p_student_id in students.student_id%type,
--           p_old_gpa out number, p_new_gpa out number
-- returns : i recalculate and update the student's GPA.
--           the result is stored in the students table.
-- rules   : r7, r8, r9
-- author  : Irakoze Kabera Bruno | ID: 20251SEN296
-- ===========================================
create or replace procedure pr_recalculate_gpa (
    p_student_id in students.student_id%type,
    p_old_gpa    out number,
    p_new_gpa    out number
)
is
    v_average number;
begin
    select gpa into p_old_gpa
      from students
     where student_id = p_student_id;

    p_new_gpa := p_old_gpa;
    v_average := fn_student_average(p_student_id);

    if v_average is null then
        return;
    end if;

    p_new_gpa := least(4.00, round(v_average / 25, 2));

    if nvl(p_old_gpa, -1) <> nvl(p_new_gpa, -1) then
        update students
           set gpa = p_new_gpa
         where student_id = p_student_id;

        pr_log_action('GPA_UPDATE', p_student_id, null,
                      'gpa ' || nvl(to_char(p_old_gpa), 'null') ||
                      ' -> ' || to_char(p_new_gpa));
    end if;
exception
    when no_data_found then
        p_old_gpa := null;
        p_new_gpa := null;
end pr_recalculate_gpa;
/





