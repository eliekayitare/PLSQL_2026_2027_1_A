-- Register an EXISTING, dedicated Oracle login as an application user.
-- Oracle authenticates passwords. No password is sent to this package.
CREATE OR REPLACE PACKAGE pkg_admin_registration AUTHID DEFINER AS
    PROCEDURE register_user(p_oracle_username IN VARCHAR2, p_full_name IN VARCHAR2,
                            p_email IN VARCHAR2, p_role IN VARCHAR2,
                            p_user_id OUT NUMBER);
END pkg_admin_registration;
/
SHOW ERRORS PACKAGE pkg_admin_registration

CREATE OR REPLACE PACKAGE BODY pkg_admin_registration AS
    PROCEDURE register_user(p_oracle_username IN VARCHAR2, p_full_name IN VARCHAR2,
                            p_email IN VARCHAR2, p_role IN VARCHAR2,
                            p_user_id OUT NUMBER) IS
        v_actor NUMBER;
        v_oracle_id NUMBER;
        v_role_id NUMBER;
        v_count NUMBER;
        v_username VARCHAR2(128) := UPPER(TRIM(p_oracle_username));
        v_full_name VARCHAR2(100) := TRIM(p_full_name);
        v_email VARCHAR2(150) := LOWER(TRIM(p_email));
        v_role VARCHAR2(50) := UPPER(TRIM(p_role));
    BEGIN
        SELECT user_id INTO v_actor FROM taxi_login_map
        WHERE oracle_user_id = TO_NUMBER(SYS_CONTEXT('USERENV','SESSION_USERID'));
        pkg_user_security.require_role(v_actor, 'ADMINISTRATOR');
        SAVEPOINT website_user_registration;
        BEGIN
            IF NOT REGEXP_LIKE(v_username, '^[A-Z][A-Z0-9_]{2,29}$')
               OR v_username IN ('SYS', 'SYSTEM', 'TAXI_PROJECT') THEN
                RAISE_APPLICATION_ERROR(-20340, 'Enter a dedicated Oracle username (3–30 letters, digits or underscores).');
            END IF;
            IF v_full_name IS NULL OR v_email IS NULL OR NOT REGEXP_LIKE(v_email, '^[[:alnum:]_.%+-]+@[[:alnum:].-]+\.[[:alpha:]]{2,}$') THEN
                RAISE_APPLICATION_ERROR(-20341, 'Enter a name and valid email address.');
            END IF;
            IF v_role IS NULL OR v_role NOT IN ('ADMINISTRATOR','ANALYST','OPERATOR') THEN
                RAISE_APPLICATION_ERROR(-20342, 'Select an application role.');
            END IF;
            BEGIN
                SELECT user_id INTO v_oracle_id FROM all_users WHERE username = v_username;
            EXCEPTION WHEN NO_DATA_FOUND THEN
                RAISE_APPLICATION_ERROR(-20343, 'Oracle login does not exist; ask the database administrator to create it first.');
            END;
            SELECT COUNT(*) INTO v_count FROM taxi_login_map WHERE oracle_user_id = v_oracle_id;
            IF v_count <> 0 THEN
                RAISE_APPLICATION_ERROR(-20344, 'This Oracle login is already linked.');
            END IF;
            SELECT role_id INTO v_role_id FROM roles WHERE role_name = v_role AND is_active = 'Y';
            INSERT INTO user_accounts(user_id, username, password_hash, full_name, email, account_status)
            VALUES(seq_user_accounts.NEXTVAL, LOWER(v_username), 'ORACLE_AUTHENTICATION_ONLY_NO_APP_PASSWORD', v_full_name, v_email, 'ACTIVE')
            RETURNING user_id INTO p_user_id;
            INSERT INTO taxi_login_map(oracle_user_id,user_id) VALUES(v_oracle_id,p_user_id);
            INSERT INTO user_role_assignments(user_id,role_id,assigned_by_user_id,assignment_status)
            VALUES(p_user_id,v_role_id,v_actor,'ACTIVE');
            INSERT INTO audit_log(audit_id,user_id,db_username,action_type,table_name,record_id,new_values)
            VALUES(seq_audit_log.NEXTVAL,v_actor,SYS_CONTEXT('USERENV','SESSION_USER'),
                   'ACCOUNT_CREATED','USER_ACCOUNTS',TO_CHAR(p_user_id),TO_CLOB('ORACLE_USER=' || v_username || '; ROLE=' || v_role));
        EXCEPTION WHEN OTHERS THEN
            ROLLBACK TO website_user_registration;
            RAISE;
        END;
    EXCEPTION WHEN NO_DATA_FOUND THEN
        RAISE_APPLICATION_ERROR(-20345, 'Administrator mapping or active role was not found.');
    END;
END pkg_admin_registration;
/
SHOW ERRORS PACKAGE BODY pkg_admin_registration
