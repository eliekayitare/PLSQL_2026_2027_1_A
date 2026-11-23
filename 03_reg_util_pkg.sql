-- ===========================================
-- package : registrar_pkg
-- purpose : enrollment, scores and gpa (r1-r9)
-- public  : enroll_student (2 versions), record_score,
--           recalculate_gpa, print_session_summary,
--           reset_session
-- private : can_enroll, log_action, session counters,
--           g_start_time, g_semester, c_advanced_level
-- author  : [Alliance] | id: [28756]
-- ===========================================
-- assumed: enrollments(enrollment_id, student_id, course_id, score, grade, status)
-- if enrollments has other not null columns (e.g. an enrollment date),
-- add them to the insert in enroll_student (check with: desc enrollments)

create or replace package registrar_pkg as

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

show errors

create or replace package body registrar_pkg as

  -- ---------------------------------------------------------
  -- private state (lives for the length of one session)
  -- ---------------------------------------------------------
  g_start_time      timestamp;
  g_semester        varchar2(30);
  g_enrolled        pls_integer := 0;
  g_rejected        pls_integer := 0;
  g_scores_saved    pls_integer := 0;
  g_scores_rejected pls_integer := 0;
  g_gpa_updates     pls_integer := 0;

  -- first digit of the course number that marks the advanced level (r4)
  c_advanced_level  constant varchar2(1) := '5';

  -- ---------------------------------------------------------
  -- log_action (private)
  -- purpose : write one row to registrar_log
  -- params  : p_action, p_student_id, p_course_id, p_details (all in)
  -- rules   : r8; no commit (r9)
  -- ---------------------------------------------------------
  procedure log_action(p_action     in varchar2,
                       p_student_id in number,
                       p_course_id  in number,
                       p_details    in varchar2) is
  begin
    insert into registrar_log (log_id, action, student_id, course_id, details)
    values (registrar_log_seq.nextval, p_action, p_student_id, p_course_id,
            substr(p_details, 1, 400));
  end log_action;

  -- ---------------------------------------------------------
  -- can_enroll (private)
  -- purpose : first failing rule, or 'OK'
  -- params  : p_student_id, p_course_id (in)
  -- rules   : r1, r2, r3, r4 checked in this order:
  --           student not found, student not active, course not found,
  --           already enrolled, course full, gpa too low
  -- ---------------------------------------------------------
  function can_enroll(p_student_id in number,
                      p_course_id  in number) return varchar2 is
    v_status  students.status%type;
    v_gpa     students.gpa%type;
    v_code    courses.course_code%type;
    v_already number;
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

    if v_status is null or v_status <> reg_constants_pkg.c_student_active then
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
      into v_already
      from enrollments
     where student_id = p_student_id
       and course_id  = p_course_id;

    if v_already > 0 then
      return 'ALREADY ENROLLED';
    end if;

    if reg_util_pkg.seats_left(p_course_id) <= 0 then
      return 'COURSE FULL';
    end if;

    -- 500-level course: first digit of the course number is the level
    if substr(regexp_substr(v_code, '[0-9]+'), 1, 1) = c_advanced_level
       and nvl(v_gpa, 0) < reg_constants_pkg.c_min_gpa_500 then
      return 'GPA TOO LOW';
    end if;

    return 'OK';
  end can_enroll;

  -- ---------------------------------------------------------
  -- enroll_student (version 1: by course id)
  -- purpose : enroll a student after can_enroll says ok
  -- params  : p_student_id, p_course_id (in), p_message (out)
  -- rules   : r1-r4, r8; no commit (r9)
  -- ---------------------------------------------------------
  procedure enroll_student(p_student_id in number,
                           p_course_id  in number,
                           p_message    out varchar2) is
    v_reason varchar2(50);
    v_code   courses.course_code%type;
  begin
    v_reason := can_enroll(p_student_id, p_course_id);

    if v_reason = 'OK' then
      insert into enrollments (enrollment_id, student_id, course_id, status)
      values (enrollment_seq.nextval, p_student_id, p_course_id,
              reg_constants_pkg.c_enroll_active);

      select course_code
        into v_code
        from courses
       where course_id = p_course_id;

      p_message := 'Enrolled: ' || reg_util_pkg.student_name(p_student_id)
                   || ' in ' || v_code || ' (' || g_semester || ')';
      log_action(reg_constants_pkg.c_act_enroll, p_student_id, p_course_id,
                 p_message);
      g_enrolled := g_enrolled + 1;
    else
      p_message := 'Rejected: ' || v_reason;
      log_action(reg_constants_pkg.c_act_enroll_rejected, p_student_id,
                 p_course_id, p_message);
      g_rejected := g_rejected + 1;
    end if;
  exception
    when others then
      p_message := 'Error: ' || substr(sqlerrm, 1, 200);
  end enroll_student;

  -- ---------------------------------------------------------
  -- enroll_student (version 2: by course code)
  -- purpose : find the course id, then call version 1
  -- params  : p_student_id, p_course_code (in), p_message (out)
  -- rules   : 'COURSE NOT FOUND' when the code does not exist
  -- ---------------------------------------------------------
  procedure enroll_student(p_student_id  in number,
                           p_course_code in varchar2,
                           p_message     out varchar2) is
    v_course_id courses.course_id%type;
  begin
    begin
      select course_id
        into v_course_id
        from courses
       where upper(course_code) = upper(trim(p_course_code));
    exception
      when no_data_found then
        p_message := 'Rejected: COURSE NOT FOUND';
        log_action(reg_constants_pkg.c_act_enroll_rejected, p_student_id, null,
                   p_message || ' (' || p_course_code || ')');
        g_rejected := g_rejected + 1;
        return;
    end;

    enroll_student(p_student_id, v_course_id, p_message);
  end enroll_student;

  -- ---------------------------------------------------------
  -- record_score
  -- purpose : validate, round and store a score and its grade
  -- params  : p_enrollment_id, p_score (in), p_message (out)
  -- rules   : r5, r6, r8; no commit (r9)
  -- ---------------------------------------------------------
  procedure record_score(p_enrollment_id in number,
                         p_score         in number,
                         p_message       out varchar2) is
    v_student_id enrollments.student_id%type;
    v_course_id  enrollments.course_id%type;
    v_old_score  enrollments.score%type;
    v_rounded    number;
    v_grade      varchar2(2);
  begin
    begin
      select student_id, course_id, score
        into v_student_id, v_course_id, v_old_score
        from enrollments
       where enrollment_id = p_enrollment_id;
    exception
      when no_data_found then
        p_message := 'Rejected: ENROLLMENT NOT FOUND';
        log_action(reg_constants_pkg.c_act_score_rejected, null, null,
                   p_message || ' (' || p_enrollment_id || ')');
        g_scores_rejected := g_scores_rejected + 1;
        return;
    end;

    if p_score is null
       or p_score < reg_constants_pkg.c_score_min
       or p_score > reg_constants_pkg.c_score_max then
      p_message := 'Rejected: SCORE MUST BE BETWEEN '
                   || reg_constants_pkg.c_score_min || ' AND '
                   || reg_constants_pkg.c_score_max;
      log_action(reg_constants_pkg.c_act_score_rejected, v_student_id,
                 v_course_id,
                 'enrollment ' || p_enrollment_id || ': ' || p_message);
      g_scores_rejected := g_scores_rejected + 1;
      return;
    end if;

    v_rounded := reg_util_pkg.round_score(p_score);
    v_grade   := reg_util_pkg.letter_grade(v_rounded);

    update enrollments
       set score = v_rounded,
           grade = v_grade
     where enrollment_id = p_enrollment_id;

    p_message := 'Score saved: ' || to_char(v_rounded, 'fm990.0')
                 || ' (' || v_grade || ')';
    log_action(reg_constants_pkg.c_act_score, v_student_id, v_course_id,
               'enrollment ' || p_enrollment_id || ': '
               || nvl(to_char(v_old_score), 'none') || ' -> ' || v_rounded);
    g_scores_saved := g_scores_saved + 1;
  exception
    when others then
      p_message := 'Error: ' || substr(sqlerrm, 1, 200);
  end record_score;

  -- ---------------------------------------------------------
  -- recalculate_gpa
  -- purpose : gpa = average graded score / divisor, 2 decimals, capped
  -- params  : p_student_id (in), p_old_gpa, p_new_gpa (out)
  -- rules   : r7 (only when at least one graded course), r8, r9
  -- ---------------------------------------------------------
  procedure recalculate_gpa(p_student_id in number,
                            p_old_gpa    out number,
                            p_new_gpa    out number) is
    v_avg   number;
    v_count number;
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

    select avg(score), count(score)
      into v_avg, v_count
      from enrollments
     where student_id = p_student_id
       and score is not null;

    if v_count = 0 then
      p_new_gpa := p_old_gpa;
    else
      p_new_gpa := least(round(v_avg / reg_constants_pkg.c_gpa_divisor, 2),
                         reg_constants_pkg.c_gpa_max);

      update students
         set gpa = p_new_gpa
       where student_id = p_student_id;

      log_action(reg_constants_pkg.c_act_gpa_update, p_student_id, null,
                 'gpa ' || to_char(p_old_gpa, 'fm0.00') || ' -> '
                 || to_char(p_new_gpa, 'fm0.00'));
      g_gpa_updates := g_gpa_updates + 1;
    end if;
  end recalculate_gpa;

  -- ---------------------------------------------------------
  -- print_session_summary
  -- purpose : print the session counters and the start time
  -- rules   : writes nothing to the database
  -- ---------------------------------------------------------
  procedure print_session_summary is
  begin
    dbms_output.put_line('--- registrar session summary ---');
    dbms_output.put_line('session started  : '
                         || to_char(g_start_time, 'yyyy-mm-dd hh24:mi:ss'));
    dbms_output.put_line('enrolled         : ' || g_enrolled);
    dbms_output.put_line('rejected         : ' || g_rejected);
    dbms_output.put_line('scores saved     : ' || g_scores_saved);
    dbms_output.put_line('scores rejected  : ' || g_scores_rejected);
    dbms_output.put_line('gpa updates      : ' || g_gpa_updates);
  end print_session_summary;

  -- ---------------------------------------------------------
  -- reset_session
  -- purpose : set every session counter back to zero
  -- ---------------------------------------------------------
  procedure reset_session is
  begin
    g_enrolled        := 0;
    g_rejected        := 0;
    g_scores_saved    := 0;
    g_scores_rejected := 0;
    g_gpa_updates     := 0;
  end reset_session;

-- ---------------------------------------------------------
-- initialization section: runs once per session, the first
-- time the package is referenced in that session
-- ---------------------------------------------------------
begin
  g_start_time := systimestamp;

  -- the current semester: the latest semester value found in courses
  select max(semester)
    into g_semester
    from courses;

  dbms_output.put_line('registrar_pkg loaded for ' || g_semester);
exception
  when others then
    g_semester := 'UNKNOWN';
end registrar_pkg;
/

show errors

-- ===========================================
-- quick smoke test (rolled back, leaves no data)
-- ===========================================
set serveroutput on size unlimited
declare
  v_msg varchar2(200);
  v_old number;
  v_new number;
  v_enr number;
begin
  registrar_pkg.enroll_student(1010, 103, v_msg);
  dbms_output.put_line(v_msg);

  select enrollment_id into v_enr
    from enrollments
   where student_id = 1010 and course_id = 103;

  registrar_pkg.record_score(v_enr, 87.3, v_msg);
  dbms_output.put_line(v_msg);

  registrar_pkg.recalculate_gpa(1010, v_old, v_new);
  dbms_output.put_line('gpa ' || v_old || ' -> ' || v_new);

  registrar_pkg.print_session_summary;
  rollback;
end;
/