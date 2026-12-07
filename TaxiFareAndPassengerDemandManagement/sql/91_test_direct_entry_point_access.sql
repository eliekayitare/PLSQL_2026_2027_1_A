SET SERVEROUTPUT ON

DECLARE
    v_total NUMBER;

    PROCEDURE expect_unavailable (
        p_label  IN VARCHAR2,
        p_action IN VARCHAR2
    )
    IS
    BEGIN
        BEGIN
            IF p_action = 'OLD_REPORT' THEN
                EXECUTE IMMEDIATE
                    'BEGIN :result := ' ||
                    'taxi_project.pkg_taxi_analytics.get_total_trips(); END;'
                    USING OUT v_total;

            ELSIF p_action = 'OLD_IMPORT' THEN
                EXECUTE IMMEDIATE
                    'BEGIN taxi_project.prc_import_next_taxi_batch(0); END;';
            END IF;
        EXCEPTION
            WHEN OTHERS THEN
                -- Oracle reports PLS-00201 when the referenced object
                -- is not available to this caller.
                IF SQLCODE = -6550
                   AND INSTR(
                       DBMS_UTILITY.FORMAT_ERROR_STACK,
                       'PLS-00201'
                   ) > 0 THEN
                    DBMS_OUTPUT.PUT_LINE('PASS - ' || p_label);
                    RETURN;
                END IF;

                RAISE;
        END;

        RAISE_APPLICATION_ERROR(
            -20990,
            'The test login unexpectedly accessed: ' || p_label
        );
    END expect_unavailable;

BEGIN
    IF SYS_CONTEXT('USERENV', 'SESSION_USER') <> 'TAXI_ACCESS_TEST' THEN
        RAISE_APPLICATION_ERROR(
            -20991,
            'Run this test using the TAXI_ACCESS_TEST connection.'
        );
    END IF;

    expect_unavailable(
        'Direct call to older analytics package denied',
        'OLD_REPORT'
    );

    expect_unavailable(
        'Direct call to older import procedure denied',
        'OLD_IMPORT'
    );
END;
/