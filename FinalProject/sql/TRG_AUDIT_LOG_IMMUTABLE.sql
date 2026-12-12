--------------------------------------------------------
--  DDL for Trigger TRG_AUDIT_LOG_IMMUTABLE
--------------------------------------------------------

  CREATE OR REPLACE EDITIONABLE TRIGGER "STUDENT_SUPPORT"."TRG_AUDIT_LOG_IMMUTABLE" 
BEFORE UPDATE OR DELETE ON audit_log
BEGIN
  RAISE_APPLICATION_ERROR(-20060, 'Audit log entries cannot be changed or deleted.');
END trg_audit_log_immutable;

ALTER TRIGGER "STUDENT_SUPPORT"."TRG_AUDIT_LOG_IMMUTABLE" ENABLE
