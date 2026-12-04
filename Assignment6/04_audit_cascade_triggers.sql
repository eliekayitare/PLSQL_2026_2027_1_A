-- ============================================================================
-- TRIGGER: trg_enrollments_audit
-- Table  : ENROLLMENTS
-- Timing : AFTER    Level: ROW
-- Events : INSERT OR UPDATE OR DELETE
-- Rules  : R7
-- Author : Merveille Kabisuba Sekya   ID: 27849
-- ============================================================================
create or replace trigger trg_enrollments_audit
after insert or update or delete on enrollments
for each row
declare
    v_action char(1);
    v_enr_id enrollments.enrollment_id%type;
    v_stu_id enrollments.student_id%type;
    v_crs_id enrollments.course_id%type;
begin
    if inserting then
        v_action := 'I';
        v_enr_id := :new.enrollment_id;
        v_stu_id := :new.student_id;
        v_crs_id := :new.course_id;
    elsif updating then
        v_action := 'U';
        v_enr_id := nvl(:new.enrollment_id, :old.enrollment_id);
        v_stu_id := nvl(:new.student_id, :old.student_id);
        v_crs_id := nvl(:new.course_id, :old.course_id);
    else
        v_action := 'D';
        v_enr_id := :old.enrollment_id;
        v_stu_id := :old.student_id;
        v_crs_id := :old.course_id;
    end if;

    insert into enrollment_audit (
        audit_id,
        enrollment_id,
        student_id,
        course_id,
        action,
        old_status,
        new_status,
        old_score,
        new_score,
        old_grade,
        new_grade,
        changed_by,
        changed_at
    ) values (
        enrollment_audit_seq.nextval,
        v_enr_id,
        v_stu_id,
        v_crs_id,
        v_action,
        :old.status,
        :new.status,
        :old.score,
        :new.score,
        :old.grade,
        :new.grade,
        user,
        systimestamp
    );
end;
/

-- ============================================================================
-- TRIGGER: trg_students_status_cascade
-- Table  : STUDENTS
-- Timing : AFTER    Level: ROW (WHEN old.status = 'Active' AND (new.status IS NULL OR new.status <> 'Active'))
-- Events : UPDATE OF status
-- Rules  : R8
-- Author : Merveille Kabisuba Sekya   ID: 27849
-- ============================================================================
create or replace trigger trg_students_status_cascade
after update of status on students
for each row
when (old.status = 'Active' and (new.status is null or new.status <> 'Active'))
begin
    update enrollments
    set status = 'Dropped'
    where student_id = :old.student_id
      and status = 'Active';

    dbms_output.put_line(
        'Cascade: ' || sql%rowcount || ' active enrollment(s) set to Dropped for student ' || :old.student_id
    );
end;
/

-- ============================================================================
-- TRIGGER: trg_enrollments_capacity
-- Table  : ENROLLMENTS
-- Timing : AFTER    Level: STATEMENT
-- Events : INSERT OR UPDATE OF status
-- Rules  : R4
-- Author : Merveille Kabisuba Sekya   ID: 27849
-- ============================================================================
create or replace trigger trg_enrollments_capacity
after insert or update of status on enrollments
declare
    v_course_code courses.course_code%type;
    v_active_cnt  number;
    v_max_stu     courses.max_students%type;
begin
    select
        c.course_code,
        count(e.enrollment_id),
        c.max_students
    into
        v_course_code,
        v_active_cnt,
        v_max_stu
    from courses c
    join enrollments e on c.course_id = e.course_id
    where e.status = 'Active'
      and c.max_students is not null
    group by c.course_code, c.max_students
    having count(e.enrollment_id) > c.max_students
    fetch first 1 row only;

    trg_support_pkg.raise_error(
        trg_support_pkg.c_err_course_full,
        'Course ' || v_course_code || ' has ' || v_active_cnt || ' active enrollments (max ' || v_max_stu || ')'
    );
exception
    when no_data_found then
        null;
end;
/

-- ============================================================================
-- TRIGGER: trg_enrollments_maintenance
-- Table  : ENROLLMENTS
-- Timing : BEFORE   Level: STATEMENT
-- Events : INSERT OR UPDATE OR DELETE
-- Rules  : R10
-- Author : Merveille Kabisuba Sekya   ID: 27849
-- ============================================================================
create or replace trigger trg_enrollments_maintenance
before insert or update or delete on enrollments
begin
    -- Statement-level check avoids evaluating maintenance mode repeatedly per row
    -- and rejects the entire statement upfront before row triggers run.
    if trg_support_pkg.is_maintenance_mode then
        trg_support_pkg.raise_error(
            trg_support_pkg.c_err_maintenance_mode,
            'DML blocked on ENROLLMENTS while maintenance mode is ON'
        );
    end if;
end;
/