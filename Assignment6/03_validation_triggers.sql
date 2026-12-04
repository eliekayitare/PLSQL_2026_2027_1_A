-- ============================================================================
-- TRIGGER: trg_students_validate
-- Table  : STUDENTS
-- Timing : BEFORE   Level: ROW
-- Events : INSERT OR UPDATE
-- Rules  : R1
-- Author : Merveille Kabisuba Sekya   ID: 27849
-- ============================================================================
create or replace trigger trg_students_validate
before insert or update on students
for each row
declare
    v_at_pos  number;
    v_dot_pos number;
begin
    if :new.first_name is not null then
        :new.first_name := initcap(trim(:new.first_name));
    end if;

    if :new.last_name is not null then
        :new.last_name := initcap(trim(:new.last_name));
    end if;

    if :new.email is not null then
        :new.email := lower(trim(:new.email));
        v_at_pos  := instr(:new.email, '@');
        v_dot_pos := instr(:new.email, '.', v_at_pos + 1);
        if v_at_pos = 0 or v_dot_pos = 0 then
            trg_support_pkg.raise_error(
                trg_support_pkg.c_err_invalid_student,
                'Invalid email format: ' || :new.email
            );
        end if;
    else
        trg_support_pkg.raise_error(
            trg_support_pkg.c_err_invalid_student,
            'Email cannot be null'
        );
    end if;

    if :new.status is null then
        :new.status := 'Active';
    end if;

    if :new.status not in ('Active', 'Inactive', 'Suspended', 'Graduated') then
        trg_support_pkg.raise_error(
            trg_support_pkg.c_err_invalid_student,
            'Invalid status: ' || :new.status
        );
    end if;
end;
/

-- ============================================================================
-- TRIGGER: trg_enrollments_before_insert
-- Table  : ENROLLMENTS
-- Timing : BEFORE   Level: ROW
-- Events : INSERT
-- Rules  : R2, R3, R11
-- Author : Merveille Kabisuba Sekya   ID: 27849
-- ============================================================================
create or replace trigger trg_enrollments_before_insert
before insert on enrollments
for each row
declare
    v_status     students.status%type;
    v_gpa        students.gpa%type;
    v_course_code courses.course_code%type;
    v_num_pos    number;
    v_level_char varchar2(1);
begin
    if :new.enrollment_date is null then
        :new.enrollment_date := sysdate;
    end if;

    if :new.status is null then
        :new.status := 'Active';
    end if;

    select status, nvl(gpa, 0)
    into v_status, v_gpa
    from students
    where student_id = :new.student_id;

    if v_status != 'Active' then
        trg_support_pkg.raise_error(
            trg_support_pkg.c_err_student_not_active,
            'Student ' || :new.student_id || ' status is ' || v_status
        );
    end if;

    select course_code
    into v_course_code
    from courses
    where course_id = :new.course_id;

    v_num_pos := regexp_instr(v_course_code, '[0-9]');
    if v_num_pos > 0 then
        v_level_char := substr(v_course_code, v_num_pos, 1);
        if v_level_char = '5' and v_gpa < 3.0 then
            trg_support_pkg.raise_error(
                trg_support_pkg.c_err_gpa_too_low,
                'Course ' || v_course_code || ' requires GPA >= 3.0 (current: ' || v_gpa || ')'
            );
        end if;
    end if;
end;
/

-- ============================================================================
-- TRIGGER: trg_enrollments_score
-- Table  : ENROLLMENTS
-- Timing : BEFORE   Level: ROW
-- Events : INSERT OR UPDATE OF score, grade
-- Rules  : R5, R6
-- Author : Merveille Kabisuba Sekya   ID: 27849
-- ============================================================================
create or replace trigger trg_enrollments_score
before insert or update of score, grade on enrollments
for each row
begin
    if updating('GRADE') and not updating('SCORE') and inserting = false then
        if nvl(:new.grade, '~') != nvl(:old.grade, '~') then
            trg_support_pkg.raise_error(
                trg_support_pkg.c_err_grade_change,
                'Attempted direct grade update on enrollment ' || :new.enrollment_id
            );
        end if;
    end if;

    if inserting or updating('SCORE') then
        if :new.score is not null and (:new.score < 0 or :new.score > 100) then
            trg_support_pkg.raise_error(
                trg_support_pkg.c_err_invalid_score,
                'Invalid score ' || :new.score || ' for enrollment ' || :new.enrollment_id
            );
        end if;

        if :new.score is null then
            :new.grade := null;
        else
            :new.score := reg_util_pkg.round_score(:new.score);
            :new.grade := reg_util_pkg.letter_grade(:new.score);
        end if;
    end if;
end;
/

-- ============================================================================
-- TRIGGER: trg_courses_protect
-- Table  : COURSES
-- Timing : BEFORE   Level: ROW
-- Events : DELETE OR UPDATE OF max_students
-- Rules  : R9
-- Author : Merveille Kabisuba Sekya   ID: 27849
-- ============================================================================
create or replace trigger trg_courses_protect
before delete or update of max_students on courses
for each row
declare
    v_total_enr  number;
    v_active_enr number;
begin
    if deleting then
        select count(*)
        into v_total_enr
        from enrollments
        where course_id = :old.course_id;

        if v_total_enr > 0 then
            trg_support_pkg.raise_error(
                trg_support_pkg.c_err_course_in_use,
                'Course ' || :old.course_code || ' has ' || v_total_enr || ' enrollment(s)'
            );
        end if;
    end if;

    if updating('MAX_STUDENTS') then
        select count(*)
        into v_active_enr
        from enrollments
        where course_id = :old.course_id
          and status = 'Active';

        if :new.max_students < v_active_enr then
            trg_support_pkg.raise_error(
                trg_support_pkg.c_err_capacity_too_low,
                'New capacity ' || :new.max_students || ' < active enrollments ' || v_active_enr
            );
        end if;
    end if;
end;
/