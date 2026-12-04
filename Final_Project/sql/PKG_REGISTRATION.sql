-- =======================================================
-- RSHMS REGISTRATION PACKAGE SPECFICATION
-- =======================================================

CREATE OR REPLACE PACKAGE PKG_REGISTRATION AS

    -- Registers a new staff member after verifying administrator access.
    PROCEDURE PR_REGISTER_STAFF(
        p_admin_id IN NUMBER,
        p_name IN VARCHAR2,
        p_email IN VARCHAR2,
        p_password IN VARCHAR2,
        p_role IN VARCHAR2,
        p_message OUT VARCHAR2
    );

END PKG_REGISTRATION;
/

-- =======================================================
-- RSHMS REGISTRATION PACKAGE BODY SPECFICATION
-- =======================================================

CREATE OR REPLACE PACKAGE BODY PKG_REGISTRATION AS

-- Registers a new staff member after verifying administrator access.
    PROCEDURE PR_REGISTER_STAFF(
        p_admin_id IN NUMBER,
        p_name IN VARCHAR2,
        p_email IN VARCHAR2,
        p_password IN VARCHAR2,
        p_role IN VARCHAR2,
        p_message OUT VARCHAR2
    ) AS
        v_result VARCHAR2(100);
    
    BEGIN
        v_result := PKG_USER_MANAGEMENT.FN_IS_ACTIVE_ADMIN(p_admin_id);

        IF v_result = 'OK' THEN

            INSERT INTO users(full_name, email, password, role)
            VALUES(p_name, p_email, p_password, p_role);

            p_message := 'New staff saved successfully!';

        ELSE
            p_message := v_result;
        END IF;
    END PR_REGISTER_STAFF;

END PKG_REGISTRATION;
/