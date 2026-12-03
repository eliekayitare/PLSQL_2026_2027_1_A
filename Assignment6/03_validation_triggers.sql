-- ============================================================
-- Assignment 6 | Phase 2: BEFORE row validation triggers
-- Author: Rugema Bill Gates | ID: 28293
-- ============================================================

-- ============================================================
-- TRIGGER : trg_students_validate
-- Table   : STUDENTS
-- Timing  : BEFORE | Level: ROW
-- Events  : INSERT OR UPDATE
-- Rules   : R1
-- Author  : Rugema Bill Gates | ID: 28293
-- ============================================================
create or replace trigger trg_students_validate
before insert or update on students
for each row
begin
  :new.first_name := initcap(trim(:new.first_name));
  :new.last_name  := initcap(trim(:new.last_name));
  :new.email      := lower(trim(:new.email));

  if :new.status is null then
    :new.status := 'Active';
  end if;

  -- e-mail must contain '@' and a '.' after it
  if :new.email not like '%@%.%' then
    trg_support_pkg.raise_error(trg_support_pkg.c_err_invalid_student,
      'bad e-mail ' || :new.email);
  end if;

  if :new.status not in ('Active','Inactive','Suspended','Graduated') then
    trg_support_pkg.raise_error(trg_support_pkg.c_err_invalid_student,
      'bad status ' || :new.status);
  end if;
end;
/

-- ============================================================
-- TRIGGER : trg_enrollments_before_insert
-- Table   : ENROLLMENTS
-- Timing  : BEFORE | Level: ROW
-- Events  : INSERT
-- Rules   : R2, R3, R11
-- Author  : Rugema Bill Gates | ID: 28293
-- ============================================================
create or replace trigger trg_enrollments_before_insert
before insert on enrollments
for each row
declare
  v_status students.status%type;
  v_gpa    students.gpa%type;
  v_code   courses.course_code%type;
begin
  -- R2: default values
  if :new.enrollment_date is null then
    :new.enrollment_date := trunc(sysdate);
  end if;
  if :new.status is null then
    :new.status := 'Active';
  end if;

  -- foreign keys already reject unknown ids; we only need status & GPA
  select status, gpa into v_status, v_gpa
  from   students
  where  student_id = :new.student_id;

  select course_code into v_code
  from   courses
  where  course_id = :new.course_id;

  -- R3
  if v_status <> reg_constants_pkg.c_student_active then
    trg_support_pkg.raise_error(trg_support_pkg.c_err_student_not_active,
      'student ' || :new.student_id || ' is ' || v_status);
  end if;

  -- R11: 500-level courses need GPA 3.0
  if substr(v_code, 3, 1) = reg_constants_pkg.c_restricted_level
     and v_gpa < reg_constants_pkg.c_min_gpa_restricted then
    trg_support_pkg.raise_error(trg_support_pkg.c_err_gpa_too_low,
      v_code || ' needs GPA ' || reg_constants_pkg.c_min_gpa_restricted ||
      ', student has ' || v_gpa);
  end if;
end;
/

-- ============================================================
-- TRIGGER : trg_enrollments_score
-- Table   : ENROLLMENTS
-- Timing  : BEFORE | Level: ROW
-- Events  : INSERT OR UPDATE OF score, grade
-- Rules   : R5, R6
-- Author  : Rugema Bill Gates | ID: 28293
-- ============================================================
create or replace trigger trg_enrollments_score
before insert or update of score, grade on enrollments
for each row
begin
  -- R6: grade change without a score change
  if updating('GRADE') and not updating('SCORE') then
    trg_support_pkg.raise_error(trg_support_pkg.c_err_grade_change,
      'change the score instead');
  end if;

  -- R5: range, rounding, derived grade
  if :new.score is not null then
    if :new.score < reg_constants_pkg.c_score_min
       or :new.score > reg_constants_pkg.c_score_max then
      trg_support_pkg.raise_error(trg_support_pkg.c_err_invalid_score,
        'score ' || :new.score);
    end if;
    :new.score := reg_util_pkg.round_score(:new.score);
    :new.grade := reg_util_pkg.letter_grade(:new.score);
  else
    :new.grade := null;
  end if;
end;
/

-- ============================================================
-- TRIGGER : trg_courses_protect
-- Table   : COURSES
-- Timing  : BEFORE | Level: ROW
-- Events  : DELETE OR UPDATE OF max_students
-- Rules   : R9
-- Author  : Rugema Bill Gates | ID: 28293
-- ============================================================
create or replace trigger trg_courses_protect
before delete or update of max_students on courses
for each row
declare
  v_total  number;
  v_active number;
begin
  if deleting then
    select count(*) into v_total
    from   enrollments
    where  course_id = :old.course_id;
    if v_total > 0 then
      trg_support_pkg.raise_error(trg_support_pkg.c_err_course_in_use,
        'course ' || :old.course_code || ' has ' || v_total || ' enrollments');
    end if;
  end if;

  if updating and :new.max_students is not null then
    select count(*) into v_active
    from   enrollments
    where  course_id = :old.course_id
    and    status = 'Active';
    if :new.max_students < v_active then
      trg_support_pkg.raise_error(trg_support_pkg.c_err_capacity_too_low,
        'course ' || :old.course_code || ' has ' || v_active || ' active enrollments');
    end if;
  end if;
end;
/