SET SERVEROUTPUT ON

DECLARE
    e_inactive_user EXCEPTION;
    PRAGMA EXCEPTION_INIT(e_inactive_user, -20031);

    v_total NUMBER;

    PROCEDURE expect_inactive_denied (
        p_action IN VARCHAR2
    )
    IS
    BEGIN
        BEGIN
            CASE p_action
                WHEN 'ANALYST REPORT' THEN
                    v_total := taxi_project.fn_analyst_total_trips();

                WHEN 'OPERATOR IMPORT' THEN
                    taxi_project.prc_operator_import_next(0);

                WHEN 'ACCOUNT STATUS' THEN
                    taxi_project.prc_admin_set_account_status(
                        16, 'INACTIVE'
                    );

                WHEN 'ASSIGN ROLE' THEN
                    taxi_project.prc_admin_assign_role(16, 'ANALYST');

                WHEN 'REVOKE ROLE' THEN
                    taxi_project.prc_admin_revoke_role(16, 'ANALYST');
            END CASE;
        EXCEPTION
            WHEN e_inactive_user THEN
                DBMS_OUTPUT.PUT_LINE(
                    'PASS - Inactive account denied: ' || p_action
                );
                RETURN;
        END;

        RAISE_APPLICATION_ERROR(
            -20990,
            'Expected inactive account to be denied: ' || p_action
        );
    END expect_inactive_denied;

BEGIN
    IF SYS_CONTEXT('USERENV', 'SESSION_USER') <> 'TAXI_ACCESS_TEST' THEN
        RAISE_APPLICATION_ERROR(
            -20991,
            'Run this test using the TAXI_ACCESS_TEST connection.'
        );
    END IF;

    expect_inactive_denied('ANALYST REPORT');
    expect_inactive_denied('OPERATOR IMPORT');
    expect_inactive_denied('ACCOUNT STATUS');
    expect_inactive_denied('ASSIGN ROLE');
    expect_inactive_denied('REVOKE ROLE');
END;
/