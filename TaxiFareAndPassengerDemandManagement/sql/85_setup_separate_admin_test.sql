SET SERVEROUTPUT ON

DECLARE
    v_actor_id  user_accounts.user_id%TYPE;
    v_target_id user_accounts.user_id%TYPE;
BEGIN
    SAVEPOINT separate_admin_setup;

    SELECT user_id
    INTO v_actor_id
    FROM user_accounts
    WHERE username = 'separate_analyst_test';

    -- Change the mapped test account from Operator to Administrator.
    pkg_user_security.revoke_role(v_actor_id, 'OPERATOR');
    pkg_user_security.assign_role(v_actor_id, 'ADMINISTRATOR');

    -- Create an inactive account for the Administrator to manage.
    pkg_user_security.create_user(
        'separate_admin_test_target',
        'TEST_ONLY_PLACEHOLDER_FOR_DATABASE_ACCESS',
        'Separate Administrator Test Target',
        'separate.admin.target@example.invalid',
        v_target_id
    );

    COMMIT;

    DBMS_OUTPUT.PUT_LINE(
        'PASS - Separate test login linked to an Administrator account'
    );
    DBMS_OUTPUT.PUT_LINE('Administrator user ID: ' || v_actor_id);
    DBMS_OUTPUT.PUT_LINE('Target user ID: ' || v_target_id);
EXCEPTION
    WHEN OTHERS THEN
        ROLLBACK TO separate_admin_setup;
        RAISE;
END;
/