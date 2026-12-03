-- ============================================================================
-- AgriHub Rwanda - Autonomous Audit & Business Rule Enforcement Triggers
-- Name: Eric Kayihura ID: 29719
-- ============================================================================

CREATE OR REPLACE PROCEDURE pr_write_audit_autonomous(
    p_table_name  IN VARCHAR2,
    p_action_type IN VARCHAR2,
    p_status      IN VARCHAR2,
    p_details     IN VARCHAR2
) IS
    PRAGMA AUTONOMOUS_TRANSACTION;
BEGIN
    INSERT INTO audit_log (table_name, action_type, status, details)
    VALUES (p_table_name, p_action_type, p_status, p_details);
    COMMIT;
END pr_write_audit_autonomous;
/

CREATE OR REPLACE TRIGGER trg_seed_certification_gate
BEFORE INSERT OR UPDATE ON seed_logs
FOR EACH ROW
BEGIN
    IF UPPER(:NEW.seed_category) = 'CERTIFIED' AND TRIM(:NEW.certification_no) IS NULL THEN
        pr_write_audit_autonomous(
            'SEED_LOGS',
            'SEED_CERT_VIOLATION',
            'BLOCKED',
            'Attempted to log CERTIFIED seed for ' || :NEW.crop_name || ' on plot ' || :NEW.plot_id || ' without a RAB certification number.'
        );
        RAISE_APPLICATION_ERROR(
            -20004,
            'CERTIFICATION ERROR: Certified seeds require a valid RAB certification number.'
        );
    END IF;

    pr_write_audit_autonomous(
        'SEED_LOGS',
        'SEED_LOGGED',
        'ALLOWED',
        'Logged ' || :NEW.quantity_kg || ' kg of ' || :NEW.seed_category || ' ' || :NEW.crop_name || ' seed on plot ' || :NEW.plot_id || '.'
    );
END;
/

CREATE OR REPLACE TRIGGER trg_harvest_withholding_gate
BEFORE INSERT ON harvest_records
FOR EACH ROW
DECLARE
    v_earliest_allowed DATE;
BEGIN
    SELECT MAX(earliest_harvest)
      INTO v_earliest_allowed
      FROM pesticide_applications
     WHERE plot_id = :NEW.plot_id
       AND application_date <= :NEW.harvest_date;

    IF v_earliest_allowed IS NOT NULL AND :NEW.harvest_date < v_earliest_allowed THEN
        pr_write_audit_autonomous(
            'HARVEST_RECORDS',
            'PRE_HARVEST_VIOLATION',
            'BLOCKED',
            'Harvest date ' || TO_CHAR(:NEW.harvest_date, 'YYYY-MM-DD') ||
            ' on plot ' || :NEW.plot_id ||
            ' is earlier than safe pesticide clearance date ' || TO_CHAR(v_earliest_allowed, 'YYYY-MM-DD') || '.'
        );
        RAISE_APPLICATION_ERROR(
            -20005,
            'FOOD SAFETY VIOLATION: Plot ' || :NEW.plot_id || ' cannot be harvested before ' ||
            TO_CHAR(v_earliest_allowed, 'YYYY-MM-DD') || ' due to pesticide withholding period.'
        );
    END IF;
END;
/
