SET SERVEROUTPUT ON

DECLARE
    e_access_denied EXCEPTION;
    PRAGMA EXCEPTION_INIT(e_access_denied, -20032);

    e_invalid_batch_size EXCEPTION;
    PRAGMA EXCEPTION_INIT(e_invalid_batch_size, -20101);

    v_total NUMBER;

    PROCEDURE expect_role_denied (
        p_action IN VARCHAR2
    )
    IS
    BEGIN
        BEGIN
            CASE p_action
                WHEN 'ANALYST REPORT' THEN
                    v_total := taxi_project.fn_analyst_total_trips();

                WHEN 'ACCOUNT STATUS' THEN
                    taxi_project.prc_admin_set_account_status(
                        NULL, 'INACTIVE'
                    );

                WHEN 'ASSIGN ROLE' THEN
                    taxi_project.prc_admin_assign_role(NULL, 'ANALYST');

                WHEN 'REVOKE ROLE' THEN
                    taxi_project.prc_admin_revoke_role(NULL, 'ANALYST');
            END CASE;
        EXCEPTION
            WHEN e_access_denied THEN
                DBMS_OUTPUT.PUT_LINE(
                    'PASS - Operator denied: ' || p_action
                );
                RETURN;
        END;

        RAISE_APPLICATION_ERROR(
            -20990,
            'Expected Operator to be denied: ' || p_action
        );
    END expect_role_denied;

BEGIN
    IF SYS_CONTEXT('USERENV', 'SESSION_USER') <> 'TAXI_ACCESS_TEST' THEN
        RAISE_APPLICATION_ERROR(
            -20991,
            'Run this test using the TAXI_ACCESS_TEST connection.'
        );
    END IF;

    -- An active Operator should reach batch-size validation.
    BEGIN
        taxi_project.prc_operator_import_next(0);

        RAISE_APPLICATION_ERROR(
            -20992,
            'Expected the invalid batch size to be rejected.'
        );
    EXCEPTION
        WHEN e_invalid_batch_size THEN
            DBMS_OUTPUT.PUT_LINE(
                'PASS - Operator reached batch-size validation'
            );
    END;

    expect_role_denied('ANALYST REPORT');
    expect_role_denied('ACCOUNT STATUS');
    expect_role_denied('ASSIGN ROLE');
    expect_role_denied('REVOKE ROLE');
END;
/