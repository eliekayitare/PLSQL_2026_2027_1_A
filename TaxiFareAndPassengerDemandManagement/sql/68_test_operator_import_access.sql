SET SERVEROUTPUT ON

DECLARE
    v_user_id  user_accounts.user_id%TYPE;
    v_login_id NUMBER := TO_NUMBER(SYS_CONTEXT('USERENV', 'SESSION_USERID'));

    PROCEDURE check_import(p_case VARCHAR2, p_expected_code NUMBER) IS
    BEGIN
        BEGIN
            prc_operator_import_next(0);
        EXCEPTION
            WHEN OTHERS THEN
                IF SQLCODE <> p_expected_code THEN
                    RAISE;
                END IF;

                DBMS_OUTPUT.PUT_LINE('PASS - ' || p_case ||
                                     ' (' || p_expected_code || ')');
                RETURN;
        END;

        RAISE_APPLICATION_ERROR(-20990, p_case || ' unexpectedly succeeded.');
    END check_import;

BEGIN
    SAVEPOINT operator_import_test;

    check_import('Unmapped login denied', -20074);

    pkg_user_security.create_user(
        'operator_import_test_user',
        'TEST_ONLY_PLACEHOLDER_FOR_ROLLBACK',
        'Temporary Import Test User',
        'operator.import.test@example.invalid',
        v_user_id
    );

    INSERT INTO taxi_login_map (oracle_user_id, user_id)
    VALUES (v_login_id, v_user_id);

    -- Active account with only the Analyst role.
    pkg_user_security.assign_role(v_user_id, 'ANALYST');
    pkg_user_security.set_account_status(v_user_id, 'ACTIVE');
    check_import('Active Analyst denied', -20032);

    -- Switch the same account to Operator and try the same call.
    pkg_user_security.revoke_role(v_user_id, 'ANALYST');
    pkg_user_security.assign_role(v_user_id, 'OPERATOR');
    check_import('Active Operator reached batch-size validation', -20101);

    -- The role is still assigned, but the account is now inactive.
    pkg_user_security.set_account_status(v_user_id, 'INACTIVE');
    check_import('Inactive Operator denied', -20031);

    ROLLBACK TO operator_import_test;
    DBMS_OUTPUT.PUT_LINE('Temporary account, mapping and role changes rolled back.');
EXCEPTION
    WHEN OTHERS THEN
        ROLLBACK TO operator_import_test;
        RAISE;
END;
/