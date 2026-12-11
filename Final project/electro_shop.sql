-- ===========================================
-- Project: electronic_shop
-- TASK A: Create Tables
-- Public  : user table,
--           record_users_email, role, status
-- Author  : Gisele Dushimimana | ID: 26710
-- ===========================================
CREATE TABLE users (
  user_id    NUMBER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  full_name  VARCHAR2(100) NOT NULL,
  email      VARCHAR2(120) NOT NULL,
  role       VARCHAR2(10)  NOT NULL,
  status     VARCHAR2(10)  DEFAULT 'ACTIVE' NOT NULL,
  created_at DATE DEFAULT SYSDATE NOT NULL,
  CONSTRAINT uq_users_email UNIQUE (email),
  CONSTRAINT ck_users_role  CHECK (role IN ('ADMIN','CUSTOMER')),
  CONSTRAINT ck_users_status CHECK (status IN ('ACTIVE','INACTIVE'))
  -- ===============================================================================
-- TASK A1: Create table and insert the datas, Categories, brands, products,Oders
-- Student: GiseleDushimimana | ID:26710  
-- =================================================================================
);

CREATE TABLE categories (
  category_id NUMBER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  name        VARCHAR2(60) NOT NULL UNIQUE
);

CREATE TABLE brands (
  brand_id NUMBER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  name     VARCHAR2(60) NOT NULL UNIQUE
);

CREATE TABLE products (
  product_id    NUMBER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  name          VARCHAR2(120) NOT NULL UNIQUE,
  category_id   NUMBER NOT NULL REFERENCES categories(category_id),
  brand_id      NUMBER NOT NULL REFERENCES brands(brand_id),
  price         NUMBER(10,2) NOT NULL,
  stock_qty     NUMBER(8) DEFAULT 0 NOT NULL,
  reorder_level NUMBER(8) DEFAULT 10 NOT NULL,
  CONSTRAINT ck_prod_price CHECK (price > 0),
  CONSTRAINT ck_prod_stock CHECK (stock_qty >= 0),
  CONSTRAINT ck_prod_reorder CHECK (reorder_level >= 0)
);

CREATE TABLE orders (
  order_id       NUMBER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  order_ref      VARCHAR2(30),
  user_id        NUMBER NOT NULL REFERENCES users(user_id),
  order_date     DATE DEFAULT SYSDATE NOT NULL,
  status         VARCHAR2(10) DEFAULT 'PLACED' NOT NULL,
  total          NUMBER(12,2) DEFAULT 0 NOT NULL,
  payment_status VARCHAR2(10) DEFAULT 'UNPAID' NOT NULL,
  CONSTRAINT uq_orders_ref UNIQUE (order_ref),
  CONSTRAINT ck_ord_status CHECK (status IN ('PLACED','PAID','SHIPPED','DELIVERED','CANCELLED')),
  CONSTRAINT ck_ord_pay CHECK (payment_status IN ('UNPAID','PAID','REFUNDED')),
  CONSTRAINT ck_ord_total CHECK (total >= 0)
);
  -- =============================================================
-- TASK A2: Create tables oder- items, alters,Audit_log,prediction
-- Student: GiseleDushimimana | ID:26710  
-- ===============================================================
CREATE TABLE order_items (
  order_id   NUMBER NOT NULL REFERENCES orders(order_id),
  product_id NUMBER NOT NULL REFERENCES products(product_id),
  qty        NUMBER(6) NOT NULL,
  unit_price NUMBER(10,2) NOT NULL,
  CONSTRAINT pk_order_items PRIMARY KEY (order_id, product_id),
  CONSTRAINT ck_oi_qty CHECK (qty > 0),
  CONSTRAINT ck_oi_price CHECK (unit_price > 0)
);

CREATE TABLE alerts (
  alert_id   NUMBER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  product_id NUMBER NOT NULL REFERENCES products(product_id),
  message    VARCHAR2(200) NOT NULL,
  created_at DATE DEFAULT SYSDATE NOT NULL
);

CREATE TABLE audit_log (
  log_id     NUMBER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  table_name VARCHAR2(30) NOT NULL,
  action     VARCHAR2(10) NOT NULL,
  record_id  NUMBER,
  old_value  VARCHAR2(1000),
  new_value  VARCHAR2(1000),
  changed_by VARCHAR2(60),
  changed_at TIMESTAMP DEFAULT SYSTIMESTAMP NOT NULL
);

CREATE TABLE rejected_rows (
  reject_id     NUMBER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  raw_data      VARCHAR2(1000),
  reject_reason VARCHAR2(200) NOT NULL,
  rejected_at   DATE DEFAULT SYSDATE NOT NULL
);

CREATE TABLE predictions (
  prediction_id NUMBER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  category_id   NUMBER NOT NULL REFERENCES categories(category_id),
  for_month     DATE NOT NULL,
  predicted_qty NUMBER(10,1) NOT NULL,
  method        VARCHAR2(30) NOT NULL,
  created_at    DATE DEFAULT SYSDATE NOT NULL
);
  -- =============================================================
-- TASK A3: CREATE OR REPLACE DIRECTORY data_dir 
-- Student: GiseleDushimimana | ID:26710  
-- ===============================================================
CREATE OR REPLACE DIRECTORY data_dir AS '/opt/oracle/data';

CREATE TABLE stg_sales_raw (
  order_ref      VARCHAR2(50),
  order_date     VARCHAR2(50),
  customer_email VARCHAR2(150),
  product_name   VARCHAR2(200),
  category       VARCHAR2(80),
  brand          VARCHAR2(80),
  qty            VARCHAR2(30),
  unit_price     VARCHAR2(40),
  currency       VARCHAR2(10)
)
ORGANIZATION EXTERNAL (
  TYPE ORACLE_LOADER
  DEFAULT DIRECTORY data_dir
  ACCESS PARAMETERS (
    RECORDS DELIMITED BY NEWLINE SKIP 1
    FIELDS TERMINATED BY ',' OPTIONALLY ENCLOSED BY '"' MISSING FIELD VALUES ARE NULL
  )
  LOCATION ('sales_raw.csv')
)
REJECT LIMIT UNLIMITED;

CREATE OR REPLACE PACKAGE pkg_ctx AS
  g_loading BOOLEAN := FALSE;
  g_user_id NUMBER;
END pkg_ctx;
/

CREATE OR REPLACE PACKAGE pkg_security AS
  PROCEDURE check_access(p_user_id NUMBER, p_action VARCHAR2);
END pkg_security;
/
CREATE OR REPLACE PACKAGE BODY pkg_security AS
  PROCEDURE check_access(p_user_id NUMBER, p_action VARCHAR2) IS
    v_role users.role%TYPE; v_status users.status%TYPE;
  BEGIN
    SELECT role, status INTO v_role, v_status FROM users WHERE user_id = p_user_id;
    IF v_status <> 'ACTIVE' THEN
      RAISE_APPLICATION_ERROR(-20001, 'Account is inactive: no action allowed.');
    END IF;
    IF v_role = 'CUSTOMER' AND p_action NOT IN ('CREATE_ORDER','ADD_ITEM','PAY_ORDER','CANCEL_ORDER','VIEW') THEN
      RAISE_APPLICATION_ERROR(-20002, 'Role CUSTOMER is not allowed to do ' || p_action || '.');
    END IF;
    pkg_ctx.g_user_id := p_user_id;   
  EXCEPTION WHEN NO_DATA_FOUND THEN
    RAISE_APPLICATION_ERROR(-20003, 'Unknown user id ' || p_user_id || '.');
  END;
END pkg_security;
/

CREATE OR REPLACE TRIGGER trg_oi_stock
BEFORE INSERT ON order_items FOR EACH ROW
DECLARE v_stock products.stock_qty%TYPE;
BEGIN
  IF NOT pkg_ctx.g_loading THEN
    SELECT stock_qty INTO v_stock FROM products WHERE product_id = :NEW.product_id FOR UPDATE;
    IF :NEW.qty > v_stock THEN
      RAISE_APPLICATION_ERROR(-20010, 'Not enough stock: requested ' || :NEW.qty || ', available ' || v_stock || '.');
    END IF;
    UPDATE products SET stock_qty = stock_qty - :NEW.qty WHERE product_id = :NEW.product_id;
  END IF;
END;
/
CREATE OR REPLACE TRIGGER trg_oi_total
AFTER INSERT OR DELETE ON order_items FOR EACH ROW
BEGIN
  IF INSERTING THEN
    UPDATE orders SET total = total + :NEW.qty * :NEW.unit_price WHERE order_id = :NEW.order_id;
  ELSE
    UPDATE orders SET total = total - :OLD.qty * :OLD.unit_price WHERE order_id = :OLD.order_id;
  END IF;
END;
/
------------------------------------------------------------------------------------------------------------------------------------------------
 -- =============================================================
-- TASK B: low stock alert
-- Student: GiseleDushimimana | ID:26710  
-- ===============================================================

CREATE OR REPLACE TRIGGER trg_prod_alert
AFTER UPDATE OF stock_qty ON products FOR EACH ROW
WHEN (NEW.stock_qty <= OLD.reorder_level AND OLD.stock_qty > OLD.reorder_level)
BEGIN
  INSERT INTO alerts(product_id, message)
  VALUES (:NEW.product_id, 'Low stock for ' || :NEW.name || ': ' || :NEW.stock_qty || ' left (reorder level ' || :NEW.reorder_level || ').');
END;
/
 -- ======================================================================
-- TASK B1: block invalid status changes and keep payment status in sync
-- Student: GiseleDushimimana | ID:26710  
-- =======================================================================

CREATE OR REPLACE TRIGGER trg_order_status
BEFORE UPDATE OF status ON orders FOR EACH ROW
BEGIN
  IF NOT pkg_ctx.g_loading AND :OLD.status <> :NEW.status THEN
    IF NOT ( (:OLD.status = 'PLACED'    AND :NEW.status IN ('PAID','CANCELLED'))
          OR (:OLD.status = 'PAID'      AND :NEW.status IN ('SHIPPED','CANCELLED'))
          OR (:OLD.status = 'SHIPPED'   AND :NEW.status = 'DELIVERED') ) THEN
      RAISE_APPLICATION_ERROR(-20011, 'Invalid status change: ' || :OLD.status || ' -> ' || :NEW.status || '.');
    END IF;
  END IF;
  IF :NEW.status = 'PAID' THEN :NEW.payment_status := 'PAID';
  ELSIF :NEW.status = 'CANCELLED' AND :OLD.payment_status = 'PAID' THEN :NEW.payment_status := 'REFUNDED';
  END IF;
END;
/
 -- ======================================================================
-- TASK B2:cancelled order returns its items to stock
-- Student: GiseleDushimimana | ID:26710  
-- =======================================================================
CREATE OR REPLACE TRIGGER trg_order_cancel
AFTER UPDATE OF status ON orders FOR EACH ROW
WHEN (NEW.status = 'CANCELLED' AND OLD.status <> 'CANCELLED')
BEGIN
  UPDATE products p
     SET p.stock_qty = p.stock_qty +
         (SELECT oi.qty FROM order_items oi WHERE oi.order_id = :NEW.order_id AND oi.product_id = p.product_id)
   WHERE p.product_id IN (SELECT product_id FROM order_items WHERE order_id = :NEW.order_id);
END;
/
--------------------------------------------------------------------------------------------------------------------------------------------------
-- ======================================================================
-- TASK C:History (audit) triggers 
-- Student: GiseleDushimimana | ID:26710  
-- =======================================================================
CREATE OR REPLACE TRIGGER trg_aud_products
AFTER INSERT OR UPDATE OR DELETE ON products FOR EACH ROW
DECLARE v_by VARCHAR2(60) := NVL(TO_CHAR(pkg_ctx.g_user_id), SYS_CONTEXT('USERENV','SESSION_USER'));
BEGIN
  IF INSERTING THEN
    INSERT INTO audit_log(table_name,action,record_id,new_value,changed_by)
    VALUES ('PRODUCTS','INSERT',:NEW.product_id,'price='||:NEW.price||';stock='||:NEW.stock_qty,v_by);
  ELSIF UPDATING THEN
    INSERT INTO audit_log(table_name,action,record_id,old_value,new_value,changed_by)
    VALUES ('PRODUCTS','UPDATE',:NEW.product_id,'price='||:OLD.price||';stock='||:OLD.stock_qty,
            'price='||:NEW.price||';stock='||:NEW.stock_qty,v_by);
  ELSE
    INSERT INTO audit_log(table_name,action,record_id,old_value,changed_by)
    VALUES ('PRODUCTS','DELETE',:OLD.product_id,'price='||:OLD.price||';stock='||:OLD.stock_qty,v_by);
  END IF;
END;
/
CREATE OR REPLACE TRIGGER trg_aud_orders
AFTER INSERT OR UPDATE OR DELETE ON orders FOR EACH ROW
DECLARE v_by VARCHAR2(60) := NVL(TO_CHAR(pkg_ctx.g_user_id), SYS_CONTEXT('USERENV','SESSION_USER'));
BEGIN
  IF pkg_ctx.g_loading THEN RETURN; END IF;

   --==== bulk load is logged by the load report--===================

  IF INSERTING THEN
    INSERT INTO audit_log(table_name,action,record_id,new_value,changed_by)
    VALUES ('ORDERS','INSERT',:NEW.order_id,'status='||:NEW.status,v_by);
  ELSIF UPDATING THEN
    INSERT INTO audit_log(table_name,action,record_id,old_value,new_value,changed_by)
    VALUES ('ORDERS','UPDATE',:NEW.order_id,'status='||:OLD.status||';total='||:OLD.total,
            'status='||:NEW.status||';total='||:NEW.total,v_by);
  ELSE
    INSERT INTO audit_log(table_name,action,record_id,old_value,changed_by)
    VALUES ('ORDERS','DELETE',:OLD.order_id,'status='||:OLD.status,v_by);
  END IF;
END;
/
CREATE OR REPLACE TRIGGER trg_aud_users
AFTER INSERT OR UPDATE OR DELETE ON users FOR EACH ROW
DECLARE v_by VARCHAR2(60) := NVL(TO_CHAR(pkg_ctx.g_user_id), SYS_CONTEXT('USERENV','SESSION_USER'));
BEGIN
  IF pkg_ctx.g_loading THEN RETURN; END IF;
  IF INSERTING THEN
    INSERT INTO audit_log(table_name,action,record_id,new_value,changed_by)
    VALUES ('USERS','INSERT',:NEW.user_id,'role='||:NEW.role||';status='||:NEW.status,v_by);
  ELSIF UPDATING THEN
    INSERT INTO audit_log(table_name,action,record_id,old_value,new_value,changed_by)
    VALUES ('USERS','UPDATE',:NEW.user_id,'role='||:OLD.role||';status='||:OLD.status,
            'role='||:NEW.role||';status='||:NEW.status,v_by);
  ELSE
    INSERT INTO audit_log(table_name,action,record_id,old_value,changed_by)
    VALUES ('USERS','DELETE',:OLD.user_id,'role='||:OLD.role,v_by);
  END IF;
END;
/
-- ======================================================================
-- TASK C1:CREATE OR REPLACE TRIGGER trg_aud_products
-- Student: GiseleDushimimana | ID:26710  
-- =======================================================================

CREATE OR REPLACE PACKAGE pkg_shop AS
  FUNCTION  create_order(p_user_id NUMBER) RETURN NUMBER;
  PROCEDURE add_item(p_user_id NUMBER, p_order_id NUMBER, p_product_id NUMBER, p_qty NUMBER);
  PROCEDURE pay_order(p_user_id NUMBER, p_order_id NUMBER, p_amount NUMBER);
  PROCEDURE cancel_order(p_user_id NUMBER, p_order_id NUMBER);
  PROCEDURE ship_order(p_user_id NUMBER, p_order_id NUMBER);
  PROCEDURE deliver_order(p_user_id NUMBER, p_order_id NUMBER);
  PROCEDURE add_product(p_user_id NUMBER, p_name VARCHAR2, p_category_id NUMBER, p_brand_id NUMBER,
                        p_price NUMBER, p_stock NUMBER, p_reorder NUMBER DEFAULT 10);
  PROCEDURE restock(p_user_id NUMBER, p_product_id NUMBER, p_qty NUMBER);
  PROCEDURE set_user_status(p_user_id NUMBER, p_target_user NUMBER, p_status VARCHAR2);
END pkg_shop;
/
-- ======================================================================
-- TASK C2:CREATE OR REPLACE PACKAGE BODY pkg_shop AS
-- Student: GiseleDushimimana | ID:26710  
-- ======================================================================

CREATE OR REPLACE PACKAGE BODY pkg_shop AS
  PROCEDURE own_order(p_user_id NUMBER, p_order_id NUMBER) IS
    v_owner orders.user_id%TYPE; v_role users.role%TYPE;
  BEGIN
    SELECT o.user_id, u.role INTO v_owner, v_role
      FROM orders o, users u WHERE o.order_id = p_order_id AND u.user_id = p_user_id;
    IF v_role = 'CUSTOMER' AND v_owner <> p_user_id THEN
      RAISE_APPLICATION_ERROR(-20020, 'You can only work with your own orders.');
    END IF;
  EXCEPTION WHEN NO_DATA_FOUND THEN
    RAISE_APPLICATION_ERROR(-20021, 'Order ' || p_order_id || ' not found.');

  FUNCTION create_order(p_user_id NUMBER) RETURN NUMBER IS v_id NUMBER;
  BEGIN
    pkg_security.check_access(p_user_id, 'CREATE_ORDER');
    INSERT INTO orders(user_id) VALUES (p_user_id) RETURNING order_id INTO v_id;
    RETURN v_id;
  END;

  PROCEDURE add_item(p_user_id NUMBER, p_order_id NUMBER, p_product_id NUMBER, p_qty NUMBER) IS
    v_price products.price%TYPE; v_status orders.status%TYPE;
  BEGIN
    pkg_security.check_access(p_user_id, 'ADD_ITEM');
    own_order(p_user_id, p_order_id);
    SELECT status INTO v_status FROM orders WHERE order_id = p_order_id;
    IF v_status <> 'PLACED' THEN
      RAISE_APPLICATION_ERROR(-20022, 'Items can only be added to a PLACED order (now ' || v_status || ').');
    END IF;
    IF p_qty IS NULL OR p_qty <= 0 THEN RAISE_APPLICATION_ERROR(-20023, 'Quantity must be positive.'); END IF;
    IF p_qty > 10 THEN RAISE_APPLICATION_ERROR(-20024, 'Maximum 10 units per product per order.'); END IF;
    SELECT price INTO v_price FROM products WHERE product_id = p_product_id;
    INSERT INTO order_items(order_id, product_id, qty, unit_price) VALUES (p_order_id, p_product_id, p_qty, v_price);
  EXCEPTION WHEN NO_DATA_FOUND THEN
    RAISE_APPLICATION_ERROR(-20025, 'Product ' || p_product_id || ' not found.');
  END;

  PROCEDURE pay_order(p_user_id NUMBER, p_order_id NUMBER, p_amount NUMBER) IS
    v_total orders.total%TYPE;
  BEGIN
    pkg_security.check_access(p_user_id, 'PAY_ORDER');
    own_order(p_user_id, p_order_id);
    SELECT total INTO v_total FROM orders WHERE order_id = p_order_id;
    IF v_total = 0 THEN RAISE_APPLICATION_ERROR(-20026, 'Order is empty.'); END IF;
    IF p_amount <> v_total THEN
      RAISE_APPLICATION_ERROR(-20027, 'Payment ' || p_amount || ' does not match order total ' || v_total || '.');
    END IF;
    UPDATE orders SET status = 'PAID' WHERE order_id = p_order_id;
  END;

  PROCEDURE cancel_order(p_user_id NUMBER, p_order_id NUMBER) IS
    v_status orders.status%TYPE;
  BEGIN
    pkg_security.check_access(p_user_id, 'CANCEL_ORDER');
    own_order(p_user_id, p_order_id);
    SELECT status INTO v_status FROM orders WHERE order_id = p_order_id;
    IF v_status NOT IN ('PLACED','PAID') THEN
      RAISE_APPLICATION_ERROR(-20028, 'Cannot cancel an order that is ' || v_status || '.');
    END IF;
    UPDATE orders SET status = 'CANCELLED' WHERE order_id = p_order_id;
  END;

  PROCEDURE ship_order(p_user_id NUMBER, p_order_id NUMBER) IS
  BEGIN
    pkg_security.check_access(p_user_id, 'SHIP_ORDER');
    UPDATE orders SET status = 'SHIPPED' WHERE order_id = p_order_id;
    IF SQL%ROWCOUNT = 0 THEN RAISE_APPLICATION_ERROR(-20021, 'Order not found.'); END IF;
  END;

  PROCEDURE deliver_order(p_user_id NUMBER, p_order_id NUMBER) IS
  BEGIN
    pkg_security.check_access(p_user_id, 'DELIVER_ORDER');
    UPDATE orders SET status = 'DELIVERED' WHERE order_id = p_order_id;
    IF SQL%ROWCOUNT = 0 THEN RAISE_APPLICATION_ERROR(-20021, 'Order not found.'); END IF;
  END;

  PROCEDURE add_product(p_user_id NUMBER, p_name VARCHAR2, p_category_id NUMBER, p_brand_id NUMBER,
                        p_price NUMBER, p_stock NUMBER, p_reorder NUMBER DEFAULT 10) IS
  BEGIN
    pkg_security.check_access(p_user_id, 'ADD_PRODUCT');
    IF p_price IS NULL OR p_price <= 0 THEN RAISE_APPLICATION_ERROR(-20030, 'Price must be greater than zero.'); END IF;
    INSERT INTO products(name, category_id, brand_id, price, stock_qty, reorder_level)
    VALUES (p_name, p_category_id, p_brand_id, p_price, p_stock, p_reorder);
  EXCEPTION WHEN DUP_VAL_ON_INDEX THEN
    RAISE_APPLICATION_ERROR(-20031, 'Product name already exists.');
  END;

  PROCEDURE restock(p_user_id NUMBER, p_product_id NUMBER, p_qty NUMBER) IS
  BEGIN
    pkg_security.check_access(p_user_id, 'RESTOCK');
    IF p_qty <= 0 THEN RAISE_APPLICATION_ERROR(-20032, 'Restock quantity must be positive.'); END IF;
    UPDATE products SET stock_qty = stock_qty + p_qty WHERE product_id = p_product_id;
    IF SQL%ROWCOUNT = 0 THEN RAISE_APPLICATION_ERROR(-20025, 'Product not found.'); END IF;
  END;

  PROCEDURE set_user_status(p_user_id NUMBER, p_target_user NUMBER, p_status VARCHAR2) IS
  BEGIN
    pkg_security.check_access(p_user_id, 'SET_USER_STATUS');
    UPDATE users SET status = p_status WHERE user_id = p_target_user;
    IF SQL%ROWCOUNT = 0 THEN RAISE_APPLICATION_ERROR(-20003, 'Unknown user.'); END IF;
  END;
END pkg_shop;
/
--------------------------------------------------------------------------------------------------------------------------------------------
-- ======================================================================
-- TASK D:DATA LOAD: staging -> clean tables + rejects
-- Student: GiseleDushimimana | ID:26710  
-- ======================================================================

CREATE OR REPLACE PACKAGE pkg_load AS
  PROCEDURE run;
  PROCEDURE report;
END pkg_load;
/
CREATE OR REPLACE PACKAGE BODY pkg_load AS
  g_total NUMBER; g_ok NUMBER;
  c_rwf_per_usd CONSTANT NUMBER := 1300; 
- ======================================================================
-- TASK D1:assumption, state it in your repor
-- Student: GiseleDushimimana | ID:26710  
-- ======================================================================
   

  FUNCTION to_dt(p VARCHAR2) RETURN DATE IS
  BEGIN
    IF    VALIDATE_CONVERSION(p AS DATE, 'YYYY-MM-DD') = 1 THEN RETURN TO_DATE(p,'YYYY-MM-DD');
    ELSIF VALIDATE_CONVERSION(p AS DATE, 'DD/MM/YYYY') = 1 THEN RETURN TO_DATE(p,'DD/MM/YYYY');
    ELSIF VALIDATE_CONVERSION(p AS DATE, 'DD-MON-YYYY') = 1 THEN RETURN TO_DATE(p,'DD-MON-YYYY');
    END IF;
    RETURN NULL;
  END;

  PROCEDURE reject(r stg_sales_raw%ROWTYPE, p_reason VARCHAR2) IS
  BEGIN
    INSERT INTO rejected_rows(raw_data, reject_reason)
    VALUES (SUBSTR(r.order_ref||'|'||r.order_date||'|'||r.customer_email||'|'||r.product_name||'|'||
                   r.category||'|'||r.brand||'|'||r.qty||'|'||r.unit_price||'|'||r.currency,1,1000), p_reason);
  END;

  PROCEDURE run IS
    v_date DATE; v_qty NUMBER; v_price NUMBER; v_email VARCHAR2(150);
    v_cat NUMBER; v_brand NUMBER; v_user NUMBER; v_prod NUMBER; v_ord NUMBER; v_dummy NUMBER;
    v_reason VARCHAR2(200); v_cur VARCHAR2(10);
  BEGIN
    g_total := 0; g_ok := 0;
    DELETE FROM rejected_rows;
    pkg_ctx.g_loading := TRUE;
    FOR r IN (SELECT * FROM stg_sales_raw) LOOP
      g_total := g_total + 1;
      v_reason := NULL;
      v_date := to_dt(TRIM(r.order_date));
      v_email := LOWER(TRIM(r.customer_email));
      v_cur := UPPER(NVL(TRIM(r.currency),'USD'));
      v_qty := NULL; v_price := NULL;
      IF VALIDATE_CONVERSION(TRIM(r.qty) AS NUMBER) = 1 THEN v_qty := TO_NUMBER(TRIM(r.qty)); END IF;
      IF r.unit_price IS NOT NULL AND REGEXP_REPLACE(r.unit_price,'[^0-9.]','') IS NOT NULL
         AND VALIDATE_CONVERSION(REGEXP_REPLACE(r.unit_price,'[^0-9.]','') AS NUMBER) = 1 THEN
        v_price := TO_NUMBER(REGEXP_REPLACE(r.unit_price,'[^0-9.]',''));   -- strips "$", "RWF", commas
        IF v_cur = 'RWF' THEN v_price := ROUND(v_price / c_rwf_per_usd, 2); END IF;  -- unit fix
      END IF;

      IF    r.order_ref IS NULL                                  THEN v_reason := 'Missing order reference';
      ELSIF v_date IS NULL                                       THEN v_reason := 'Unreadable or missing date';
      ELSIF v_email IS NULL OR v_email NOT LIKE '%_@_%._%'       THEN v_reason := 'Invalid or missing email';
      ELSIF r.product_name IS NULL                               THEN v_reason := 'Missing product name';
      ELSIF r.category IS NULL OR r.brand IS NULL                THEN v_reason := 'Missing category or brand';
      ELSIF v_qty IS NULL OR v_qty <= 0 OR v_qty <> TRUNC(v_qty) THEN v_reason := 'Invalid quantity';
      ELSIF v_price IS NULL OR v_price <= 0                      THEN v_reason := 'Invalid or missing price';
      ELSIF v_qty > 100 OR v_price > 10000                       THEN v_reason := 'Outlier (qty>100 or price>10000 USD)';
      END IF;

      IF v_reason IS NULL THEN
        SELECT COUNT(*) INTO v_dummy FROM orders o JOIN order_items oi ON oi.order_id = o.order_id
         JOIN products p ON p.product_id = oi.product_id
         WHERE o.order_ref = TRIM(r.order_ref) AND p.name = TRIM(r.product_name);
        IF v_dummy > 0 THEN v_reason := 'Duplicate row'; END IF;
      END IF;

      IF v_reason IS NOT NULL THEN
        reject(r, v_reason);
      ELSE
        BEGIN
-- ======================================================================
-- TASK D2:category, brand, user, product: get or create
-- Student: GiseleDushimimana | ID:26710  
-- ======================================================================

      

          BEGIN SELECT category_id INTO v_cat FROM categories WHERE name = INITCAP(TRIM(r.category));
          EXCEPTION WHEN NO_DATA_FOUND THEN
            INSERT INTO categories(name) VALUES (INITCAP(TRIM(r.category))) RETURNING category_id INTO v_cat; END;
          BEGIN SELECT brand_id INTO v_brand FROM brands WHERE name = INITCAP(TRIM(r.brand));
          EXCEPTION WHEN NO_DATA_FOUND THEN
            INSERT INTO brands(name) VALUES (INITCAP(TRIM(r.brand))) RETURNING brand_id INTO v_brand; END;
          BEGIN SELECT user_id INTO v_user FROM users WHERE email = v_email;
          EXCEPTION WHEN NO_DATA_FOUND THEN
            INSERT INTO users(full_name, email, role) VALUES (INITCAP(SUBSTR(v_email,1,INSTR(v_email,'@')-1)), v_email, 'CUSTOMER')
            RETURNING user_id INTO v_user; END;
          BEGIN SELECT product_id INTO v_prod FROM products WHERE name = TRIM(r.product_name);
          EXCEPTION WHEN NO_DATA_FOUND THEN
            INSERT INTO products(name, category_id, brand_id, price, stock_qty)
            VALUES (TRIM(r.product_name), v_cat, v_brand, v_price, 1000) RETURNING product_id INTO v_prod; END;
          BEGIN SELECT order_id INTO v_ord FROM orders WHERE order_ref = TRIM(r.order_ref);
          EXCEPTION WHEN NO_DATA_FOUND THEN
            INSERT INTO orders(order_ref, user_id, order_date, status, payment_status)
            VALUES (TRIM(r.order_ref), v_user, v_date, 'DELIVERED', 'PAID') RETURNING order_id INTO v_ord; END;
          INSERT INTO order_items(order_id, product_id, qty, unit_price) VALUES (v_ord, v_prod, v_qty, v_price);
          g_ok := g_ok + 1;
        EXCEPTION WHEN OTHERS THEN
          reject(r, 'Load error: ' || SUBSTR(SQLERRM,1,150));
        END;
      END IF;
    END LOOP;
    pkg_ctx.g_loading := FALSE;
    COMMIT;
  EXCEPTION WHEN OTHERS THEN
    pkg_ctx.g_loading := FALSE; ROLLBACK; RAISE;
  END;

  PROCEDURE report IS
    v_rej NUMBER;
  BEGIN
    SELECT COUNT(*) INTO v_rej FROM rejected_rows;
    DBMS_OUTPUT.PUT_LINE('===== LOAD REPORT =====');
    DBMS_OUTPUT.PUT_LINE('Rows read in last run : ' || g_total);
    DBMS_OUTPUT.PUT_LINE('Rows loaded           : ' || g_ok);
    DBMS_OUTPUT.PUT_LINE('Rows rejected         : ' || v_rej);
    DBMS_OUTPUT.PUT_LINE('--- Rejected by reason ---');
    FOR x IN (SELECT reject_reason, COUNT(*) n FROM rejected_rows GROUP BY reject_reason ORDER BY n DESC) LOOP
      DBMS_OUTPUT.PUT_LINE(RPAD(x.reject_reason, 45) || x.n);
    END LOOP;
  END;
END pkg_load;
/
---------------------------------------------------------------------------------------------------------------------------------------------

-- ======================================================================
-- TASK E:VIEWS (the only thing the AI question tool may read)
-- Student: GiseleDushimimana | ID:26710  
-- ======================================================================

CREATE OR REPLACE VIEW v_monthly_demand AS
SELECT TRUNC(o.order_date,'MM') AS month, c.category_id, c.name AS category,
       SUM(oi.qty) AS units, SUM(oi.qty*oi.unit_price) AS revenue
  FROM orders o JOIN order_items oi ON oi.order_id=o.order_id
  JOIN products p ON p.product_id=oi.product_id
  JOIN categories c ON c.category_id=p.category_id
 WHERE o.status <> 'CANCELLED'
 GROUP BY TRUNC(o.order_date,'MM'), c.category_id, c.name;

CREATE OR REPLACE VIEW v_sales_by_brand AS
SELECT b.name AS brand, SUM(oi.qty) AS units, SUM(oi.qty*oi.unit_price) AS revenue
  FROM order_items oi JOIN orders o ON o.order_id=oi.order_id
  JOIN products p ON p.product_id=oi.product_id JOIN brands b ON b.brand_id=p.brand_id
 WHERE o.status <> 'CANCELLED' GROUP BY b.name;

CREATE OR REPLACE VIEW v_stock_status AS
SELECT p.name AS product, c.name AS category, p.stock_qty, p.reorder_level,
       CASE WHEN p.stock_qty <= p.reorder_level THEN 'LOW' ELSE 'OK' END AS stock_flag
  FROM products p JOIN categories c ON c.category_id=p.category_id;

CREATE OR REPLACE VIEW v_top_customers AS
SELECT u.email, COUNT(DISTINCT o.order_id) AS orders, SUM(o.total) AS spent
  FROM orders o JOIN users u ON u.user_id=o.user_id
 WHERE o.status <> 'CANCELLED' GROUP BY u.email;

CREATE OR REPLACE VIEW v_forecast AS
SELECT c.name AS category, pr.for_month, pr.predicted_qty, pr.method
  FROM predictions pr JOIN categories c ON c.category_id=pr.category_id;

CREATE OR REPLACE VIEW v_open_alerts AS
SELECT a.created_at, p.name AS product, a.message FROM alerts a JOIN products p ON p.product_id=a.product_id;
-- ======================================================================
-- TASK E1:OPTION B: DBMS_OUTPUT reports 
-- Student: GiseleDushimimana | ID:26710  
-- ======================================================================
 
CREATE OR REPLACE PACKAGE pkg_report AS
  PROCEDURE sales_summary;
  PROCEDURE stock_status;
  PROCEDURE audit_trail(p_rows NUMBER DEFAULT 20);
END pkg_report;
/
CREATE OR REPLACE PACKAGE BODY pkg_report AS
  PROCEDURE sales_summary IS
  BEGIN
    DBMS_OUTPUT.PUT_LINE(RPAD('CATEGORY',25)||RPAD('UNITS',10)||'REVENUE');
    FOR x IN (SELECT category, SUM(units) u, SUM(revenue) r FROM v_monthly_demand GROUP BY category ORDER BY r DESC) LOOP
      DBMS_OUTPUT.PUT_LINE(RPAD(x.category,25)||RPAD(x.u,10)||TO_CHAR(x.r,'FM999,999,990.00'));
    END LOOP;
  END;
  PROCEDURE stock_status IS
  BEGIN
    DBMS_OUTPUT.PUT_LINE(RPAD('PRODUCT',40)||RPAD('STOCK',8)||'FLAG');
    FOR x IN (SELECT * FROM v_stock_status ORDER BY stock_qty) LOOP
      DBMS_OUTPUT.PUT_LINE(RPAD(x.product,40)||RPAD(x.stock_qty,8)||x.stock_flag);
    END LOOP;
  END;
  PROCEDURE audit_trail(p_rows NUMBER DEFAULT 20) IS
  BEGIN
    FOR x IN (SELECT * FROM (SELECT * FROM audit_log ORDER BY log_id DESC) WHERE ROWNUM <= p_rows) LOOP
      DBMS_OUTPUT.PUT_LINE(TO_CHAR(x.changed_at,'YYYY-MM-DD HH24:MI')||' '||x.changed_by||' '||x.action||' '||
                           x.table_name||'#'||x.record_id||' '||x.old_value||' -> '||x.new_value);
    END LOOP;
  END;
END pkg_report;
/
-- ======================================================================
-- TASK E2:SEED USERS AND DEMO
-- Student: GiseleDushimimana | ID:26710  
-- ======================================================================

INSERT INTO users(full_name,email,role) VALUES ('Shop Admin','admin@electroshop.rw','ADMIN');
INSERT INTO users(full_name,email,role) VALUES ('Test Customer','customer@electroshop.rw','CUSTOMER');
INSERT INTO users(full_name,email,role,status) VALUES ('Old Customer','old@electroshop.rw','CUSTOMER','INACTIVE');
COMMIT;

