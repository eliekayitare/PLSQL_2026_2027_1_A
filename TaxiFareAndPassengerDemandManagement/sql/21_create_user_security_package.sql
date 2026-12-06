
-- ============================================================
-- TAXI FARE AND PASSENGER DEMAND MANAGEMENT SYSTEM
-- SCRIPT: 21_create_user_security_package.sql
-- PURPOSE: User accounts, role assignment and access checks
-- ============================================================

-- Create the user ID sequence only if it does not exist.

DECLARE
    v_count NUMBER;
BEGIN
    SELECT COUNT(*)
    INTO v_count
    FROM USER_SEQUENCES
    WHERE SEQUENCE_NAME = 'SEQ_USER_ACCOUNTS';

    IF v_count = 0 THEN
        EXECUTE IMMEDIATE
            'CREATE SEQUENCE SEQ_USER_ACCOUNTS ' ||
            'START WITH 1 INCREMENT BY 1 NOCACHE NOCYCLE';
    END IF;
END;
/

-- ============================================================
-- PACKAGE SPECIFICATION
-- ============================================================

CREATE OR REPLACE PACKAGE PKG_USER_SECURITY
AUTHID DEFINER
AS

    e_inactive_user EXCEPTION;
    PRAGMA EXCEPTION_INIT(e_inactive_user, -20031);

    e_access_denied EXCEPTION;
    PRAGMA EXCEPTION_INIT(e_access_denied, -20032);

    -- Create an account using an already-hashed password.
    PROCEDURE CREATE_USER (
        p_username IN VARCHAR2,
        p_password_hash IN VARCHAR2,
        p_full_name IN VARCHAR2,
        p_email IN VARCHAR2,
        p_user_id OUT NUMBER
    );

    PROCEDURE SET_ACCOUNT_STATUS (
        p_user_id IN NUMBER,
        p_status IN VARCHAR2
    );

    PROCEDURE ASSIGN_ROLE (
        p_user_id IN NUMBER,
        p_role_name IN VARCHAR2
    );

    PROCEDURE REVOKE_ROLE (
        p_user_id IN NUMBER,
        p_role_name IN VARCHAR2
    );

    FUNCTION IS_USER_ACTIVE (
        p_user_id IN NUMBER
    ) RETURN NUMBER;

    FUNCTION HAS_ACTIVE_ROLE (
        p_user_id IN NUMBER,
        p_role_name IN VARCHAR2
    ) RETURN NUMBER;

    PROCEDURE REQUIRE_ROLE (
        p_user_id IN NUMBER,
        p_role_name IN VARCHAR2
    );

END PKG_USER_SECURITY;
/

-- ============================================================
-- PACKAGE BODY
-- ============================================================

CREATE OR REPLACE PACKAGE BODY PKG_USER_SECURITY
AS

    -- Administrative changes are restricted to the
    -- TAXI_PROJECT database-owner connection at this stage.
    PROCEDURE REQUIRE_DB_OWNER
    IS
    BEGIN
        IF SYS_CONTEXT('USERENV', 'SESSION_USER')
           <> 'TAXI_PROJECT' THEN

            RAISE_APPLICATION_ERROR(
                -20035,
                'Administrative operation requires the ' ||
                'authorized database-owner connection.'
            );
        END IF;
    END REQUIRE_DB_OWNER;


    -- --------------------------------------------------------
    -- 1. CREATE USER
    -- --------------------------------------------------------

    PROCEDURE CREATE_USER (
        p_username IN VARCHAR2,
        p_password_hash IN VARCHAR2,
        p_full_name IN VARCHAR2,
        p_email IN VARCHAR2,
        p_user_id OUT NUMBER
    )
    IS
        v_username VARCHAR2(50);
        v_email VARCHAR2(150);
    BEGIN
        REQUIRE_DB_OWNER;

        v_username := LOWER(TRIM(p_username));
        v_email := LOWER(TRIM(p_email));

        IF v_username IS NULL
           OR LENGTH(v_username) < 3 THEN

            RAISE_APPLICATION_ERROR(
                -20040,
                'Username must contain at least 3 characters.'
            );
        END IF;

        IF TRIM(p_full_name) IS NULL THEN
            RAISE_APPLICATION_ERROR(
                -20040,
                'Full name is required.'
            );
        END IF;

        IF p_password_hash IS NULL
           OR LENGTH(TRIM(p_password_hash)) < 20 THEN

            RAISE_APPLICATION_ERROR(
                -20040,
                'A valid precomputed password hash is required.'
            );
        END IF;

        IF v_email IS NULL
           OR NOT REGEXP_LIKE(
               v_email,
               '^[[:alnum:]_.%+-]+@[[:alnum:].-]+\.[[:alpha:]]{2,}$'
           ) THEN

            RAISE_APPLICATION_ERROR(
                -20040,
                'Enter a valid email address.'
            );
        END IF;

        INSERT INTO USER_ACCOUNTS (
            USER_ID,
            USERNAME,
            PASSWORD_HASH,
            FULL_NAME,
            EMAIL,
            ACCOUNT_STATUS
        )
        VALUES (
            SEQ_USER_ACCOUNTS.NEXTVAL,
            v_username,
            p_password_hash,
            TRIM(p_full_name),
            v_email,
            'INACTIVE'
        )
        RETURNING USER_ID INTO p_user_id;

    EXCEPTION
        WHEN DUP_VAL_ON_INDEX THEN
            RAISE_APPLICATION_ERROR(
                -20041,
                'Username or email already exists.'
            );
    END CREATE_USER;


    -- --------------------------------------------------------
    -- 2. ACTIVATE OR DEACTIVATE AN ACCOUNT
    -- --------------------------------------------------------

    PROCEDURE SET_ACCOUNT_STATUS (
        p_user_id IN NUMBER,
        p_status IN VARCHAR2
    )
    IS
        v_status VARCHAR2(10);
    BEGIN
        REQUIRE_DB_OWNER;

        v_status := UPPER(TRIM(p_status));

        IF v_status IS NULL
           OR v_status NOT IN ('ACTIVE', 'INACTIVE') THEN

            RAISE_APPLICATION_ERROR(
                -20042,
                'Account status must be ACTIVE or INACTIVE.'
            );
        END IF;

        UPDATE USER_ACCOUNTS
        SET ACCOUNT_STATUS = v_status,
            UPDATED_AT = SYSTIMESTAMP
        WHERE USER_ID = p_user_id;

        IF SQL%ROWCOUNT = 0 THEN
            RAISE_APPLICATION_ERROR(
                -20043,
                'User account does not exist.'
            );
        END IF;
    END SET_ACCOUNT_STATUS;


    -- --------------------------------------------------------
    -- 3. ASSIGN A ROLE
    -- --------------------------------------------------------

    PROCEDURE ASSIGN_ROLE (
        p_user_id IN NUMBER,
        p_role_name IN VARCHAR2
    )
    IS
        v_user_count NUMBER;
        v_role_id NUMBER;
    BEGIN
        REQUIRE_DB_OWNER;

        SELECT COUNT(*)
        INTO v_user_count
        FROM USER_ACCOUNTS
        WHERE USER_ID = p_user_id;

        IF v_user_count = 0 THEN
            RAISE_APPLICATION_ERROR(
                -20043,
                'Cannot assign role: user does not exist.'
            );
        END IF;

        BEGIN
            SELECT ROLE_ID
            INTO v_role_id
            FROM ROLES
            WHERE ROLE_NAME = UPPER(TRIM(p_role_name))
              AND IS_ACTIVE = 'Y';

        EXCEPTION
            WHEN NO_DATA_FOUND THEN
                RAISE_APPLICATION_ERROR(
                    -20044,
                    'Role does not exist or is inactive.'
                );
        END;

        -- Reactivate an existing assignment if necessary.
        UPDATE USER_ROLE_ASSIGNMENTS
        SET ASSIGNMENT_STATUS = 'ACTIVE',
            REVOKED_AT = NULL,
            ASSIGNED_AT = SYSTIMESTAMP
        WHERE USER_ID = p_user_id
          AND ROLE_ID = v_role_id;

        -- Otherwise, create a new assignment.
        IF SQL%ROWCOUNT = 0 THEN
            INSERT INTO USER_ROLE_ASSIGNMENTS (
                USER_ID,
                ROLE_ID,
                ASSIGNMENT_STATUS
            )
            VALUES (
                p_user_id,
                v_role_id,
                'ACTIVE'
            );
        END IF;

    END ASSIGN_ROLE;


    -- --------------------------------------------------------
    -- 4. REVOKE A ROLE
    -- --------------------------------------------------------

    PROCEDURE REVOKE_ROLE (
        p_user_id IN NUMBER,
        p_role_name IN VARCHAR2
    )
    IS
        v_role_id NUMBER;
    BEGIN
        REQUIRE_DB_OWNER;

        BEGIN
            SELECT ROLE_ID
            INTO v_role_id
            FROM ROLES
            WHERE ROLE_NAME = UPPER(TRIM(p_role_name));

        EXCEPTION
            WHEN NO_DATA_FOUND THEN
                RAISE_APPLICATION_ERROR(
                    -20044,
                    'Role does not exist.'
                );
        END;

        UPDATE USER_ROLE_ASSIGNMENTS
        SET ASSIGNMENT_STATUS = 'REVOKED',
            REVOKED_AT = SYSTIMESTAMP
        WHERE USER_ID = p_user_id
          AND ROLE_ID = v_role_id;

        IF SQL%ROWCOUNT = 0 THEN
            RAISE_APPLICATION_ERROR(
                -20045,
                'User does not have this role assignment.'
            );
        END IF;

    END REVOKE_ROLE;


    -- --------------------------------------------------------
    -- 5. CHECK WHETHER AN ACCOUNT IS ACTIVE
    -- --------------------------------------------------------

    FUNCTION IS_USER_ACTIVE (
        p_user_id IN NUMBER
    )
    RETURN NUMBER
    IS
        v_count NUMBER;
    BEGIN
        SELECT COUNT(*)
        INTO v_count
        FROM USER_ACCOUNTS
        WHERE USER_ID = p_user_id
          AND ACCOUNT_STATUS = 'ACTIVE';

        IF v_count > 0 THEN
            RETURN 1;
        END IF;

        RETURN 0;
    END IS_USER_ACTIVE;


    -- --------------------------------------------------------
    -- 6. CHECK WHETHER A USER HAS AN ACTIVE ROLE
    -- --------------------------------------------------------

    FUNCTION HAS_ACTIVE_ROLE (
        p_user_id IN NUMBER,
        p_role_name IN VARCHAR2
    )
    RETURN NUMBER
    IS
        v_count NUMBER;
    BEGIN
        SELECT COUNT(*)
        INTO v_count
        FROM USER_ACCOUNTS u
        JOIN USER_ROLE_ASSIGNMENTS a
            ON u.USER_ID = a.USER_ID
        JOIN ROLES r
            ON a.ROLE_ID = r.ROLE_ID
        WHERE u.USER_ID = p_user_id
          AND u.ACCOUNT_STATUS = 'ACTIVE'
          AND a.ASSIGNMENT_STATUS = 'ACTIVE'
          AND r.IS_ACTIVE = 'Y'
          AND r.ROLE_NAME = UPPER(TRIM(p_role_name));

        IF v_count > 0 THEN
            RETURN 1;
        END IF;

        RETURN 0;
    END HAS_ACTIVE_ROLE;


    -- --------------------------------------------------------
    -- 7. REQUIRE A SPECIFIC ROLE
    -- --------------------------------------------------------

    PROCEDURE REQUIRE_ROLE (
        p_user_id IN NUMBER,
        p_role_name IN VARCHAR2
    )
    IS
    BEGIN
        IF IS_USER_ACTIVE(p_user_id) = 0 THEN
            RAISE_APPLICATION_ERROR(
                -20031,
                'Access denied: user is missing or inactive.'
            );
        END IF;

        IF HAS_ACTIVE_ROLE(p_user_id, p_role_name) = 0 THEN
            RAISE_APPLICATION_ERROR(
                -20032,
                'Access denied: required role '
                || UPPER(TRIM(p_role_name))
                || ' is not assigned or active.'
            );
        END IF;

    END REQUIRE_ROLE;

END PKG_USER_SECURITY;
/

-- ============================================================
-- COMPILATION VERIFICATION
-- ============================================================

SELECT
    OBJECT_NAME,
    OBJECT_TYPE,
    STATUS
FROM USER_OBJECTS
WHERE OBJECT_NAME = 'PKG_USER_SECURITY'
ORDER BY OBJECT_TYPE;

SELECT
    NAME,
    TYPE,
    LINE,
    TEXT
FROM USER_ERRORS
WHERE NAME = 'PKG_USER_SECURITY'
ORDER BY SEQUENCE;
