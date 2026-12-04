-- =======================================================
-- RSHMS USER MANAGEMENT PACKAGE SPECFICATION
-- =======================================================

CREATE OR REPLACE PACKAGE PKG_USER_MANAGEMENT AS
    -- IS ACTIVE ADMIN
    FUNCTION FN_IS_ACTIVE_ADMIN(
        p_id IN NUMBER
    ) RETURN VARCHAR2;

    --IS ACTIVE DATA ANALYST
    FUNCTION FN_IS_ACTIVE_ANALYST(
        p_id IN NUMBER
    ) RETURN VARCHAR2;

    -- IS ACTIVE USER
    FUNCTION FN_IS_ACTIVE_USER(
        p_id IN NUMBER
    ) RETURN VARCHAR2;

END PKG_USER_MANAGEMENT;
/


-- =======================================================
-- RSHMS USER MANAGEMENT PACKAGE BODY
-- =======================================================

CREATE OR REPLACE PACKAGE BODY PKG_USER_MANAGEMENT AS

    -- IS ACTIVE USER
    FUNCTION FN_IS_ACTIVE_USER(
        p_id IN NUMBER
    ) RETURN VARCHAR2
    AS
        v_status VARCHAR2(10);
    BEGIN
        SELECT status
        INTO v_status
        FROM users
        WHERE id = p_id;

        IF v_status = 'ACTIVE' THEN
            RETURN 'OK';
        ELSE
            RETURN 'Process failed: Your account is inactive.';
        END IF;

    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            RETURN 'User not found';

        WHEN OTHERS THEN
            RETURN 'Unexpected error checking user status';
    END FN_IS_ACTIVE_USER;


    --IS ACTIVE ADMIN?
    FUNCTION FN_IS_ACTIVE_ADMIN(
        p_id IN NUMBER
    ) RETURN VARCHAR2
    AS
        v_role VARCHAR2(15);
        v_result VARCHAR2(100);
    BEGIN
        v_result := FN_IS_ACTIVE_USER(p_id);

        IF v_result <> 'OK' THEN
            RETURN v_result;
        END IF;

        SELECT role
        INTO v_role
        FROM users
        WHERE id = p_id;

        IF v_role = 'ADMIN' THEN
            RETURN 'OK';
        ELSE
            RETURN 'Registration is for admin users only';
        END IF;

    EXCEPTION
        WHEN OTHERS THEN
            RETURN 'Unexpected error checking administrator';
    END FN_IS_ACTIVE_ADMIN;

    -- IS ACTIVE DATA ANALYST?
    FUNCTION FN_IS_ACTIVE_ANALYST(
        p_id IN NUMBER
    ) RETURN VARCHAR2
    AS
        v_role VARCHAR2(15);
        v_result VARCHAR2(100);
    BEGIN
        v_result := FN_IS_ACTIVE_USER(p_id);

        IF v_result <> 'OK' THEN
            RETURN v_result;
        END IF;

        SELECT role
        INTO v_role
        FROM users
        WHERE id = p_id;

        IF v_role = 'ANALYST' THEN
            RETURN 'OK';
        ELSE
            RETURN 'This operation is restricted to analyst users';
        END IF;

    EXCEPTION
        WHEN OTHERS THEN
            RETURN 'Unexpected error checking analyst';
    END FN_IS_ACTIVE_ANALYST;

END PKG_USER_MANAGEMENT;
/