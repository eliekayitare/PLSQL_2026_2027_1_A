set serveroutput on size unlimited

-- PACKAGE : registrar_pkg
-- Purpose : enrolls students, records scores and updates GPAs, with a session summary
-- Public  : enroll_student (2 versions), record_score, recalculate_gpa,
--           print_session_summary, reset_session
-- Author  : Benitha Uwituze Rutagengwa | ID: 20253SEN054
create or replace package registrar_pkg is

  procedure enroll_student (p_student_id in  number,
                            p_course_id  in  number,
                            p_message    out varchar2);

  procedure enroll_student (p_student_id  in  number,
                            p_course_code in  varchar2,
                            p_message     out varchar2);

  procedure record_score (p_enrollment_id in  number,
                          p_score         in  number,
                          p_message       out varchar2);

  procedure recalculate_gpa (p_student_id in  number,
                             p_old_gpa    out number,
                             p_new_gpa    out number);

  procedure print_session_summary;

  procedure reset_session;

end registrar_pkg;
/

create or replace package body registrar_pkg is

  g_session_start   timestamp;
  g_semester        courses.semester%type;
  g_enrolled        pls_integer := 0;
  g_enroll_rejected pls_integer := 0;
  g_scores_saved    pls_integer := 0;
  g_scores_rejected pls_integer := 0;
  g_gpa_updates     pls_integer := 0;

  -- Purpose: saves one row in REGISTRAR_LOG (private)
  -- Params : p_action, p_student_id, p_course_id, p_details
  -- Rules  : R8, R9
  procedure log_action (p_action     in registrar_log.action%type,
                        p_student_id in registrar_log.student_id%type,
                        p_course_id  in registrar_log.course_id%type,
                        p_details    in registrar_log.details%type) is
  begin
    insert into registrar_log (log_id, action, student_id, course_id, details)
    values (registrar_log_seq.nextval, p_action, p_student_id, p_course_id,
            substr(p_details, 1, 400));
  end log_action;

  -- Purpose: returns 'OK' or the first reason the student cannot enroll (private)
  -- Params : p_student_id, p_course_id
  -- Rules  : R1, R2, R3, R4
  function can_enroll (p_student_id in number,
                       p_course_id  in number) return varchar2 is
    v_status  students.status%type;
    v_gpa     students.gpa%type;
    v_code    courses.course_code%type;
    v_already pls_integer;
  begin
    begin
      select status, gpa
        into v_status, v_gpa
        from students
       where student_id = p_student_id;
    exception
      when no_data_found then
        return reg_constants_pkg.c_err_student_not_found;
    end;

    if v_status is null or v_status <> reg_constants_pkg.c_student_active then
      return reg_constants_pkg.c_err_student_not_active;
    end if;

    begin
      select course_code
        into v_code
        from courses
       where course_id = p_course_id;
    exception
      when no_data_found then
        return reg_constants_pkg.c_err_course_not_found;
    end;

    select count(*)
      into v_already
      from enrollments
     where student_id = p_student_id
       and course_id  = p_course_id;

    if v_already > 0 then
      return reg_constants_pkg.c_err_already_enrolled;
    end if;

    if reg_util_pkg.seats_left(p_course_id) <= 0 then
      return reg_constants_pkg.c_err_course_full;
    end if;

    if to_number(substr(regexp_substr(v_code, '[0-9]+'), 1, 1))
         = reg_constants_pkg.c_restricted_level
       and (v_gpa is null or v_gpa < reg_constants_pkg.c_min_gpa_500) then
      return reg_constants_pkg.c_err_gpa_too_low;
    end if;

    return reg_constants_pkg.c_ok;
  end can_enroll;

  -- Purpose: enrolls the student if allowed, otherwise rejects; logs and counts both
  -- Params : p_student_id, p_course_id, p_message (OUT)
  -- Rules  : R1-R4, R8, R9
  procedure enroll_student (p_student_id in  number,
                            p_course_id  in  number,
                            p_message    out varchar2) is
    v_check varchar2(30);
    v_code  courses.course_code%type;
  begin
    v_check := can_enroll(p_student_id, p_course_id);

    if v_check = reg_constants_pkg.c_ok then
      insert into enrollments (enrollment_id, student_id, course_id,
                               enrollment_date, status)
      values (enrollment_seq.nextval, p_student_id, p_course_id,
              sysdate, reg_constants_pkg.c_enroll_active);

      select course_code
        into v_code
        from courses
       where course_id = p_course_id;

      log_action(reg_constants_pkg.c_log_enroll, p_student_id, p_course_id,
                 'Enrolled in ' || v_code);
      g_enrolled := g_enrolled + 1;

      p_message := 'Enrolled: ' || reg_util_pkg.student_name(p_student_id)
                   || ' in ' || v_code
                   || ' (' || nvl(g_semester, reg_constants_pkg.c_unknown_semester) || ')';
    else
      log_action(reg_constants_pkg.c_log_enroll_rejected, p_student_id, p_course_id,
                 v_check);
      g_enroll_rejected := g_enroll_rejected + 1;

      p_message := 'Rejected: ' || v_check;
    end if;
  end enroll_student;

  -- Purpose: finds the course ID from the code, then calls the ID version
  -- Params : p_student_id, p_course_code, p_message (OUT)
  -- Rules  : R1-R4, R8, R9
  procedure enroll_student (p_student_id  in  number,
                            p_course_code in  varchar2,
                            p_message     out varchar2) is
    v_course_id courses.course_id%type;
  begin
    select course_id
      into v_course_id
      from courses
     where course_code = upper(trim(p_course_code));

    enroll_student(p_student_id, v_course_id, p_message);
  exception
    when no_data_found then
      log_action(reg_constants_pkg.c_log_enroll_rejected, p_student_id, null,
                 reg_constants_pkg.c_err_course_not_found || ': ' || p_course_code);
      g_enroll_rejected := g_enroll_rejected + 1;
      p_message := 'Rejected: ' || reg_constants_pkg.c_err_course_not_found;
  end enroll_student;

  -- Purpose: checks the score is 0-100, rounds it, saves score and grade
  -- Params : p_enrollment_id, p_score, p_message (OUT)
  -- Rules  : R5, R6, R8, R9
  procedure record_score (p_enrollment_id in  number,
                          p_score         in  number,
                          p_message       out varchar2) is
    v_score   enrollments.score%type;
    v_grade   enrollments.grade%type;
    v_old     enrollments.score%type;
    v_student enrollments.student_id%type;
    v_course  enrollments.course_id%type;
  begin
    begin
      select student_id, course_id, score
        into v_student, v_course, v_old
        from enrollments
       where enrollment_id = p_enrollment_id;
    exception
      when no_data_found then
        null;
    end;

    if p_score is null
       or p_score < reg_constants_pkg.c_score_min
       or p_score > reg_constants_pkg.c_score_max then
      log_action(reg_constants_pkg.c_log_score_rejected, v_student, v_course,
                 'Enrollment ' || p_enrollment_id || ': score '
                 || nvl(to_char(p_score), 'NULL') || ' out of range');
      g_scores_rejected := g_scores_rejected + 1;
      p_message := 'Rejected: score must be between '
                   || reg_constants_pkg.c_score_min || ' and '
                   || reg_constants_pkg.c_score_max;
      return;
    end if;

    v_score := reg_util_pkg.round_score(p_score);
    v_grade := reg_util_pkg.letter_grade(v_score);

    update enrollments
       set score = v_score,
           grade = v_grade
     where enrollment_id = p_enrollment_id;

    if sql%rowcount = 0 then
      log_action(reg_constants_pkg.c_log_score_rejected, null, null,
                 'Enrollment ' || p_enrollment_id || ' not found');
      g_scores_rejected := g_scores_rejected + 1;
      p_message := 'Rejected: enrollment not found';
    else
      log_action(reg_constants_pkg.c_log_score, v_student, v_course,
                 'Enrollment ' || p_enrollment_id || ': old '
                 || nvl(to_char(v_old), 'none') || ', new ' || v_score);
      g_scores_saved := g_scores_saved + 1;
      p_message := 'Score saved: ' || v_score || ' (' || v_grade || ')';
    end if;
  end record_score;

  -- Purpose: recalculates the GPA from graded scores (only if at least one is graded)
  -- Params : p_student_id, p_old_gpa (OUT), p_new_gpa (OUT)
  -- Rules  : R7, R8, R9
  procedure recalculate_gpa (p_student_id in  number,
                             p_old_gpa    out number,
                             p_new_gpa    out number) is
    v_avg    number;
    v_graded pls_integer;
  begin
    select gpa
      into p_old_gpa
      from students
     where student_id = p_student_id;

    select avg(score), count(score)
      into v_avg, v_graded
      from enrollments
     where student_id = p_student_id;

    if v_graded = 0 then
      p_new_gpa := p_old_gpa;
      return;
    end if;

    p_new_gpa := least(round(v_avg / reg_constants_pkg.c_gpa_divisor,
                             reg_constants_pkg.c_gpa_decimals),
                       reg_constants_pkg.c_gpa_max);

    if p_old_gpa is null or p_old_gpa <> p_new_gpa then
      update students
         set gpa = p_new_gpa
       where student_id = p_student_id;

      log_action(reg_constants_pkg.c_log_gpa_update, p_student_id, null,
                 'old ' || nvl(to_char(p_old_gpa, reg_constants_pkg.c_gpa_format), 'none')
                 || ', new ' || to_char(p_new_gpa, reg_constants_pkg.c_gpa_format));
      g_gpa_updates := g_gpa_updates + 1;
    end if;
  exception
    when no_data_found then
      p_old_gpa := null;
      p_new_gpa := null;
  end recalculate_gpa;

  -- Purpose: prints the session start time and the five counters
  -- Params : none
  -- Rules  : none
  procedure print_session_summary is
  begin
    dbms_output.put_line('--- registrar_pkg session summary ---');
    dbms_output.put_line('Session started : '
                         || to_char(g_session_start, reg_constants_pkg.c_time_format));
    dbms_output.put_line('Students enrolled     : ' || g_enrolled);
    dbms_output.put_line('Enrollments rejected  : ' || g_enroll_rejected);
    dbms_output.put_line('Scores saved          : ' || g_scores_saved);
    dbms_output.put_line('Scores rejected       : ' || g_scores_rejected);
    dbms_output.put_line('GPAs updated          : ' || g_gpa_updates);
  end print_session_summary;

  -- Purpose: sets the five counters back to zero
  -- Params : none
  -- Rules  : none
  procedure reset_session is
  begin
    g_enrolled        := 0;
    g_enroll_rejected := 0;
    g_scores_saved    := 0;
    g_scores_rejected := 0;
    g_gpa_updates     := 0;
  end reset_session;

begin
  g_session_start := systimestamp;

  begin
    select semester
      into g_semester
      from (select semester
              from courses
             where semester is not null
             group by semester
             order by count(*) desc, semester desc)
     where rownum = 1;
  exception
    when no_data_found then
      g_semester := reg_constants_pkg.c_unknown_semester;
  end;

  dbms_output.put_line('registrar_pkg loaded for ' || g_semester);
end registrar_pkg;
/

show errors package body registrar_pkg

declare
  v_msg varchar2(200);
begin
  registrar_pkg.enroll_student(1030, 'XX999', v_msg);
  dbms_output.put_line('call 1: ' || v_msg);
  registrar_pkg.enroll_student(9999, 101, v_msg);
  dbms_output.put_line('call 2: ' || v_msg);
  registrar_pkg.print_session_summary;
  registrar_pkg.reset_session;
end;
/

rollback;
