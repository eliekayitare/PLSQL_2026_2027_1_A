-- ===========================================
-- PHASE 3: Audit, cascade and statement-level triggers
-- Author : AHISHAKIYE Levis | ID: 27972
-- Run as : lecturer @ XEPDB1 (needs scripts 01 to 03)
-- ===========================================
set serveroutput on size unlimited
set linesize 200

-- ===========================================
-- TRIGGER : trg_enrollments_audit
-- Table   : ENROLLMENTS
-- Timing  : AFTER | Level: ROW
-- Events  : INSERT OR UPDATE OR DELETE
-- Rules   : R7
-- Author  : AHISHAKIYE Levis | ID: 27972
-- ===========================================
-- One row in ENROLLMENT_AUDIT for every inserted, updated or deleted enrollment.
-- AFTER, so the row is only recorded when the change passed all BEFORE checks.
-- For an INSERT the :OLD values are NULL, for a DELETE the :NEW values are NULL;
-- NVL(:NEW, :OLD) gives the key columns in both cases.
-- changed_by and changed_at come from the column defaults.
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

  insert into enrollment_audit
         (audit_id, enrollment_id, student_id, course_id, action,
          old_status, new_status, old_score, new_score, old_grade, new_grade)
  values (enrollment_audit_seq.nextval,
          nvl(:new.enrollment_id, :old.enrollment_id),
          nvl(:new.student_id,    :old.student_id),
          nvl(:new.course_id,     :old.course_id),
          v_action,
          :old.status, :new.status,
          :old.score,  :new.score,
          :old.grade,  :new.grade);
end trg_enrollments_audit;
/
show errors

-- ===========================================
-- TRIGGER : trg_students_status_cascade
-- Table   : STUDENTS
-- Timing  : AFTER | Level: ROW (with WHEN)
-- Events  : UPDATE OF status
-- Rules   : R8
-- Author  : AHISHAKIYE Levis | ID: 27972
-- ===========================================
-- The WHEN clause makes the body run only when a student goes from Active to any
-- other status. (A WHEN clause cannot use a package constant, so the literal
-- 'Active' is written there; the body uses reg_constants_pkg.)
-- The UPDATE below fires the ENROLLMENTS triggers too (audit, capacity,
-- maintenance), which is wanted: every cascaded change is audited.
create or replace trigger trg_students_status_cascade
after update of status on students
for each row
when (old.status = 'Active' and new.status <> 'Active')
begin
  update enrollments
  set    status     = trg_support_pkg.c_enrollment_dropped
  where  student_id = :old.student_id
  and    status     = reg_constants_pkg.c_enrollment_active;

  dbms_output.put_line('Student ' || :old.student_id || ': ' || sql%rowcount ||
                       ' enrollment(s) set to ' || trg_support_pkg.c_enrollment_dropped);
end trg_students_status_cascade;
/
show errors

-- ===========================================
-- TRIGGER : trg_enrollments_maintenance
-- Table   : ENROLLMENTS
-- Timing  : BEFORE | Level: STATEMENT
-- Events  : INSERT OR UPDATE OR DELETE
-- Rules   : R10
-- Author  : AHISHAKIYE Levis | ID: 27972
-- ===========================================
-- Why statement level: the rule does not depend on any row value. It is one yes/no
-- question (is maintenance mode on?) for the whole statement, so it is asked once,
-- before the first row is touched, instead of once per row, and a rejected
-- statement changes nothing at all.
create or replace trigger trg_enrollments_maintenance
before insert or update or delete on enrollments
begin
  if trg_support_pkg.is_maintenance_mode then
    trg_support_pkg.raise_error(trg_support_pkg.c_err_maintenance_mode,
                                'ENROLLMENTS cannot be changed now');
  end if;
end trg_enrollments_maintenance;
/
show errors

-- ===========================================================================
-- README question 1: first try rule R4 as a ROW trigger (the wrong way)
-- ===========================================================================
-- Temporary experiment trigger. It is dropped at the end of this section.
create or replace trigger trg_exp_capacity_row
before insert on enrollments
for each row
declare
  v_taken number;
  v_max   courses.max_students%type;
begin
  select count(*) into v_taken
  from   enrollments                                  -- the table of this trigger
  where  course_id = :new.course_id
  and    status    = reg_constants_pkg.c_enrollment_active;

  select max_students into v_max from courses where course_id = :new.course_id;

  if v_taken + 1 > v_max then
    trg_support_pkg.raise_error(trg_support_pkg.c_err_course_full, 'experiment');
  end if;
end trg_exp_capacity_row;
/
show errors

-- Test with INSERT ... SELECT (two students at once into ENG101)
begin
  insert into enrollments (enrollment_id, student_id, course_id)
  select enrollment_seq.nextval, s.student_id,
         (select course_id from courses where course_code = 'ENG101')
  from   students s
  where  s.student_id in (1020, 1021);
  dbms_output.put_line('Experiment: no error (unexpected)');
exception
  when others then
    dbms_output.put_line('Experiment error code : ' || sqlcode);
    dbms_output.put_line('Experiment message    : ' || sqlerrm);
end;
/
rollback;

drop trigger trg_exp_capacity_row;

-- ===========================================
-- TRIGGER : trg_enrollments_capacity
-- Table   : ENROLLMENTS
-- Timing  : AFTER | Level: STATEMENT
-- Events  : INSERT OR UPDATE OF status
-- Rules   : R4
-- Author  : AHISHAKIYE Levis | ID: 27972
-- ===========================================
-- Runs once after the whole INSERT or UPDATE statement has finished. At that point
-- ENROLLMENTS is no longer mutating, so one GROUP BY / HAVING query can look at
-- all the rows. If any course has more Active enrollments than max_students, the
-- error is raised and the whole statement is undone.
create or replace trigger trg_enrollments_capacity
after insert or update of status on enrollments
begin
  for r in (select c.course_code, c.max_students, count(*) as taken
            from   enrollments e
            join   courses c on c.course_id = e.course_id
            where  e.status = reg_constants_pkg.c_enrollment_active
            group by c.course_id, c.course_code, c.max_students
            having count(*) > c.max_students) loop
    trg_support_pkg.raise_error(trg_support_pkg.c_err_course_full,
                                r.course_code || ' has ' || r.taken || ' of ' ||
                                r.max_students || ' seats taken');
  end loop;
end trg_enrollments_capacity;
/
show errors

-- Same INSERT ... SELECT again: now no mutating-table error (the course has free seats)
begin
  insert into enrollments (enrollment_id, student_id, course_id)
  select enrollment_seq.nextval, s.student_id,
         (select course_id from courses where course_code = 'ENG101')
  from   students s
  where  s.student_id in (1020, 1021);
  dbms_output.put_line('INSERT ... SELECT with the statement-level trigger: ' ||
                       sql%rowcount || ' rows inserted');
exception
  when others then
    dbms_output.put_line('Error code : ' || sqlcode);
    dbms_output.put_line('Message    : ' || sqlerrm);
end;
/
rollback;

-- Status of the four triggers of this phase
column trigger_name format a32
column table_name   format a14
select trigger_name, table_name, trigger_type, triggering_event, status
from   user_triggers
where  trigger_name in ('TRG_ENROLLMENTS_AUDIT', 'TRG_STUDENTS_STATUS_CASCADE',
                        'TRG_ENROLLMENTS_CAPACITY', 'TRG_ENROLLMENTS_MAINTENANCE',
                        'TRG_EXP_CAPACITY_ROW')
order by trigger_name;
