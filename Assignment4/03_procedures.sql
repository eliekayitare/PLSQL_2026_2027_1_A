-- INSY 8311 - Assignment 4: Registrar Module
-- Phase 2: Core procedures
-- Author: Rugema Bill Gates | ID: 28293
-- no commit or rollback inside the procedures (R9)

set serveroutput on;

-- =============================================
-- PROCEDURE: pr_log_action
-- Purpose  : inserts one row into registrar_log
-- Params   : p_action IN VARCHAR2, p_student_id IN NUMBER,
--            p_course_id IN NUMBER DEFAULT NULL,
--            p_details IN VARCHAR2 DEFAULT NULL
-- Rules    : R8, R9
-- Author   : Rugema Bill Gates | ID: 28293
-- =============================================
create or replace procedure pr_log_action(
  p_action in registrar_log.action%type,
  p_student_id in registrar_log.student_id%type,
  p_course_id in registrar_log.course_id%type default null,
  p_details in registrar_log.details%type default null
) is
begin
  -- substr so a long message cannot go over 400 characters
  insert into registrar_log (log_id, action, student_id, course_id, details)
  values (registrar_log_seq.nextval, p_action, p_student_id, p_course_id,
          substr(p_details, 1, 400));
end;
/


-- =============================================
-- PROCEDURE: pr_round_score
-- Purpose  : rounds a score to the nearest 0.5
-- Params   : p_score IN OUT NUMBER
-- Rules    : R5, R9
-- Author   : Rugema Bill Gates | ID: 28293
-- =============================================
create or replace procedure pr_round_score(
  p_score in out enrollments.score%type
) is
begin
  -- times 2, round, divide by 2  (87.3 -> 174.6 -> 175 -> 87.5)
  p_score := round(p_score * 2) / 2;
end;
/

-- test: 87.3 should become 87.5
declare
  v_score number := 87.3;
begin
  dbms_output.put_line('Before: ' || v_score);
  pr_round_score(v_score);
  dbms_output.put_line('After : ' || v_score);
end;
/


-- =============================================
-- PROCEDURE: pr_enroll_student
-- Purpose  : enrolls a student if fn_can_enroll says OK,
--            otherwise rejects and logs the reason
-- Params   : p_student_id IN NUMBER, p_course_id IN NUMBER,
--            p_message OUT VARCHAR2
-- Rules    : R1, R2, R3, R4, R8, R9
-- Author   : Rugema Bill Gates | ID: 28293
-- =============================================
create or replace procedure pr_enroll_student(
  p_student_id in students.student_id%type,
  p_course_id in courses.course_id%type,
  p_message out varchar2
) is
  v_result varchar2(30);
  v_code courses.course_code%type;
begin
  v_result := fn_can_enroll(p_student_id, p_course_id);

  if v_result = 'OK' then
    insert into enrollments (enrollment_id, student_id, course_id, enrollment_date,
                             grade, score, status)
    values (enrollment_seq.nextval, p_student_id, p_course_id, trunc(sysdate),
            null, null, 'Active');

    select course_code into v_code
    from courses
    where course_id = p_course_id;

    pr_log_action('ENROLL', p_student_id, p_course_id, 'Enrolled in ' || v_code);
    p_message := 'Enrolled: ' || fn_student_name(p_student_id) || ' in ' || v_code;
  else
    pr_log_action('ENROLL_REJECTED', p_student_id, p_course_id, v_result);
    p_message := 'Rejected: ' || v_result;
  end if;
exception
  when dup_val_on_index then
    pr_log_action('ENROLL_REJECTED', p_student_id, p_course_id, 'ALREADY ENROLLED');
    p_message := 'Rejected: ALREADY ENROLLED';
end;
/


-- =============================================
-- PROCEDURE: pr_record_score
-- Purpose  : saves the score and letter grade of one enrollment
-- Params   : p_enrollment_id IN NUMBER, p_score IN NUMBER,
--            p_message OUT VARCHAR2
-- Rules    : R5, R6, R8, R9
-- Author   : Rugema Bill Gates | ID: 28293
-- =============================================
create or replace procedure pr_record_score(
  p_enrollment_id in enrollments.enrollment_id%type,
  p_score in enrollments.score%type,
  p_message out varchar2
) is
  v_student_id enrollments.student_id%type;
  v_course_id enrollments.course_id%type;
  v_old_score enrollments.score%type;
  v_score enrollments.score%type;
  v_grade enrollments.grade%type;
begin
  -- need these for the log, they stay null if the enrollment does not exist
  begin
    select student_id, course_id, score
    into v_student_id, v_course_id, v_old_score
    from enrollments
    where enrollment_id = p_enrollment_id;
  exception
    when no_data_found then
      null;
  end;

  -- R5
  if p_score is null or p_score < 0 or p_score > 100 then
    pr_log_action('SCORE_REJECTED', v_student_id, v_course_id,
                  'Score ' || nvl(to_char(p_score), 'NULL') || ' is outside 0-100 (enrollment '
                  || p_enrollment_id || ')');
    p_message := 'Rejected: score must be between 0 and 100';
  else
    v_score := p_score;
    pr_round_score(v_score);
    v_grade := fn_letter_grade(v_score);

    update enrollments
    set score = v_score, grade = v_grade
    where enrollment_id = p_enrollment_id;

    -- 0 rows updated = that enrollment id does not exist
    if sql%rowcount = 0 then
      pr_log_action('SCORE_REJECTED', null, null,
                    'Enrollment ' || p_enrollment_id || ' not found');
      p_message := 'Rejected: enrollment not found';
    else
      pr_log_action('SCORE', v_student_id, v_course_id,
                    'Enrollment ' || p_enrollment_id || ': old score '
                    || nvl(to_char(v_old_score), 'none') || ', new score ' || v_score);
      p_message := 'Score saved: ' || v_score || ' (' || v_grade || ')';
    end if;
  end if;
end;
/


-- =============================================
-- PROCEDURE: pr_recalculate_gpa
-- Purpose  : recalculates the gpa of a student from the graded scores
-- Params   : p_student_id IN NUMBER, p_old_gpa OUT NUMBER,
--            p_new_gpa OUT NUMBER
-- Rules    : R7, R8, R9
-- Author   : Rugema Bill Gates | ID: 28293
-- =============================================
create or replace procedure pr_recalculate_gpa(
  p_student_id in students.student_id%type,
  p_old_gpa out students.gpa%type,
  p_new_gpa out students.gpa%type
) is
  v_avg number;
begin
  select gpa into p_old_gpa
  from students
  where student_id = p_student_id;

  v_avg := fn_student_average(p_student_id);

  if v_avg is null then
    -- nothing graded, so nothing changes
    p_new_gpa := p_old_gpa;
  else
    -- R7: average / 25, 2 decimals
    p_new_gpa := round(v_avg / 25, 2);

    if p_new_gpa <> p_old_gpa then
      update students
      set gpa = p_new_gpa
      where student_id = p_student_id;

      pr_log_action('GPA_UPDATE', p_student_id, null,
                    'GPA ' || p_old_gpa || ' -> ' || p_new_gpa);
    end if;
  end if;
exception
  when no_data_found then
    p_old_gpa := null;
    p_new_gpa := null;
end;
/
