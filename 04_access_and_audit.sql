-- ==========================================================
-- 04_access_and_audit.sql : Role Checks and Audit History
-- ==========================================================

SET LONG 20000
SET LONGCHUNKSIZE 20000
SET LINESIZE 180
SET PAGESIZE 100

PROMPT === 4.1 Access and audit table definitions ===

SELECT DBMS_METADATA.GET_DDL('TABLE', 'APP_USERS', USER) AS table_ddl
FROM dual;

SELECT DBMS_METADATA.GET_DDL('TABLE', 'ROLES', USER) AS table_ddl
FROM dual;

SELECT DBMS_METADATA.GET_DDL('TABLE', 'ROLE_PERMISSIONS', USER) AS table_ddl
FROM dual;

SELECT DBMS_METADATA.GET_DDL('TABLE', 'AUDIT_LOG', USER) AS table_ddl
FROM dual;

PROMPT === 4.2 Existing roles and permissions ===

SELECT * FROM roles;
SELECT * FROM role_permissions;

PROMPT === 4.3 Application user count ===

SELECT COUNT(*) AS app_user_count
FROM app_users;
-- ==========================================================
-- 04_access_and_audit.sql : 4.4 Review Permission and Audit
-- ==========================================================

SET SERVEROUTPUT ON

MERGE INTO roles r
USING (
    SELECT 'PLATFORM_ADMIN' AS role_name FROM dual
    UNION ALL SELECT 'LOGISTIC_OFFICER' FROM dual
    UNION ALL SELECT 'MARKETPLACE_SELLER' FROM dual
    UNION ALL SELECT 'CUSTOMER' FROM dual
) src
ON (r.role_name = src.role_name)
WHEN NOT MATCHED THEN
    INSERT (role_name) VALUES (src.role_name);

MERGE INTO role_permissions p
USING (
    SELECT role_id, 'CLEAR_REVIEW_FLAG' AS action_code
    FROM roles
    WHERE role_name = 'PLATFORM_ADMIN'
) src
ON (p.role_id = src.role_id AND p.action_code = src.action_code)
WHEN NOT MATCHED THEN
    INSERT (role_id, action_code)
    VALUES (src.role_id, src.action_code);

MERGE INTO app_users u
USING (
    SELECT 'demo_admin' AS username, 'Demo Admin' AS full_name,
           role_id, 'ACTIVE' AS status
    FROM roles WHERE role_name = 'PLATFORM_ADMIN'
    UNION ALL
    SELECT 'demo_inactive_admin', 'Demo Inactive Admin', role_id, 'INACTIVE'
    FROM roles WHERE role_name = 'PLATFORM_ADMIN'
    UNION ALL
    SELECT 'demo_seller', 'Demo Seller', role_id, 'ACTIVE'
    FROM roles WHERE role_name = 'MARKETPLACE_SELLER'
) src
ON (u.username = src.username)
WHEN NOT MATCHED THEN
    INSERT (username, full_name, role_id, status)
    VALUES (src.username, src.full_name, src.role_id, src.status);

COMMIT;

CREATE OR REPLACE PROCEDURE clear_seller_review_flag (
    p_user_id IN app_users.user_id%TYPE,
    p_flag_id IN seller_review_flags.flag_id%TYPE
) AS
    l_username    app_users.username%TYPE;
    l_user_status app_users.status%TYPE;
    l_role_id     app_users.role_id%TYPE;
    l_allowed     NUMBER;
BEGIN
    SAVEPOINT clear_review_start;

    BEGIN
        SELECT username, status, role_id
        INTO l_username, l_user_status, l_role_id
        FROM app_users
        WHERE user_id = p_user_id;
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            RAISE_APPLICATION_ERROR(-20040, 'Application user was not found.');
    END;

    IF l_user_status <> 'ACTIVE' THEN
        RAISE_APPLICATION_ERROR(-20041, 'Application user is inactive.');
    END IF;

    SELECT COUNT(*)
    INTO l_allowed
    FROM role_permissions
    WHERE role_id = l_role_id
      AND action_code = 'CLEAR_REVIEW_FLAG';

    IF l_allowed = 0 THEN
        RAISE_APPLICATION_ERROR(-20042, 'Role cannot clear seller review flags.');
    END IF;

    UPDATE seller_review_flags
    SET flag_status = 'CLEARED',
        resolved_by = l_username,
        resolved_at = SYSTIMESTAMP
    WHERE flag_id = p_flag_id
      AND flag_status = 'OPEN';

    IF SQL%ROWCOUNT = 0 THEN
        RAISE_APPLICATION_ERROR(-20043, 'No open review flag with that ID.');
    END IF;

    INSERT INTO audit_log (
        changed_by, action, table_name, record_id, old_value, new_value
    ) VALUES (
        l_username, 'CLEAR_REVIEW_FLAG', 'SELLER_REVIEW_FLAGS',
        TO_CHAR(p_flag_id), 'OPEN', 'CLEARED'
    );
EXCEPTION
    WHEN OTHERS THEN
        ROLLBACK TO clear_review_start;
        RAISE;
END clear_seller_review_flag;
/

SHOW ERRORS PROCEDURE clear_seller_review_flag

PROMPT === Test permitted, inactive, and unauthorized users ===

DECLARE
    l_admin_id    app_users.user_id%TYPE;
    l_inactive_id app_users.user_id%TYPE;
    l_seller_id   app_users.user_id%TYPE;
    l_flag_id     seller_review_flags.flag_id%TYPE;
    l_audit_count NUMBER;

    PROCEDURE expect_error(
        p_user_id       IN NUMBER,
        p_expected_code IN NUMBER
    ) IS
    BEGIN
        clear_seller_review_flag(p_user_id, l_flag_id);
        RAISE_APPLICATION_ERROR(-20044, 'Expected the action to be blocked.');
    EXCEPTION
        WHEN OTHERS THEN
            IF SQLCODE <> p_expected_code THEN
                RAISE;
            END IF;
            DBMS_OUTPUT.PUT_LINE('PASS: ' || SQLERRM);
    END expect_error;
BEGIN
    SAVEPOINT review_demo_start;

    SELECT user_id INTO l_admin_id
    FROM app_users WHERE username = 'demo_admin';

    SELECT user_id INTO l_inactive_id
    FROM app_users WHERE username = 'demo_inactive_admin';

    SELECT user_id INTO l_seller_id
    FROM app_users WHERE username = 'demo_seller';

    SELECT MIN(flag_id) INTO l_flag_id
    FROM seller_review_flags WHERE flag_status = 'OPEN';

    IF l_flag_id IS NULL THEN
        RAISE_APPLICATION_ERROR(-20045, 'An open review flag is needed for the test.');
    END IF;

    expect_error(l_inactive_id, -20041);
    expect_error(l_seller_id, -20042);

    clear_seller_review_flag(l_admin_id, l_flag_id);

    SELECT COUNT(*)
    INTO l_audit_count
    FROM seller_review_flags f
    JOIN audit_log a
      ON a.record_id = TO_CHAR(f.flag_id)
     AND a.table_name = 'SELLER_REVIEW_FLAGS'
    WHERE f.flag_id = l_flag_id
      AND f.flag_status = 'CLEARED'
      AND f.resolved_by = 'demo_admin'
      AND a.changed_by = 'demo_admin'
      AND a.action = 'CLEAR_REVIEW_FLAG'
      AND a.old_value = 'OPEN'
      AND a.new_value = 'CLEARED';

    IF l_audit_count = 0 THEN
        RAISE_APPLICATION_ERROR(-20046, 'Expected a cleared flag and an audit entry.');
    END IF;

    DBMS_OUTPUT.PUT_LINE('PASS: Active admin cleared the flag and created an audit entry.');
    ROLLBACK TO review_demo_start;
    DBMS_OUTPUT.PUT_LINE('Test changes rolled back.');
EXCEPTION
    WHEN OTHERS THEN
        ROLLBACK TO review_demo_start;
        RAISE;
END;
/

-- ==========================================================
-- 04_access_and_audit.sql : 4.5 Check Seller Account Statuses
-- ==========================================================

SET LINESIZE 180
COLUMN search_condition_vc FORMAT A100

SELECT constraint_name, search_condition_vc
FROM user_constraints
WHERE table_name = 'SELLERS'
  AND constraint_type = 'C'
  AND UPPER(search_condition_vc) LIKE '%ACCOUNT_STATUS%'
ORDER BY constraint_name;

SELECT account_status, COUNT(*) AS seller_count
FROM sellers
GROUP BY account_status
ORDER BY account_status;

SELECT flag_status, COUNT(*) AS flag_count
FROM seller_review_flags
GROUP BY flag_status
ORDER BY flag_status;
-- ==========================================================
-- 04_access_and_audit.sql : 4.6 Suspend a Seller After Review
-- ==========================================================

SET SERVEROUTPUT ON

MERGE INTO role_permissions p
USING (
    SELECT role_id, 'SUSPEND_SELLER' AS action_code
    FROM roles
    WHERE role_name = 'PLATFORM_ADMIN'
) src
ON (p.role_id = src.role_id AND p.action_code = src.action_code)
WHEN NOT MATCHED THEN
    INSERT (role_id, action_code)
    VALUES (src.role_id, src.action_code);

COMMIT;

CREATE OR REPLACE PROCEDURE suspend_seller_after_review (
    p_user_id IN app_users.user_id%TYPE,
    p_flag_id IN seller_review_flags.flag_id%TYPE
) AS
    l_username   app_users.username%TYPE;
    l_status     app_users.status%TYPE;
    l_role_id    app_users.role_id%TYPE;
    l_allowed    NUMBER;
    l_seller_id  sellers.seller_id%TYPE;
    l_old_status sellers.account_status%TYPE;
BEGIN
    SAVEPOINT suspend_review_start;

    BEGIN
        SELECT username, status, role_id
        INTO l_username, l_status, l_role_id
        FROM app_users
        WHERE user_id = p_user_id;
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
      AND action_code = 'SUSPEND_SELLER';

    IF l_allowed = 0 THEN
        RAISE_APPLICATION_ERROR(-20042, 'Role cannot suspend sellers.');
    END IF;

    UPDATE seller_review_flags
    SET flag_status = 'SUSPENDED',
        resolved_by = l_username,
        resolved_at = SYSTIMESTAMP
    WHERE flag_id = p_flag_id
      AND flag_status = 'OPEN'
    RETURNING seller_id INTO l_seller_id;

    IF SQL%ROWCOUNT = 0 THEN
        RAISE_APPLICATION_ERROR(-20043, 'No open review flag with that ID.');
    END IF;

    SELECT account_status
    INTO l_old_status
    FROM sellers
    WHERE seller_id = l_seller_id
    FOR UPDATE;

    IF l_old_status = 'SUSPENDED' THEN
        RAISE_APPLICATION_ERROR(-20046, 'Seller account is already suspended.');
    END IF;

    UPDATE sellers
    SET account_status = 'SUSPENDED'
    WHERE seller_id = l_seller_id;

    INSERT INTO audit_log (
        changed_by, action, table_name, record_id, old_value, new_value
    ) VALUES (
        l_username, 'SUSPEND_SELLER', 'SELLER_REVIEW_FLAGS',
        TO_CHAR(p_flag_id), 'OPEN', 'SUSPENDED'
    );

    INSERT INTO audit_log (
        changed_by, action, table_name, record_id, old_value, new_value
    ) VALUES (
        l_username, 'SUSPEND_SELLER', 'SELLERS',
        l_seller_id, l_old_status, 'SUSPENDED'
    );
EXCEPTION
    WHEN OTHERS THEN
        ROLLBACK TO suspend_review_start;
        RAISE;
END suspend_seller_after_review;
/

SHOW ERRORS PROCEDURE suspend_seller_after_review

PROMPT === Test suspension and both audit entries ===

DECLARE
    l_admin_id     app_users.user_id%TYPE;
    l_flag_id      seller_review_flags.flag_id%TYPE;
    l_seller_id    sellers.seller_id%TYPE;
    l_flag_status  seller_review_flags.flag_status%TYPE;
    l_seller_state sellers.account_status%TYPE;
    l_audit_count  NUMBER;
    l_last_audit   NUMBER;
BEGIN
    SAVEPOINT suspend_demo_start;

    SELECT user_id INTO l_admin_id
    FROM app_users WHERE username = 'demo_admin';

    SELECT MIN(f.flag_id) INTO l_flag_id
    FROM seller_review_flags f
    JOIN sellers s ON s.seller_id = f.seller_id
    WHERE f.flag_status = 'OPEN'
      AND s.account_status = 'ACTIVE';

    IF l_flag_id IS NULL THEN
        RAISE_APPLICATION_ERROR(-20047, 'Test needs an open flag for an active seller.');
    END IF;

    SELECT NVL(MAX(audit_id), 0) INTO l_last_audit FROM audit_log;

    suspend_seller_after_review(l_admin_id, l_flag_id);

    SELECT f.flag_status, f.seller_id, s.account_status
    INTO l_flag_status, l_seller_id, l_seller_state
    FROM seller_review_flags f
    JOIN sellers s ON s.seller_id = f.seller_id
    WHERE f.flag_id = l_flag_id;

    SELECT COUNT(DISTINCT table_name)
    INTO l_audit_count
    FROM audit_log
    WHERE audit_id > l_last_audit
      AND action = 'SUSPEND_SELLER'
      AND changed_by = 'demo_admin'
      AND new_value = 'SUSPENDED'
      AND (
          (table_name = 'SELLER_REVIEW_FLAGS'
           AND record_id = TO_CHAR(l_flag_id) AND old_value = 'OPEN')
          OR
          (table_name = 'SELLERS'
           AND record_id = l_seller_id AND old_value = 'ACTIVE')
      );

    IF l_flag_status <> 'SUSPENDED'
       OR l_seller_state <> 'SUSPENDED'
       OR l_audit_count <> 2 THEN
        RAISE_APPLICATION_ERROR(-20048, 'Suspension or audit verification failed.');
    END IF;

    DBMS_OUTPUT.PUT_LINE('PASS: Seller and flag suspended, both changes audited.');
    ROLLBACK TO suspend_demo_start;
    DBMS_OUTPUT.PUT_LINE('Test changes rolled back.');
EXCEPTION
    WHEN OTHERS THEN
        ROLLBACK TO suspend_demo_start;
        RAISE;
END;
/
-- ==========================================================
-- 04_access_and_audit.sql : 4.7 Require a Delivery Timestamp
-- ==========================================================

SET SERVEROUTPUT ON

CREATE OR REPLACE TRIGGER trg_order_delivered_date
BEFORE INSERT OR UPDATE OF order_status, order_delivered_customer_date
ON orders
FOR EACH ROW
BEGIN
    IF :NEW.order_status = 'delivered'
       AND :NEW.order_delivered_customer_date IS NULL THEN
        RAISE_APPLICATION_ERROR(
            -20051, 'A delivered order requires an actual delivery timestamp.'
        );
    END IF;
END;
/

SHOW ERRORS TRIGGER trg_order_delivered_date

PROMPT === Test that the trigger blocks an invalid update ===

DECLARE
    l_order_id orders.order_id%TYPE;
BEGIN
    SAVEPOINT delivered_date_demo;

    SELECT MIN(order_id)
    INTO l_order_id
    FROM orders
    WHERE order_status = 'delivered'
      AND order_delivered_customer_date IS NOT NULL;

    IF l_order_id IS NULL THEN
        RAISE_APPLICATION_ERROR(-20052, 'Test needs a delivered order.');
    END IF;

    UPDATE orders
    SET order_delivered_customer_date = NULL
    WHERE order_id = l_order_id;

    RAISE_APPLICATION_ERROR(-20053, 'Trigger test failed: update was accepted.');
EXCEPTION
    WHEN OTHERS THEN
        ROLLBACK TO delivered_date_demo;

        IF SQLCODE <> -20051 THEN
            RAISE;
        END IF;

        DBMS_OUTPUT.PUT_LINE(
            'PASS: Trigger blocked a delivered order with no timestamp.'
        );
END;
/

-- ==========================================================
-- 04_access_and_audit.sql : 4.8 Business Rule Triggers
-- ==========================================================

SET SERVEROUTPUT ON

CREATE OR REPLACE TRIGGER trg_breach_delay_days
BEFORE INSERT OR UPDATE OF estimated_delivery_date, actual_delivery_date, delay_days
ON delivery_sla_breaches
FOR EACH ROW
BEGIN
    :NEW.delay_days := pkg_delivery_rules.delay_days(
        :NEW.actual_delivery_date,
        :NEW.estimated_delivery_date
    );

    IF :NEW.delay_days IS NULL OR :NEW.delay_days < 1 THEN
        RAISE_APPLICATION_ERROR(-20054, 'An SLA breach requires a late delivery.');
    END IF;
END;
/

SHOW ERRORS TRIGGER trg_breach_delay_days

CREATE OR REPLACE TRIGGER trg_warning_no_charge
BEFORE INSERT OR UPDATE OF penalty_tier, penalty_amount
ON seller_penalties
FOR EACH ROW
BEGIN
    IF :NEW.penalty_tier = 'WARNING_GRACE'
       AND (:NEW.penalty_amount IS NULL OR :NEW.penalty_amount <> 0) THEN
        RAISE_APPLICATION_ERROR(-20055, 'A grace-period warning must have a zero charge.');
    END IF;
END;
/

SHOW ERRORS TRIGGER trg_warning_no_charge

CREATE OR REPLACE TRIGGER trg_flag_resolution_time
BEFORE UPDATE OF flag_status, resolved_at
ON seller_review_flags
FOR EACH ROW
BEGIN
    IF :NEW.flag_status IN ('CLEARED', 'SUSPENDED')
       AND :NEW.resolved_at IS NULL THEN
        :NEW.resolved_at := SYSTIMESTAMP;
    END IF;
END;
/

SHOW ERRORS TRIGGER trg_flag_resolution_time

PROMPT === Test the three trigger actions ===

DECLARE
    l_breach_id    delivery_sla_breaches.breach_id%TYPE;
    l_expected     delivery_sla_breaches.delay_days%TYPE;
    l_actual       delivery_sla_breaches.delay_days%TYPE;
    l_penalty_id   seller_penalties.penalty_id%TYPE;
    l_flag_id      seller_review_flags.flag_id%TYPE;
    l_resolved_at  seller_review_flags.resolved_at%TYPE;
BEGIN
    SAVEPOINT rule_trigger_demo;

    SELECT MIN(breach_id) INTO l_breach_id FROM delivery_sla_breaches;
    SELECT MIN(penalty_id) INTO l_penalty_id
    FROM seller_penalties WHERE penalty_tier = 'WARNING_GRACE';
    SELECT MIN(flag_id) INTO l_flag_id
    FROM seller_review_flags WHERE flag_status = 'OPEN';

    IF l_breach_id IS NULL OR l_penalty_id IS NULL OR l_flag_id IS NULL THEN
        RAISE_APPLICATION_ERROR(-20056, 'The test needs a breach, a warning, and an open flag.');
    END IF;

    SELECT delay_days INTO l_expected
    FROM delivery_sla_breaches WHERE breach_id = l_breach_id;

    UPDATE delivery_sla_breaches
    SET delay_days = 0
    WHERE breach_id = l_breach_id
    RETURNING delay_days INTO l_actual;

    IF l_actual <> l_expected THEN
        RAISE_APPLICATION_ERROR(-20057, 'Delay days were not recalculated correctly.');
    END IF;
    DBMS_OUTPUT.PUT_LINE('PASS: Breach delay was recalculated from the timestamps.');

    BEGIN
        UPDATE seller_penalties
        SET penalty_amount = 1
        WHERE penalty_id = l_penalty_id;

        RAISE_APPLICATION_ERROR(-20058, 'The warning charge was accepted.');
    EXCEPTION
        WHEN OTHERS THEN
            IF SQLCODE <> -20055 THEN
                RAISE;
            END IF;
            DBMS_OUTPUT.PUT_LINE('PASS: A charge on a grace-period warning was blocked.');
    END;

    UPDATE seller_review_flags
    SET flag_status = 'CLEARED',
        resolved_at = NULL
    WHERE flag_id = l_flag_id
    RETURNING resolved_at INTO l_resolved_at;

    IF l_resolved_at IS NULL THEN
        RAISE_APPLICATION_ERROR(-20059, 'The resolution timestamp was not filled.');
    END IF;
    DBMS_OUTPUT.PUT_LINE('PASS: Closing the flag filled the resolution timestamp.');

    ROLLBACK TO rule_trigger_demo;
    DBMS_OUTPUT.PUT_LINE('Test changes rolled back.');
EXCEPTION
    WHEN OTHERS THEN
        ROLLBACK TO rule_trigger_demo;
        RAISE;
END;
/