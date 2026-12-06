-- ===========================================
-- SCRIPT  : 04_audit_cascade_triggers.sql
-- Phase   : 3 - audit, cascade and statement-level triggers
-- Author  : Karengera Fred | ID: 28372
-- ===========================================
SET SERVEROUTPUT ON

-- ===========================================
-- TRIGGER : trg_enrollments_audit
-- Table   : ENROLLMENTS
-- Timing  : AFTER | Level: ROW
-- Events  : INSERT OR UPDATE OR DELETE
-- Rules   : R7
-- Purpose : write one ENROLLMENT_AUDIT row per inserted, updated or deleted
--           enrollment, with the old and new status, score and grade
--           (old values are NULL on INSERT, new values NULL on DELETE)
-- Author  : Karengera Fred | ID: 28372
-- ===========================================
create or replace trigger trg_enrollments_audit
after insert or update or delete on enrollments
for each row
declare
  v_action char(1);
begin
  if inserting then
    v_action := 'I';
  elsif updating then
    v_action := 'U';
  else
    v_action := 'D';
  end if;

  insert into enrollment_audit (audit_id, enrollment_id, student_id, course_id, action,
                                old_status, new_status, old_score, new_score,
                                old_grade, new_grade)
  values (enrollment_audit_seq.nextval,
          nvl(:new.enrollment_id, :old.enrollment_id),
          nvl(:new.student_id,    :old.student_id),
          nvl(:new.course_id,     :old.course_id),
          v_action,
          :old.status, :new.status,
          :old.score,  :new.score,
          :old.grade,  :new.grade);
end;
/
show errors

-- ===========================================
-- TRIGGER : trg_students_status_cascade
-- Table   : STUDENTS
-- Timing  : AFTER | Level: ROW (with WHEN clause)
-- Events  : UPDATE OF status
-- Rules   : R8
-- Purpose : when a student changes from 'Active' to any other status, set
--           that student's Active enrollments to 'Dropped' and print how many
--           were changed (these updates fire the ENROLLMENTS triggers too)
-- Author  : Karengera Fred | ID: 28372
-- ===========================================
create or replace trigger trg_students_status_cascade
after update of status on students
for each row
when (old.status = 'Active' and new.status <> 'Active')
begin
  update enrollments
  set status = 'Dropped'
  where student_id = :new.student_id
  and status = 'Active';

  dbms_output.put_line('Dropped enrollments: ' || sql%rowcount);
end;
/
show errors

-- ===========================================
-- TRIGGER : trg_enrollments_capacity
-- Table   : ENROLLMENTS
-- Timing  : AFTER | Level: STATEMENT
-- Events  : INSERT OR UPDATE OF status, course_id
-- Rules   : R4
-- Purpose : after the statement has finished, reject it (-20103) if any course
--           has more Active enrollments than max_students. It must be a
--           statement-level trigger: a row-level trigger cannot query
--           ENROLLMENTS without raising ORA-04091 (mutating table).
-- Author  : Karengera Fred | ID: 28372
-- ===========================================
create or replace trigger trg_enrollments_capacity
after insert or update of status, course_id on enrollments
begin
  for r in (select c.course_code, c.max_students, count(*) as taken
            from courses c
            join enrollments e on e.course_id = c.course_id
            where e.status = 'Active'
            group by c.course_id, c.course_code, c.max_students
            having count(*) > c.max_students) loop
    trg_support_pkg.raise_error(trg_support_pkg.c_err_course_full,
                                r.course_code || ' has ' || r.taken ||
                                ' Active enrollments but only ' || r.max_students || ' seats');
  end loop;
end;
/
show errors

-- ===========================================
-- TRIGGER : trg_enrollments_maintenance
-- Table   : ENROLLMENTS
-- Timing  : BEFORE | Level: STATEMENT
-- Events  : INSERT OR UPDATE OR DELETE
-- Rules   : R10
-- Purpose : reject any INSERT, UPDATE or DELETE on ENROLLMENTS (-20108) while
--           maintenance mode is on
-- Author  : Karengera Fred | ID: 28372
-- ===========================================
create or replace trigger trg_enrollments_maintenance
before insert or update or delete on enrollments
-- Why statement level: maintenance mode is a single yes/no flag that does not
-- depend on any row. A statement-level trigger runs exactly once per statement,
-- BEFORE any row is touched, so the statement is refused at once and no work
-- is wasted - and it also fires when the statement matches zero rows, which a
-- row-level trigger would never see.
begin
  if trg_support_pkg.is_maintenance_mode then
    trg_support_pkg.raise_error(trg_support_pkg.c_err_maintenance_mode, null);
  end if;
end;
/
show errors
