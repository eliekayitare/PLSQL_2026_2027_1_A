CREATE OR REPLACE PROCEDURE prc_admin_assign_role (
    p_target_user_id IN NUMBER,
    p_role_name      IN VARCHAR2
)
AUTHID DEFINER
IS
    v_user_count NUMBER;
    v_role_id    roles.role_id%TYPE;
BEGIN
    -- Check the person making the request.
    prc_require_session_role('ADMINISTRATOR');

    -- Check that the target account exists.
    SELECT COUNT(*)
    INTO v_user_count
    FROM user_accounts
    WHERE user_id = p_target_user_id;

    IF v_user_count = 0 THEN
        RAISE_APPLICATION_ERROR(
            -20043,
            'Cannot assign role: user does not exist.'
        );
    END IF;

    -- Find the requested active role.
    BEGIN
        SELECT role_id
        INTO v_role_id
        FROM roles
        WHERE role_name = UPPER(TRIM(p_role_name))
          AND is_active = 'Y';
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            RAISE_APPLICATION_ERROR(
                -20044,
                'Role does not exist or is inactive.'
            );
    END;

    -- Reactivate an existing assignment when there is one.
    UPDATE user_role_assignments
    SET assignment_status = 'ACTIVE',
        revoked_at = NULL,
        assigned_at = SYSTIMESTAMP
    WHERE user_id = p_target_user_id
      AND role_id = v_role_id;

    -- Otherwise, create the assignment.
    IF SQL%ROWCOUNT = 0 THEN
        INSERT INTO user_role_assignments (
            user_id,
            role_id,
            assignment_status
        )
        VALUES (
            p_target_user_id,
            v_role_id,
            'ACTIVE'
        );
    END IF;
END prc_admin_assign_role;
/

SHOW ERRORS PROCEDURE prc_admin_assign_role