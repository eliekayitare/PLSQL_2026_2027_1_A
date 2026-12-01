-- ============================================================================
-- SCRIPT  : 03_validation_triggers.sql
-- Purpose : Phase 2 - Row-level BEFORE validation triggers (Rules R1, R2, R3,
--           R5, R6, R9, R11)
-- Author  : Kelly Tuyisenge | ID: 28417
-- ============================================================================
set serveroutput on size unlimited
set linesize 220

-- ----------------------------------------------------------------------------
-- 2.1 trg_students_validate (Rule R1)
-- ============================================================================
-- TRIGGER: trg_students_validate
-- Table  : STUDENTS
-- Timing : BEFORE  Level: ROW
-- Events : INSERT OR UPDATE
-- Rules  : R1
-- Author : Kelly Tuyisenge | ID: 28417
-- ============================================================================
create or replace trigger trg_students_validate
before insert or update on students
for each row
declare
    v_at_pos  pls_integer;
    v_dot_pos pls_integer;
begin
    -- Normalize names and email
    if :new.first_name is not null then
        :new.first_name := initcap(trim(:new.first_name));
    end if;

    if :new.last_name is not null then
        :new.last_name := initcap(trim(:new.last_name));
    end if;

    if :new.email is not null then
        :new.email := lower(trim(:new.email));
    end if;

    -- Default missing status to Active
    if :new.status is null then
        :new.status := 'Active';
    end if;

    -- Validate email contains '@' and a '.' after '@'
    if :new.email is null then
        trg_support_pkg.raise_error(
            trg_support_pkg.c_err_invalid_student,
            'Email address is required'
        );
    end if;

    v_at_pos := instr(:new.email, '@');
    if v_at_pos <= 1 then
        trg_support_pkg.raise_error(
            trg_support_pkg.c_err_invalid_student,
            'Email "' || :new.email || '" must contain @'
        );
    end if;

    v_dot_pos := instr(:new.email, '.', v_at_pos + 2);
    if v_dot_pos = 0 or v_dot_pos = length(:new.email) then
        trg_support_pkg.raise_error(
            trg_support_pkg.c_err_invalid_student,
            'Email "' || :new.email || '" must contain a dot after @'
        );
    end if;

    -- Validate allowed status values
    if :new.status not in ('Active', 'Inactive', 'Suspended', 'Graduated') then
        trg_support_pkg.raise_error(
            trg_support_pkg.c_err_invalid_student,
            'Invalid status "' || :new.status || '"'
        );
    end if;
end trg_students_validate;
/

-- ----------------------------------------------------------------------------
-- 2.2 trg_enrollments_before_insert (Rules R2, R3, R11)
-- ============================================================================
-- TRIGGER: trg_enrollments_before_insert
-- Table  : ENROLLMENTS
-- Timing : BEFORE  Level: ROW
-- Events : INSERT
-- Rules  : R2, R3, R11
-- Author : Kelly Tuyisenge | ID: 28417
-- ============================================================================
create or replace trigger trg_enrollments_before_insert
before insert on enrollments
for each row
declare
    v_student_status students.status%type;
    v_student_gpa    students.gpa%type;
    v_course_code    courses.course_code%type;
begin
    -- Rule R2: Default enrollment_date and status if not supplied
    if :new.enrollment_date is null then
        :new.enrollment_date := sysdate;
    end if;

    if :new.status is null then
        :new.status := 'Active';
    end if;

    -- Lookup student status and GPA (FK enforces student_id existence)
    select status, gpa
      into v_student_status, v_student_gpa
      from students
     where student_id = :new.student_id;

    -- Rule R3: Only Active students may be enrolled
    if v_student_status <> 'Active' then
        trg_support_pkg.raise_error(
            trg_support_pkg.c_err_student_not_active,
            'Student ' || :new.student_id || ' has status ' || v_student_status
        );
    end if;

    -- Lookup course code (FK enforces course_id existence)
    select course_code
      into v_course_code
      from courses
     where course_id = :new.course_id;

    -- Rule R11: 500-level courses require GPA >= 3.0
    if regexp_like(upper(trim(v_course_code)), '^[A-Z]+5[0-9]{2}$')
       and nvl(v_student_gpa, 0) < 3.0 then
        trg_support_pkg.raise_error(
            trg_support_pkg.c_err_gpa_too_low,
            'Student ' || :new.student_id || ' GPA '
            || to_char(nvl(v_student_gpa, 0), 'FM0.00')
            || ' is below 3.00 required for ' || v_course_code
        );
    end if;
end trg_enrollments_before_insert;
/

-- ----------------------------------------------------------------------------
-- 2.3 trg_enrollments_score (Rules R5, R6)
-- ============================================================================
-- TRIGGER: trg_enrollments_score
-- Table  : ENROLLMENTS
-- Timing : BEFORE  Level: ROW
-- Events : INSERT OR UPDATE OF score, grade
-- Rules  : R5, R6
-- Author : Kelly Tuyisenge | ID: 28417
-- ============================================================================
create or replace trigger trg_enrollments_score
before insert or update of score, grade on enrollments
for each row
begin
    -- Rule R6: Reject changing grade on its own without changing score
    if updating('GRADE') and not updating('SCORE') then
        trg_support_pkg.raise_error(
            trg_support_pkg.c_err_grade_change,
            'Cannot update grade directly without updating score'
        );
    end if;

    if updating('GRADE') and updating('SCORE')
       and ((:old.score is null and :new.score is null)
            or (:old.score = :new.score))
       and nvl(:old.grade, '~') <> nvl(:new.grade, '~') then
        trg_support_pkg.raise_error(
            trg_support_pkg.c_err_grade_change,
            'Grade cannot change when score is unchanged'
        );
    end if;

    -- Rule R5: Validate score range, round to nearest 0.5, and derive grade
    if :new.score is null then
        :new.grade := null;
    else
        if :new.score < 0 or :new.score > 100 then
            trg_support_pkg.raise_error(
                trg_support_pkg.c_err_invalid_score,
                'Score ' || :new.score || ' is outside 0 to 100'
            );
        end if;

        :new.score := reg_util_pkg.round_score(:new.score);
        :new.grade := reg_util_pkg.letter_grade(:new.score);
    end if;
end trg_enrollments_score;
/

-- ----------------------------------------------------------------------------
-- 2.4 trg_courses_protect (Rule R9)
-- ============================================================================
-- TRIGGER: trg_courses_protect
-- Table  : COURSES
-- Timing : BEFORE  Level: ROW
-- Events : DELETE OR UPDATE OF max_students
-- Rules  : R9
-- Author : Kelly Tuyisenge | ID: 28417
-- ============================================================================
create or replace trigger trg_courses_protect
before delete or update of max_students on courses
for each row
declare
    v_total_enr  pls_integer;
    v_active_enr pls_integer;
begin
    if deleting then
        select count(*)
          into v_total_enr
          from enrollments
         where course_id = :old.course_id;

        if v_total_enr > 0 then
            trg_support_pkg.raise_error(
                trg_support_pkg.c_err_course_in_use,
                :old.course_code || ' still has ' || v_total_enr || ' enrollment(s)'
            );
        end if;
    elsif updating('MAX_STUDENTS') then
        select count(*)
          into v_active_enr
          from enrollments
         where course_id = :old.course_id
           and status = 'Active';

        if :new.max_students < v_active_enr then
            trg_support_pkg.raise_error(
                trg_support_pkg.c_err_capacity_too_low,
                :old.course_code || ' new capacity ' || :new.max_students
                || ' is below ' || v_active_enr || ' active enrollment(s)'
            );
        end if;
    end if;
end trg_courses_protect;
/

-- ----------------------------------------------------------------------------
-- Verify all four Phase 2 triggers compiled and are ENABLED / VALID
-- ----------------------------------------------------------------------------
select trigger_name, table_name, trigger_type, triggering_event, status
from user_triggers
where trigger_name in (
    'TRG_STUDENTS_VALIDATE',
    'TRG_ENROLLMENTS_BEFORE_INSERT',
    'TRG_ENROLLMENTS_SCORE',
    'TRG_COURSES_PROTECT'
)
order by trigger_name;

select object_name, object_type, status
from user_objects
where object_name in (
    'TRG_STUDENTS_VALIDATE',
    'TRG_ENROLLMENTS_BEFORE_INSERT',
    'TRG_ENROLLMENTS_SCORE',
    'TRG_COURSES_PROTECT'
)
order by object_name;
