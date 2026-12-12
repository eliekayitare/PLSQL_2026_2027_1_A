-- Audit helper used by AFTER-row triggers (Trigger 1). Participates in the caller's transaction.
CREATE OR REPLACE PACKAGE pkg_audit AS
  PROCEDURE log_event(p_table IN VARCHAR2, p_op IN VARCHAR2, p_key IN VARCHAR2,
                      p_old IN VARCHAR2 DEFAULT NULL, p_new IN VARCHAR2 DEFAULT NULL);
END pkg_audit;
/
CREATE OR REPLACE PACKAGE BODY pkg_audit AS
  PROCEDURE log_event(p_table IN VARCHAR2, p_op IN VARCHAR2, p_key IN VARCHAR2,
                      p_old IN VARCHAR2 DEFAULT NULL, p_new IN VARCHAR2 DEFAULT NULL) IS
  BEGIN
    INSERT INTO audit_log (table_name, operation, record_key, app_user_id, db_user, old_values, new_values)
    VALUES (p_table, p_op, p_key, pkg_security.g_user_id,
            SYS_CONTEXT('USERENV','SESSION_USER'), SUBSTR(p_old,1,1000), SUBSTR(p_new,1,1000));
  END;
END pkg_audit;
/
