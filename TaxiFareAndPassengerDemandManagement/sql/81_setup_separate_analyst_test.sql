SET SERVEROUTPUT ON

DECLARE
    v_application_user_id user_accounts.user_id%TYPE;
    v_oracle_user_id      NUMBER;
BEGIN
    SAVEPOINT separate_analyst_setup;

    -- Find the ID of the separate Oracle login.
    SELECT user_id
    INTO v_oracle_user_id
    FROM all_users
    WHERE username = 'TAXI_ACCESS_TEST';

    -- This application account is only for the access test.
    pkg_user_security.create_user(
        'separate_analyst_test',
        'TEST_ONLY_PLACEHOLDER_FOR_DATABASE_ACCESS',
        'Separate Analyst Test Account',
        'separate.analyst.test@example.invalid',
        v_application_user_id
    );

    pkg_user_security.assign_role(v_application_user_id, 'ANALYST');
    pkg_user_security.set_account_status(v_application_user_id, 'ACTIVE');

    INSERT INTO taxi_login_map (oracle_user_id, user_id)
    VALUES (v_oracle_user_id, v_application_user_id);

    COMMIT;

    DBMS_OUTPUT.PUT_LINE(
        'PASS - Separate Oracle login linked to an active Analyst account'
    );
    DBMS_OUTPUT.PUT_LINE(
        'Application user ID: ' || v_application_user_id
    );
EXCEPTION
    WHEN OTHERS THEN
        ROLLBACK TO separate_analyst_setup;
        RAISE;
END;
/