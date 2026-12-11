SET DEFINE OFF;
SET SERVEROUTPUT ON SIZE UNLIMITED;
SET LINESIZE 180;
SET PAGESIZE 50;

BEGIN
    DBMS_OUTPUT.PUT_LINE('=== TEST 1: INACTIVE USER BLOCKED FROM ALL ACTIONS (ORA-20004) ===');
    pkg_stayguard_core.set_active_user('admin_kelly');
    pkg_stayguard_core.pr_set_user_status('officer_vanwyk', 'N');
    BEGIN
        pkg_stayguard_core.set_active_user('officer_vanwyk');
        pkg_stayguard_core.pr_resolve_violation(2, 'Should fail while inactive');
    EXCEPTION
        WHEN OTHERS THEN
            DBMS_OUTPUT.PUT_LINE('Expected Inactive Block: ' || SQLERRM);
    END;
    pkg_stayguard_core.set_active_user('admin_kelly');
    pkg_stayguard_core.pr_set_user_status('officer_vanwyk', 'Y');

    DBMS_OUTPUT.PUT_LINE(CHR(10) || '=== TEST 2: TRIGGER AUTO-COMPLIANCE STATUS ON LICENSE UPDATE ===');
    UPDATE listings SET license_number = 'CCT-STR-2026-9901'
    WHERE compliance_status = 'UNLICENSED' AND ROWNUM = 1;
    COMMIT;

    DBMS_OUTPUT.PUT_LINE(CHR(10) || '=== TEST 3: TRIGGER AUTO-SYNC HOST PORTFOLIO TIER ===');
    UPDATE dim_hosts SET total_listings_count = total_listings_count
    WHERE ROWNUM = 1;
    COMMIT;

    DBMS_OUTPUT.PUT_LINE(CHR(10) || '=== TEST 4: TRIGGER CRITICAL VIOLATION ESCALATION ALERT ===');
    INSERT INTO compliance_violations (listing_id, host_id, rule_code, severity, violation_details, resolved_flag)
    SELECT listing_id, host_id, 'R02_PORTFOLIO_CAP', 'CRITICAL', 'Live trigger escalation test alert', 'N'
    FROM listings WHERE ROWNUM = 1;
    COMMIT;
END;
/

SELECT audit_id, table_name, operation_type, record_key, changed_by, status
FROM audit_log
ORDER BY audit_id DESC
FETCH FIRST 8 ROWS ONLY;
EXIT;
