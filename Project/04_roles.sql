-- =====================================================================
-- Retail Sales and Inventory Control System
-- Script 04: Oracle roles, test users, grants
--
-- RUN THIS ONE AS  SYSTEM  ON  XEPDB1  (not as RETAIL_APP).
-- Creating roles and users needs DBA rights. Check first:
--     SELECT USER, SYS_CONTEXT('USERENV','CON_NAME') FROM dual;
--     -> must show SYSTEM and XEPDB1
-- It can be run again (it removes the old
-- test users and roles first).
--
-- ROLES
--   RETAIL_CASHIER  records sales and returns, reads prices and stock
--   RETAIL_MANAGER  cashier + approvals, purchase orders, price changes
--   RETAIL_ANALYST  read-only reports, NO customer details
--   RETAIL_ADMIN    users, products, data load, audit log, rejected rows
-- TEST USERS (one per role)
--   CASHIER1 / Cashier2026   MANAGER1 / Manager2026
--   ANALYST1 / Analyst2026   ADMIN1   / Admin2026
-- =====================================================================
SET SERVEROUTPUT ON SIZE UNLIMITED

SELECT USER AS connected_as, SYS_CONTEXT('USERENV','CON_NAME') AS container FROM dual;

-- ---------- remove old test users and roles (so the script can be re-run) ----------
BEGIN
  FOR u IN (SELECT username FROM dba_users
            WHERE  username IN ('CASHIER1','MANAGER1','ANALYST1','ADMIN1')) LOOP
    EXECUTE IMMEDIATE 'DROP USER ' || u.username || ' CASCADE';
  END LOOP;
  FOR r IN (SELECT role FROM dba_roles
            WHERE  role IN ('RETAIL_CASHIER','RETAIL_MANAGER','RETAIL_ANALYST','RETAIL_ADMIN')) LOOP
    EXECUTE IMMEDIATE 'DROP ROLE ' || r.role;
  END LOOP;
END;
/

-- ---------- views for the analyst: no customer details ----------
CREATE OR REPLACE VIEW retail_app.v_product_stock AS
SELECT p.product_id, p.stock_code, p.description,
       c.category_name, s.supplier_name,
       sl.qty_on_hand, p.reorder_level,
       CASE WHEN sl.qty_on_hand < p.reorder_level THEN 'LOW' ELSE 'OK' END AS stock_status
FROM   retail_app.product p
JOIN   retail_app.stock_level sl ON sl.product_id = p.product_id
LEFT   JOIN retail_app.category c ON c.category_id = p.category_id
LEFT   JOIN retail_app.supplier s ON s.supplier_id = p.supplier_id;

CREATE OR REPLACE VIEW retail_app.v_sales_detail AS
SELECT i.invoice_no, i.invoice_date, co.country_name,
       p.stock_code, p.description, c.category_name,
       l.quantity, l.unit_price, l.line_total,
       CASE WHEN i.customer_id = 0 THEN 'Y' ELSE 'N' END AS guest_sale
FROM   retail_app.invoice_line l
JOIN   retail_app.invoice i   ON i.invoice_id  = l.invoice_id
JOIN   retail_app.product p   ON p.product_id  = l.product_id
JOIN   retail_app.country co  ON co.country_id = i.country_id
LEFT   JOIN retail_app.category c ON c.category_id = p.category_id;

-- ---------- roles ----------
CREATE ROLE retail_cashier;
CREATE ROLE retail_manager;
CREATE ROLE retail_analyst;
CREATE ROLE retail_admin;

GRANT CREATE SESSION TO retail_cashier;
GRANT CREATE SESSION TO retail_manager;
GRANT CREATE SESSION TO retail_analyst;
GRANT CREATE SESSION TO retail_admin;

-- ---------- CASHIER: sell, return, look up ----------
GRANT SELECT ON retail_app.product       TO retail_cashier;
GRANT SELECT ON retail_app.category      TO retail_cashier;
GRANT SELECT ON retail_app.country       TO retail_cashier;
GRANT SELECT ON retail_app.customer      TO retail_cashier;
GRANT SELECT ON retail_app.stock_level   TO retail_cashier;
GRANT SELECT ON retail_app.reorder_alert TO retail_cashier;
GRANT SELECT ON retail_app.invoice       TO retail_cashier;
GRANT SELECT ON retail_app.invoice_line  TO retail_cashier;
GRANT SELECT ON retail_app.return_item   TO retail_cashier;
GRANT INSERT ON retail_app.invoice       TO retail_cashier;
GRANT INSERT ON retail_app.invoice_line  TO retail_cashier;
GRANT INSERT ON retail_app.return_item   TO retail_cashier;
-- (the triggers update stock with the owner's rights, so the cashier needs nothing more)

-- ---------- MANAGER: everything a cashier does, plus approvals and purchasing ----------
GRANT retail_cashier TO retail_manager;
GRANT SELECT ON retail_app.supplier             TO retail_manager;
GRANT SELECT ON retail_app.stock_movement       TO retail_manager;
GRANT SELECT ON retail_app.purchase_order       TO retail_manager;
GRANT SELECT ON retail_app.price_change_request TO retail_manager;
GRANT SELECT ON retail_app.v_product_stock      TO retail_manager;
GRANT SELECT ON retail_app.v_sales_detail       TO retail_manager;
GRANT INSERT, UPDATE ON retail_app.purchase_order TO retail_manager;
GRANT UPDATE (unit_price, reorder_level) ON retail_app.product TO retail_manager;
GRANT EXECUTE ON retail_app.pkg_rules TO retail_manager;   -- approve_price, approve_return

-- ---------- ANALYST: views only, no customer details ----------
GRANT SELECT ON retail_app.v_product_stock TO retail_analyst;
GRANT SELECT ON retail_app.v_sales_detail  TO retail_analyst;

-- ---------- ADMIN: reference data, users, data load, audit ----------
GRANT SELECT ON retail_app.product            TO retail_admin;
GRANT SELECT ON retail_app.category           TO retail_admin;
GRANT SELECT ON retail_app.supplier           TO retail_admin;
GRANT SELECT ON retail_app.customer           TO retail_admin;
GRANT SELECT ON retail_app.country            TO retail_admin;
GRANT SELECT ON retail_app.stock_level        TO retail_admin;
GRANT SELECT ON retail_app.stock_movement     TO retail_admin;
GRANT SELECT ON retail_app.invoice            TO retail_admin;
GRANT SELECT ON retail_app.invoice_line       TO retail_admin;
GRANT SELECT ON retail_app.return_item        TO retail_admin;
GRANT SELECT ON retail_app.purchase_order     TO retail_admin;
GRANT SELECT ON retail_app.price_change_request TO retail_admin;
GRANT SELECT ON retail_app.reorder_alert      TO retail_admin;
GRANT SELECT ON retail_app.app_user           TO retail_admin;
GRANT SELECT ON retail_app.audit_log          TO retail_admin;
GRANT SELECT ON retail_app.rejected_rows      TO retail_admin;
GRANT SELECT ON retail_app.load_report        TO retail_admin;
GRANT SELECT ON retail_app.non_product_code   TO retail_admin;
GRANT SELECT ON retail_app.v_product_stock    TO retail_admin;
GRANT SELECT ON retail_app.v_sales_detail     TO retail_admin;
GRANT INSERT, UPDATE ON retail_app.product          TO retail_admin;
GRANT INSERT, UPDATE ON retail_app.category         TO retail_admin;
GRANT INSERT, UPDATE ON retail_app.supplier         TO retail_admin;
GRANT INSERT, UPDATE ON retail_app.app_user         TO retail_admin;
GRANT INSERT, UPDATE ON retail_app.non_product_code TO retail_admin;
GRANT EXECUTE ON retail_app.pkg_rules       TO retail_admin;
GRANT EXECUTE ON retail_app.pkg_retail_load TO retail_admin;

-- ---------- test users, one per role ----------
CREATE USER cashier1 IDENTIFIED BY "Cashier2026";
CREATE USER manager1 IDENTIFIED BY "Manager2026";
CREATE USER analyst1 IDENTIFIED BY "Analyst2026";
CREATE USER admin1   IDENTIFIED BY "Admin2026";

GRANT retail_cashier TO cashier1;
GRANT retail_manager TO manager1;
GRANT retail_analyst TO analyst1;
GRANT retail_admin   TO admin1;

-- ---------- PROOF (take screenshots) ----------
SELECT grantee AS role_or_user, granted_role
FROM   dba_role_privs
WHERE  grantee IN ('CASHIER1','MANAGER1','ANALYST1','ADMIN1',
                   'RETAIL_CASHIER','RETAIL_MANAGER','RETAIL_ANALYST','RETAIL_ADMIN')
ORDER  BY grantee;

SELECT grantee AS role_name, table_name, LISTAGG(privilege, ', ') WITHIN GROUP (ORDER BY privilege) AS privileges
FROM   dba_tab_privs
WHERE  grantee LIKE 'RETAIL\_%' ESCAPE '\'
GROUP  BY grantee, table_name
ORDER  BY grantee, table_name;