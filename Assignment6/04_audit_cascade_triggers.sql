SET SERVEROUTPUT ON;
-- ============================================================
-- Assignment 6 | Phase 3: Audit, cascade, statement-level triggers
-- Author: Rugema Bill Gates | ID: 28293
-- ============================================================

-- ============================================================
-- TRIGGER : trg_enrollments_audit
-- Table   : ENROLLMENTS
-- Timing  : AFTER | Level: ROW
-- Events  : INSERT OR UPDATE OR DELETE
-- Rules   : R7
-- Author  : Rugema Bill Gates | ID: 28293
-- ============================================================
create or replace trigger trg_enrollments_audit
after insert or update or delete on enrollments
for each row
DECLARE
  v_action char(1);
begin
  if inserting then
    v_action := 'I';
  elsif updating then
    v_action := 'U';
  else
    v_action := 'D';
  end if;

  insert into enrollment_audit (
    audit_id, enrollment_id, student_id, course_id, action,
    old_status, new_status, old_score, new_score, old_grade, new_grade,
    changed_by, changed_at)
  values (
    enrollment_audit_seq.nextval,
    nvl(:new.enrollment_id, :old.enrollment_id),
    nvl(:new.student_id,    :old.student_id),
    nvl(:new.course_id,     :old.course_id),
    v_action,
    :old.status, :new.status,
    :old.score,  :new.score,
    :old.grade,  :new.grade,
    user, systimestamp);
end;
/

-- ============================================================
-- TRIGGER : trg_students_status_cascade
-- Table   : STUDENTS
-- Timing  : AFTER | Level: ROW, with WHEN clause
-- Events  : UPDATE OF status
-- Rules   : R8
-- Author  : Rugema Bill Gates | ID: 28293
-- ============================================================
create or replace trigger trg_students_status_cascade
after update of status on students
for each row
when (old.status = 'Active' and new.status <> 'Active')
begin
  update enrollments
  set    status = 'Dropped'
  where  student_id = :old.student_id
  and    status = 'Active';
  dbms_output.put_line('Cascade: ' || sql%rowcount ||
    ' enrollment(s) dropped for student ' || :old.student_id);
end;
/

-- ============================================================
-- TRIGGER : trg_enrollments_capacity
-- Table   : ENROLLMENTS
-- Timing  : AFTER | Level: STATEMENT
-- Events  : INSERT OR UPDATE OF status
-- Rules   : R4
-- Author  : Rugema Bill Gates | ID: 28293
-- Note    : a row trigger cannot query ENROLLMENTS (ORA-04091); a
--           statement trigger runs once when the table is stable.
-- ============================================================
create or replace trigger trg_enrollments_capacity
after insert or update of status on enrollments
DECLARE
  v_code varchar2(10);
begin
  select course_code into v_code
  from (
    select c.course_code
    from courses c
    join enrollments e on e.course_id = c.course_id
    where e.status = 'Active'
    group by c.course_id, c.course_code, c.max_students
    having count(*) > c.max_students
  )
  where rownum = 1;

  trg_support_pkg.raise_error(trg_support_pkg.c_err_course_full,
    'course ' || v_code || ' is over capacity');
exception
  when no_data_found then
    null;   -- no course over capacity — that's the normal case
end;
/

-- ============================================================
-- TRIGGER : trg_enrollments_maintenance
-- Table   : ENROLLMENTS
-- Timing  : BEFORE | Level: STATEMENT
-- Events  : INSERT OR UPDATE OR DELETE
-- Rules   : R10
-- Author  : Rugema Bill Gates | ID: 28293
-- Note    : the rule is about the statement as a whole, not the rows,
--           so statement-level means it fires once regardless of how
--           many rows are touched.
-- ============================================================
create or replace trigger trg_enrollments_maintenance
before insert or update or delete on enrollments
begin
  if trg_support_pkg.is_maintenance_mode then
    trg_support_pkg.raise_error(trg_support_pkg.c_err_maintenance_mode,
      'ENROLLMENTS is locked by the Registrar');
  end if;
end;
/

prompt ===== Trigger compilation and enabled status =====
select o.object_name, o.status as compilation_status, t.status as trigger_status
from user_objects o join user_triggers t on o.object_name = t.trigger_name
where o.object_type = 'TRIGGER' order by o.object_name;
show errors trigger trg_enrollments_capacity
begin
  trg_support_pkg.set_maintenance_mode(false);
end;
/
