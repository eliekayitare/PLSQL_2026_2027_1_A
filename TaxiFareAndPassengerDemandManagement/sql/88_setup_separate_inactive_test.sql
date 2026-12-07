SET SERVEROUTPUT ON

DECLARE
    v_user_id user_accounts.user_id%TYPE;
BEGIN
    SAVEPOINT inactive_test_setup;

    SELECT user_id
    INTO v_user_id
    FROM user_accounts
    WHERE username = 'separate_analyst_test';

    pkg_user_security.set_account_status(v_user_id, 'INACTIVE');

    COMMIT;

    DBMS_OUTPUT.PUT_LINE(
        'PASS - Separate test application account is INACTIVE'
    );
    DBMS_OUTPUT.PUT_LINE('Application user ID: ' || v_user_id);
EXCEPTION
    WHEN OTHERS THEN
        ROLLBACK TO inactive_test_setup;
        RAISE;
END;
/