--------------------------------------------------------
--  DDL for Trigger TRG_AUDIT_SLOTS
--------------------------------------------------------

  CREATE OR REPLACE EDITIONABLE TRIGGER "STUDENT_SUPPORT"."TRG_AUDIT_SLOTS" 
AFTER INSERT OR UPDATE OR DELETE ON availability_slots
FOR EACH ROW
BEGIN
  IF INSERTING THEN
    log_audit('AVAILABILITY_SLOTS', :NEW.slot_id, 'INSERT', NULL,
      'staff=' || :NEW.staff_user_id || ', ' || TO_CHAR(:NEW.slot_start, 'YYYY-MM-DD HH24:MI')
      || ' to ' || TO_CHAR(:NEW.slot_end, 'HH24:MI') || ', status=' || :NEW.status);
  ELSIF UPDATING THEN
    log_audit('AVAILABILITY_SLOTS', :NEW.slot_id, 'UPDATE',
      'status=' || :OLD.status, 'status=' || :NEW.status);
  ELSE
    log_audit('AVAILABILITY_SLOTS', :OLD.slot_id, 'DELETE',
      'staff=' || :OLD.staff_user_id || ', ' || TO_CHAR(:OLD.slot_start, 'YYYY-MM-DD HH24:MI')
      || ', status=' || :OLD.status, NULL);
  END IF;
END trg_audit_slots;

ALTER TRIGGER "STUDENT_SUPPORT"."TRG_AUDIT_SLOTS" ENABLE
