-- ===========================================
-- SCRIPT  : 03_validation_triggers.sql
-- Phase   : 2 - row-level validation triggers (BEFORE)
-- Author  : Karengera Fred | ID: 28372
-- ===========================================
SET SERVEROUTPUT ON

-- ===========================================
-- TRIGGER : trg_students_validate
-- Table   : STUDENTS
-- Timing  : BEFORE | Level: ROW
-- Events  : INSERT OR UPDATE
-- Rules   : R1
-- Purpose : clean names (trim + INITCAP) and e-mail (trim + lower case),
--           default the status to 'Active', and reject an invalid e-mail
--           or status with error -20101
-- Author  : Karengera Fred | ID: 28372
-- ===========================================
create or replace trigger trg_students_validate
before insert or update on students
for each row
begin
  :new.first_name := initcap(trim(:new.first_name));
  :new.last_name  := initcap(trim(:new.last_name));
  :new.email      := lower(trim(:new.email));
  :new.status     := nvl(:new.status, 'Active');

  if :new.email is null
     or not regexp_like(:new.email, '^[^@[:space:]]+@[^@[:space:]]+\.[^@[:space:]]+$')
     or :new.status not in ('Active', 'Inactive', 'Suspended', 'Graduated') then
    trg_support_pkg.raise_error(trg_support_pkg.c_err_invalid_student, null);
  end if;
end;
/
show errors

-- ===========================================
-- TRIGGER : trg_enrollments_before_insert
-- Table   : ENROLLMENTS
-- Timing  : BEFORE | Level: ROW
-- Events  : INSERT
-- Rules   : R2, R3, R11
-- Purpose : fill a missing enrollment date and status (R2); reject the insert
--           if the student is not Active (R3, -20102) or if the course is a
--           500-level course and the GPA is below 3.0 (R11, -20109).
--           Unknown students/courses are left to the foreign keys.
-- Author  : Karengera Fred | ID: 28372
-- ===========================================
create or replace trigger trg_enrollments_before_insert
before insert on enrollments
for each row
declare
  v_status students.status%type;
  v_gpa    students.gpa%type;
  v_code   courses.course_code%type;
  v_found  boolean;
begin
  -- R2
  :new.enrollment_date := nvl(:new.enrollment_date, trunc(sysdate));
  :new.status          := nvl(:new.status, 'Active');

  -- R3: only Active students may be enrolled
  v_found := true;
  begin
    select status, gpa
    into v_status, v_gpa
    from students
    where student_id = :new.student_id;
  exception
    when no_data_found then
      v_found := false;     -- the foreign key will reject it
  end;

  if v_found and nvl(v_status, '?') <> 'Active' then
    trg_support_pkg.raise_error(trg_support_pkg.c_err_student_not_active, null);
  end if;

  -- R11: 500-level courses need a GPA of at least 3.0
  v_found := true;
  begin
    select course_code
    into v_code
    from courses
    where course_id = :new.course_id;
  exception
    when no_data_found then
      v_found := false;     -- the foreign key will reject it
  end;

  if v_found and regexp_like(v_code, '5[0-9][0-9]$') and nvl(v_gpa, 0) < 3 then
    trg_support_pkg.raise_error(trg_support_pkg.c_err_gpa_too_low, null);
  end if;
end;
/
show errors

-- ===========================================
-- TRIGGER : trg_enrollments_score
-- Table   : ENROLLMENTS
-- Timing  : BEFORE | Level: ROW
-- Events  : INSERT OR UPDATE OF score, grade
-- Rules   : R5, R6
-- Purpose : reject a grade change without a score change (-20105) and a score
--           outside 0-100 (-20104); otherwise round the score to 0.5 and
--           derive the letter grade from it
-- Author  : Karengera Fred | ID: 28372
-- ===========================================
create or replace trigger trg_enrollments_score
before insert or update of score, grade on enrollments
for each row
begin
  -- R6: the grade can only change through the score
  if updating('GRADE') and not updating('SCORE') then
    trg_support_pkg.raise_error(trg_support_pkg.c_err_grade_change, null);
  end if;

  -- R5: valid range
  if :new.score < 0 or :new.score > 100 then
    trg_support_pkg.raise_error(trg_support_pkg.c_err_invalid_score, null);
  end if;

  -- R5: round, then always derive the grade (NULL score gives NULL grade)
  :new.score := reg_util_pkg.round_score(:new.score);
  :new.grade := reg_util_pkg.letter_grade(:new.score);
end;
/
show errors

-- ===========================================
-- TRIGGER : trg_courses_protect
-- Table   : COURSES
-- Timing  : BEFORE | Level: ROW
-- Events  : DELETE OR UPDATE OF max_students
-- Rules   : R9
-- Purpose : refuse to delete a course that has enrollments (-20106) and refuse
--           a max_students below the current number of Active enrollments
--           (-20107)
-- Author  : Karengera Fred | ID: 28372
-- ===========================================
create or replace trigger trg_courses_protect
before delete or update of max_students on courses
for each row
declare
  n number;
begin
  if deleting then
    select count(*) into n
    from enrollments
    where course_id = :old.course_id;

    if n > 0 then
      trg_support_pkg.raise_error(trg_support_pkg.c_err_course_in_use, :old.course_code);
    end if;
  elsif updating then
    select count(*) into n
    from enrollments
    where course_id = :old.course_id
    and status = 'Active';

    if :new.max_students < n then
      trg_support_pkg.raise_error(trg_support_pkg.c_err_capacity_too_low, :old.course_code);
    end if;
  end if;
end;
/
show errors
