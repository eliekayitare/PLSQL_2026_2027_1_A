-- =============================================
-- PACKAGE : registrar_pkg
-- Purpose : enrollment, scores and GPA (R1-R9)
-- Public  : enroll_student (2 versions), record_score,
--           recalculate_gpa, print_session_summary, reset_session
-- Author  : Rugema Bill Gates | ID: 28293
-- No COMMIT or ROLLBACK inside the package, the caller decides (R9)
-- =============================================
create or replace package registrar_pkg is

  procedure enroll_student(p_student_id in number,
                           p_course_id in number,
                           p_message out varchar2);

  procedure enroll_student(p_student_id in number,
                           p_course_code in varchar2,
                           p_message out varchar2);

  procedure record_score(p_enrollment_id in number,
                         p_score in number,
                         p_message out varchar2);

  procedure recalculate_gpa(p_student_id in number,
                            p_old_gpa out number,
                            p_new_gpa out number);

  procedure print_session_summary;

  procedure reset_session;

end registrar_pkg;
/

create or replace package body registrar_pkg is

  -- private session state: counters for the current session only
  g_enrolled number := 0;
  g_rejected number := 0;
  g_scores_saved number := 0;
  g_scores_rejected number := 0;
  g_gpa_updates number := 0;

  -- private: time the session started and the semester used in messages
  g_start_time timestamp;
  g_semester courses.semester%type;


  -- =============================================
  -- PROCEDURE: log_action (private)
  -- Purpose  : writes one row to REGISTRAR_LOG
  -- Params   : p_action IN, p_student_id IN, p_course_id IN, p_details IN
  -- Rules    : R8
  -- =============================================
  procedure log_action(p_action in varchar2,
                       p_student_id in number,
                       p_course_id in number,
                       p_details in varchar2) is
  begin
    -- substr so a long message can not go over the 400 characters of the column
    insert into registrar_log (log_id, action, student_id, course_id, details)
    values (registrar_log_seq.nextval, p_action, p_student_id, p_course_id,
            substr(p_details, 1, 400));
  end log_action;


  -- =============================================
  -- FUNCTION: can_enroll (private)
  -- Purpose : 'OK' or the first rule that fails, in this order:
  --           STUDENT NOT FOUND, STUDENT NOT ACTIVE, COURSE NOT FOUND,
  --           ALREADY ENROLLED, COURSE FULL, GPA TOO LOW
  -- Params  : p_student_id IN NUMBER, p_course_id IN NUMBER
  -- Rules   : R1, R2, R3, R4
  -- =============================================
  function can_enroll(p_student_id in number, p_course_id in number) return varchar2 is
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

    -- R1
    if nvl(v_status, 'x') <> reg_constants_pkg.c_student_active then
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

    -- R2
    select count(*)
    into v_count
    from enrollments
    where student_id = p_student_id
    and course_id = p_course_id;

    if v_count > 0 then
      return 'ALREADY ENROLLED';
    end if;

    -- R3, with the shared function
    if reg_util_pkg.seats_left(p_course_id) <= 0 then
      return 'COURSE FULL';
    end if;

    -- R4: first digit of the number in the course code is the level
    if regexp_substr(v_code, '[0-9]') = reg_constants_pkg.c_restricted_level
       and v_gpa < reg_constants_pkg.c_min_gpa_restricted then
      return 'GPA TOO LOW';
    end if;

    return 'OK';
  end can_enroll;


  -- =============================================
  -- PROCEDURE: enroll_student (version 1, by course id)
  -- Purpose  : enrolls the student if can_enroll says OK, else rejects and logs
  -- Params   : p_student_id IN NUMBER, p_course_id IN NUMBER, p_message OUT VARCHAR2
  -- Rules    : R1, R2, R3, R4, R8, R9
  -- =============================================
  procedure enroll_student(p_student_id in number,
                           p_course_id in number,
                           p_message out varchar2) is
    v_result varchar2(30);
    v_code   courses.course_code%type;
  begin
    v_result := can_enroll(p_student_id, p_course_id);

    if v_result = 'OK' then
      insert into enrollments (enrollment_id, student_id, course_id, enrollment_date,
                               grade, score, status)
      values (enrollment_seq.nextval, p_student_id, p_course_id, trunc(sysdate),
              null, null, reg_constants_pkg.c_enrollment_active);

      select course_code
      into v_code
      from courses
      where course_id = p_course_id;

      log_action(reg_constants_pkg.c_action_enroll, p_student_id, p_course_id,
                 'Enrolled in ' || v_code);
      g_enrolled := g_enrolled + 1;
      p_message := 'Enrolled: ' || reg_util_pkg.student_name(p_student_id) || ' in ' ||
                   v_code || ' (' || g_semester || ')';
    else
      log_action(reg_constants_pkg.c_action_enroll_rejected, p_student_id, p_course_id,
                 v_result);
      g_rejected := g_rejected + 1;
      p_message := 'Rejected: ' || v_result;
    end if;
  exception
    when dup_val_on_index then
      log_action(reg_constants_pkg.c_action_enroll_rejected, p_student_id, p_course_id,
                 'ALREADY ENROLLED');
      g_rejected := g_rejected + 1;
      p_message := 'Rejected: ALREADY ENROLLED';
  end enroll_student;


  -- =============================================
  -- PROCEDURE: enroll_student (version 2, by course code)
  -- Purpose  : finds the course id from the code, then calls version 1 so the
  --            enrollment logic exists only once
  -- Params   : p_student_id IN NUMBER, p_course_code IN VARCHAR2, p_message OUT VARCHAR2
  -- Rules    : R1, R2, R3, R4, R8, R9
  -- =============================================
  procedure enroll_student(p_student_id in number,
                           p_course_code in varchar2,
                           p_message out varchar2) is
    v_course_id courses.course_id%type;
  begin
    begin
      select course_id
      into v_course_id
      from courses
      where course_code = p_course_code;
    exception
      when no_data_found then
        v_course_id := null;
    end;

    if v_course_id is null then
      log_action(reg_constants_pkg.c_action_enroll_rejected, p_student_id, null,
                 'COURSE NOT FOUND');
      g_rejected := g_rejected + 1;
      p_message := 'Rejected: COURSE NOT FOUND';
    else
      -- v_course_id is a NUMBER, so this calls version 1
      enroll_student(p_student_id, v_course_id, p_message);
    end if;
  end enroll_student;


  -- =============================================
  -- PROCEDURE: record_score
  -- Purpose  : saves the score and letter grade of one enrollment
  -- Params   : p_enrollment_id IN NUMBER, p_score IN NUMBER, p_message OUT VARCHAR2
  -- Rules    : R5, R6, R8, R9
  -- =============================================
  procedure record_score(p_enrollment_id in number,
                         p_score in number,
                         p_message out varchar2) is
    v_student_id enrollments.student_id%type;
    v_course_id  enrollments.course_id%type;
    v_old_score  enrollments.score%type;
    v_score      enrollments.score%type;
    v_grade      enrollments.grade%type;
  begin
    -- needed for the log, stay null if the enrollment does not exist
    begin
      select student_id, course_id, score
      into v_student_id, v_course_id, v_old_score
      from enrollments
      where enrollment_id = p_enrollment_id;
    exception
      when no_data_found then
        null;
    end;

    -- R5: score must be inside the allowed range
    if p_score is null
       or p_score < reg_constants_pkg.c_score_min
       or p_score > reg_constants_pkg.c_score_max then
      log_action(reg_constants_pkg.c_action_score_rejected, v_student_id, v_course_id,
                 'Score ' || nvl(to_char(p_score), 'NULL') || ' is outside ' ||
                 reg_constants_pkg.c_score_min || '-' || reg_constants_pkg.c_score_max ||
                 ' (enrollment ' || p_enrollment_id || ')');
      g_scores_rejected := g_scores_rejected + 1;
      p_message := 'Rejected: score must be between ' || reg_constants_pkg.c_score_min ||
                   ' and ' || reg_constants_pkg.c_score_max;
    else
      v_score := reg_util_pkg.round_score(p_score);
      v_grade := reg_util_pkg.letter_grade(v_score);

      update enrollments
      set score = v_score,
          grade = v_grade
      where enrollment_id = p_enrollment_id;

      -- 0 rows updated = that enrollment id does not exist
      if sql%rowcount = 0 then
        log_action(reg_constants_pkg.c_action_score_rejected, null, null,
                   'Enrollment ' || p_enrollment_id || ' not found');
        g_scores_rejected := g_scores_rejected + 1;
        p_message := 'Rejected: enrollment not found';
      else
        log_action(reg_constants_pkg.c_action_score, v_student_id, v_course_id,
                   'Enrollment ' || p_enrollment_id || ': old score ' ||
                   nvl(to_char(v_old_score), 'none') || ', new score ' || v_score);
        g_scores_saved := g_scores_saved + 1;
        p_message := 'Score saved: ' || v_score || ' (' || v_grade || ')';
      end if;
    end if;
  end record_score;


  -- =============================================
  -- PROCEDURE: recalculate_gpa
  -- Purpose  : recalculates the GPA from the graded scores
  -- Params   : p_student_id IN NUMBER, p_old_gpa OUT NUMBER, p_new_gpa OUT NUMBER
  -- Rules    : R7, R8, R9
  -- =============================================
  procedure recalculate_gpa(p_student_id in number,
                            p_old_gpa out number,
                            p_new_gpa out number) is
    v_avg number;
  begin
    select gpa
    into p_old_gpa
    from students
    where student_id = p_student_id;

    -- average of the graded scores only
    select avg(score)
    into v_avg
    from enrollments
    where student_id = p_student_id
    and score is not null;

    if v_avg is null then
      -- nothing graded: nothing changes
      p_new_gpa := p_old_gpa;
    else
      -- R7: average / divisor, 2 decimals, never above the maximum
      p_new_gpa := least(round(v_avg / reg_constants_pkg.c_gpa_divisor, 2),
                         reg_constants_pkg.c_gpa_max);

      if p_new_gpa <> p_old_gpa then
        update students
        set gpa = p_new_gpa
        where student_id = p_student_id;

        log_action(reg_constants_pkg.c_action_gpa_update, p_student_id, null,
                   'GPA ' || p_old_gpa || ' -> ' || p_new_gpa);
        g_gpa_updates := g_gpa_updates + 1;
      end if;
    end if;
  exception
    when no_data_found then
      -- student does not exist
      p_old_gpa := null;
      p_new_gpa := null;
  end recalculate_gpa;


  -- =============================================
  -- PROCEDURE: print_session_summary
  -- Purpose  : prints the session counters and the start time (writes nothing to the database)
  -- =============================================
  procedure print_session_summary is
  begin
    dbms_output.put_line('Session started    : ' || to_char(g_start_time, 'YYYY-MM-DD HH24:MI:SS'));
    dbms_output.put_line('Students enrolled  : ' || g_enrolled);
    dbms_output.put_line('Enrollments rejected: ' || g_rejected);
    dbms_output.put_line('Scores saved       : ' || g_scores_saved);
    dbms_output.put_line('Scores rejected    : ' || g_scores_rejected);
    dbms_output.put_line('GPA updates        : ' || g_gpa_updates);
  end print_session_summary;


  -- =============================================
  -- PROCEDURE: reset_session
  -- Purpose  : sets all the session counters back to zero
  -- =============================================
  procedure reset_session is
  begin
    g_enrolled := 0;
    g_rejected := 0;
    g_scores_saved := 0;
    g_scores_rejected := 0;
    g_gpa_updates := 0;
  end reset_session;


-- initialization section: runs once per session, the first time the package is used
begin
  g_start_time := systimestamp;

  select max(semester)
  into g_semester
  from courses;

  dbms_output.put_line('registrar_pkg loaded for ' || g_semester);
end registrar_pkg;
/
