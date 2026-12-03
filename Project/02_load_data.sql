-- =====================================================================
-- Retail Sales and Inventory Control System
-- Script 02: clean STG_ONLINE_RETAIL and load the project tables
-- Run as RETAIL_APP in XEPDB1. (Run Script).
-- Run it BEFORE you create the stock triggers (script 03), because the
-- historical data must not fire the stock triggers.
-- =====================================================================


SET SERVEROUTPUT ON SIZE UNLIMITED

-- ---------- Work table: typed copy of the staging data + reject reason ----------
CREATE TABLE stg_work (
  src_row_id     NUMBER NOT NULL,
  invoice_no     VARCHAR2(50),
  stock_code     VARCHAR2(50),
  description    VARCHAR2(500),
  quantity       NUMBER,
  invoice_date   DATE,
  unit_price     NUMBER,
  customer_id    NUMBER,
  country_name   VARCHAR2(100),
  is_cancel      CHAR(1),
  reject_reason  VARCHAR2(100),
  CONSTRAINT pk_stg_work PRIMARY KEY (src_row_id)
);
/

CREATE OR REPLACE PACKAGE pkg_retail_load AS
  c_outlier_qty CONSTANT NUMBER := 10000;
  PROCEDURE reset_load;
  PROCEDURE run_load;
END pkg_retail_load;
/

CREATE OR REPLACE PACKAGE BODY pkg_retail_load AS

  PROCEDURE log_step(p_text IN VARCHAR2) IS
  BEGIN
    DBMS_OUTPUT.PUT_LINE(TO_CHAR(SYSDATE, 'HH24:MI:SS') || '  ' || p_text);
  END log_step;

  PROCEDURE reset_load IS
  BEGIN
    DELETE FROM stock_movement;
    DELETE FROM reorder_alert;
    DELETE FROM price_change_request;
    DELETE FROM purchase_order;
    DELETE FROM return_item;
    DELETE FROM invoice_line;
    DELETE FROM invoice;
    DELETE FROM stock_level;
    DELETE FROM product;
    DELETE FROM supplier;
    DELETE FROM category;
    DELETE FROM customer WHERE customer_id <> 0;
    DELETE FROM country;
    DELETE FROM rejected_rows;
    EXECUTE IMMEDIATE 'TRUNCATE TABLE stg_work';
    COMMIT;
  END reset_load;

  PROCEDURE run_load IS
    v_step      VARCHAR2(80);
    v_staged    NUMBER;
    v_sales     NUMBER;
    v_returns   NUMBER;
    v_rejected  NUMBER;
    v_guest     NUMBER;
  BEGIN
    v_step := 'reset';
    reset_load;
    log_step('Reset done');

    -- STEP 1: typed copy
    v_step := '1 typed copy';
    INSERT INTO stg_work
      (src_row_id, invoice_no, stock_code, description, quantity, invoice_date,
       unit_price, customer_id, country_name, is_cancel)
    SELECT src_row_id,
           TRIM(invoice_no),
           UPPER(TRIM(stock_code)),
           TRIM(description),
           TO_NUMBER(quantity     DEFAULT NULL ON CONVERSION ERROR),
           TO_DATE(invoice_date   DEFAULT NULL ON CONVERSION ERROR, 'YYYY-MM-DD HH24:MI:SS'),
           TO_NUMBER(unit_price   DEFAULT NULL ON CONVERSION ERROR),
           TO_NUMBER(customer_id  DEFAULT NULL ON CONVERSION ERROR),
           TRIM(country),
           CASE WHEN UPPER(SUBSTR(TRIM(invoice_no), 1, 1)) = 'C' THEN 'Y' ELSE 'N' END
    FROM   stg_online_retail;
    log_step('Step 1: rows copied to stg_work = ' || SQL%ROWCOUNT);
    COMMIT;

    -- STEP 2: reject reasons (first matching rule wins)
    v_step := '2 reject reasons';
    UPDATE stg_work
    SET reject_reason = CASE
          WHEN invoice_no IS NULL OR stock_code IS NULL OR quantity IS NULL
            OR invoice_date IS NULL OR unit_price IS NULL OR country_name IS NULL
            THEN 'Missing or invalid value'
          WHEN stock_code IN (SELECT stock_code FROM non_product_code)
            THEN 'Non-product code'
          WHEN unit_price < 0.01
            THEN 'Unit price zero, negative or below 0.01'
          WHEN is_cancel = 'N' AND quantity <= 0
            THEN 'Non-sale adjustment (quantity <= 0)'
          WHEN is_cancel = 'Y' AND quantity >= 0
            THEN 'Cancellation without negative quantity'
          WHEN ABS(quantity) > c_outlier_qty
            THEN 'Outlier quantity'
        END;
    log_step('Step 2: rows checked = ' || SQL%ROWCOUNT);

    UPDATE stg_work
    SET reject_reason = 'Duplicate row'
    WHERE src_row_id IN (
      SELECT src_row_id
      FROM (SELECT src_row_id,
                   ROW_NUMBER() OVER (
                     PARTITION BY invoice_no, stock_code, description, quantity,
                                  invoice_date, unit_price, customer_id, country_name
                     ORDER BY src_row_id) AS rn
            FROM   stg_work
            WHERE  reject_reason IS NULL)
      WHERE rn > 1);
    log_step('Step 2b: duplicate rows rejected = ' || SQL%ROWCOUNT);
    COMMIT;

    -- STEP 3: keep every bad row with its reason
    v_step := '3 rejected rows';
    INSERT INTO rejected_rows
      (src_row_id, invoice_no, stock_code, description, quantity, invoice_date,
       unit_price, customer_id, country, reject_reason)
    SELECT s.src_row_id, s.invoice_no, s.stock_code, s.description, s.quantity,
           s.invoice_date, s.unit_price, s.customer_id, s.country, w.reject_reason
    FROM   stg_online_retail s
    JOIN   stg_work w ON w.src_row_id = s.src_row_id
    WHERE  w.reject_reason IS NOT NULL;
    log_step('Step 3: rejected rows saved = ' || SQL%ROWCOUNT);
    COMMIT;

    -- STEP 4: countries
    v_step := '4 countries';
    INSERT INTO country (country_name)
    SELECT DISTINCT country_name FROM stg_work WHERE reject_reason IS NULL;
    log_step('Step 4: countries = ' || SQL%ROWCOUNT);

    -- STEP 5: customers
    v_step := '5 customers';
    INSERT INTO customer (customer_id, country_id, is_guest)
    SELECT customer_id, country_id, 'N'
    FROM (SELECT w.customer_id, c.country_id,
                 ROW_NUMBER() OVER (PARTITION BY w.customer_id
                                    ORDER BY COUNT(*) DESC, c.country_id) AS rn
          FROM   stg_work w
          JOIN   country c ON c.country_name = w.country_name
          WHERE  w.reject_reason IS NULL AND w.customer_id IS NOT NULL
          GROUP  BY w.customer_id, c.country_id)
    WHERE rn = 1;
    log_step('Step 5: customers = ' || SQL%ROWCOUNT || ' (plus the GUEST row)');
    COMMIT;

    -- STEP 6: products
    v_step := '6 products';
    INSERT INTO product (stock_code, description, unit_price)
    SELECT stock_code,
           SUBSTR(NVL(MAX(description) KEEP (DENSE_RANK LAST ORDER BY invoice_date),
                      NVL(MAX(description), 'UNKNOWN')), 1, 200),
           ROUND(MAX(unit_price) KEEP (DENSE_RANK LAST ORDER BY invoice_date), 2)
    FROM   stg_work
    WHERE  reject_reason IS NULL
    GROUP  BY stock_code;
    log_step('Step 6: products = ' || SQL%ROWCOUNT);
    COMMIT;

    -- STEP 7: generated categories and suppliers
    v_step := '7 categories and suppliers';
    INSERT INTO category (category_name) VALUES ('Lighting and Candles');
    INSERT INTO category (category_name) VALUES ('Bags and Storage');
    INSERT INTO category (category_name) VALUES ('Kitchen and Dining');
    INSERT INTO category (category_name) VALUES ('Home Decor');
    INSERT INTO category (category_name) VALUES ('Gifts and Stationery');
    INSERT INTO category (category_name) VALUES ('Toys and Party');
    INSERT INTO category (category_name) VALUES ('Garden and Outdoor');
    INSERT INTO category (category_name) VALUES ('General Merchandise');

    INSERT INTO supplier (supplier_name) VALUES ('Northern Wholesale Ltd');
    INSERT INTO supplier (supplier_name) VALUES ('Kigali Home Supplies');
    INSERT INTO supplier (supplier_name) VALUES ('Lakeside Trading Co');
    INSERT INTO supplier (supplier_name) VALUES ('Eastern Imports Ltd');
    INSERT INTO supplier (supplier_name) VALUES ('Highland Distributors');

    UPDATE product p
    SET p.category_id = (
      SELECT c.category_id
      FROM   category c
      WHERE  c.category_name = CASE
        WHEN REGEXP_LIKE(UPPER(p.description), 'LIGHT|CANDLE|LANTERN|LAMP|HOLDER')
          THEN 'Lighting and Candles'
        WHEN REGEXP_LIKE(UPPER(p.description), 'BAG|BOX|BASKET|JAR|STORAGE|CASE|TRUNK')
          THEN 'Bags and Storage'
        WHEN REGEXP_LIKE(UPPER(p.description), 'MUG|CUP|PLATE|BOWL|CAKE|SPOON|GLASS|KITCHEN|LUNCH|JUG|TEAPOT|APRON')
          THEN 'Kitchen and Dining'
        WHEN REGEXP_LIKE(UPPER(p.description), 'FRAME|CLOCK|SIGN|HEART|CUSHION|MIRROR|WALL|DOORMAT|VINTAGE|DECORATION|ORNAMENT')
          THEN 'Home Decor'
        WHEN REGEXP_LIKE(UPPER(p.description), 'CARD|WRAP|GIFT|RIBBON|TAG|PAPER|STICKER|NOTEBOOK')
          THEN 'Gifts and Stationery'
        WHEN REGEXP_LIKE(UPPER(p.description), 'TOY|GAME|DOLL|PUZZLE|PLAYING|CHILDREN|KIDS|PARTY')
          THEN 'Toys and Party'
        WHEN REGEXP_LIKE(UPPER(p.description), 'GARDEN|BIRD|PLANT|FLOWER|SEED|WATERING|OUTDOOR')
          THEN 'Garden and Outdoor'
        ELSE 'General Merchandise'
      END);
    log_step('Step 7: categories assigned to products = ' || SQL%ROWCOUNT);

    UPDATE product p
    SET p.supplier_id = (
      SELECT s.supplier_id
      FROM   supplier s
      WHERE  s.supplier_name = DECODE(MOD(p.category_id, 5),
               0, 'Northern Wholesale Ltd',
               1, 'Kigali Home Supplies',
               2, 'Lakeside Trading Co',
               3, 'Eastern Imports Ltd',
                  'Highland Distributors'));
    COMMIT;

    -- STEP 8: invoices (no customer = GUEST, id 0)
    v_step := '8 invoices';
    INSERT INTO invoice (invoice_no, customer_id, country_id, invoice_date)
    SELECT w.invoice_no,
           NVL(MAX(w.customer_id), 0),
           MIN(c.country_id),
           MIN(w.invoice_date)
    FROM   stg_work w
    JOIN   country c ON c.country_name = w.country_name
    WHERE  w.reject_reason IS NULL AND w.is_cancel = 'N'
    GROUP  BY w.invoice_no;
    log_step('Step 8: invoices = ' || SQL%ROWCOUNT);
    COMMIT;

    -- STEP 9: invoice lines
    v_step := '9 invoice lines';
    INSERT INTO invoice_line (invoice_id, product_id, quantity, unit_price)
    SELECT i.invoice_id, p.product_id, w.quantity, ROUND(w.unit_price, 2)
    FROM   stg_work w
    JOIN   invoice i ON i.invoice_no = w.invoice_no
    JOIN   product p ON p.stock_code = w.stock_code
    WHERE  w.reject_reason IS NULL AND w.is_cancel = 'N'
    ORDER  BY w.src_row_id;
    log_step('Step 9: invoice lines = ' || SQL%ROWCOUNT);
    COMMIT;

    -- STEP 10: historical returns
    v_step := '10 returns';
    INSERT INTO return_item
      (return_no, product_id, customer_id, quantity, unit_price, return_date,
       reason, status, data_source)
    SELECT w.invoice_no, p.product_id, NVL(w.customer_id, 0), ABS(w.quantity),
           ROUND(w.unit_price, 2), w.invoice_date,
           'Cancelled invoice (historical data)', 'APPROVED', 'HISTORICAL'
    FROM   stg_work w
    JOIN   product p ON p.stock_code = w.stock_code
    WHERE  w.reject_reason IS NULL AND w.is_cancel = 'Y';
    log_step('Step 10: historical returns = ' || SQL%ROWCOUNT);
    COMMIT;

    -- STEP 11: generated reorder level and current stock
    v_step := '11 stock';
    MERGE INTO product p
    USING (SELECT stock_code, SUM(quantity) AS sold
           FROM   stg_work
           WHERE  reject_reason IS NULL AND is_cancel = 'N'
           GROUP  BY stock_code) s
    ON (p.stock_code = s.stock_code)
    WHEN MATCHED THEN
      UPDATE SET p.reorder_level = GREATEST(CEIL(0.10 * s.sold), 5);

    INSERT INTO stock_level (product_id, qty_on_hand)
    SELECT product_id,
           ROUND(reorder_level * (0.6 + MOD(ORA_HASH(stock_code), 25) / 10))
    FROM   product;
    log_step('Step 11: stock levels = ' || SQL%ROWCOUNT);
    COMMIT;

    -- STEP 12: load report
    v_step := '12 report';
    SELECT COUNT(*) INTO v_staged   FROM stg_online_retail;
    SELECT COUNT(*) INTO v_sales    FROM invoice_line;
    SELECT COUNT(*) INTO v_returns  FROM return_item;
    SELECT COUNT(*) INTO v_rejected FROM rejected_rows;
    SELECT COUNT(*) INTO v_guest
    FROM   invoice_line l JOIN invoice i ON i.invoice_id = l.invoice_id
    WHERE  i.customer_id = 0;

    INSERT INTO load_report
      (rows_staged, rows_sales, rows_returns, rows_rejected, rows_guest, notes)
    VALUES
      (v_staged, v_sales, v_returns, v_rejected, v_guest,
       CASE WHEN v_staged = v_sales + v_returns + v_rejected
            THEN 'Reconciled: staged = sales + returns + rejected'
            ELSE 'MISMATCH: staged <> sales + returns + rejected' END);
    COMMIT;

    log_step('Staged=' || v_staged || ' Sales=' || v_sales || ' Returns=' || v_returns
             || ' Rejected=' || v_rejected || ' Guest lines=' || v_guest);

    BEGIN
      DBMS_STATS.GATHER_SCHEMA_STATS(ownname => USER);
    EXCEPTION WHEN OTHERS THEN NULL;
    END;
    log_step('Load finished');

  EXCEPTION
    WHEN OTHERS THEN
      ROLLBACK;
      RAISE_APPLICATION_ERROR(-20001, 'Load failed at step ' || v_step || ': ' || SQLERRM);
  END run_load;

END pkg_retail_load;
/

SHOW ERRORS

-- RUN THE LOAD (takes a few minutes)
BEGIN
  pkg_retail_load.run_load;
END;
/

-- CHECKS (take screenshots)
SELECT * FROM load_report ORDER BY report_id DESC FETCH FIRST 1 ROW ONLY;

SELECT reject_reason, COUNT(*) AS total
FROM   rejected_rows
GROUP  BY reject_reason
ORDER  BY total DESC;

SELECT 'COUNTRY' AS tbl, COUNT(*) AS total FROM country
UNION ALL SELECT 'CUSTOMER',     COUNT(*) FROM customer
UNION ALL SELECT 'PRODUCT',      COUNT(*) FROM product
UNION ALL SELECT 'INVOICE',      COUNT(*) FROM invoice
UNION ALL SELECT 'INVOICE_LINE', COUNT(*) FROM invoice_line
UNION ALL SELECT 'RETURN_ITEM',  COUNT(*) FROM return_item
UNION ALL SELECT 'STOCK_LEVEL',  COUNT(*) FROM stock_level
UNION ALL SELECT 'REJECTED_ROWS',COUNT(*) FROM rejected_rows;