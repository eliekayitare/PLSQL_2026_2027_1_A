-- =====================================================================
-- Retail Sales and Inventory Control System
-- Test script for 04_roles.sql
-- Run with F5 from any connection. It logs in as each test user by itself
-- Test data is rolled back.
-- =====================================================================
SET SERVEROUTPUT ON SIZE UNLIMITED

-- ===================== CASHIER =====================
CONNECT cashier1/"Cashier2026"@localhost:1521/XEPDB1
SET SERVEROUTPUT ON SIZE UNLIMITED
SELECT 'Logged in as ' || USER AS who FROM dual;

DECLARE
  PROCEDURE ok(p_name VARCHAR2, p_sql VARCHAR2) IS
  BEGIN
    EXECUTE IMMEDIATE p_sql;
    DBMS_OUTPUT.PUT_LINE(RPAD(p_name, 62) || 'PASS');
  EXCEPTION WHEN OTHERS THEN
    DBMS_OUTPUT.PUT_LINE(RPAD(p_name, 62) || 'FAIL  ' || SUBSTR(SQLERRM, 1, 60));
  END ok;
  PROCEDURE denied(p_name VARCHAR2, p_sql VARCHAR2) IS
  BEGIN
    EXECUTE IMMEDIATE p_sql;
    DBMS_OUTPUT.PUT_LINE(RPAD(p_name, 62) || 'FAIL  (it was allowed)');
  EXCEPTION WHEN OTHERS THEN
    DBMS_OUTPUT.PUT_LINE(RPAD(p_name, 62) ||
      CASE WHEN SQLCODE IN (-1031, -942, -6550) THEN 'PASS' ELSE 'FAIL  ' || SUBSTR(SQLERRM, 1, 50) END);
  END denied;
BEGIN
  DBMS_OUTPUT.PUT_LINE('CASHIER');
  ok    ('  can read products',        'SELECT COUNT(*) FROM retail_app.product');
  ok    ('  can record a sale (invoice)',
         'INSERT INTO retail_app.invoice (invoice_no, customer_id, country_id, invoice_date) ' ||
         'SELECT ''ROLE-TEST'', 0, MIN(country_id), SYSDATE FROM retail_app.country');
  ok    ('  can record a sale (line, trigger lowers stock)',
         'INSERT INTO retail_app.invoice_line (invoice_id, product_id, quantity, unit_price) ' ||
         'SELECT i.invoice_id, (SELECT MIN(product_id) FROM retail_app.stock_level WHERE qty_on_hand > 1), 1, 1 ' ||
         'FROM retail_app.invoice i WHERE i.invoice_no = ''ROLE-TEST''');
  denied('  cannot change a price',     'UPDATE retail_app.product SET unit_price = unit_price WHERE 1 = 0');
  denied('  cannot read the audit log', 'SELECT COUNT(*) FROM retail_app.audit_log');
  denied('  cannot approve prices',     'BEGIN retail_app.pkg_rules.approve_price(1); END;');
  ROLLBACK;
END;
/

-- ===================== MANAGER =====================
CONNECT manager1/"Manager2026"@localhost:1521/XEPDB1
SET SERVEROUTPUT ON SIZE UNLIMITED
SELECT 'Logged in as ' || USER AS who FROM dual;

DECLARE
  PROCEDURE ok(p_name VARCHAR2, p_sql VARCHAR2) IS
  BEGIN
    EXECUTE IMMEDIATE p_sql;
    DBMS_OUTPUT.PUT_LINE(RPAD(p_name, 62) || 'PASS');
  EXCEPTION WHEN OTHERS THEN
    DBMS_OUTPUT.PUT_LINE(RPAD(p_name, 62) || 'FAIL  ' || SUBSTR(SQLERRM, 1, 60));
  END ok;
  PROCEDURE denied(p_name VARCHAR2, p_sql VARCHAR2) IS
  BEGIN
    EXECUTE IMMEDIATE p_sql;
    DBMS_OUTPUT.PUT_LINE(RPAD(p_name, 62) || 'FAIL  (it was allowed)');
  EXCEPTION WHEN OTHERS THEN
    DBMS_OUTPUT.PUT_LINE(RPAD(p_name, 62) ||
      CASE WHEN SQLCODE IN (-1031, -942, -6550) THEN 'PASS' ELSE 'FAIL  ' || SUBSTR(SQLERRM, 1, 50) END);
  END denied;
BEGIN
  DBMS_OUTPUT.PUT_LINE('MANAGER');
  ok    ('  can read purchase orders',  'SELECT COUNT(*) FROM retail_app.purchase_order');
  ok    ('  can create a purchase order',
         'INSERT INTO retail_app.purchase_order (supplier_id, product_id, qty_ordered) ' ||
         'SELECT supplier_id, product_id, 5 FROM retail_app.product WHERE ROWNUM = 1');
  ok    ('  can change a reorder level', 'UPDATE retail_app.product SET reorder_level = reorder_level WHERE 1 = 0');
  -- the manager may approve: reaching our own "not found" error (-20006) proves the right to run it
  BEGIN
    retail_app.pkg_rules.approve_price(999999);
  EXCEPTION WHEN OTHERS THEN
    DBMS_OUTPUT.PUT_LINE(RPAD('  can approve price requests (reaches the rule)', 62) ||
      CASE WHEN SQLCODE = -20006 THEN 'PASS' ELSE 'FAIL  ' || SUBSTR(SQLERRM, 1, 50) END);
  END;
  denied('  cannot read the audit log',  'SELECT COUNT(*) FROM retail_app.audit_log');
  denied('  cannot delete an invoice',   'DELETE FROM retail_app.invoice WHERE 1 = 0');
  ROLLBACK;
END;
/

-- ===================== ANALYST =====================
CONNECT analyst1/"Analyst2026"@localhost:1521/XEPDB1
SET SERVEROUTPUT ON SIZE UNLIMITED
SELECT 'Logged in as ' || USER AS who FROM dual;

DECLARE
  PROCEDURE ok(p_name VARCHAR2, p_sql VARCHAR2) IS
  BEGIN
    EXECUTE IMMEDIATE p_sql;
    DBMS_OUTPUT.PUT_LINE(RPAD(p_name, 62) || 'PASS');
  EXCEPTION WHEN OTHERS THEN
    DBMS_OUTPUT.PUT_LINE(RPAD(p_name, 62) || 'FAIL  ' || SUBSTR(SQLERRM, 1, 60));
  END ok;
  PROCEDURE denied(p_name VARCHAR2, p_sql VARCHAR2) IS
  BEGIN
    EXECUTE IMMEDIATE p_sql;
    DBMS_OUTPUT.PUT_LINE(RPAD(p_name, 62) || 'FAIL  (it was allowed)');
  EXCEPTION WHEN OTHERS THEN
    DBMS_OUTPUT.PUT_LINE(RPAD(p_name, 62) ||
      CASE WHEN SQLCODE IN (-1031, -942, -6550) THEN 'PASS' ELSE 'FAIL  ' || SUBSTR(SQLERRM, 1, 50) END);
  END denied;
BEGIN
  DBMS_OUTPUT.PUT_LINE('ANALYST');
  ok    ('  can read the sales report view',  'SELECT COUNT(*) FROM retail_app.v_sales_detail');
  ok    ('  can read the stock report view',  'SELECT COUNT(*) FROM retail_app.v_product_stock');
  denied('  cannot read customer details',    'SELECT COUNT(*) FROM retail_app.customer');
  denied('  cannot read the invoice table',   'SELECT COUNT(*) FROM retail_app.invoice');
  denied('  cannot change products',          'DELETE FROM retail_app.product WHERE 1 = 0');
  denied('  cannot read the audit log',       'SELECT COUNT(*) FROM retail_app.audit_log');
END;
/

-- ===================== ADMIN =====================
CONNECT admin1/"Admin2026"@localhost:1521/XEPDB1
SET SERVEROUTPUT ON SIZE UNLIMITED
SELECT 'Logged in as ' || USER AS who FROM dual;

DECLARE
  PROCEDURE ok(p_name VARCHAR2, p_sql VARCHAR2) IS
  BEGIN
    EXECUTE IMMEDIATE p_sql;
    DBMS_OUTPUT.PUT_LINE(RPAD(p_name, 62) || 'PASS');
  EXCEPTION WHEN OTHERS THEN
    DBMS_OUTPUT.PUT_LINE(RPAD(p_name, 62) || 'FAIL  ' || SUBSTR(SQLERRM, 1, 60));
  END ok;
  PROCEDURE denied(p_name VARCHAR2, p_sql VARCHAR2) IS
  BEGIN
    EXECUTE IMMEDIATE p_sql;
    DBMS_OUTPUT.PUT_LINE(RPAD(p_name, 62) || 'FAIL  (it was allowed)');
  EXCEPTION WHEN OTHERS THEN
    DBMS_OUTPUT.PUT_LINE(RPAD(p_name, 62) ||
      CASE WHEN SQLCODE IN (-1031, -942, -6550) THEN 'PASS' ELSE 'FAIL  ' || SUBSTR(SQLERRM, 1, 50) END);
  END denied;
BEGIN
  DBMS_OUTPUT.PUT_LINE('ADMIN');
  ok    ('  can read the audit log',        'SELECT COUNT(*) FROM retail_app.audit_log');
  ok    ('  can read the rejected rows',    'SELECT COUNT(*) FROM retail_app.rejected_rows');
  ok    ('  can read the load report',      'SELECT COUNT(*) FROM retail_app.load_report');
  ok    ('  can manage categories',         'UPDATE retail_app.category SET category_name = category_name WHERE 1 = 0');
  denied('  cannot record a sale',          'INSERT INTO retail_app.invoice (invoice_no) VALUES (''X'')');
  denied('  cannot delete audit entries',   'DELETE FROM retail_app.audit_log WHERE 1 = 0');
END;
/

-- back to the project owner
CONNECT retail_app/"Retail2026!"@localhost:1521/XEPDB1
SELECT 'Back as ' || USER AS who FROM dual;