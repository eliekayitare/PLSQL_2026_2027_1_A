--------------------------------------------------------
--  DDL for Trigger TRG_AUDIT_USERS
--------------------------------------------------------

  CREATE OR REPLACE EDITIONABLE TRIGGER "STUDENT_SUPPORT"."TRG_AUDIT_USERS" 
AFTER INSERT OR UPDATE OR DELETE ON users
FOR EACH ROW
BEGIN
  IF INSERTING THEN
    log_audit('USERS', :NEW.user_id, 'INSERT', NULL,
      'username=' || :NEW.username || ', role_id=' || :NEW.role_id || ', status=' || :NEW.status);
  ELSIF UPDATING THEN
    log_audit('USERS', :NEW.user_id, 'UPDATE',
      'role_id=' || :OLD.role_id || ', status=' || :OLD.status,
      'role_id=' || :NEW.role_id || ', status=' || :NEW.status);
  ELSE
    log_audit('USERS', :OLD.user_id, 'DELETE',
      'username=' || :OLD.username || ', role_id=' || :OLD.role_id || ', status=' || :OLD.status, NULL);
  END IF;
END trg_audit_users;

ALTER TRIGGER "STUDENT_SUPPORT"."TRG_AUDIT_USERS" ENABLE
