--------------------------------------------------------
--  DDL for Trigger TRG_AUDIT_STAFF_SERVICES
--------------------------------------------------------

  CREATE OR REPLACE EDITIONABLE TRIGGER "STUDENT_SUPPORT"."TRG_AUDIT_STAFF_SERVICES" 
AFTER INSERT OR UPDATE OR DELETE ON staff_services
FOR EACH ROW
BEGIN
  IF INSERTING THEN
    log_audit('STAFF_SERVICES', :NEW.staff_user_id || '/' || :NEW.service_id,
      'INSERT', NULL, 'assigned_by=' || :NEW.assigned_by);
  ELSIF UPDATING THEN
    log_audit('STAFF_SERVICES', :NEW.staff_user_id || '/' || :NEW.service_id,
      'UPDATE', 'assigned_by=' || :OLD.assigned_by, 'assigned_by=' || :NEW.assigned_by);
  ELSE
    log_audit('STAFF_SERVICES', :OLD.staff_user_id || '/' || :OLD.service_id,
      'DELETE', 'assigned_by=' || :OLD.assigned_by, NULL);
  END IF;
END trg_audit_staff_services;

ALTER TRIGGER "STUDENT_SUPPORT"."TRG_AUDIT_STAFF_SERVICES" ENABLE
