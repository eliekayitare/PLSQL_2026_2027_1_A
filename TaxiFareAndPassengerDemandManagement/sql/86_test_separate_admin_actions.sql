SET SERVEROUTPUT ON

BEGIN
    SAVEPOINT separate_admin_actions;

    IF SYS_CONTEXT('USERENV', 'SESSION_USER') <> 'TAXI_ACCESS_TEST' THEN
        RAISE_APPLICATION_ERROR(
            -20991,
            'Run this test using the TAXI_ACCESS_TEST connection.'
        );
    END IF;

    -- Activate the temporary target account.
    taxi_project.prc_admin_set_account_status(16, 'ACTIVE');
    DBMS_OUTPUT.PUT_LINE('PASS - Administrator activated target account 16');

    -- Assign and then revoke the target's Analyst role.
    taxi_project.prc_admin_assign_role(16, 'ANALYST');
    DBMS_OUTPUT.PUT_LINE('PASS - Administrator assigned the Analyst role');

    taxi_project.prc_admin_revoke_role(16, 'ANALYST');
    DBMS_OUTPUT.PUT_LINE('PASS - Administrator revoked the Analyst role');

    COMMIT;
    DBMS_OUTPUT.PUT_LINE('Test actions committed for audit verification.');
EXCEPTION
    WHEN OTHERS THEN
        ROLLBACK TO separate_admin_actions;
        RAISE;
END;
/