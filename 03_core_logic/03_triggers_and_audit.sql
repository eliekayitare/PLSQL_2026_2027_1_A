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

    IF pkg_stayguard_core.fn_is_user_active(v_user) = 'N' THEN
        pr_write_audit_autonomous('LISTINGS', v_op, v_key, v_old, v_new, v_user, 'BLOCKED');
        RAISE_APPLICATION_ERROR(-20004, 'SECURITY VIOLATION: User [' || v_user || '] is INACTIVE.');
    END IF;

    IF pkg_stayguard_core.fn_check_access(v_user, 'OFFICER') = 'N' THEN
        pr_write_audit_autonomous('LISTINGS', v_op, v_key, v_old, v_new, v_user, 'BLOCKED');
        RAISE_APPLICATION_ERROR(-20001, 'SECURITY VIOLATION: User [' || v_user || '] lacks OFFICER/ADMIN privilege on LISTINGS.');
    END IF;

    IF NOT DELETING AND (:NEW.base_nightly_price_zar IS NULL OR :NEW.base_nightly_price_zar <= 0) THEN
        pr_write_audit_autonomous('LISTINGS', v_op, v_key, v_old, v_new, v_user, 'BLOCKED');
        RAISE_APPLICATION_ERROR(-20003, 'BUSINESS RULE VIOLATION: Nightly ZAR price must be greater than zero.');
    END IF;

    pr_write_audit_autonomous('LISTINGS', v_op, v_key, v_old, v_new, v_user, 'ALLOWED');
END;
/

CREATE OR REPLACE TRIGGER trg_listing_auto_compliance_status
BEFORE INSERT OR UPDATE OF license_number ON listings
FOR EACH ROW
BEGIN
    IF :NEW.license_number IS NULL OR UPPER(TRIM(:NEW.license_number)) IN ('', 'N/A', 'NONE', 'EXEMPT') THEN
        IF NVL(:NEW.compliance_status, 'UNLICENSED') <> 'OVER_CAP' THEN
            :NEW.compliance_status := 'UNLICENSED';
        END IF;
    ELSE
        IF NVL(:NEW.compliance_status, 'UNLICENSED') = 'UNLICENSED' THEN
            :NEW.compliance_status := 'COMPLIANT';
        END IF;
    END IF;
END;
/

CREATE OR REPLACE TRIGGER trg_violation_escalation_alert
AFTER INSERT ON compliance_violations
FOR EACH ROW
WHEN (NEW.severity = 'CRITICAL' AND NEW.resolved_flag = 'N')
BEGIN
    pr_write_audit_autonomous(
        'COMPLIANCE_VIOLATIONS',
        'CRITICAL_ALERT',
        TO_CHAR(:NEW.violation_id),
        NULL,
        'listing=' || :NEW.listing_id || '|rule=' || :NEW.rule_code || '|' || :NEW.violation_details,
        NVL(pkg_stayguard_core.g_current_user, USER),
        'ALERT_LOGGED'
    );
END;
/

CREATE OR REPLACE TRIGGER trg_host_portfolio_sync
BEFORE INSERT OR UPDATE OF total_listings_count ON dim_hosts
FOR EACH ROW
BEGIN
    :NEW.portfolio_tier := CASE
        WHEN NVL(:NEW.total_listings_count, 0) >= 10 THEN 'COMMERCIAL_OPERATOR'
        WHEN NVL(:NEW.total_listings_count, 0) >= 3  THEN 'MULTI_LISTING_HOST'
        ELSE 'INDIVIDUAL'
    END;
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

    IF pkg_stayguard_core.fn_is_user_active(v_user) = 'N' THEN
        pr_write_audit_autonomous('COMPLIANCE_RULES', v_op, v_key, v_old, v_new, v_user, 'BLOCKED');
        RAISE_APPLICATION_ERROR(-20004, 'SECURITY VIOLATION: User [' || v_user || '] is INACTIVE.');
    END IF;

    IF pkg_stayguard_core.fn_check_access(v_user, 'ADMIN') = 'N' THEN
        pr_write_audit_autonomous('COMPLIANCE_RULES', v_op, v_key, v_old, v_new, v_user, 'BLOCKED');
        RAISE_APPLICATION_ERROR(-20001, 'SECURITY VIOLATION: User [' || v_user || '] lacks ADMIN privilege on COMPLIANCE_RULES.');
    END IF;

    pr_write_audit_autonomous('COMPLIANCE_RULES', v_op, v_key, v_old, v_new, v_user, 'ALLOWED');
END;
/

SHOW ERRORS TRIGGER trg_listings_audit_and_guard;
SHOW ERRORS TRIGGER trg_listing_auto_compliance_status;
SHOW ERRORS TRIGGER trg_violation_escalation_alert;
SHOW ERRORS TRIGGER trg_host_portfolio_sync;
SHOW ERRORS TRIGGER trg_compliance_rules_guard;
EXIT;
