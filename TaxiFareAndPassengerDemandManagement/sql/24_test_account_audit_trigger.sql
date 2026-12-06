
-- ============================================================
-- TAXI FARE AND PASSENGER DEMAND MANAGEMENT SYSTEM
-- SCRIPT: 24_test_account_audit_trigger.sql
-- PURPOSE: Verify automatic account status auditing
-- ============================================================

SET SERVEROUTPUT ON;

DECLARE

    v_user_id NUMBER;
    v_audit_count NUMBER;
    v_activation_count NUMBER;
    v_deactivation_count NUMBER;

BEGIN

    -- Keep the tests reversible.
    SAVEPOINT audit_trigger_test_start;

    -- ========================================================
    -- TEST 1: CREATE A TEMPORARY INACTIVE USER
    -- ========================================================

    PKG_USER_SECURITY.CREATE_USER(
        'audit_trigger_test',
        'TEST_ONLY_NOT_A_REAL_PASSWORD_HASH_123456789',
        'Temporary Audit Test User',
        'audit.trigger.test@example.invalid',
        v_user_id
    );

    DBMS_OUTPUT.PUT_LINE(
        'Test 1: Temporary user created with ID '
        || v_user_id
    );

    -- ========================================================
    -- TEST 2: ACTIVATE THE USER
    -- ========================================================

    PKG_USER_SECURITY.SET_ACCOUNT_STATUS(
        v_user_id,
        'ACTIVE'
    );

    DBMS_OUTPUT.PUT_LINE(
        'Test 2: Account activated.'
    );

    -- ========================================================
    -- TEST 3: DEACTIVATE THE USER
    -- ========================================================

    PKG_USER_SECURITY.SET_ACCOUNT_STATUS(
        v_user_id,
        'INACTIVE'
    );

    DBMS_OUTPUT.PUT_LINE(
        'Test 3: Account deactivated.'
    );

    -- ========================================================
    -- TEST 4: UPDATE WITHOUT CHANGING STATUS
    -- ========================================================

    PKG_USER_SECURITY.SET_ACCOUNT_STATUS(
        v_user_id,
        'INACTIVE'
    );

    DBMS_OUTPUT.PUT_LINE(
        'Test 4: Repeated same status.'
    );

    -- ========================================================
    -- TEST 5: VERIFY AUDIT RECORDS
    -- ========================================================

    SELECT COUNT(*)
    INTO v_audit_count
    FROM AUDIT_LOG
    WHERE TABLE_NAME = 'USER_ACCOUNTS'
      AND RECORD_ID = TO_CHAR(v_user_id)
      AND ACTION_TYPE = 'ACCOUNT_STATUS_CHANGED';

    SELECT COUNT(*)
    INTO v_activation_count
    FROM AUDIT_LOG
    WHERE TABLE_NAME = 'USER_ACCOUNTS'
      AND RECORD_ID = TO_CHAR(v_user_id)
      AND DBMS_LOB.SUBSTR(OLD_VALUES, 100, 1)
          = 'ACCOUNT_STATUS=INACTIVE'
      AND DBMS_LOB.SUBSTR(NEW_VALUES, 100, 1)
          = 'ACCOUNT_STATUS=ACTIVE';

    SELECT COUNT(*)
    INTO v_deactivation_count
    FROM AUDIT_LOG
    WHERE TABLE_NAME = 'USER_ACCOUNTS'
      AND RECORD_ID = TO_CHAR(v_user_id)
      AND DBMS_LOB.SUBSTR(OLD_VALUES, 100, 1)
          = 'ACCOUNT_STATUS=ACTIVE'
      AND DBMS_LOB.SUBSTR(NEW_VALUES, 100, 1)
          = 'ACCOUNT_STATUS=INACTIVE';

    DBMS_OUTPUT.PUT_LINE(
        'Audit records created: ' || v_audit_count
    );

    DBMS_OUTPUT.PUT_LINE(
        'Activation records: ' || v_activation_count
    );

    DBMS_OUTPUT.PUT_LINE(
        'Deactivation records: ' || v_deactivation_count
    );

    IF v_audit_count <> 2
       OR v_activation_count <> 1
       OR v_deactivation_count <> 1 THEN

        RAISE_APPLICATION_ERROR(
            -20980,
            'Audit trigger verification failed.'
        );

    END IF;

    DBMS_OUTPUT.PUT_LINE(
        'Test 5: Exactly two correct audit records - PASS'
    );

    -- ========================================================
    -- DISPLAY THE RECORDED AUDIT HISTORY
    -- ========================================================

    DBMS_OUTPUT.PUT_LINE(
        '-----------------------------------------'
    );

    DBMS_OUTPUT.PUT_LINE(
        'ACCOUNT STATUS AUDIT HISTORY'
    );

    FOR r IN (
        SELECT
            AUDIT_ID,
            DB_USERNAME,
            ACTION_TYPE,
            DBMS_LOB.SUBSTR(OLD_VALUES, 100, 1)
                AS OLD_STATUS,
            DBMS_LOB.SUBSTR(NEW_VALUES, 100, 1)
                AS NEW_STATUS
        FROM AUDIT_LOG
        WHERE TABLE_NAME = 'USER_ACCOUNTS'
          AND RECORD_ID = TO_CHAR(v_user_id)
        ORDER BY AUDIT_ID
    )
    LOOP

        DBMS_OUTPUT.PUT_LINE(
            'Audit ID: ' || r.AUDIT_ID
        );

        DBMS_OUTPUT.PUT_LINE(
            'Database user: ' || r.DB_USERNAME
        );

        DBMS_OUTPUT.PUT_LINE(
            'Action: ' || r.ACTION_TYPE
        );

        DBMS_OUTPUT.PUT_LINE(
            'Old: ' || r.OLD_STATUS
        );

        DBMS_OUTPUT.PUT_LINE(
            'New: ' || r.NEW_STATUS
        );

    END LOOP;

    -- ========================================================
    -- REMOVE TEMPORARY TEST DATA
    -- ========================================================

    ROLLBACK TO audit_trigger_test_start;

    DBMS_OUTPUT.PUT_LINE(
        '-----------------------------------------'
    );

    DBMS_OUTPUT.PUT_LINE(
        'Temporary account and audit records rolled back.'
    );

    DBMS_OUTPUT.PUT_LINE(
        'ACCOUNT AUDIT TRIGGER TEST PASSED.'
    );

EXCEPTION

    WHEN OTHERS THEN

        ROLLBACK TO audit_trigger_test_start;

        DBMS_OUTPUT.PUT_LINE(
            'AUDIT TRIGGER TEST FAILED: ' || SQLERRM
        );

        RAISE;

END;
/

-- ============================================================
-- VERIFY TEMPORARY ACCOUNT CLEANUP
-- ============================================================

SELECT COUNT(*) AS REMAINING_TEST_USERS
FROM USER_ACCOUNTS
WHERE USERNAME = 'audit_trigger_test';
