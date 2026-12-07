SET SERVEROUTPUT ON

DECLARE
    e_access_denied EXCEPTION;
    PRAGMA EXCEPTION_INIT(e_access_denied, -20032);

    e_table_unavailable EXCEPTION;
    PRAGMA EXCEPTION_INIT(e_table_unavailable, -942);

    e_insufficient_privileges EXCEPTION;
    PRAGMA EXCEPTION_INIT(e_insufficient_privileges, -1031);

    v_total NUMBER;

    PROCEDURE expect_role_denied (
        p_action IN VARCHAR2
    )
    IS
    BEGIN
        BEGIN
            CASE p_action
                WHEN 'OPERATOR IMPORT' THEN
                    taxi_project.prc_operator_import_next(0);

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
                    'PASS - Analyst denied: ' || p_action
                );
                RETURN;
        END;

        RAISE_APPLICATION_ERROR(
            -20990,
            'Expected Analyst to be denied: ' || p_action
        );
    END expect_role_denied;

    PROCEDURE check_direct_table_access
    IS
    BEGIN
        BEGIN
            EXECUTE IMMEDIATE
                'SELECT COUNT(*) FROM taxi_project.taxi_trips'
            INTO v_total;
        EXCEPTION
            WHEN e_table_unavailable OR e_insufficient_privileges THEN
                DBMS_OUTPUT.PUT_LINE(
                    'PASS - Direct access to TAXI_TRIPS denied'
                );
                RETURN;
        END;

        RAISE_APPLICATION_ERROR(
            -20991,
            'Test login unexpectedly read TAXI_TRIPS directly.'
        );
    END check_direct_table_access;

BEGIN
    IF SYS_CONTEXT('USERENV', 'SESSION_USER') <> 'TAXI_ACCESS_TEST' THEN
        RAISE_APPLICATION_ERROR(
            -20992,
            'Run this test using the TAXI_ACCESS_TEST connection.'
        );
    END IF;

    -- An active Analyst can use the protected report.
    v_total := taxi_project.fn_analyst_total_trips();

    IF v_total IS NULL OR v_total <> 3253310 THEN
        RAISE_APPLICATION_ERROR(
            -20993,
            'Unexpected accepted-trip count: ' || NVL(TO_CHAR(v_total), 'NULL')
        );
    END IF;

    DBMS_OUTPUT.PUT_LINE(
        'PASS - Analyst report returned ' ||
        TO_CHAR(v_total, 'FM999,999,999,990') || ' accepted trips'
    );

    expect_role_denied('OPERATOR IMPORT');
    expect_role_denied('ACCOUNT STATUS');
    expect_role_denied('ASSIGN ROLE');
    expect_role_denied('REVOKE ROLE');

    check_direct_table_access;
END;
/