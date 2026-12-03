-- ============================================================================
-- SCRIPT  : 04_audit_cascade_triggers.sql
-- Purpose : Phase 3 - Audit trail, status cascade, and statement-level
--           maintenance guard triggers (Rules R7, R8, R10)
-- Author  : Kelly Tuyisenge | ID: 28417
-- ============================================================================
set serveroutput on size unlimited
set linesize 220

-- ----------------------------------------------------------------------------
-- 3.1 trg_enrollments_audit (Rule R7)
-- ============================================================================
-- TRIGGER: trg_enrollments_audit
-- Table  : ENROLLMENTS
-- Timing : AFTER   Level: ROW
-- Events : INSERT OR UPDATE OR DELETE
-- Rules  : R7
-- Author : Kelly Tuyisenge | ID: 28417
-- ============================================================================
create or replace trigger trg_enrollments_audit
after insert or update or delete on enrollments
for each row
begin
    if inserting then
        insert into enrollment_audit (
            audit_id, enrollment_id, student_id, course_id, action,
            old_status, new_status, old_score, new_score, old_grade, new_grade
        ) values (
            enrollment_audit_seq.nextval,
            :new.enrollment_id, :new.student_id, :new.course_id, 'I',
            null, :new.status, null, :new.score, null, :new.grade
        );
    elsif updating then
        insert into enrollment_audit (
            audit_id, enrollment_id, student_id, course_id, action,
            old_status, new_status, old_score, new_score, old_grade, new_grade
        ) values (
            enrollment_audit_seq.nextval,
            :new.enrollment_id, :new.student_id, :new.course_id, 'U',
            :old.status, :new.status, :old.score, :new.score, :old.grade, :new.grade
        );
    elsif deleting then
        insert into enrollment_audit (
            audit_id, enrollment_id, student_id, course_id, action,
            old_status, new_status, old_score, new_score, old_grade, new_grade
        ) values (
            enrollment_audit_seq.nextval,
            :old.enrollment_id, :old.student_id, :old.course_id, 'D',
            :old.status, null, :old.score, null, :old.grade, null
        );
    end if;
end trg_enrollments_audit;
/

-- ----------------------------------------------------------------------------
-- 3.2 trg_students_status_cascade (Rule R8)
-- ============================================================================
-- TRIGGER: trg_students_status_cascade
-- Table  : STUDENTS
-- Timing : AFTER   Level: ROW
-- Events : UPDATE OF status
-- Rules  : R8
-- Author : Kelly Tuyisenge | ID: 28417
-- ============================================================================
create or replace trigger trg_students_status_cascade
after update of status on students
for each row
begin
    if :old.status = 'Active'
       and :new.status in ('Inactive', 'Suspended', 'Graduated') then
        update enrollments
           set status = 'Dropped'
         where student_id = :new.student_id
           and status = 'Active';
    end if;
end trg_students_status_cascade;
/

-- ----------------------------------------------------------------------------
-- 3.3 TRG_ENROLLMENTS_MAINTENANCE (Rule R10 - Statement-level trigger)
-- ============================================================================
-- TRIGGER: TRG_ENROLLMENTS_MAINTENANCE
-- Table  : ENROLLMENTS
-- Timing : BEFORE  Level: STATEMENT
-- Events : INSERT OR UPDATE OR DELETE
-- Rules  : R10
-- Author : Kelly Tuyisenge | ID: 28417
-- ============================================================================
create or replace trigger TRG_ENROLLMENTS_MAINTENANCE
before insert or update or delete on enrollments
begin
    if trg_support_pkg.is_maintenance_mode then
        trg_support_pkg.raise_error(
            trg_support_pkg.c_err_maintenance_mode,
            'Enrollment changes are blocked during maintenance'
        );
    end if;
end TRG_ENROLLMENTS_MAINTENANCE;
/

-- ----------------------------------------------------------------------------
-- Verify all three Phase 3 triggers compiled and are ENABLED
-- ----------------------------------------------------------------------------
select trigger_name, table_name, trigger_type, triggering_event, status
from user_triggers
where trigger_name in (
    'TRG_ENROLLMENTS_AUDIT',
    'TRG_STUDENTS_STATUS_CASCADE',
    'TRG_ENROLLMENTS_MAINTENANCE'
)
order by trigger_name;
