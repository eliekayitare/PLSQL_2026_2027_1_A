--------------------------------------------------------
--  DDL for Procedure LOG_AUDIT
--------------------------------------------------------
set define off;

  CREATE OR REPLACE EDITIONABLE PROCEDURE "STUDENT_SUPPORT"."LOG_AUDIT" (p_table VARCHAR2, p_key VARCHAR2, p_action VARCHAR2,
                                      p_old VARCHAR2, p_new VARCHAR2) AS
BEGIN
  INSERT INTO audit_log (table_name, record_key, action, changed_by, old_value, new_value)
  VALUES (p_table, p_key, p_action,
          USER || ' / ' || NVL(SYS_CONTEXT('USERENV', 'CLIENT_IDENTIFIER'), 'no app user'),
          p_old, p_new);
END log_audit;
