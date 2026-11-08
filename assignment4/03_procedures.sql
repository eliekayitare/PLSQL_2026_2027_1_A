set serveroutput on

-- ===========================================
-- PROCEDURE: pr_log_action
-- Purpose : writes one row to registrar_log
-- Params : p_action IN registrar_log.action%TYPE,
--          p_student_id IN registrar_log.student_id%TYPE,
--          p_course_id IN registrar_log.course_id%TYPE DEFAULT NULL,
--          p_details IN registrar_log.details%TYPE DEFAULT NULL
-- Returns : none
-- Rules : R8, R9
-- Author : Benitha Uwituze Rutagengwa | ID: 20253SEN054
-- ===========================================
create or replace procedure pr_log_action (
  p_action     in registrar_log.action%type,
  p_student_id in registrar_log.student_id%type,
  p_course_id  in registrar_log.course_id%type default null,
  p_details    in registrar_log.details%type   default null
) is
begin
  insert into registrar_log (log_id, action, student_id, course_id, details)
  values (registrar_log_seq.nextval, p_action, p_student_id, p_course_id, p_details);
end pr_log_action;
/

-- ===========================================
-- PROCEDURE: pr_round_score
-- Purpose : rounds a score to the nearest 0.5
-- Params : p_score IN OUT NUMBER
-- Returns : none (rounded value comes back in p_score)
-- Rules : R5
-- Author : Benitha Uwituze Rutagengwa | ID: 20253SEN054
-- ===========================================
create or replace procedure pr_round_score (
  p_score in out number
) is
begin
  p_score := round(p_score * 2) / 2;
end pr_round_score;
/

-- test: 87.3 should come back as 87.5
declare
  v_score number := 87.3;
begin
  dbms_output.put_line('before: ' || v_score);
  pr_round_score(v_score);
  dbms_output.put_line('after : ' || v_score);
end;
/

-- ===========================================
-- PROCEDURE: pr_enroll_student
-- Purpose : enrolls a student in a course if fn_can_enroll says OK, otherwise logs the rejection
-- Params : p_student_id IN enrollments.student_id%TYPE,
--          p_course_id IN enrollments.course_id%TYPE,
--          p_message OUT VARCHAR2
-- Returns : none (result text in p_message)
-- Rules : R1, R2, R3, R4 (through fn_can_enroll), R8, R9
-- Author : Benitha Uwituze Rutagengwa | ID: 20253SEN054
-- ===========================================
create or replace procedure pr_enroll_student (
  p_student_id in  enrollments.student_id%type,
  p_course_id  in  enrollments.course_id%type,
  p_message    out varchar2
) is
  v_check varchar2(30);
  v_code  courses.course_code%type;
begin
  v_check := fn_can_enroll(p_student_id, p_course_id);

  if v_check = 'OK' then
    insert into enrollments (enrollment_id, student_id, course_id, enrollment_date, status)
    values (enrollment_seq.nextval, p_student_id, p_course_id, sysdate, 'Active');

    select course_code into v_code from courses where course_id = p_course_id;

    pr_log_action('ENROLL', p_student_id, p_course_id, 'Enrolled in ' || v_code);
    p_message := 'Enrolled: ' || fn_student_name(p_student_id) || ' in ' || v_code;
  else
    pr_log_action('ENROLL_REJECTED', p_student_id, p_course_id, v_check);
    p_message := 'Rejected: ' || v_check;
  end if;
end pr_enroll_student;
/

-- ===========================================
-- PROCEDURE: pr_record_score
-- Purpose : validates, rounds and saves a score and its letter grade
-- Params : p_enrollment_id IN enrollments.enrollment_id%TYPE,
--          p_score IN enrollments.score%TYPE,
--          p_message OUT VARCHAR2
-- Returns : none (result text in p_message)
-- Rules : R5, R6, R8, R9
-- Author : Benitha Uwituze Rutagengwa | ID: 20253SEN054
-- ===========================================
create or replace procedure pr_record_score (
  p_enrollment_id in  enrollments.enrollment_id%type,
  p_score         in  enrollments.score%type,
  p_message       out varchar2
) is
  v_score   enrollments.score%type := p_score;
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

  if p_score is null or p_score < 0 or p_score > 100 then
    pr_log_action('SCORE_REJECTED', v_student, v_course,
                  'Enrollment ' || p_enrollment_id || ': score ' || p_score || ' out of range');
    p_message := 'Rejected: score must be between 0 and 100';
    return;
  end if;

  pr_round_score(v_score);
  v_grade := fn_letter_grade(v_score);

  update enrollments
     set score = v_score,
         grade = v_grade
   where enrollment_id = p_enrollment_id;

  if sql%rowcount = 0 then
    pr_log_action('SCORE_REJECTED', null, null,
                  'Enrollment ' || p_enrollment_id || ' not found');
    p_message := 'Rejected: enrollment not found';
  else
    pr_log_action('SCORE', v_student, v_course,
                  'Enrollment ' || p_enrollment_id || ': old ' || nvl(to_char(v_old), 'none')
                  || ', new ' || v_score);
    p_message := 'Score saved: ' || v_score || ' (' || v_grade || ')';
  end if;
end pr_record_score;
/

-- ===========================================
-- PROCEDURE: pr_recalculate_gpa
-- Purpose : recalculates a student's gpa from the graded scores
-- Params : p_student_id IN students.student_id%TYPE,
--          p_old_gpa OUT students.gpa%TYPE,
--          p_new_gpa OUT students.gpa%TYPE
-- Returns : none (old and new gpa in the OUT parameters)
-- Rules : R7, R8, R9
-- Author : Benitha Uwituze Rutagengwa | ID: 20253SEN054
-- ===========================================
create or replace procedure pr_recalculate_gpa (
  p_student_id in  students.student_id%type,
  p_old_gpa    out students.gpa%type,
  p_new_gpa    out students.gpa%type
) is
  v_avg number;
begin
  select gpa
    into p_old_gpa
    from students
   where student_id = p_student_id;

  v_avg := fn_student_average(p_student_id);

  if v_avg is null then
    p_new_gpa := p_old_gpa;
  else
    p_new_gpa := least(round(v_avg / 25, 2), 4);

    if nvl(p_old_gpa, -1) <> p_new_gpa then
      update students
         set gpa = p_new_gpa
       where student_id = p_student_id;

      pr_log_action('GPA_UPDATE', p_student_id, null,
                    'old ' || nvl(to_char(p_old_gpa), 'none') || ', new ' || p_new_gpa);
    end if;
  end if;
exception
  when no_data_found then
    p_old_gpa := null;
    p_new_gpa := null;
end pr_recalculate_gpa;
/