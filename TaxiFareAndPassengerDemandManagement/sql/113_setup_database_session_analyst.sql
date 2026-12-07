SET SERVEROUTPUT ON

DECLARE
    v_user_id       user_accounts.user_id%TYPE;
    v_password_field user_accounts.password_hash%TYPE;
    v_count         NUMBER;
BEGIN
    SAVEPOINT database_analyst_setup;

    IF SYS_CONTEXT('USERENV', 'SESSION_USER') <> 'TAXI_PROJECT' THEN
        RAISE_APPLICATION_ERROR(
            -20084,
            'Run this setup using the TAXI_PROJECT connection.'
        );
    END IF;

    -- Stop if this local account name already exists.
    SELECT COUNT(*)
    INTO v_count
    FROM user_accounts
    WHERE username = 'database_session_analyst';

    IF v_count <> 0 THEN
        RAISE_APPLICATION_ERROR(
            -20085,
            'The database-session Analyst account already exists.'
        );
    END IF;

    -- Stop if this Oracle session already has an application mapping.
    SELECT COUNT(*)
    INTO v_count
    FROM taxi_login_map
    WHERE oracle_user_id =
          TO_NUMBER(SYS_CONTEXT('USERENV', 'SESSION_USERID'));

    IF v_count <> 0 THEN
        RAISE_APPLICATION_ERROR(
            -20086,
            'This Oracle login already has an application mapping.'
        );
    END IF;

    -- This marker identifies a local-session account.
    -- It is not a password for signing in to the future website.
    SELECT 'LOCAL_SESSION_ONLY$' ||
           RAWTOHEX(
               STANDARD_HASH(
                   RAWTOHEX(SYS_GUID()) || RAWTOHEX(SYS_GUID()),
                   'SHA256'
               )
           )
    INTO v_password_field
    FROM dual;

    pkg_user_security.create_user(
        'database_session_analyst',
        v_password_field,
        'TAXI_PROJECT Database Session Analyst',
        'database.session.analyst@example.invalid',
        v_user_id
    );

    pkg_user_security.assign_role(v_user_id, 'ANALYST');
    pkg_user_security.set_account_status(v_user_id, 'ACTIVE');

    INSERT INTO taxi_login_map (oracle_user_id, user_id)
    VALUES (
        TO_NUMBER(SYS_CONTEXT('USERENV', 'SESSION_USERID')),
        v_user_id
    );

    COMMIT;

    DBMS_OUTPUT.PUT_LINE(
        'PASS - TAXI_PROJECT linked to an active database-session Analyst'
    );
    DBMS_OUTPUT.PUT_LINE('Application user ID: ' || v_user_id);
EXCEPTION
    WHEN OTHERS THEN
        ROLLBACK TO database_analyst_setup;
        RAISE;
END;
/