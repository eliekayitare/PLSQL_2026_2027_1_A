-- ==========================================================
-- 07_sql_developer_interface.sql : Seller Review Console
-- ==========================================================

SET SERVEROUTPUT ON SIZE UNLIMITED

MERGE INTO role_permissions p
USING (
    SELECT role_id, 'LIST_OPEN_REVIEW_FLAGS' AS action_code
    FROM roles
    WHERE role_name IN ('PLATFORM_ADMIN', 'LOGISTIC_OFFICER')
) src
ON (p.role_id = src.role_id AND p.action_code = src.action_code)
WHEN NOT MATCHED THEN
    INSERT (role_id, action_code)
    VALUES (src.role_id, src.action_code);

COMMIT;

CREATE OR REPLACE PACKAGE pkg_review_console AUTHID DEFINER AS
    PROCEDURE list_open_flags(
        p_username IN app_users.username%TYPE,
        p_limit    IN PLS_INTEGER DEFAULT 10
    );

    PROCEDURE clear_flag(
        p_username IN app_users.username%TYPE,
        p_flag_id  IN seller_review_flags.flag_id%TYPE
    );

    PROCEDURE suspend_seller(
        p_username IN app_users.username%TYPE,
        p_flag_id  IN seller_review_flags.flag_id%TYPE
    );
END pkg_review_console;
/

CREATE OR REPLACE PACKAGE BODY pkg_review_console AS
    FUNCTION authorized_user(
        p_username    IN app_users.username%TYPE,
        p_action_code IN role_permissions.action_code%TYPE
    ) RETURN app_users.user_id%TYPE IS
        l_user_id      app_users.user_id%TYPE;
        l_status       app_users.status%TYPE;
        l_role_id      app_users.role_id%TYPE;
        l_allowed      NUMBER;
        l_session_user VARCHAR2(128) := SYS_CONTEXT('USERENV', 'SESSION_USER');
    BEGIN
        -- SHOP_USER is the schema owner running the classroom demo.
        -- Other Oracle logins can act only as their mapped application username.
        IF l_session_user <> 'SHOP_USER'
           AND (p_username IS NULL OR LOWER(l_session_user) <> p_username) THEN
            RAISE_APPLICATION_ERROR(-20060, 'Use your own application username.');
        END IF;

        BEGIN
            SELECT user_id, status, role_id
            INTO l_user_id, l_status, l_role_id
            FROM app_users
            WHERE username = p_username;
        EXCEPTION
            WHEN NO_DATA_FOUND THEN
                RAISE_APPLICATION_ERROR(-20040, 'Application user was not found.');
        END;

        IF l_status <> 'ACTIVE' THEN
            RAISE_APPLICATION_ERROR(-20041, 'Application user is inactive.');
        END IF;

        SELECT COUNT(*)
        INTO l_allowed
        FROM role_permissions
        WHERE role_id = l_role_id
          AND action_code = p_action_code;

        IF l_allowed = 0 THEN
            RAISE_APPLICATION_ERROR(-20042, 'Role does not allow ' || p_action_code || '.');
        END IF;

        RETURN l_user_id;
    END authorized_user;

    PROCEDURE list_open_flags(
        p_username IN app_users.username%TYPE,
        p_limit    IN PLS_INTEGER
    ) IS
        l_user_id app_users.user_id%TYPE;
        l_shown   PLS_INTEGER := 0;
    BEGIN
        l_user_id := authorized_user(p_username, 'LIST_OPEN_REVIEW_FLAGS');

        IF p_limit IS NULL OR p_limit < 1 OR p_limit > 100 THEN
            RAISE_APPLICATION_ERROR(-20061, 'Choose a row limit between 1 and 100.');
        END IF;

        DBMS_OUTPUT.PUT_LINE('Open review flags');
        DBMS_OUTPUT.PUT_LINE('Flag ID | Seller ID | On-time orders / Total | On-time rate');

        FOR r IN (
            SELECT f.flag_id, f.seller_id, f.on_time_orders,
                   f.total_orders, f.on_time_rate
            FROM seller_review_flags f
            JOIN sellers s ON s.seller_id = f.seller_id
            WHERE f.flag_status = 'OPEN'
              AND s.account_status = 'ACTIVE'
            ORDER BY f.on_time_rate, f.total_orders DESC, f.flag_id
            FETCH FIRST p_limit ROWS ONLY
        ) LOOP
            DBMS_OUTPUT.PUT_LINE(
                r.flag_id || ' | ' || r.seller_id || ' | '
                || r.on_time_orders || ' / ' || r.total_orders || ' | '
                || TO_CHAR(r.on_time_rate, 'FM990D00') || '%'
            );
            l_shown := l_shown + 1;
        END LOOP;

        DBMS_OUTPUT.PUT_LINE('Rows shown: ' || l_shown);
    END list_open_flags;

    PROCEDURE clear_flag(
        p_username IN app_users.username%TYPE,
        p_flag_id  IN seller_review_flags.flag_id%TYPE
    ) IS
        l_user_id app_users.user_id%TYPE;
    BEGIN
        l_user_id := authorized_user(p_username, 'CLEAR_REVIEW_FLAG');
        clear_seller_review_flag(l_user_id, p_flag_id);
        DBMS_OUTPUT.PUT_LINE('Review flag ' || p_flag_id || ' cleared.');
    END clear_flag;

    PROCEDURE suspend_seller(
        p_username IN app_users.username%TYPE,
        p_flag_id  IN seller_review_flags.flag_id%TYPE
    ) IS
        l_user_id app_users.user_id%TYPE;
    BEGIN
        l_user_id := authorized_user(p_username, 'SUSPEND_SELLER');
        suspend_seller_after_review(l_user_id, p_flag_id);
        DBMS_OUTPUT.PUT_LINE('Seller suspended for review flag ' || p_flag_id || '.');
    END suspend_seller;
END pkg_review_console;
/

SHOW ERRORS PACKAGE pkg_review_console
SHOW ERRORS PACKAGE BODY pkg_review_console

PROMPT === 7.1 Active admin can list open flags ===

BEGIN
    pkg_review_console.list_open_flags('demo_admin', 5);
END;
/

PROMPT === 7.2 Marketplace seller cannot list open flags ===

BEGIN
    pkg_review_console.list_open_flags('demo_seller', 5);
    RAISE_APPLICATION_ERROR(-20062, 'Test failed: marketplace seller was allowed.');
EXCEPTION
    WHEN OTHERS THEN
        IF SQLCODE <> -20042 THEN
            RAISE;
        END IF;
        DBMS_OUTPUT.PUT_LINE('PASS: ' || SQLERRM);
END;
/