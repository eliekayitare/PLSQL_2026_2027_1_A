SET DEFINE OFF;
SET SERVEROUTPUT ON SIZE UNLIMITED;
SET LINESIZE 180;
SET PAGESIZE 50;

BEGIN
    DBMS_OUTPUT.PUT_LINE('=== STEP 1: RUNNING MUNICIPAL COMPLIANCE SCAN AS ADMIN ===');
    pkg_stayguard_core.set_active_user('admin_kelly');
    pkg_stayguard_core.pr_run_compliance_scan;

    DBMS_OUTPUT.PUT_LINE(CHR(10) || '=== STEP 2: RBAC NEGATIVE TEST 1 (OFFICER MODIFYING ADMIN RULES) ===');
    BEGIN
        pkg_stayguard_core.set_active_user('officer_vanwyk');
        pkg_stayguard_core.pr_update_rule_cap('R02_PORTFOLIO_CAP', 10);
    EXCEPTION
        WHEN OTHERS THEN
            DBMS_OUTPUT.PUT_LINE('Expected Block Caught: ' || SQLERRM);
    END;

    DBMS_OUTPUT.PUT_LINE(CHR(10) || '=== STEP 3: RBAC NEGATIVE TEST 2 (CITIZEN MODIFYING LISTING) ===');
    BEGIN
        pkg_stayguard_core.set_active_user('citizen_guest');
        UPDATE listings SET base_nightly_price_zar = 500 WHERE ROWNUM = 1;
    EXCEPTION
        WHEN OTHERS THEN
            DBMS_OUTPUT.PUT_LINE('Expected Block Caught: ' || SQLERRM);
    END;

    DBMS_OUTPUT.PUT_LINE(CHR(10) || '=== STEP 4: RBAC POSITIVE TEST (OFFICER RESOLVING A VIOLATION) ===');
    DECLARE
        v_sample_viol_id NUMBER;
    BEGIN
        pkg_stayguard_core.set_active_user('officer_vanwyk');
        SELECT violation_id INTO v_sample_viol_id FROM compliance_violations WHERE ROWNUM = 1;
        pkg_stayguard_core.pr_resolve_violation(v_sample_viol_id, 'Verified municipal STR permit #CCT-2026-8841');
        DBMS_OUTPUT.PUT_LINE('Successfully resolved violation_id=' || v_sample_viol_id || ' as officer_vanwyk');
    END;

    pkg_stayguard_core.set_active_user('admin_kelly');
END;
/

PROMPT
PROMPT === COMPLIANCE VIOLATIONS BREAKDOWN ===
COLUMN rule_code FORMAT A20
COLUMN severity FORMAT A12
SELECT rule_code, severity, resolved_flag, COUNT(*) AS violation_count
FROM compliance_violations
GROUP BY rule_code, severity, resolved_flag
ORDER BY rule_code, severity;

PROMPT
PROMPT === AUDIT LOG SECURITY PROOF (ALLOWED VS BLOCKED) ===
COLUMN table_name FORMAT A18
COLUMN operation_type FORMAT A10
COLUMN record_key FORMAT A20
COLUMN changed_by FORMAT A16
COLUMN status FORMAT A10
SELECT log_id, table_name, operation_type, record_key, changed_by, status
FROM audit_log
ORDER BY log_id;

EXIT;
