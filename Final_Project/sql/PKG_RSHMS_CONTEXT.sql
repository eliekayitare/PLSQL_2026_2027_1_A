
-- =======================================================
-- RSHMS APPLICATION CONTEXT PACKAGE SPECIFICATION
-- =======================================================

CREATE OR REPLACE PACKAGE PKG_RSHMS_CONTEXT AS

    -- Set the authenticated user's session context
    PROCEDURE PR_SET_USER_CONTEXT(
        P_USER_ID IN NUMBER,
        P_MESSAGE OUT VARCHAR2
    );

    -- Clear the authenticated user's session context
    PROCEDURE PR_CLEAR_USER_CONTEXT(
        P_MESSAGE OUT VARCHAR2
    );

END PKG_RSHMS_CONTEXT;
/


-- =======================================================
-- RSHMS CONTEXT PACKAGE BODY
-- =======================================================

CREATE OR REPLACE PACKAGE BODY PKG_RSHMS_CONTEXT AS

    -- Set the authenticated user's context
    PROCEDURE PR_SET_USER_CONTEXT(
        P_USER_ID IN NUMBER,
        P_MESSAGE OUT VARCHAR2
    )
    IS
        V_USER_NAME USERS.FULL_NAME%TYPE;
        V_STATUS    USERS.STATUS%TYPE;
    BEGIN
        -- Clear any previously established context
        DBMS_SESSION.CLEAR_CONTEXT(
            'RSHMS_CONTEXT',
            NULL,
            NULL
        );

        -- Retrieve the user's official details
        SELECT FULL_NAME, STATUS
        INTO V_USER_NAME, V_STATUS
        FROM USERS
        WHERE ID = P_USER_ID;

        -- Ensure the account is active
        IF UPPER(TRIM(V_STATUS)) <> 'ACTIVE' THEN
            P_MESSAGE := 'User account is not active.';
            RETURN;
        END IF;

        -- Establish the user's session context
        DBMS_SESSION.SET_CONTEXT(
            'RSHMS_CONTEXT',
            'USER_ID',
            TO_CHAR(P_USER_ID)
        );

        DBMS_SESSION.SET_CONTEXT(
            'RSHMS_CONTEXT',
            'USER_NAME',
            V_USER_NAME
        );

        P_MESSAGE := 'User context established successfully.';

    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            P_MESSAGE := 'Invalid user ID.';

        WHEN OTHERS THEN
            DBMS_SESSION.CLEAR_CONTEXT(
                'RSHMS_CONTEXT',
                NULL,
                NULL
            );

            P_MESSAGE := 'Unable to establish user context: '
                         || SQLERRM;
    END PR_SET_USER_CONTEXT;


    -- Clear the authenticated user's context
    PROCEDURE PR_CLEAR_USER_CONTEXT(
        P_MESSAGE OUT VARCHAR2
    )
    IS
    BEGIN
        DBMS_SESSION.CLEAR_CONTEXT(
            'RSHMS_CONTEXT',
            NULL,
            NULL
        );

        P_MESSAGE := 'User context cleared successfully.';

    EXCEPTION
        WHEN OTHERS THEN
            P_MESSAGE := 'Unable to clear user context: '
                         || SQLERRM;
    END PR_CLEAR_USER_CONTEXT;

END PKG_RSHMS_CONTEXT;
/

