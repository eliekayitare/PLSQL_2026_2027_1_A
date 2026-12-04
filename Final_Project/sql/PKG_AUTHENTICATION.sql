-- =======================================================
-- RSHMS AUTHENTICATION PACKAGE SPECIFICATION
-- =======================================================

CREATE OR REPLACE PACKAGE PKG_AUTHENTICATION AS

    -- Checks whether a user's email exists.
    FUNCTION FN_CHECK_EMAIL(
        P_EMAIL IN VARCHAR2
    ) RETURN VARCHAR2;

    -- Retrieves the hashed password of an existing user.
    FUNCTION FN_GET_HASHED_PASSWORD(
        P_EMAIL IN VARCHAR2
    ) RETURN VARCHAR2;

END PKG_AUTHENTICATION;
/

-- =======================================================
-- RSHMS AUTHENTICATION PACKAGE BODY
-- =======================================================

CREATE OR REPLACE PACKAGE BODY PKG_AUTHENTICATION AS

    -- Checks whether a user's email exists.
    FUNCTION FN_CHECK_EMAIL(
        P_EMAIL IN VARCHAR2
    ) RETURN VARCHAR2
    AS
        V_COUNT NUMBER;
    BEGIN
        SELECT COUNT(*)
        INTO V_COUNT
        FROM USERS
        WHERE EMAIL = P_EMAIL;

        IF V_COUNT > 0 THEN
            RETURN 'ok';
        ELSE
            RETURN 'User not found';
        END IF;

    END FN_CHECK_EMAIL;


    -- Retrieves the hashed password of an existing user.
    FUNCTION FN_GET_HASHED_PASSWORD(
        P_EMAIL IN VARCHAR2
    ) RETURN VARCHAR2
    AS
        V_MESSAGE VARCHAR2(100);
        V_HASHED_PASSWORD VARCHAR2(250);
    BEGIN
        V_MESSAGE := FN_CHECK_EMAIL(P_EMAIL);

        IF V_MESSAGE != 'ok' THEN
            RETURN NULL;
        END IF;

        SELECT PASSWORD
        INTO V_HASHED_PASSWORD
        FROM USERS
        WHERE EMAIL = P_EMAIL;

        RETURN V_HASHED_PASSWORD;

    END FN_GET_HASHED_PASSWORD;

END PKG_AUTHENTICATION;
/