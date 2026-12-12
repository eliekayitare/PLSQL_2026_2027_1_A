--------------------------------------------------------
--  DDL for Trigger TRG_AUDIT_APPOINTMENTS
--------------------------------------------------------

  CREATE OR REPLACE EDITIONABLE TRIGGER "STUDENT_SUPPORT"."TRG_AUDIT_APPOINTMENTS" 
AFTER INSERT OR UPDATE OR DELETE ON appointments
FOR EACH ROW
BEGIN
  IF INSERTING THEN
    log_audit('APPOINTMENTS', :NEW.appointment_id, 'INSERT', NULL,
      'student_id=' || :NEW.student_id || ', staff=' || :NEW.staff_user_id
      || ', slot=' || :NEW.slot_id || ', status=' || :NEW.status || ', source=' || :NEW.source);
  ELSIF UPDATING THEN
    log_audit('APPOINTMENTS', :NEW.appointment_id, 'UPDATE',
      'status=' || :OLD.status, 'status=' || :NEW.status
      || CASE WHEN :NEW.cancel_reason IS NOT NULL THEN ', reason=' || :NEW.cancel_reason END);
  ELSE
    log_audit('APPOINTMENTS', :OLD.appointment_id, 'DELETE',
      'student_id=' || :OLD.student_id || ', staff=' || :OLD.staff_user_id
      || ', slot=' || :OLD.slot_id || ', status=' || :OLD.status, NULL);
  END IF;
END trg_audit_appointments;

ALTER TRIGGER "STUDENT_SUPPORT"."TRG_AUDIT_APPOINTMENTS" ENABLE
