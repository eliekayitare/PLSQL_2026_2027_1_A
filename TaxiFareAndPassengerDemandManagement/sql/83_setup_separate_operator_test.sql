SET SERVEROUTPUT ON

DECLARE
    v_user_id user_accounts.user_id%TYPE;
BEGIN
    SAVEPOINT separate_operator_setup;

    SELECT user_id
    INTO v_user_id
    FROM user_accounts
    WHERE username = 'separate_analyst_test';

    pkg_user_security.revoke_role(v_user_id, 'ANALYST');
    pkg_user_security.assign_role(v_user_id, 'OPERATOR');

    COMMIT;

    DBMS_OUTPUT.PUT_LINE(
        'PASS - Test account changed from Analyst to Operator'
    );
    DBMS_OUTPUT.PUT_LINE('Application user ID: ' || v_user_id);
EXCEPTION
    WHEN OTHERS THEN
        ROLLBACK TO separate_operator_setup;
        RAISE;
END;
/