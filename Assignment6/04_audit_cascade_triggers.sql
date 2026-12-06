set serveroutput on size unlimited

-- README Q1 experiment: the capacity check (R4) inside a BEFORE ROW trigger.
-- A temporary copy of the check is added as its own BEFORE INSERT row trigger,
-- which behaves exactly like putting it inside trg_enrollments_before_insert.
-- It counts the Active rows of ENROLLMENTS while ENROLLMENTS is being changed.
create or replace trigger trg_q1_row_capacity
  before insert on enrollments
  for each row
declare
  v_active pls_integer;
  v_max    courses.max_students%type;
  v_code   courses.course_code%type;
begin
  select count(*)
    into v_active
    from enrollments
   where course_id = :new.course_id
     and status    = reg_constants_pkg.c_enroll_active;

  select max_students, course_code
    into v_max, v_code
    from courses
   where course_id = :new.course_id;

  if v_active >= v_max then
    trg_support_pkg.raise_error(trg_support_pkg.c_err_course_full,
                                v_code || ' has ' || v_active || ' of '
                                || v_max || ' seats taken');
  end if;
end;
/

-- INSERT ... SELECT (even for one row) makes the row trigger fail with ORA-04091.
-- Take the README Q1 screenshot of this output.
begin
  insert into enrollments (enrollment_id, student_id, course_id)
  select enrollment_seq.nextval, 1010, 103
    from dual;
  dbms_output.put_line('No error, ' || sql%rowcount || ' row inserted');
exception
  when others then
    dbms_output.put_line('SQLCODE = ' || sqlcode);
    dbms_output.put_line(dbms_utility.format_error_stack);
end;
/

rollback;

drop trigger trg_q1_row_capacity;

-- ===========================================
-- TRIGGER : trg_enrollments_audit
-- Table   : ENROLLMENTS
-- Timing  : AFTER | Level: ROW
-- Events  : INSERT OR UPDATE OR DELETE
-- Rules   : R7
-- Author  : Benitha Uwituze Rutagengwa | ID: 20253SEN054
-- ===========================================
-- One ENROLLMENT_AUDIT row per changed enrollment. :OLD is all NULL on
-- INSERT and :NEW is all NULL on DELETE, so they can be stored as they are.
-- changed_by and changed_at come from the column defaults.
create or replace trigger trg_enrollments_audit
  after insert or update or delete on enrollments
  for each row
declare
  v_action enrollment_audit.action%type;
begin
  v_action := case
                when inserting then trg_support_pkg.c_action_insert
                when updating  then trg_support_pkg.c_action_update
                else                trg_support_pkg.c_action_delete
              end;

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
end;
/

show errors trigger trg_enrollments_audit

-- ===========================================
-- TRIGGER : trg_students_status_cascade
-- Table   : STUDENTS
-- Timing  : AFTER | Level: ROW (with WHEN)
-- Events  : UPDATE OF status
-- Rules   : R8
-- Author  : Benitha Uwituze Rutagengwa | ID: 20253SEN054
-- ===========================================
-- Runs only when a student goes from 'Active' to another status.
-- A WHEN clause is plain SQL and cannot read package constants,
-- so 'Active' is written out here.
-- The UPDATE below fires the ENROLLMENTS triggers (audit, capacity, maintenance).
create or replace trigger trg_students_status_cascade
  after update of status on students
  for each row
  when (old.status = 'Active' and new.status <> 'Active')
begin
  update enrollments
     set status = trg_support_pkg.c_enroll_dropped
   where student_id = :new.student_id
     and status     = reg_constants_pkg.c_enroll_active;

  dbms_output.put_line('Student ' || :new.student_id || ' is now ' || :new.status
                       || ': ' || sql%rowcount || ' Active enrollment(s) set to '
                       || trg_support_pkg.c_enroll_dropped);
end;
/

show errors trigger trg_students_status_cascade

-- ===========================================
-- TRIGGER : trg_enrollments_capacity
-- Table   : ENROLLMENTS
-- Timing  : AFTER | Level: STATEMENT
-- Events  : INSERT OR UPDATE OF status
-- Rules   : R4
-- Author  : Benitha Uwituze Rutagengwa | ID: 20253SEN054
-- ===========================================
-- Runs once after the whole statement, when ENROLLMENTS is no longer
-- changing, so it may read the table. If a course is over its limit the
-- error undoes the whole statement.
create or replace trigger trg_enrollments_capacity
  after insert or update of status on enrollments
begin
  for r in (select c.course_code,
                   c.max_students,
                   count(*) as active_count
              from enrollments e
              join courses     c on c.course_id = e.course_id
             where e.status = reg_constants_pkg.c_enroll_active
             group by c.course_id, c.course_code, c.max_students
            having count(*) > c.max_students
             order by c.course_code) loop
    trg_support_pkg.raise_error(trg_support_pkg.c_err_course_full,
                                r.course_code || ' has ' || r.active_count
                                || ' of ' || r.max_students || ' seats taken');
  end loop;
end;
/

show errors trigger trg_enrollments_capacity

-- ===========================================
-- TRIGGER : trg_enrollments_maintenance
-- Table   : ENROLLMENTS
-- Timing  : BEFORE | Level: STATEMENT
-- Events  : INSERT OR UPDATE OR DELETE
-- Rules   : R10
-- Author  : Benitha Uwituze Rutagengwa | ID: 20253SEN054
-- ===========================================
-- Why statement level: the rule does not depend on any row, only on the flag.
-- Checking it once, before the statement touches anything, is enough.
-- A row trigger would check the same flag once per row, and would not fire
-- at all for a statement that changes no rows.
create or replace trigger trg_enrollments_maintenance
  before insert or update or delete on enrollments
begin
  if trg_support_pkg.is_maintenance_mode then
    trg_support_pkg.raise_error(trg_support_pkg.c_err_maintenance_mode,
                                'no INSERT, UPDATE or DELETE on ENROLLMENTS');
  end if;
end;
/

show errors trigger trg_enrollments_maintenance

select trigger_name, table_name, trigger_type, triggering_event, status
  from user_triggers
 where trigger_name like 'TRG\_%' escape '\'
 order by table_name, trigger_name;
