-- ==========================================================
-- 09_shop_orders.sql : Live Shop Orders and Customer Access
-- ==========================================================

ALTER TABLE app_users ADD (
    can_view_stock CHAR(1) DEFAULT 'N' NOT NULL
        CHECK (can_view_stock IN ('Y', 'N'))
);

CREATE TABLE web_catalog (
    product_id NUMBER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    product_name VARCHAR2(100) NOT NULL,
    unit_price NUMBER(12,2) NOT NULL CHECK (unit_price > 0),
    stock_qty NUMBER(10) NOT NULL CHECK (stock_qty >= 0)
);

CREATE TABLE web_orders (
    order_id NUMBER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    customer_user_id NUMBER NOT NULL REFERENCES app_users(user_id),
    status VARCHAR2(20) DEFAULT 'PLACED' NOT NULL
        CHECK (status IN ('PLACED', 'SHIPPED', 'DELIVERED', 'RECEIVED', 'CANCELLED')),
    placed_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP NOT NULL,
    delivered_at TIMESTAMP,
    received_at TIMESTAMP
);

CREATE TABLE web_order_items (
    order_id NUMBER REFERENCES web_orders(order_id),
    product_id NUMBER REFERENCES web_catalog(product_id),
    quantity NUMBER(3) NOT NULL CHECK (quantity BETWEEN 1 AND 99),
    unit_price NUMBER(12,2) NOT NULL CHECK (unit_price > 0),
    PRIMARY KEY (order_id, product_id)
);

CREATE INDEX ix_web_orders_customer ON web_orders(customer_user_id);

INSERT INTO web_catalog (product_name, unit_price, stock_qty)
VALUES ('Desk lamp', 59.90, 12);

INSERT INTO web_catalog (product_name, unit_price, stock_qty)
VALUES ('Laptop stand', 89.90, 8);

INSERT INTO web_catalog (product_name, unit_price, stock_qty)
VALUES ('Travel mug', 34.90, 0);

COMMIT;

CREATE OR REPLACE PACKAGE pkg_web_shop AS
    PROCEDURE dashboard(
        p_username IN VARCHAR2,
        p_accounts OUT SYS_REFCURSOR,
        p_catalog  OUT SYS_REFCURSOR,
        p_orders   OUT SYS_REFCURSOR
    );

    PROCEDURE manage_customer(
        p_username IN VARCHAR2,
        p_target_id IN NUMBER,
        p_action IN VARCHAR2,
        p_value IN VARCHAR2
    );

    PROCEDURE place_order(
        p_username IN VARCHAR2,
        p_items IN CLOB,
        p_order_id OUT NUMBER
    );

    PROCEDURE change_order_status(
        p_username IN VARCHAR2,
        p_order_id IN NUMBER,
        p_next_status IN VARCHAR2
    );
END pkg_web_shop;
/

CREATE OR REPLACE PACKAGE BODY pkg_web_shop AS
    PROCEDURE get_actor(
        p_username IN VARCHAR2,
        p_user_id OUT NUMBER,
        p_role OUT VARCHAR2,
        p_can_view_stock OUT CHAR
    ) IS
    BEGIN
        SELECT u.user_id, r.role_name, u.can_view_stock
        INTO p_user_id, p_role, p_can_view_stock
        FROM app_users u
        JOIN roles r ON r.role_id = u.role_id
        WHERE u.username = p_username
          AND u.status = 'ACTIVE';
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            RAISE_APPLICATION_ERROR(-20100, 'An active account is required.');
    END get_actor;

    PROCEDURE log_change(
        p_username IN VARCHAR2,
        p_action IN VARCHAR2,
        p_table IN VARCHAR2,
        p_id IN NUMBER,
        p_old IN VARCHAR2,
        p_new IN VARCHAR2
    ) IS
    BEGIN
        INSERT INTO audit_log (
            changed_by, action, table_name, record_id, old_value, new_value
        ) VALUES (
            p_username, p_action, p_table, TO_CHAR(p_id), p_old, p_new
        );
    END log_change;

    PROCEDURE dashboard(
        p_username IN VARCHAR2,
        p_accounts OUT SYS_REFCURSOR,
        p_catalog OUT SYS_REFCURSOR,
        p_orders OUT SYS_REFCURSOR
    ) IS
        l_actor_id NUMBER;
        l_role VARCHAR2(50);
        l_stock CHAR(1);
    BEGIN
        get_actor(p_username, l_actor_id, l_role, l_stock);

        IF l_role NOT IN ('PLATFORM_ADMIN', 'CUSTOMER') THEN
            RAISE_APPLICATION_ERROR(-20101, 'This account cannot use the shop dashboard.');
        END IF;

        OPEN p_accounts FOR
            SELECT u.user_id, u.username, u.full_name, u.status, u.can_view_stock
            FROM app_users u
            JOIN roles r ON r.role_id = u.role_id
            WHERE r.role_name = 'CUSTOMER'
              AND (l_role = 'PLATFORM_ADMIN' OR u.user_id = l_actor_id)
            ORDER BY u.username;

        OPEN p_catalog FOR
            SELECT product_id, product_name, unit_price,
                   CASE
                       WHEN l_role = 'PLATFORM_ADMIN' OR l_stock = 'Y' THEN
                           CASE WHEN stock_qty > 0 THEN 'Available'
                                ELSE 'Out of stock' END
                   END AS availability
            FROM web_catalog
            ORDER BY product_name, product_id;

        OPEN p_orders FOR
            SELECT o.order_id, u.username, o.status, o.placed_at,
                   c.product_name, i.quantity, i.unit_price,
                   i.quantity * i.unit_price AS line_total
            FROM web_orders o
            JOIN app_users u ON u.user_id = o.customer_user_id
            JOIN web_order_items i ON i.order_id = o.order_id
            JOIN web_catalog c ON c.product_id = i.product_id
            WHERE l_role = 'PLATFORM_ADMIN'
               OR o.customer_user_id = l_actor_id
            ORDER BY o.order_id DESC, c.product_name, i.product_id;
    END dashboard;

    PROCEDURE manage_customer(
        p_username IN VARCHAR2,
        p_target_id IN NUMBER,
        p_action IN VARCHAR2,
        p_value IN VARCHAR2
    ) IS
        l_actor_id NUMBER;
        l_role VARCHAR2(50);
        l_stock CHAR(1);
        l_name app_users.full_name%TYPE;
        l_status app_users.status%TYPE;
        l_old_stock CHAR(1);
    BEGIN
        get_actor(p_username, l_actor_id, l_role, l_stock);
        IF l_role <> 'PLATFORM_ADMIN' THEN
            RAISE_APPLICATION_ERROR(-20102, 'Only an admin can manage customers.');
        END IF;

        BEGIN
            SELECT u.full_name, u.status, u.can_view_stock
            INTO l_name, l_status, l_old_stock
            FROM app_users u
            JOIN roles r ON r.role_id = u.role_id
            WHERE u.user_id = p_target_id AND r.role_name = 'CUSTOMER'
            FOR UPDATE OF u.status;
        EXCEPTION
            WHEN NO_DATA_FOUND THEN
                RAISE_APPLICATION_ERROR(-20103, 'Customer account not found.');
        END;

        CASE p_action
            WHEN 'UPDATE' THEN
                IF TRIM(p_value) IS NULL OR LENGTH(TRIM(p_value)) > 100 THEN
                    RAISE_APPLICATION_ERROR(-20104, 'Enter a name of up to 100 characters.');
                END IF;
                UPDATE app_users SET full_name = TRIM(p_value)
                WHERE user_id = p_target_id;
                log_change(p_username, 'UPDATE_CUSTOMER', 'APP_USERS',
                           p_target_id, l_name, TRIM(p_value));

            WHEN 'STOCK' THEN
                IF p_value IS NULL OR p_value NOT IN ('Y', 'N') THEN
                    RAISE_APPLICATION_ERROR(-20105, 'Invalid stock permission.');
                END IF;
                UPDATE app_users SET can_view_stock = p_value
                WHERE user_id = p_target_id;
                log_change(p_username, 'SET_STOCK_PERMISSION', 'APP_USERS',
                           p_target_id, l_old_stock, p_value);

            WHEN 'DELETE' THEN
                IF l_status = 'ACTIVE' THEN
                    UPDATE app_users SET status = 'INACTIVE'
                    WHERE user_id = p_target_id;
                    log_change(p_username, 'DEACTIVATE_CUSTOMER', 'APP_USERS',
                               p_target_id, l_status, 'INACTIVE');
                END IF;

            ELSE
                RAISE_APPLICATION_ERROR(-20106, 'Unknown customer action.');
        END CASE;
    END manage_customer;

    PROCEDURE place_order(
        p_username IN VARCHAR2,
        p_items IN CLOB,
        p_order_id OUT NUMBER
    ) IS
        l_actor_id NUMBER;
        l_role VARCHAR2(50);
        l_stock CHAR(1);
        l_price web_catalog.unit_price%TYPE;
        l_count PLS_INTEGER := 0;
    BEGIN
        SAVEPOINT web_order_start;

        get_actor(p_username, l_actor_id, l_role, l_stock);
        IF l_role <> 'CUSTOMER' THEN
            RAISE_APPLICATION_ERROR(-20107, 'Only a customer can place an order.');
        END IF;

        INSERT INTO web_orders (customer_user_id)
        VALUES (l_actor_id)
        RETURNING order_id INTO p_order_id;

        FOR r IN (
            SELECT j.product_id, SUM(j.quantity) AS quantity,
                   COUNT(*) AS item_count, COUNT(j.quantity) AS qty_count,
                   MIN(j.quantity) AS smallest_qty,
                   MAX(ABS(j.quantity - TRUNC(j.quantity))) AS fractional_qty
            FROM JSON_TABLE(
                p_items, '$[*]' ERROR ON ERROR
                COLUMNS (
                    product_id NUMBER PATH '$.product_id' ERROR ON ERROR,
                    quantity NUMBER PATH '$.quantity' ERROR ON ERROR
                )
            ) j
            GROUP BY j.product_id
            ORDER BY j.product_id
        ) LOOP
            IF r.product_id IS NULL OR r.product_id <> TRUNC(r.product_id)
               OR r.qty_count <> r.item_count
               OR r.smallest_qty < 1
               OR r.fractional_qty <> 0
               OR r.quantity > 99 THEN
                RAISE_APPLICATION_ERROR(-20108, 'Choose whole quantities from 1 to 99.');
            END IF;

            UPDATE web_catalog
            SET stock_qty = stock_qty - r.quantity
            WHERE product_id = r.product_id AND stock_qty >= r.quantity
            RETURNING unit_price INTO l_price;

            IF SQL%ROWCOUNT = 0 THEN
                RAISE_APPLICATION_ERROR(
                    -20109, 'The order could not be placed for the selected quantities.'
                );
            END IF;

            INSERT INTO web_order_items (order_id, product_id, quantity, unit_price)
            VALUES (p_order_id, r.product_id, r.quantity, l_price);

            l_count := l_count + 1;
        END LOOP;

        IF l_count = 0 THEN
            RAISE_APPLICATION_ERROR(-20110, 'Choose at least one product.');
        END IF;

        log_change(p_username, 'PLACE_ORDER', 'WEB_ORDERS',
                   p_order_id, NULL, 'PLACED');
    EXCEPTION
        WHEN OTHERS THEN
            ROLLBACK TO web_order_start;
            RAISE;
    END place_order;

    PROCEDURE change_order_status(
        p_username IN VARCHAR2,
        p_order_id IN NUMBER,
        p_next_status IN VARCHAR2
    ) IS
        l_actor_id NUMBER;
        l_role VARCHAR2(50);
        l_stock CHAR(1);
        l_old_status web_orders.status%TYPE;
    BEGIN
        get_actor(p_username, l_actor_id, l_role, l_stock);

        IF l_role NOT IN ('PLATFORM_ADMIN', 'CUSTOMER') THEN
            RAISE_APPLICATION_ERROR(-20111, 'This account cannot manage orders.');
        END IF;

        BEGIN
            SELECT status INTO l_old_status
            FROM web_orders
            WHERE order_id = p_order_id
              AND (l_role = 'PLATFORM_ADMIN' OR customer_user_id = l_actor_id)
            FOR UPDATE;
        EXCEPTION
            WHEN NO_DATA_FOUND THEN
                RAISE_APPLICATION_ERROR(-20112, 'Order not found.');
        END;

        IF p_next_status IS NULL THEN
            RAISE_APPLICATION_ERROR(-20113, 'Choose an order action.');
        ELSIF l_role = 'CUSTOMER' THEN
            IF l_old_status <> 'DELIVERED' OR p_next_status <> 'RECEIVED' THEN
                RAISE_APPLICATION_ERROR(-20114, 'You can confirm receipt only after delivery.');
            END IF;
        ELSIF NOT (
            (l_old_status = 'PLACED' AND p_next_status IN ('SHIPPED', 'CANCELLED'))
            OR (l_old_status = 'SHIPPED' AND p_next_status = 'DELIVERED')
        ) THEN
            RAISE_APPLICATION_ERROR(-20115, 'That order status change is not allowed.');
        END IF;

        IF p_next_status = 'CANCELLED' THEN
            FOR r IN (
                SELECT product_id, quantity
                FROM web_order_items
                WHERE order_id = p_order_id
                ORDER BY product_id
            ) LOOP
                UPDATE web_catalog
                SET stock_qty = stock_qty + r.quantity
                WHERE product_id = r.product_id;
            END LOOP;
        END IF;

        UPDATE web_orders
        SET status = p_next_status,
            delivered_at = CASE WHEN p_next_status = 'DELIVERED'
                                THEN SYSTIMESTAMP ELSE delivered_at END,
            received_at = CASE WHEN p_next_status = 'RECEIVED'
                               THEN SYSTIMESTAMP ELSE received_at END
        WHERE order_id = p_order_id;

        log_change(p_username, 'UPDATE_ORDER_STATUS', 'WEB_ORDERS',
                   p_order_id, l_old_status, p_next_status);
    END change_order_status;
END pkg_web_shop;
/

SHOW ERRORS PACKAGE pkg_web_shop
SHOW ERRORS PACKAGE BODY pkg_web_shop