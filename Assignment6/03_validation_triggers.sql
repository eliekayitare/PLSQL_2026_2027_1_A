set serveroutput on size unlimited

-- ===========================================
-- TRIGGER : trg_students_validate
-- Table   : STUDENTS
-- Timing  : BEFORE | Level: ROW
-- Events  : INSERT OR UPDATE
-- Rules   : R1
-- Author  : Benitha Uwituze Rutagengwa | ID: 20253SEN054
-- ===========================================
-- Cleans names and email, gives a missing status 'Active',
-- and rejects a bad email or an unknown status.
create or replace trigger trg_students_validate
  before insert or update on students
  for each row
begin
  :new.first_name := initcap(trim(:new.first_name));
  :new.last_name  := initcap(trim(:new.last_name));
  :new.email      := lower(trim(:new.email));
  :new.status     := nvl(trim(:new.status), reg_constants_pkg.c_student_active);

  -- one '@' with text before it, and a '.' with text on both sides after it
  if :new.email is not null
     and not regexp_like(:new.email, '^[^@]+@[^@]+\.[^@]+$') then
    trg_support_pkg.raise_error(trg_support_pkg.c_err_invalid_student,
                                'email "' || :new.email || '" needs an @ and a dot after it');
  end if;

  if :new.status not in (reg_constants_pkg.c_student_active,
                         trg_support_pkg.c_status_inactive,
                         trg_support_pkg.c_status_suspended,
                         trg_support_pkg.c_status_graduated) then
    trg_support_pkg.raise_error(trg_support_pkg.c_err_invalid_student,
                                'status "' || :new.status || '" is not allowed');
  end if;
end;
/

show errors trigger trg_students_validate

-- ===========================================
-- TRIGGER : trg_enrollments_before_insert
-- Table   : ENROLLMENTS
-- Timing  : BEFORE | Level: ROW
-- Events  : INSERT
-- Rules   : R2, R3, R11
-- Author  : Benitha Uwituze Rutagengwa | ID: 20253SEN054
-- ===========================================
-- Fills in the date and status, then checks the student is Active
-- and has the GPA a 500-level course needs. It reads STUDENTS and COURSES
-- only, never ENROLLMENTS, so there is no mutating table problem.
create or replace trigger trg_enrollments_before_insert
  before insert on enrollments
  for each row
declare
  v_status students.status%type;
  v_gpa    students.gpa%type;
  v_code   courses.course_code%type;
begin
  :new.enrollment_date := nvl(:new.enrollment_date, sysdate);
  :new.status          := nvl(:new.status, reg_constants_pkg.c_enroll_active);

  begin
    select s.status, s.gpa, c.course_code
      into v_status, v_gpa, v_code
      from students s
     cross join courses c
     where s.student_id = :new.student_id
       and c.course_id  = :new.course_id;
  exception
    when no_data_found then
      return;  -- unknown student or course: the foreign keys reject it
  end;

  if v_status <> reg_constants_pkg.c_student_active then
    trg_support_pkg.raise_error(trg_support_pkg.c_err_student_not_active,
                                'student ' || :new.student_id || ' is ' || v_status);
  end if;

  if to_number(substr(regexp_substr(v_code, '[0-9]+'), 1, 1))
       = reg_constants_pkg.c_restricted_level
     and nvl(v_gpa, 0) < reg_constants_pkg.c_min_gpa_500 then
    trg_support_pkg.raise_error(trg_support_pkg.c_err_gpa_too_low,
                                v_code || ' needs '
                                || to_char(reg_constants_pkg.c_min_gpa_500, 'fm0.0')
                                || ', student ' || :new.student_id || ' has '
                                || nvl(to_char(v_gpa, reg_constants_pkg.c_gpa_format), 'no GPA'));
  end if;
end;
/

show errors trigger trg_enrollments_before_insert

-- ===========================================
-- TRIGGER : trg_enrollments_score
-- Table   : ENROLLMENTS
-- Timing  : BEFORE | Level: ROW
-- Events  : INSERT OR UPDATE OF score, grade
-- Rules   : R5, R6
-- Author  : Benitha Uwituze Rutagengwa | ID: 20253SEN054
-- ===========================================
-- The grade is never typed in: it always comes from the rounded score.
create or replace trigger trg_enrollments_score
  before insert or update of score, grade on enrollments
  for each row
begin
  if updating('GRADE') and not updating('SCORE') then
    trg_support_pkg.raise_error(trg_support_pkg.c_err_grade_change,
                                'enrollment ' || :old.enrollment_id
                                || ', change the score instead');
  end if;

  if :new.score < reg_constants_pkg.c_score_min
     or :new.score > reg_constants_pkg.c_score_max then
    trg_support_pkg.raise_error(trg_support_pkg.c_err_invalid_score,
                                :new.score || ' is not between '
                                || reg_constants_pkg.c_score_min || ' and '
                                || reg_constants_pkg.c_score_max);
  end if;

  -- on INSERT and on UPDATE OF score; NULL score gives NULL grade
  if inserting or updating('SCORE') then
    :new.score := reg_util_pkg.round_score(:new.score);
    :new.grade := reg_util_pkg.letter_grade(:new.score);
  end if;
end;
/

show errors trigger trg_enrollments_score

-- ===========================================
-- TRIGGER : trg_courses_protect
-- Table   : COURSES
-- Timing  : BEFORE | Level: ROW
-- Events  : DELETE OR UPDATE OF max_students
-- Rules   : R9
-- Author  : Benitha Uwituze Rutagengwa | ID: 20253SEN054
-- ===========================================
-- Reads ENROLLMENTS (not COURSES), so it is safe at row level.
create or replace trigger trg_courses_protect
  before delete or update of max_students on courses
  for each row
declare
  v_count pls_integer;
begin
  if deleting then
    select count(*)
      into v_count
      from enrollments
     where course_id = :old.course_id;

    if v_count > 0 then
      trg_support_pkg.raise_error(trg_support_pkg.c_err_course_in_use,
                                  :old.course_code || ' still has '
                                  || v_count || ' enrollments');
    end if;

  elsif updating then
    select count(*)
      into v_count
      from enrollments
     where course_id = :old.course_id
       and status    = reg_constants_pkg.c_enroll_active;

    if :new.max_students < v_count then
      trg_support_pkg.raise_error(trg_support_pkg.c_err_capacity_too_low,
                                  :old.course_code || ' has ' || v_count
                                  || ' Active enrollments, max_students cannot be '
                                  || :new.max_students);
    end if;
  end if;
end;
/

show errors trigger trg_courses_protect

select trigger_name, table_name, trigger_type, triggering_event, status
  from user_triggers
 where trigger_name in ('TRG_STUDENTS_VALIDATE', 'TRG_ENROLLMENTS_BEFORE_INSERT',
                        'TRG_ENROLLMENTS_SCORE', 'TRG_COURSES_PROTECT')
 order by table_name, trigger_name;
