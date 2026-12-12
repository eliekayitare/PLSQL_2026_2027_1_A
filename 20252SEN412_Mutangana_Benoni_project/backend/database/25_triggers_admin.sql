-- Audit records for administrator actions. The application never writes audit_log itself.

CREATE OR REPLACE TRIGGER trg_users_audit
AFTER UPDATE OF user_role, is_active ON users
FOR EACH ROW
BEGIN
  IF :OLD.user_role <> :NEW.user_role THEN
    INSERT INTO audit_log (table_name, action, record_key, old_value, new_value)
    VALUES ('USERS', 'ROLE', SUBSTR(:NEW.email, 1, 100), :OLD.user_role, :NEW.user_role);
  END IF;
  IF :OLD.is_active <> :NEW.is_active THEN
    INSERT INTO audit_log (table_name, action, record_key, old_value, new_value)
    VALUES ('USERS', 'ACTIVE', SUBSTR(:NEW.email, 1, 100), TO_CHAR(:OLD.is_active), TO_CHAR(:NEW.is_active));
  END IF;
END trg_users_audit;
/

CREATE OR REPLACE TRIGGER trg_pathway_req_audit
AFTER INSERT OR UPDATE OR DELETE ON pathway_requirements
FOR EACH ROW
BEGIN
  IF INSERTING THEN
    INSERT INTO audit_log (table_name, action, record_key, new_value)
    VALUES ('PATHWAY_REQUIREMENTS', 'INSERT', :NEW.pathway_id || ':' || SUBSTR(:NEW.subject_name, 1, 60), TO_CHAR(:NEW.min_mark));
  ELSIF UPDATING THEN
    INSERT INTO audit_log (table_name, action, record_key, old_value, new_value)
    VALUES ('PATHWAY_REQUIREMENTS', 'UPDATE', :NEW.pathway_id || ':' || SUBSTR(:NEW.subject_name, 1, 60),
            TO_CHAR(:OLD.min_mark), TO_CHAR(:NEW.min_mark));
  ELSE
    INSERT INTO audit_log (table_name, action, record_key, old_value)
    VALUES ('PATHWAY_REQUIREMENTS', 'DELETE', :OLD.pathway_id || ':' || SUBSTR(:OLD.subject_name, 1, 60), TO_CHAR(:OLD.min_mark));
  END IF;
END trg_pathway_req_audit;
/

CREATE OR REPLACE TRIGGER trg_programme_req_audit
AFTER INSERT OR UPDATE OR DELETE ON programme_requirements
FOR EACH ROW
BEGIN
  IF INSERTING THEN
    INSERT INTO audit_log (table_name, action, record_key, new_value)
    VALUES ('PROGRAMME_REQUIREMENTS', 'INSERT', :NEW.programme_id || ':' || SUBSTR(:NEW.subject_name, 1, 60), TO_CHAR(:NEW.min_mark));
  ELSIF UPDATING THEN
    INSERT INTO audit_log (table_name, action, record_key, old_value, new_value)
    VALUES ('PROGRAMME_REQUIREMENTS', 'UPDATE', :NEW.programme_id || ':' || SUBSTR(:NEW.subject_name, 1, 60),
            TO_CHAR(:OLD.min_mark), TO_CHAR(:NEW.min_mark));
  ELSE
    INSERT INTO audit_log (table_name, action, record_key, old_value)
    VALUES ('PROGRAMME_REQUIREMENTS', 'DELETE', :OLD.programme_id || ':' || SUBSTR(:OLD.subject_name, 1, 60), TO_CHAR(:OLD.min_mark));
  END IF;
END trg_programme_req_audit;
/
