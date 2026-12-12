--------------------------------------------------------
--  DDL for Trigger TRG_AUDIT_MODULE_ASSIGNMENTS
--------------------------------------------------------

  CREATE OR REPLACE EDITIONABLE TRIGGER "STUDENT_SUPPORT"."TRG_AUDIT_MODULE_ASSIGNMENTS" 
AFTER INSERT OR UPDATE OR DELETE ON module_assignments
FOR EACH ROW
BEGIN
  IF INSERTING THEN
    log_audit('MODULE_ASSIGNMENTS',
      :NEW.lecturer_user_id || '/' || :NEW.module_code || '/' || :NEW.presentation_code,
      'INSERT', NULL, 'assigned_by=' || :NEW.assigned_by);
  ELSIF UPDATING THEN
    log_audit('MODULE_ASSIGNMENTS',
      :NEW.lecturer_user_id || '/' || :NEW.module_code || '/' || :NEW.presentation_code,
      'UPDATE', 'assigned_by=' || :OLD.assigned_by, 'assigned_by=' || :NEW.assigned_by);
  ELSE
    log_audit('MODULE_ASSIGNMENTS',
      :OLD.lecturer_user_id || '/' || :OLD.module_code || '/' || :OLD.presentation_code,
      'DELETE', 'assigned_by=' || :OLD.assigned_by, NULL);
  END IF;
END trg_audit_module_assignments;

ALTER TRIGGER "STUDENT_SUPPORT"."TRG_AUDIT_MODULE_ASSIGNMENTS" ENABLE
