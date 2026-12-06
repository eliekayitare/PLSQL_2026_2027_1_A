
-- ============================================================
-- TAXI FARE AND PASSENGER DEMAND MANAGEMENT SYSTEM
-- SCRIPT: 22_test_user_security_package.sql
-- PURPOSE: Test user account security and role enforcement
-- ============================================================

SET SERVEROUTPUT ON;

DECLARE
    v_user_id NUMBER;
    v_check NUMBER;
    v_error_caught BOOLEAN;

BEGIN
    SAVEPOINT security_test_start;

    -- This is a disposable test placeholder, NOT a real
    -- password hash. The test account will be rolled back.

    -- TEST 1: Create an inactive user
    PKG_USER_SECURITY.CREATE_USER(
        'security_test_analyst',
        'TEST_ONLY_NOT_A_REAL_PASSWORD_HASH_123456789',
        'Temporary Security Test User',
        'security.test.analyst@example.invalid',
        v_user_id
    );

    DBMS_OUTPUT.PUT_LINE(
        'Test 1: User created with ID ' || v_user_id
    );

    -- TEST 2: Check initial inactive status
    v_check :=
        PKG_USER_SECURITY.IS_USER_ACTIVE(v_user_id);

    IF v_check <> 0 THEN
        RAISE_APPLICATION_ERROR(
            -20990,
            'Test 2 failed: new account should be inactive.'
        );
    END IF;

    DBMS_OUTPUT.PUT_LINE(
        'Test 2: New user is inactive - PASS'
    );

    -- TEST 3: Assign the ANALYST role
    PKG_USER_SECURITY.ASSIGN_ROLE(
        v_user_id,
        'ANALYST'
    );

    DBMS_OUTPUT.PUT_LINE(
        'Test 3: ANALYST role assigned - PASS'
    );

    -- TEST 4: Inactive user must be denied access
    v_error_caught := FALSE;

    BEGIN
        PKG_USER_SECURITY.REQUIRE_ROLE(
            v_user_id,
            'ANALYST'
        );
    EXCEPTION
        WHEN PKG_USER_SECURITY.e_inactive_user THEN
            v_error_caught := TRUE;
            DBMS_OUTPUT.PUT_LINE(
                'Test 4: Inactive user denied - PASS'
            );
    END;

    IF NOT v_error_caught THEN
        RAISE_APPLICATION_ERROR(
            -20991,
            'Test 4 failed: inactive user was allowed.'
        );
    END IF;

    -- TEST 5: Activate the user
    PKG_USER_SECURITY.SET_ACCOUNT_STATUS(
        v_user_id,
        'ACTIVE'
    );

    IF PKG_USER_SECURITY.IS_USER_ACTIVE(v_user_id) <> 1 THEN
        RAISE_APPLICATION_ERROR(
            -20992,
            'Test 5 failed: user was not activated.'
        );
    END IF;

    DBMS_OUTPUT.PUT_LINE(
        'Test 5: User activated - PASS'
    );

    -- TEST 6: Analyst can pass an ANALYST role check
    PKG_USER_SECURITY.REQUIRE_ROLE(
        v_user_id,
        'ANALYST'
    );

    DBMS_OUTPUT.PUT_LINE(
        'Test 6: ANALYST role check passed - PASS'
    );

    -- TEST 7: Analyst must not pass an OPERATOR role check
    v_error_caught := FALSE;

    BEGIN
        PKG_USER_SECURITY.REQUIRE_ROLE(
            v_user_id,
            'OPERATOR'
        );
    EXCEPTION
        WHEN PKG_USER_SECURITY.e_access_denied THEN
            v_error_caught := TRUE;
            DBMS_OUTPUT.PUT_LINE(
                'Test 7: Unauthorized role denied - PASS'
            );
    END;

    IF NOT v_error_caught THEN
        RAISE_APPLICATION_ERROR(
            -20993,
            'Test 7 failed: unauthorized role allowed.'
        );
    END IF;

    -- TEST 8: Revoke the ANALYST role
    PKG_USER_SECURITY.REVOKE_ROLE(
        v_user_id,
        'ANALYST'
    );

    IF PKG_USER_SECURITY.HAS_ACTIVE_ROLE(
        v_user_id,
        'ANALYST'
    ) <> 0 THEN
        RAISE_APPLICATION_ERROR(
            -20994,
            'Test 8 failed: revoked role is still active.'
        );
    END IF;

    DBMS_OUTPUT.PUT_LINE(
        'Test 8: Revoked role is no longer active - PASS'
    );

    -- TEST 9: Inactive users are denied after deactivation
    PKG_USER_SECURITY.SET_ACCOUNT_STATUS(
        v_user_id,
        'INACTIVE'
    );

    IF PKG_USER_SECURITY.IS_USER_ACTIVE(v_user_id) <> 0 THEN
        RAISE_APPLICATION_ERROR(
            -20995,
            'Test 9 failed: user remains active.'
        );
    END IF;

    DBMS_OUTPUT.PUT_LINE(
        'Test 9: Deactivation verified - PASS'
    );

    -- Remove all temporary test records.
    ROLLBACK TO security_test_start;

    DBMS_OUTPUT.PUT_LINE(
        'Temporary test records rolled back.'
    );

    DBMS_OUTPUT.PUT_LINE(
        'ALL NINE SECURITY TESTS PASSED.'
    );

EXCEPTION
    WHEN OTHERS THEN
        ROLLBACK TO security_test_start;
        DBMS_OUTPUT.PUT_LINE(
            'SECURITY TEST FAILED: ' || SQLERRM
        );
        RAISE;
END;
/

-- Verify temporary test account was not retained.
SELECT COUNT(*) AS REMAINING_TEST_USERS
FROM USER_ACCOUNTS
WHERE USERNAME = 'security_test_analyst';
