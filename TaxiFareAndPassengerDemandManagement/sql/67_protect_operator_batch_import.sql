SET SERVEROUTPUT ON

-- 1. Look up the current login and check the required application role.
CREATE OR REPLACE PROCEDURE prc_require_session_role (
    p_role_name IN VARCHAR2
)
AUTHID DEFINER
IS
    v_user_id user_accounts.user_id%TYPE;
BEGIN
    BEGIN
        SELECT user_id
        INTO v_user_id
        FROM taxi_login_map
        WHERE oracle_user_id =
              TO_NUMBER(SYS_CONTEXT('USERENV', 'SESSION_USERID'));
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            RAISE_APPLICATION_ERROR(
                -20074,
                'Access denied. This Oracle login has no linked taxi account.'
            );
    END;

    pkg_user_security.require_role(v_user_id, p_role_name);
END prc_require_session_role;
/
SHOW ERRORS PROCEDURE prc_require_session_role

-- 2. Keep the Analyst report callable exactly as before.
CREATE OR REPLACE FUNCTION fn_analyst_total_trips
    RETURN NUMBER
    AUTHID DEFINER
IS
BEGIN
    prc_require_session_role('ANALYST');
    RETURN pkg_taxi_analytics.get_total_trips();
END fn_analyst_total_trips;
/
SHOW ERRORS FUNCTION fn_analyst_total_trips

-- 3. Check the Operator role before calling the existing import.
CREATE OR REPLACE PROCEDURE prc_operator_import_next (
    p_batch_size IN PLS_INTEGER DEFAULT 100000
)
AUTHID DEFINER
IS
BEGIN
    prc_require_session_role('OPERATOR');
    prc_import_next_taxi_batch(p_batch_size);
END prc_operator_import_next;
/
SHOW ERRORS PROCEDURE prc_operator_import_next

-- 4. Verify that an unmapped caller is stopped before the import starts.
DECLARE
    e_unmapped_login EXCEPTION;
    PRAGMA EXCEPTION_INIT(e_unmapped_login, -20074);
BEGIN
    prc_operator_import_next(0);
    RAISE_APPLICATION_ERROR(-20990, 'Expected the unmapped login to be denied.');
EXCEPTION
    WHEN e_unmapped_login THEN
        DBMS_OUTPUT.PUT_LINE('PASS - Unmapped login denied before batch validation.');
END;
/