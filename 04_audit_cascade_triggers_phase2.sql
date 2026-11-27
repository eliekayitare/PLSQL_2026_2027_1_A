-- ===========================================
-- TRIGGER : trg_enrollments_audit
-- Purpose : writes one audit row per inserted, updated or deleted enrollment
-- Table   : ENROLLMENTS
-- Timing  : AFTER | Level: ROW
-- Events  : INSERT OR UPDATE OR DELETE
-- Rules   : R7
-- Author  : Justine Umutoniwase | ID: 28782
-- ===========================================
create or replace trigger trg_enrollments_audit
after insert or update or delete on ENROLLMENTS
for each row
declare
    v_action ENROLLMENT_AUDIT.action%type;
begin
    if inserting then
        v_action := 'I';
    elsif updating then
        v_action := 'U';
    else
        v_action := 'D';
    end if;

    insert into ENROLLMENT_AUDIT (audit_id, enrollment_id, student_id, course_id, action,
                                  old_status, new_status, old_score, new_score, old_grade, new_grade)
    values (ENROLLMENT_AUDIT_SEQ.nextval,
            nvl(:new.enrollment_id, :old.enrollment_id),
            nvl(:new.student_id, :old.student_id),
            nvl(:new.course_id, :old.course_id),
            v_action,
            :old.status, :new.status,
            :old.score, :new.score,
            :old.grade, :new.grade);
end;
/

-- ===========================================
-- TRIGGER : trg_students_status_cascade
-- Purpose : drops the Active enrollments of a student who stops being Active
-- Table   : STUDENTS
-- Timing  : AFTER | Level: ROW (with WHEN)
-- Events  : UPDATE OF status
-- Rules   : R8
-- Author  : Justine Umutoniwase | ID: 28782
-- ===========================================

create or replace trigger trg_students_status_cascade
after update of status on STUDENTS
for each row
when (old.status = 'Active' and new.status <> 'Active')
begin
    update ENROLLMENTS
    set status = 'Dropped'
    where student_id = :new.student_id
    and status = reg_constants_pkg.c_enrollment_active;

    dbms_output.put_line(sql%rowcount || ' enrollment(s) of student ' || :new.student_id || ' set to Dropped');
end;
/

-- ===========================================
-- TRIGGER : trg_enrollments_capacity
-- Purpose : after the statement, rejects it if any course is over capacity
-- Table   : ENROLLMENTS
-- Timing  : AFTER | Level: STATEMENT
-- Events  : INSERT OR UPDATE OF status
-- Rules   : R4
-- Author  : Justine Umutoniwase | ID: 28782
-- ===========================================
create or replace trigger trg_enrollments_capacity
after insert or update of status on ENROLLMENTS
begin
    for r in (select c.course_code,
                     c.max_students,
                     count(*) as active_count
              from COURSES c
              join ENROLLMENTS e
                  on e.course_id = c.course_id
                  and e.status = reg_constants_pkg.c_enrollment_active
              group by c.course_id, c.course_code, c.max_students
              having count(*) > c.max_students) loop
        trg_support_pkg.raise_error(trg_support_pkg.c_err_course_full,
                                    r.course_code || ' would have ' || r.active_count || ' of '
                                    || r.max_students || ' seats taken');
    end loop;
end;
/

-- ===========================================
-- TRIGGER : trg_enrollments_maintenance
-- Purpose : blocks every change to ENROLLMENTS while maintenance mode is on
-- Table   : ENROLLMENTS
-- Timing  : BEFORE | Level: STATEMENT
-- Events  : INSERT OR UPDATE OR DELETE
-- Rules   : R10
-- Author  : Justine Umutoniwase | ID: 28782
-- ===========================================

create or replace trigger trg_enrollments_maintenance
before insert or update or delete on ENROLLMENTS
begin
    if trg_support_pkg.is_maintenance_mode then
        trg_support_pkg.raise_error(trg_support_pkg.c_err_maintenance_mode,
                                    'no INSERT, UPDATE or DELETE on ENROLLMENTS is allowed');
    end if;
end;
/

set serveroutput on
set linesize 200
set pagesize 100
column trigger_name format a32
column table_name format a12
column triggering_event format a28

select trigger_name, table_name, trigger_type, triggering_event, status
from user_triggers
order by table_name, trigger_name;

select object_name, status
from user_objects
where object_type = 'TRIGGER'
order by object_name;

declare
    v_enrollment_id ENROLLMENTS.enrollment_id%type;
    v_status        ENROLLMENTS.status%type;
begin
    begin
        insert into ENROLLMENTS (enrollment_id, student_id, course_id)
        values (enrollment_seq.nextval, 1010, 103);

        select enrollment_id
        into v_enrollment_id
        from ENROLLMENTS
        where student_id = 1010
        and course_id = 103;

        update ENROLLMENTS set score = 87.3 where enrollment_id = v_enrollment_id;
        delete from ENROLLMENTS where enrollment_id = v_enrollment_id;

        dbms_output.put_line('T1 audit         : insert, update, delete done on enrollment ' || v_enrollment_id);
    exception
        when others then
            dbms_output.put_line('T1 audit         : FAIL ' || sqlerrm);
    end;

    begin
        update STUDENTS set status = 'Suspended' where student_id = 1049;

        select status
        into v_status
        from ENROLLMENTS
        where enrollment_id = 59;

        dbms_output.put_line('T2 cascade       : enrollment 59 is now ' || v_status);
    exception
        when others then
            dbms_output.put_line('T2 cascade       : FAIL ' || sqlerrm);
    end;

    begin
        update COURSES set max_students = 3 where course_id = 115;

        insert into ENROLLMENTS (enrollment_id, student_id, course_id)
        values (enrollment_seq.nextval, 1020, 115);

        dbms_output.put_line('T3 capacity      : FAIL, no error');
    exception
        when others then
            dbms_output.put_line('T3 capacity      : ' || sqlerrm);
    end;

    begin
        trg_support_pkg.set_maintenance_mode(true);

        delete from ENROLLMENTS where enrollment_id = 75;

        trg_support_pkg.set_maintenance_mode(false);
        dbms_output.put_line('T4 maintenance   : FAIL, no error');
    exception
        when others then
            trg_support_pkg.set_maintenance_mode(false);
            dbms_output.put_line('T4 maintenance   : ' || sqlerrm);
    end;
end;
/

select audit_id, enrollment_id, action, old_status, new_status, old_score, new_score, old_grade, new_grade, changed_by
from ENROLLMENT_AUDIT
order by audit_id;

rollback;

select count(*) as audit_rows_after_rollback from ENROLLMENT_AUDIT;
