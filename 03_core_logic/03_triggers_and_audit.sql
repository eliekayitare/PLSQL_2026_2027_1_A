SET DEFINE OFF;
SET SERVEROUTPUT ON;

CREATE OR REPLACE PROCEDURE pr_write_audit_autonomous(
    p_table_name     IN VARCHAR2,
    p_operation_type IN VARCHAR2,
    p_record_key     IN VARCHAR2,
    p_old_values     IN VARCHAR2,
    p_new_values     IN VARCHAR2,
    p_changed_by     IN VARCHAR2,
    p_status         IN VARCHAR2
) IS
    PRAGMA AUTONOMOUS_TRANSACTION;
BEGIN
    INSERT INTO audit_log (table_name, operation_type, record_key, old_values, new_values, changed_by, status)
    VALUES (p_table_name, p_operation_type, p_record_key, p_old_values, p_new_values, p_changed_by, p_status);
    COMMIT;
END pr_write_audit_autonomous;
/

CREATE OR REPLACE TRIGGER trg_listings_audit_and_guard
BEFORE INSERT OR UPDATE OR DELETE ON listings
FOR EACH ROW
DECLARE
    v_op   VARCHAR2(20);
    v_key  VARCHAR2(200);
    v_old  VARCHAR2(2000);
    v_new  VARCHAR2(2000);
    v_user VARCHAR2(100) := NVL(pkg_stayguard_core.g_current_user, USER);
BEGIN
    v_op  := CASE WHEN INSERTING THEN 'INSERT' WHEN UPDATING THEN 'UPDATE' ELSE 'DELETE' END;
    v_key := TO_CHAR(NVL(:NEW.listing_id, :OLD.listing_id));
    v_old := CASE WHEN INSERTING THEN NULL ELSE 'status=' || :OLD.compliance_status || ',price=' || :OLD.base_nightly_price_zar END;
    v_new := CASE WHEN DELETING  THEN NULL ELSE 'status=' || :NEW.compliance_status || ',price=' || :NEW.base_nightly_price_zar END;

    IF pkg_stayguard_core.fn_check_access(v_user, 'OFFICER') = 'N' THEN
        pr_write_audit_autonomous('LISTINGS', v_op, v_key, v_old, v_new, v_user, 'BLOCKED');
        RAISE_APPLICATION_ERROR(-20001, 'SECURITY VIOLATION: User [' || v_user || '] lacks OFFICER/ADMIN privilege on LISTINGS.');
    END IF;

    pr_write_audit_autonomous('LISTINGS', v_op, v_key, v_old, v_new, v_user, 'ALLOWED');
END;
/

CREATE OR REPLACE TRIGGER trg_compliance_rules_guard
BEFORE INSERT OR UPDATE OR DELETE ON compliance_rules
FOR EACH ROW
DECLARE
    v_op   VARCHAR2(20);
    v_key  VARCHAR2(200);
    v_old  VARCHAR2(2000);
    v_new  VARCHAR2(2000);
    v_user VARCHAR2(100) := NVL(pkg_stayguard_core.g_current_user, USER);
BEGIN
    v_op  := CASE WHEN INSERTING THEN 'INSERT' WHEN UPDATING THEN 'UPDATE' ELSE 'DELETE' END;
    v_key := NVL(:NEW.rule_code, :OLD.rule_code);
    v_old := CASE WHEN INSERTING THEN NULL ELSE 'max_listings=' || :OLD.max_host_listings || ',active=' || :OLD.is_active END;
    v_new := CASE WHEN DELETING  THEN NULL ELSE 'max_listings=' || :NEW.max_host_listings || ',active=' || :NEW.is_active END;

    IF pkg_stayguard_core.fn_check_access(v_user, 'ADMIN') = 'N' THEN
        pr_write_audit_autonomous('COMPLIANCE_RULES', v_op, v_key, v_old, v_new, v_user, 'BLOCKED');
        RAISE_APPLICATION_ERROR(-20001, 'SECURITY VIOLATION: Only ADMIN may modify COMPLIANCE_RULES (blocked user: ' || v_user || ').');
    END IF;

    pr_write_audit_autonomous('COMPLIANCE_RULES', v_op, v_key, v_old, v_new, v_user, 'ALLOWED');
END;
/

SHOW ERRORS TRIGGER trg_listings_audit_and_guard;
SHOW ERRORS TRIGGER trg_compliance_rules_guard;
EXIT;
