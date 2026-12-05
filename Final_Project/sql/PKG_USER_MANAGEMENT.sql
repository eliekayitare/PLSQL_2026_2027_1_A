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

    -- Retrieves the details of a user using their ID.
    PROCEDURE PR_GET_USER_DETAILS(
        P_EMAIL   IN VARCHAR2,
        P_ID      OUT NUMBER,
        P_NAME    OUT VARCHAR2,
        P_ROLE    OUT VARCHAR2,
        P_STATUS  OUT VARCHAR2
    );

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


    -- Retrieves the details of a user using their ID.
    PROCEDURE PR_GET_USER_DETAILS(
        P_EMAIL      IN  VARCHAR2,
        P_ID      OUT NUMBER,
        P_NAME    OUT VARCHAR2,
        P_ROLE    OUT VARCHAR2,
        P_STATUS  OUT VARCHAR2
     )
     AS
        V_ID      NUMBER;
        V_NAME    VARCHAR2(50);
        V_ROLE    VARCHAR2(15);
        V_STATUS  VARCHAR2(10);
    BEGIN
        SELECT ID,
            FULL_NAME,
            ROLE,
            STATUS
        INTO
            V_ID,
            V_NAME,
            V_ROLE,
            V_STATUS
        FROM USERS
        WHERE EMAIL = P_EMAIL;

        --ASSIGN THE VALUE TO OUT PARAMTERS
        P_ID     :=V_ID;
        P_NAME   := V_NAME;
        P_ROLE   := V_ROLE;
        P_STATUS := V_STATUS;

    END PR_GET_USER_DETAILS;
    
END PKG_USER_MANAGEMENT;
/