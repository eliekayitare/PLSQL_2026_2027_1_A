-- ===========================================
-- PHASE 2: Row-level validation triggers (BEFORE)
-- Author : AHISHAKIYE Levis | ID: 27972
-- Run as : lecturer @ XEPDB1 (needs scripts 01 and 02, and the Assignment 5 packages)
-- ===========================================
set serveroutput on size unlimited

-- ===========================================
-- TRIGGER : trg_students_validate
-- Table   : STUDENTS
-- Timing  : BEFORE | Level: ROW
-- Events  : INSERT OR UPDATE
-- Rules   : R1
-- Author  : AHISHAKIYE Levis | ID: 27972
-- ===========================================
-- Cleans the names and the e-mail by assigning to :NEW, gives a missing status
-- the value Active, and rejects a bad e-mail or status with -20101.
-- An empty (NULL) e-mail is left to the table constraints: R1 checks the e-mails
-- that are given.
create or replace trigger trg_students_validate
before insert or update on students
for each row
begin
  :new.first_name := initcap(trim(:new.first_name));
  :new.last_name  := initcap(trim(:new.last_name));
  :new.email      := lower(trim(:new.email));
  :new.status     := nvl(trim(:new.status), reg_constants_pkg.c_student_active);

  if :new.email is not null and not trg_support_pkg.is_valid_email(:new.email) then
    trg_support_pkg.raise_error(trg_support_pkg.c_err_invalid_student,
                                'invalid e-mail ' || :new.email);
  end if;

  if not trg_support_pkg.is_valid_status(:new.status) then
    trg_support_pkg.raise_error(trg_support_pkg.c_err_invalid_student,
                                'invalid status ' || :new.status);
  end if;
end trg_students_validate;
/
show errors

-- ===========================================
-- TRIGGER : trg_enrollments_before_insert
-- Table   : ENROLLMENTS
-- Timing  : BEFORE | Level: ROW
-- Events  : INSERT
-- Rules   : R2, R3, R11
-- Author  : AHISHAKIYE Levis | ID: 27972
-- ===========================================
-- Fills a missing date and status (R2), then reads the student and the course
-- (other tables, so no mutating-table problem) and rejects the insert when the
-- student is not Active (R3) or the course is 500-level and the GPA is below 3.0 (R11).
-- Unknown students or courses are left to the foreign keys: the trigger just returns.
create or replace trigger trg_enrollments_before_insert
before insert on enrollments
for each row
declare
  v_status students.status%type;
  v_gpa    students.gpa%type;
  v_code   courses.course_code%type;
begin
  :new.enrollment_date := nvl(:new.enrollment_date, sysdate);
  :new.status          := nvl(:new.status, reg_constants_pkg.c_enrollment_active);

  begin
    select status, gpa into v_status, v_gpa
    from   students
    where  student_id = :new.student_id;

    select course_code into v_code
    from   courses
    where  course_id = :new.course_id;
  exception
    when no_data_found then
      return;                       -- the foreign key reports the unknown student or course
  end;

  if nvl(v_status, 'x') <> reg_constants_pkg.c_student_active then               -- R3
    trg_support_pkg.raise_error(trg_support_pkg.c_err_student_not_active,
                                'student ' || :new.student_id || ' has status ' || v_status);
  end if;

  if trg_support_pkg.course_level(v_code) = reg_constants_pkg.c_restricted_level  -- R11
     and nvl(v_gpa, 0) < reg_constants_pkg.c_min_gpa_500 then
    trg_support_pkg.raise_error(trg_support_pkg.c_err_gpa_too_low,
                                v_code || ' needs a GPA of ' || reg_constants_pkg.c_min_gpa_500 ||
                                ', student ' || :new.student_id || ' has ' || nvl(v_gpa, 0));
  end if;
end trg_enrollments_before_insert;
/
show errors

-- ===========================================
-- TRIGGER : trg_enrollments_score
-- Table   : ENROLLMENTS
-- Timing  : BEFORE | Level: ROW
-- Events  : INSERT OR UPDATE OF score, grade
-- Rules   : R5, R6
-- Author  : AHISHAKIYE Levis | ID: 27972
-- ===========================================
-- FOLLOWS makes the order fixed: trg_enrollments_before_insert runs first.
-- A statement that sets the grade but not the score is rejected (R6, -20105).
-- A score outside 0 to 100 is rejected (-20104). Otherwise the score is rounded
-- with reg_util_pkg.round_score and the grade is set from the score with
-- reg_util_pkg.letter_grade (NULL for a NULL score), so the grade is always correct.
-- When a row is inserted with a grade, the grade is replaced by the one derived
-- from the score.
create or replace trigger trg_enrollments_score
before insert or update of score, grade on enrollments
for each row
follows trg_enrollments_before_insert
declare
  v_event varchar2(10);
begin
  if inserting then
    v_event := 'insert';
  else
    v_event := 'update';
  end if;

  if updating('GRADE') and not updating('SCORE') then                              -- R6
    trg_support_pkg.raise_error(trg_support_pkg.c_err_grade_change,
                                'enrollment ' || :old.enrollment_id ||
                                ': change the score, not the grade');
  end if;

  if :new.score is not null then                                                    -- R5
    if :new.score < reg_constants_pkg.c_score_min
       or :new.score > reg_constants_pkg.c_score_max then
      trg_support_pkg.raise_error(trg_support_pkg.c_err_invalid_score,
                                  'score ' || :new.score || ' on ' || v_event ||
                                  ' must be between ' || reg_constants_pkg.c_score_min ||
                                  ' and ' || reg_constants_pkg.c_score_max);
    end if;
    :new.score := reg_util_pkg.round_score(:new.score);
  end if;

  :new.grade := reg_util_pkg.letter_grade(:new.score);
end trg_enrollments_score;
/
show errors

-- ===========================================
-- TRIGGER : trg_courses_protect
-- Table   : COURSES
-- Timing  : BEFORE | Level: ROW
-- Events  : DELETE OR UPDATE OF max_students
-- Rules   : R9
-- Author  : AHISHAKIYE Levis | ID: 27972
-- ===========================================
-- DELETING: a course that has any enrollments cannot be deleted (-20106), with a
-- clear message instead of the foreign-key error ORA-02292.
-- UPDATING: a new max_students lower than the number of Active enrollments is
-- rejected (-20107). The queries read ENROLLMENTS, not COURSES, so no mutating table.
create or replace trigger trg_courses_protect
before delete or update of max_students on courses
for each row
declare
  v_count number;
begin
  if deleting then
    select count(*) into v_count
    from   enrollments
    where  course_id = :old.course_id;

    if v_count > 0 then
      trg_support_pkg.raise_error(trg_support_pkg.c_err_course_in_use,
                                  :old.course_code || ' still has ' || v_count || ' enrollment(s)');
    end if;

  elsif updating then
    select count(*) into v_count
    from   enrollments
    where  course_id = :old.course_id
    and    status    = reg_constants_pkg.c_enrollment_active;

    if :new.max_students < v_count then
      trg_support_pkg.raise_error(trg_support_pkg.c_err_capacity_too_low,
                                  :old.course_code || ' has ' || v_count ||
                                  ' Active enrollments, new maximum is ' || :new.max_students);
    end if;
  end if;
end trg_courses_protect;
/
show errors

-- Status of the four triggers
column trigger_name format a32
column table_name   format a14
select trigger_name, table_name, trigger_type, triggering_event, status
from   user_triggers
where  trigger_name in ('TRG_STUDENTS_VALIDATE', 'TRG_ENROLLMENTS_BEFORE_INSERT',
                        'TRG_ENROLLMENTS_SCORE', 'TRG_COURSES_PROTECT')
order by trigger_name;
