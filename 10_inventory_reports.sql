-- ==========================================================
-- 10_inventory_reports.sql : Registration, Stock History, Reports
-- Run once, after 08_website_accounts.sql and 09_shop_orders.sql
-- ==========================================================

CREATE TABLE web_stock_movements (
    movement_id NUMBER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    product_id  NUMBER NOT NULL REFERENCES web_catalog(product_id),
    moved_at    TIMESTAMP DEFAULT CURRENT_TIMESTAMP NOT NULL,
    direction   VARCHAR2(3) NOT NULL CHECK (direction IN ('IN', 'OUT')),
    units       NUMBER(10) NOT NULL CHECK (units > 0),
    stock_after NUMBER(10) NOT NULL
);

-- Records every change of stock (new product, order, cancel, restock)
CREATE OR REPLACE TRIGGER trg_web_stock_movement
AFTER INSERT OR UPDATE OF stock_qty ON web_catalog
FOR EACH ROW
DECLARE
    l_change NUMBER := :NEW.stock_qty - NVL(:OLD.stock_qty, 0);
BEGIN
    IF l_change <> 0 THEN
        INSERT INTO web_stock_movements (product_id, direction, units, stock_after)
        VALUES (:NEW.product_id,
                CASE WHEN l_change > 0 THEN 'IN' ELSE 'OUT' END,
                ABS(l_change), :NEW.stock_qty);
    END IF;
END;
/

CREATE OR REPLACE PROCEDURE register_website_customer (
    p_username      IN app_users.username%TYPE,
    p_full_name     IN app_users.full_name%TYPE,
    p_password_hash IN website_credentials.password_hash%TYPE
) AS
    l_user_id app_users.user_id%TYPE;
    l_role_id roles.role_id%TYPE;
BEGIN
    IF p_username IS NULL
       OR NOT REGEXP_LIKE(p_username, '^[a-z0-9_]{3,50}$') THEN
        RAISE_APPLICATION_ERROR(-20070, 'Use letters, numbers or _ in your username.');
    END IF;

    IF TRIM(p_full_name) IS NULL THEN
        RAISE_APPLICATION_ERROR(-20071, 'Enter your full name.');
    END IF;

    SELECT role_id INTO l_role_id FROM roles WHERE role_name = 'CUSTOMER';

    BEGIN
        INSERT INTO app_users (username, full_name, role_id)
        VALUES (p_username, TRIM(p_full_name), l_role_id)
        RETURNING user_id INTO l_user_id;
    EXCEPTION
        WHEN DUP_VAL_ON_INDEX THEN
            RAISE_APPLICATION_ERROR(-20072, 'That username is already taken.');
    END;

    INSERT INTO website_credentials (user_id, password_hash)
    VALUES (l_user_id, p_password_hash);
END register_website_customer;
/

CREATE OR REPLACE PACKAGE pkg_inventory_reports AS
    PROCEDURE report(
        p_username  IN VARCHAR2,
        p_start     IN DATE,
        p_end       IN DATE,
        p_products  OUT SYS_REFCURSOR,
        p_movements OUT SYS_REFCURSOR,
        p_orders    OUT SYS_REFCURSOR
    );

    PROCEDURE restock(
        p_username   IN VARCHAR2,
        p_product_id IN NUMBER,
        p_quantity   IN NUMBER
    );
END pkg_inventory_reports;
/

CREATE OR REPLACE PACKAGE BODY pkg_inventory_reports AS
    PROCEDURE require_admin(p_username IN VARCHAR2) IS
        l_count NUMBER;
    BEGIN
        SELECT COUNT(*) INTO l_count
        FROM app_users u
        JOIN roles r ON r.role_id = u.role_id
        WHERE u.username = p_username
          AND u.status = 'ACTIVE'
          AND r.role_name = 'PLATFORM_ADMIN';

        IF l_count = 0 THEN
            RAISE_APPLICATION_ERROR(-20120, 'Only an active admin can manage inventory.');
        END IF;
    END require_admin;

    PROCEDURE report(
        p_username  IN VARCHAR2,
        p_start     IN DATE,
        p_end       IN DATE,
        p_products  OUT SYS_REFCURSOR,
        p_movements OUT SYS_REFCURSOR,
        p_orders    OUT SYS_REFCURSOR
    ) IS
    BEGIN
        require_admin(p_username);

        OPEN p_products FOR
            SELECT product_id, product_name, stock_qty
            FROM web_catalog
            ORDER BY product_name;

        OPEN p_movements FOR
            SELECT TO_CHAR(m.moved_at, 'YYYY-MM-DD HH24:MI'), c.product_name,
                   m.direction, m.units, m.stock_after
            FROM web_stock_movements m
            JOIN web_catalog c ON c.product_id = m.product_id
            WHERE m.moved_at >= TRUNC(p_start) AND m.moved_at < TRUNC(p_end) + 1
            ORDER BY m.moved_at DESC, m.movement_id DESC;

        OPEN p_orders FOR
            SELECT TO_CHAR(o.placed_at, 'YYYY-MM-DD HH24:MI'), o.order_id,
                   u.username, c.product_name, i.quantity, o.status
            FROM web_orders o
            JOIN app_users u ON u.user_id = o.customer_user_id
            JOIN web_order_items i ON i.order_id = o.order_id
            JOIN web_catalog c ON c.product_id = i.product_id
            WHERE o.placed_at >= TRUNC(p_start) AND o.placed_at < TRUNC(p_end) + 1
            ORDER BY o.placed_at DESC, o.order_id DESC, c.product_name;
    END report;

    PROCEDURE restock(
        p_username   IN VARCHAR2,
        p_product_id IN NUMBER,
        p_quantity   IN NUMBER
    ) IS
        l_new_qty web_catalog.stock_qty%TYPE;
    BEGIN
        require_admin(p_username);

        IF p_quantity IS NULL OR p_quantity < 1 OR p_quantity > 10000
           OR p_quantity <> TRUNC(p_quantity) THEN
            RAISE_APPLICATION_ERROR(-20121, 'Enter a whole quantity from 1 to 10,000.');
        END IF;

        UPDATE web_catalog
        SET stock_qty = stock_qty + p_quantity
        WHERE product_id = p_product_id
        RETURNING stock_qty INTO l_new_qty;

        IF SQL%ROWCOUNT = 0 THEN
            RAISE_APPLICATION_ERROR(-20122, 'Product not found.');
        END IF;

        INSERT INTO audit_log (changed_by, action, table_name, record_id, old_value, new_value)
        VALUES (p_username, 'RESTOCK', 'WEB_CATALOG', TO_CHAR(p_product_id),
                TO_CHAR(l_new_qty - p_quantity), TO_CHAR(l_new_qty));
    END restock;
END pkg_inventory_reports;
/

SHOW ERRORS TRIGGER trg_web_stock_movement
SHOW ERRORS PROCEDURE register_website_customer
SHOW ERRORS PACKAGE BODY pkg_inventory_reports
