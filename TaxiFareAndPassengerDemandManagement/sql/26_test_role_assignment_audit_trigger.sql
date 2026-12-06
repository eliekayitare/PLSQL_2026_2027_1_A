
-- ============================================================
-- TAXI FARE AND PASSENGER DEMAND MANAGEMENT SYSTEM
-- SCRIPT: 26_test_role_assignment_audit_trigger.sql
-- PURPOSE: Test role assignment audit operations
-- ============================================================

SET SERVEROUTPUT ON;

DECLARE

    v_user_id NUMBER;
    v_role_id NUMBER;
    v_audit_count NUMBER;
    v_assigned_count NUMBER;
    v_revoked_count NUMBER;
    v_reactivated_count NUMBER;
    v_remaining_audits NUMBER;

BEGIN

    SAVEPOINT role_audit_test_start;

    -- ========================================================
    -- TEST 1: CREATE A TEMPORARY USER
    -- ========================================================

    PKG_USER_SECURITY.CREATE_USER(
        'role_audit_test',
        'TEST_ONLY_NOT_A_REAL_PASSWORD_HASH_123456789',
        'Temporary Role Audit User',
        'role.audit.test@example.invalid',
        v_user_id
    );

    SELECT ROLE_ID
    INTO v_role_id
    FROM ROLES
    WHERE ROLE_NAME = 'ANALYST';

    DBMS_OUTPUT.PUT_LINE(
        'Test 1: Temporary user created - PASS'
    );

    -- ========================================================
    -- TEST 2: ASSIGN THE ANALYST ROLE
    -- ========================================================

    PKG_USER_SECURITY.ASSIGN_ROLE(
        v_user_id,
        'ANALYST'
    );

    DBMS_OUTPUT.PUT_LINE(
        'Test 2: ANALYST role assigned - PASS'
    );

    -- ========================================================
    -- TEST 3: REVOKE THE ROLE
    -- ========================================================

    PKG_USER_SECURITY.REVOKE_ROLE(
        v_user_id,
        'ANALYST'
    );

    DBMS_OUTPUT.PUT_LINE(
        'Test 3: ANALYST role revoked - PASS'
    );

    -- ========================================================
    -- TEST 4: REACTIVATE THE ROLE
    -- ========================================================

    PKG_USER_SECURITY.ASSIGN_ROLE(
        v_user_id,
        'ANALYST'
    );

    DBMS_OUTPUT.PUT_LINE(
        'Test 4: ANALYST role reactivated - PASS'
    );

    -- ========================================================
    -- TEST 5: REPEAT THE SAME ROLE ASSIGNMENT
    -- ========================================================

    PKG_USER_SECURITY.ASSIGN_ROLE(
        v_user_id,
        'ANALYST'
    );

    DBMS_OUTPUT.PUT_LINE(
        'Test 5: Repeated assignment executed - PASS'
    );

    -- ========================================================
    -- TEST 6: VERIFY THE AUDIT RECORDS
    -- ========================================================

    SELECT
        COUNT(*),
        COUNT(CASE
            WHEN ACTION_TYPE = 'ROLE_ASSIGNED'
            THEN 1
        END),
        COUNT(CASE
            WHEN ACTION_TYPE = 'ROLE_REVOKED'
            THEN 1
        END),
        COUNT(CASE
            WHEN ACTION_TYPE = 'ROLE_REACTIVATED'
            THEN 1
        END)
    INTO
        v_audit_count,
        v_assigned_count,
        v_revoked_count,
        v_reactivated_count
    FROM AUDIT_LOG
    WHERE TABLE_NAME = 'USER_ROLE_ASSIGNMENTS'
      AND RECORD_ID =
          TO_CHAR(v_user_id) || ':' || TO_CHAR(v_role_id);

    DBMS_OUTPUT.PUT_LINE(
        'Total audit records: ' || v_audit_count
    );

    DBMS_OUTPUT.PUT_LINE(
        'Role assigned records: ' || v_assigned_count
    );

    DBMS_OUTPUT.PUT_LINE(
        'Role revoked records: ' || v_revoked_count
    );

    DBMS_OUTPUT.PUT_LINE(
        'Role reactivated records: ' || v_reactivated_count
    );

    IF v_audit_count <> 3
       OR v_assigned_count <> 1
       OR v_revoked_count <> 1
       OR v_reactivated_count <> 1 THEN

        RAISE_APPLICATION_ERROR(
            -20981,
            'Role assignment audit verification failed.'
        );

    END IF;

    DBMS_OUTPUT.PUT_LINE(
        'Test 6: Three correct audit records - PASS'
    );

    -- ========================================================
    -- DISPLAY THE AUDIT HISTORY
    -- ========================================================

    DBMS_OUTPUT.PUT_LINE(
        '----------------------------------------'
    );

    DBMS_OUTPUT.PUT_LINE(
        'ROLE ASSIGNMENT AUDIT HISTORY'
    );

    FOR r IN (
        SELECT
            AUDIT_ID,
            DB_USERNAME,
            ACTION_TYPE,
            RECORD_ID,
            DBMS_LOB.SUBSTR(OLD_VALUES, 100, 1)
                AS OLD_STATUS,
            DBMS_LOB.SUBSTR(NEW_VALUES, 100, 1)
                AS NEW_STATUS
        FROM AUDIT_LOG
        WHERE TABLE_NAME = 'USER_ROLE_ASSIGNMENTS'
          AND RECORD_ID =
              TO_CHAR(v_user_id) || ':' || TO_CHAR(v_role_id)
        ORDER BY AUDIT_ID
    )
    LOOP

        DBMS_OUTPUT.PUT_LINE(
            'Audit ID: ' || r.AUDIT_ID
        );

        DBMS_OUTPUT.PUT_LINE(
            'Action: ' || r.ACTION_TYPE
        );

        DBMS_OUTPUT.PUT_LINE(
            'Record: ' || r.RECORD_ID
        );

        DBMS_OUTPUT.PUT_LINE(
            'Old: ' || r.OLD_STATUS
        );

        DBMS_OUTPUT.PUT_LINE(
            'New: ' || r.NEW_STATUS
        );

    END LOOP;

    -- ========================================================
    -- REMOVE ALL TEMPORARY DATA
    -- ========================================================

    ROLLBACK TO role_audit_test_start;

    SELECT COUNT(*)
    INTO v_remaining_audits
    FROM AUDIT_LOG
    WHERE TABLE_NAME = 'USER_ROLE_ASSIGNMENTS'
      AND RECORD_ID =
          TO_CHAR(v_user_id) || ':' || TO_CHAR(v_role_id);

    IF v_remaining_audits <> 0 THEN

        RAISE_APPLICATION_ERROR(
            -20982,
            'Temporary audit records were not cleared.'
        );

    END IF;

    DBMS_OUTPUT.PUT_LINE(
        '----------------------------------------'
    );

    DBMS_OUTPUT.PUT_LINE(
        'Temporary user and audit records rolled back.'
    );

    DBMS_OUTPUT.PUT_LINE(
        'Remaining temporary audit records: '
        || v_remaining_audits
    );

    DBMS_OUTPUT.PUT_LINE(
        'ALL SIX ROLE AUDIT TESTS PASSED.'
    );

EXCEPTION

    WHEN OTHERS THEN

        ROLLBACK TO role_audit_test_start;

        DBMS_OUTPUT.PUT_LINE(
            'ROLE AUDIT TEST FAILED: ' || SQLERRM
        );

        RAISE;

END;
/

-- ============================================================
-- VERIFY TEST ACCOUNT CLEANUP
-- ============================================================

SELECT COUNT(*) AS REMAINING_TEST_USERS
FROM USER_ACCOUNTS
WHERE USERNAME = 'role_audit_test';
