CREATE OR REPLACE PROCEDURE prc_admin_revoke_role (
    p_target_user_id IN NUMBER,
    p_role_name      IN VARCHAR2
)
AUTHID DEFINER
IS
    v_role_id roles.role_id%TYPE;
BEGIN
    -- Check the person making the request.
    prc_require_session_role('ADMINISTRATOR');

    -- Find the requested role.
    BEGIN
        SELECT role_id
        INTO v_role_id
        FROM roles
        WHERE role_name = UPPER(TRIM(p_role_name));
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            RAISE_APPLICATION_ERROR(
                -20044,
                'Role does not exist.'
            );
    END;

    -- Revoke the target user's assignment.
    UPDATE user_role_assignments
    SET assignment_status = 'REVOKED',
        revoked_at = SYSTIMESTAMP
    WHERE user_id = p_target_user_id
      AND role_id = v_role_id;

    IF SQL%ROWCOUNT = 0 THEN
        RAISE_APPLICATION_ERROR(
            -20045,
            'User does not have this role assignment.'
        );
    END IF;
END prc_admin_revoke_role;
/

SHOW ERRORS PROCEDURE prc_admin_revoke_role