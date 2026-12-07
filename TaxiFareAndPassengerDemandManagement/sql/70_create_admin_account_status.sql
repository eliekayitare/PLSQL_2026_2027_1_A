SET SERVEROUTPUT ON

CREATE OR REPLACE PROCEDURE prc_admin_set_account_status (
    p_target_user_id IN NUMBER,
    p_status         IN VARCHAR2
)
AUTHID DEFINER
IS
    v_status user_accounts.account_status%TYPE;
BEGIN
    -- Check the caller before validating or changing the target.
    prc_require_session_role('ADMINISTRATOR');

    IF TRIM(p_status) IS NULL
       OR UPPER(TRIM(p_status)) NOT IN ('ACTIVE', 'INACTIVE') THEN
        RAISE_APPLICATION_ERROR(
            -20042,
            'Account status must be ACTIVE or INACTIVE.'
        );
    END IF;

    v_status := UPPER(TRIM(p_status));

    -- This update also fires TRG_AUDIT_ACCOUNT_STATUS.
    UPDATE user_accounts
    SET account_status = v_status,
        updated_at = SYSTIMESTAMP
    WHERE user_id = p_target_user_id;

    IF SQL%ROWCOUNT = 0 THEN
        RAISE_APPLICATION_ERROR(
            -20043,
            'User account does not exist.'
        );
    END IF;
END prc_admin_set_account_status;
/
SHOW ERRORS PROCEDURE prc_admin_set_account_status

-- Confirm an unmapped login is denied before any account update.
DECLARE
    e_unmapped_login EXCEPTION;
    PRAGMA EXCEPTION_INIT(e_unmapped_login, -20074);
BEGIN
    prc_admin_set_account_status(NULL, 'INACTIVE');

    RAISE_APPLICATION_ERROR(
        -20990,
        'Expected the unmapped login to be denied.'
    );
EXCEPTION
    WHEN e_unmapped_login THEN
        DBMS_OUTPUT.PUT_LINE(
            'PASS - Unmapped login denied before account update.'
        );
END;
/