-- =====================================================================
-- Retail Sales and Inventory Control System  (Oracle 21c XE, PL/SQL)
-- Script 01: tables, keys, constraints, indexes, seed data
-- Run as user RETAIL_APP in XEPDB1 (SQL Developer: open worksheet)
-- =====================================================================

-- ---------- Reference tables ----------
CREATE TABLE country (
  country_id    NUMBER GENERATED ALWAYS AS IDENTITY,
  country_name  VARCHAR2(100) NOT NULL,
  CONSTRAINT pk_country      PRIMARY KEY (country_id),
  CONSTRAINT uq_country_name UNIQUE (country_name)
);

CREATE TABLE category (
  category_id    NUMBER GENERATED ALWAYS AS IDENTITY,
  category_name  VARCHAR2(80) NOT NULL,
  CONSTRAINT pk_category      PRIMARY KEY (category_id),
  CONSTRAINT uq_category_name UNIQUE (category_name)
);

CREATE TABLE supplier (
  supplier_id    NUMBER GENERATED ALWAYS AS IDENTITY,
  supplier_name  VARCHAR2(100) NOT NULL,
  contact_email  VARCHAR2(100),
  CONSTRAINT pk_supplier      PRIMARY KEY (supplier_id),
  CONSTRAINT uq_supplier_name UNIQUE (supplier_name)
);

-- ---------- Customers (customer_id 0 = GUEST placeholder) ----------
CREATE TABLE customer (
  customer_id    NUMBER NOT NULL,                 -- original CustomerID from the data
  customer_name  VARCHAR2(100),
  country_id     NUMBER,
  is_guest       CHAR(1) DEFAULT 'N' NOT NULL,
  created_at     DATE DEFAULT SYSDATE NOT NULL,
  CONSTRAINT pk_customer         PRIMARY KEY (customer_id),
  CONSTRAINT fk_customer_country FOREIGN KEY (country_id) REFERENCES country (country_id),
  CONSTRAINT ck_customer_guest   CHECK (is_guest IN ('Y','N'))
);

-- ---------- Products and stock ----------
CREATE TABLE product (
  product_id     NUMBER GENERATED ALWAYS AS IDENTITY,
  stock_code     VARCHAR2(20)  NOT NULL,          -- stored in UPPER case
  description    VARCHAR2(200) NOT NULL,
  unit_price     NUMBER(10,2)  NOT NULL,          -- current list price
  category_id    NUMBER,
  supplier_id    NUMBER,
  reorder_level  NUMBER DEFAULT 10 NOT NULL,
  is_active      CHAR(1) DEFAULT 'Y' NOT NULL,
  CONSTRAINT pk_product          PRIMARY KEY (product_id),
  CONSTRAINT uq_product_code     UNIQUE (stock_code),
  CONSTRAINT fk_product_category FOREIGN KEY (category_id) REFERENCES category (category_id),
  CONSTRAINT fk_product_supplier FOREIGN KEY (supplier_id) REFERENCES supplier (supplier_id),
  CONSTRAINT ck_product_price    CHECK (unit_price > 0),
  CONSTRAINT ck_product_reorder  CHECK (reorder_level >= 0),
  CONSTRAINT ck_product_active   CHECK (is_active IN ('Y','N'))
);

CREATE TABLE stock_level (
  product_id    NUMBER NOT NULL,
  qty_on_hand   NUMBER DEFAULT 0 NOT NULL,
  last_updated  DATE DEFAULT SYSDATE NOT NULL,
  CONSTRAINT pk_stock_level   PRIMARY KEY (product_id),
  CONSTRAINT fk_stock_product FOREIGN KEY (product_id) REFERENCES product (product_id),
  CONSTRAINT ck_stock_qty     CHECK (qty_on_hand >= 0)
);

-- ---------- Sales ----------
CREATE TABLE invoice (
  invoice_id    NUMBER GENERATED ALWAYS AS IDENTITY,
  invoice_no    VARCHAR2(20) NOT NULL,
  customer_id   NUMBER NOT NULL,                  -- 0 = GUEST
  country_id    NUMBER NOT NULL,
  invoice_date  DATE NOT NULL,
  created_by    VARCHAR2(50) DEFAULT USER NOT NULL,
  CONSTRAINT pk_invoice          PRIMARY KEY (invoice_id),
  CONSTRAINT uq_invoice_no       UNIQUE (invoice_no),
  CONSTRAINT fk_invoice_customer FOREIGN KEY (customer_id) REFERENCES customer (customer_id),
  CONSTRAINT fk_invoice_country  FOREIGN KEY (country_id)  REFERENCES country (country_id)
);

CREATE TABLE invoice_line (
  line_id     NUMBER GENERATED ALWAYS AS IDENTITY,
  invoice_id  NUMBER NOT NULL,
  product_id  NUMBER NOT NULL,
  quantity    NUMBER NOT NULL,
  unit_price  NUMBER(10,2) NOT NULL,
  line_total  NUMBER GENERATED ALWAYS AS (quantity * unit_price) VIRTUAL,
  CONSTRAINT pk_invoice_line    PRIMARY KEY (line_id),
  CONSTRAINT fk_line_invoice    FOREIGN KEY (invoice_id) REFERENCES invoice (invoice_id),
  CONSTRAINT fk_line_product    FOREIGN KEY (product_id) REFERENCES product (product_id),
  CONSTRAINT ck_line_qty        CHECK (quantity > 0),
  CONSTRAINT ck_line_price      CHECK (unit_price > 0)
);

-- ---------- Returns (cancelled "C" invoices go here) ----------
CREATE TABLE return_item (
  return_id        NUMBER GENERATED ALWAYS AS IDENTITY,
  return_no        VARCHAR2(20) NOT NULL,
  invoice_line_id  NUMBER,                        -- original sale line, NULL for historical data
  product_id       NUMBER NOT NULL,
  customer_id      NUMBER NOT NULL,
  quantity         NUMBER NOT NULL,
  unit_price       NUMBER(10,2) NOT NULL,
  return_date      DATE NOT NULL,
  reason           VARCHAR2(200),
  status           VARCHAR2(10) DEFAULT 'APPROVED' NOT NULL,
  approved_by      VARCHAR2(50),
  data_source      VARCHAR2(10) DEFAULT 'SYSTEM' NOT NULL,  -- HISTORICAL = loaded from the dataset
  CONSTRAINT pk_return_item     PRIMARY KEY (return_id),
  CONSTRAINT fk_return_line     FOREIGN KEY (invoice_line_id) REFERENCES invoice_line (line_id),
  CONSTRAINT fk_return_product  FOREIGN KEY (product_id)  REFERENCES product (product_id),
  CONSTRAINT fk_return_customer FOREIGN KEY (customer_id) REFERENCES customer (customer_id),
  CONSTRAINT ck_return_qty      CHECK (quantity > 0),
  CONSTRAINT ck_return_price    CHECK (unit_price > 0),
  CONSTRAINT ck_return_status   CHECK (status IN ('PENDING','APPROVED','REJECTED')),
  CONSTRAINT ck_return_source   CHECK (data_source IN ('SYSTEM','HISTORICAL')),
  -- new returns must point to the sale line; only historical data may lack it
  CONSTRAINT ck_return_link     CHECK (invoice_line_id IS NOT NULL OR data_source = 'HISTORICAL')
);

-- ---------- Purchasing ----------
CREATE TABLE purchase_order (
  po_id          NUMBER GENERATED ALWAYS AS IDENTITY,
  supplier_id    NUMBER NOT NULL,
  product_id     NUMBER NOT NULL,
  qty_ordered    NUMBER NOT NULL,
  order_date     DATE DEFAULT SYSDATE NOT NULL,
  received_date  DATE,
  status         VARCHAR2(10) DEFAULT 'OPEN' NOT NULL,
  created_by     VARCHAR2(50) DEFAULT USER NOT NULL,
  CONSTRAINT pk_purchase_order PRIMARY KEY (po_id),
  CONSTRAINT fk_po_supplier    FOREIGN KEY (supplier_id) REFERENCES supplier (supplier_id),
  CONSTRAINT fk_po_product     FOREIGN KEY (product_id)  REFERENCES product (product_id),
  CONSTRAINT ck_po_qty         CHECK (qty_ordered > 0),
  CONSTRAINT ck_po_status      CHECK (status IN ('OPEN','RECEIVED','CANCELLED'))
);

-- ---------- Stock ledger: every change to stock is one row ----------
CREATE TABLE stock_movement (
  movement_id      NUMBER GENERATED ALWAYS AS IDENTITY,
  product_id       NUMBER NOT NULL,
  movement_type    VARCHAR2(10) NOT NULL,         -- direction comes from the type
  quantity         NUMBER NOT NULL,
  movement_date    DATE DEFAULT SYSDATE NOT NULL,
  invoice_line_id  NUMBER,
  return_id        NUMBER,
  po_id            NUMBER,
  CONSTRAINT pk_stock_movement PRIMARY KEY (movement_id),
  CONSTRAINT fk_move_product   FOREIGN KEY (product_id)      REFERENCES product (product_id),
  CONSTRAINT fk_move_line      FOREIGN KEY (invoice_line_id) REFERENCES invoice_line (line_id),
  CONSTRAINT fk_move_return    FOREIGN KEY (return_id)       REFERENCES return_item (return_id),
  CONSTRAINT fk_move_po        FOREIGN KEY (po_id)           REFERENCES purchase_order (po_id),
  CONSTRAINT ck_move_type      CHECK (movement_type IN ('SALE','RETURN','DELIVERY','ADJUST')),
  CONSTRAINT ck_move_qty       CHECK (quantity > 0),
  -- each movement type must carry exactly its own reference
  CONSTRAINT ck_move_ref       CHECK (
       (movement_type = 'SALE'     AND invoice_line_id IS NOT NULL AND return_id IS NULL     AND po_id IS NULL)
    OR (movement_type = 'RETURN'   AND return_id       IS NOT NULL AND invoice_line_id IS NULL AND po_id IS NULL)
    OR (movement_type = 'DELIVERY' AND po_id           IS NOT NULL AND invoice_line_id IS NULL AND return_id IS NULL)
    OR (movement_type = 'ADJUST'   AND invoice_line_id IS NULL     AND return_id IS NULL     AND po_id IS NULL) )
);

CREATE TABLE reorder_alert (
  alert_id         NUMBER GENERATED ALWAYS AS IDENTITY,
  product_id       NUMBER NOT NULL,
  stock_at_alert   NUMBER NOT NULL,
  reorder_level    NUMBER NOT NULL,
  status           VARCHAR2(10) DEFAULT 'OPEN' NOT NULL,
  created_at       DATE DEFAULT SYSDATE NOT NULL,
  closed_at        DATE,
  CONSTRAINT pk_reorder_alert  PRIMARY KEY (alert_id),
  CONSTRAINT fk_alert_product  FOREIGN KEY (product_id) REFERENCES product (product_id),
  CONSTRAINT ck_alert_status   CHECK (status IN ('OPEN','CLOSED'))
);

-- ---------- Price change approval (business rule: large price changes need a manager) ----------
CREATE TABLE price_change_request (
  request_id    NUMBER GENERATED ALWAYS AS IDENTITY,
  product_id    NUMBER NOT NULL,
  old_price     NUMBER(10,2) NOT NULL,
  new_price     NUMBER(10,2) NOT NULL,
  requested_by  VARCHAR2(50) DEFAULT USER NOT NULL,
  requested_at  DATE DEFAULT SYSDATE NOT NULL,
  status        VARCHAR2(10) DEFAULT 'PENDING' NOT NULL,
  approved_by   VARCHAR2(50),
  approved_at   DATE,
  CONSTRAINT pk_price_change    PRIMARY KEY (request_id),
  CONSTRAINT fk_pcr_product     FOREIGN KEY (product_id) REFERENCES product (product_id),
  CONSTRAINT ck_pcr_old_price   CHECK (old_price > 0),
  CONSTRAINT ck_pcr_new_price   CHECK (new_price > 0),
  CONSTRAINT ck_pcr_status      CHECK (status IN ('PENDING','APPROVED','REJECTED'))
);

-- ---------- Users and audit ----------
CREATE TABLE app_user (
  user_id     NUMBER GENERATED ALWAYS AS IDENTITY,
  username    VARCHAR2(50)  NOT NULL,
  full_name   VARCHAR2(100) NOT NULL,
  role_name   VARCHAR2(10)  NOT NULL,
  is_active   CHAR(1) DEFAULT 'Y' NOT NULL,
  created_at  DATE DEFAULT SYSDATE NOT NULL,
  CONSTRAINT pk_app_user      PRIMARY KEY (user_id),
  CONSTRAINT uq_app_username  UNIQUE (username),
  CONSTRAINT ck_app_role      CHECK (role_name IN ('CASHIER','MANAGER','ANALYST','ADMIN')),
  CONSTRAINT ck_app_active    CHECK (is_active IN ('Y','N'))
);

CREATE TABLE audit_log (
  audit_id    NUMBER GENERATED ALWAYS AS IDENTITY,
  table_name  VARCHAR2(40)  NOT NULL,
  record_id   VARCHAR2(40),
  action      VARCHAR2(10)  NOT NULL,
  old_value   VARCHAR2(4000),
  new_value   VARCHAR2(4000),
  changed_by  VARCHAR2(50) DEFAULT USER NOT NULL,
  changed_at  TIMESTAMP DEFAULT SYSTIMESTAMP NOT NULL,
  CONSTRAINT pk_audit_log    PRIMARY KEY (audit_id),
  CONSTRAINT ck_audit_action CHECK (action IN ('INSERT','UPDATE','DELETE'))
);

-- ---------- Data loading support ----------
CREATE TABLE non_product_code (
  stock_code  VARCHAR2(20) NOT NULL,
  reason      VARCHAR2(100) NOT NULL,
  CONSTRAINT pk_non_product_code PRIMARY KEY (stock_code)
);

CREATE TABLE rejected_rows (
  reject_id      NUMBER GENERATED ALWAYS AS IDENTITY,
  src_row_id     NUMBER,                          -- row number in STG_ONLINE_RETAIL
  invoice_no     VARCHAR2(50),
  stock_code     VARCHAR2(50),
  description    VARCHAR2(500),
  quantity       VARCHAR2(50),
  invoice_date   VARCHAR2(50),
  unit_price     VARCHAR2(50),
  customer_id    VARCHAR2(50),
  country        VARCHAR2(100),
  reject_reason  VARCHAR2(100) NOT NULL,
  rejected_at    TIMESTAMP DEFAULT SYSTIMESTAMP NOT NULL,
  CONSTRAINT pk_rejected_rows PRIMARY KEY (reject_id)
);

CREATE TABLE load_report (
  report_id        NUMBER GENERATED ALWAYS AS IDENTITY,
  run_at           TIMESTAMP DEFAULT SYSTIMESTAMP NOT NULL,
  rows_staged      NUMBER,
  rows_sales       NUMBER,
  rows_returns     NUMBER,
  rows_rejected    NUMBER,
  rows_guest       NUMBER,
  notes            VARCHAR2(500),
  CONSTRAINT pk_load_report PRIMARY KEY (report_id)
);

-- ---------- Indexes on foreign keys and common filters ----------
CREATE INDEX ix_invoice_customer ON invoice (customer_id);
CREATE INDEX ix_invoice_country  ON invoice (country_id);
CREATE INDEX ix_invoice_date     ON invoice (invoice_date);
CREATE INDEX ix_line_invoice     ON invoice_line (invoice_id);
CREATE INDEX ix_line_product     ON invoice_line (product_id);
CREATE INDEX ix_return_product   ON return_item (product_id);
CREATE INDEX ix_move_product     ON stock_movement (product_id);
CREATE INDEX ix_reject_reason    ON rejected_rows (reject_reason);

-- ---------- Seed data ----------
INSERT INTO customer (customer_id, customer_name, is_guest) VALUES (0, 'GUEST', 'Y');

INSERT INTO non_product_code (stock_code, reason) VALUES ('POST',         'Postage');
INSERT INTO non_product_code (stock_code, reason) VALUES ('DOT',          'Dotcom postage');
INSERT INTO non_product_code (stock_code, reason) VALUES ('C2',           'Carriage');
INSERT INTO non_product_code (stock_code, reason) VALUES ('M',            'Manual entry');
INSERT INTO non_product_code (stock_code, reason) VALUES ('D',            'Discount');
INSERT INTO non_product_code (stock_code, reason) VALUES ('S',            'Samples');
INSERT INTO non_product_code (stock_code, reason) VALUES ('B',            'Adjust bad debt');
INSERT INTO non_product_code (stock_code, reason) VALUES ('AMAZONFEE',    'Marketplace fee');
INSERT INTO non_product_code (stock_code, reason) VALUES ('BANK CHARGES', 'Bank charges');
INSERT INTO non_product_code (stock_code, reason) VALUES ('CRUK',         'Commission');
INSERT INTO non_product_code (stock_code, reason) VALUES ('GIFT_0001_10', 'Gift voucher');
INSERT INTO non_product_code (stock_code, reason) VALUES ('GIFT_0001_20', 'Gift voucher');
INSERT INTO non_product_code (stock_code, reason) VALUES ('GIFT_0001_30', 'Gift voucher');
INSERT INTO non_product_code (stock_code, reason) VALUES ('GIFT_0001_40', 'Gift voucher');
INSERT INTO non_product_code (stock_code, reason) VALUES ('GIFT_0001_50', 'Gift voucher');

COMMIT;

-- =====================================================================
-- PROOF THAT THE TABLES EXIST 
-- =====================================================================
-- 1) All tables (expect 19 rows: 18 project tables + STG_ONLINE_RETAIL)
SELECT table_name FROM user_tables ORDER BY table_name;

-- 2) Constraints per table and type (P=primary key, R=foreign key, U=unique, C=check)
SELECT table_name, constraint_type, COUNT(*) AS total
FROM   user_constraints
WHERE  constraint_type IN ('P','R','U','C')
  AND  table_name NOT LIKE 'BIN$%'
  AND  table_name <> 'STG_ONLINE_RETAIL'
GROUP  BY table_name, constraint_type
ORDER  BY table_name, constraint_type;

-- 3) Every foreign key and the table it points to
SELECT c.table_name   AS child_table,
       c.constraint_name,
       p.table_name   AS parent_table
FROM   user_constraints c
JOIN   user_constraints p ON p.constraint_name = c.r_constraint_name
WHERE  c.constraint_type = 'R'
ORDER  BY c.table_name, c.constraint_name;