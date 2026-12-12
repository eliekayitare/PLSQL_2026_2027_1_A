-- =====================================================================
-- Retail Sales and Inventory Control System
-- Script 08: PL/SQL packages the website calls
--   PKG_ERRORS   custom (named) exceptions
--   PKG_SALES    record_sale, record_return (validation + explicit cursor + savepoints), stock_of (function)
--   PKG_ALERTS   refresh_all (explicit cursors + BULK COLLECT + FORALL)
--   PKG_REPORTS  stock_report (parameterised explicit cursor, prints with DBMS_OUTPUT)
-- All business rules live here and in the triggers, never in the website.
-- =====================================================================

-- Show DBMS_OUTPUT messages (needed by PKG_REPORTS.stock_report)
SET SERVEROUTPUT ON SIZE UNLIMITED

-- Sequences that number the invoices and returns created from the website.
-- NOCACHE avoids gaps in the numbers when the database restarts.
CREATE SEQUENCE seq_web_invoice START WITH 1 NOCACHE;
CREATE SEQUENCE seq_web_return  START WITH 1 NOCACHE;

-- ---------------------------------------------------------------------
-- Custom exceptions (the numbers match the triggers from script 03)
-- PRAGMA EXCEPTION_INIT ties each name to an error number, so callers can
-- write WHEN pkg_errors.e_insufficient_stock instead of checking SQLCODE.
--   -20001 .. -20005 : raised by the triggers (script 03)
--   -20011 .. -20016 : raised by the validation in PKG_SALES below
-- A package spec with no body is enough to hold shared declarations.
-- ---------------------------------------------------------------------
CREATE OR REPLACE PACKAGE pkg_errors AS
  e_insufficient_stock  EXCEPTION;  PRAGMA EXCEPTION_INIT(e_insufficient_stock, -20001);  -- sale larger than stock
  e_no_stock_record     EXCEPTION;  PRAGMA EXCEPTION_INIT(e_no_stock_record,    -20002);  -- product has no STOCK_LEVEL row
  e_return_too_large    EXCEPTION;  PRAGMA EXCEPTION_INIT(e_return_too_large,   -20003);  -- return above quantity sold
  e_price_needs_approval EXCEPTION; PRAGMA EXCEPTION_INIT(e_price_needs_approval, -20004); -- price change needs a manager
  e_line_locked         EXCEPTION;  PRAGMA EXCEPTION_INIT(e_line_locked,        -20005);  -- sale line can no longer be changed
  e_unknown_product     EXCEPTION;  PRAGMA EXCEPTION_INIT(e_unknown_product,    -20011);
  e_unknown_customer    EXCEPTION;  PRAGMA EXCEPTION_INIT(e_unknown_customer,   -20012);
  e_unknown_country     EXCEPTION;  PRAGMA EXCEPTION_INIT(e_unknown_country,    -20013);
  e_bad_quantity        EXCEPTION;  PRAGMA EXCEPTION_INIT(e_bad_quantity,       -20014);
  e_unknown_invoice     EXCEPTION;  PRAGMA EXCEPTION_INIT(e_unknown_invoice,    -20015);
  e_bad_price           EXCEPTION;  PRAGMA EXCEPTION_INIT(e_bad_price,          -20016);
END pkg_errors;
/
SHOW ERRORS

-- ---------------------------------------------------------------------
-- Sales and returns
-- The specification is the public interface the website sees;
-- the body (further down) holds the implementation.
-- ---------------------------------------------------------------------
CREATE OR REPLACE PACKAGE pkg_sales AS
  -- Records one sale line on a new invoice. The trigger TRG_LINE_STOCK refuses the sale
  -- if the stock is too low. p_commit = FALSE is for tests (the caller commits or rolls back).
  --   OUT p_invoice_no    : the new invoice number (WEBYYMMDD-nnnnn)
  --   OUT p_stock_left    : stock remaining after the sale
  --   OUT p_below_reorder : 'Y' if the stock is now below the reorder level, else 'N'
  PROCEDURE record_sale(p_stock_code    IN  VARCHAR2,
                        p_quantity      IN  NUMBER,
                        p_customer_id   IN  NUMBER,
                        p_country       IN  VARCHAR2,
                        p_unit_price    IN  NUMBER,
                        p_invoice_no    OUT VARCHAR2,
                        p_stock_left    OUT NUMBER,
                        p_below_reorder OUT VARCHAR2,
                        p_commit        IN  BOOLEAN DEFAULT TRUE);

  -- Records a return against an existing sale line. The compound trigger TRG_RETURN_RULES
  -- refuses returns above the quantity sold and puts the stock back.
  --   OUT p_return_no  : the new return number (RETYYMMDD-nnnnn)
  --   OUT p_stock_left : stock after the returned items were put back
  PROCEDURE record_return(p_invoice_no IN  VARCHAR2,
                          p_stock_code IN  VARCHAR2,
                          p_quantity   IN  NUMBER,
                          p_reason     IN  VARCHAR2,
                          p_return_no  OUT VARCHAR2,
                          p_stock_left OUT NUMBER,
                          p_commit     IN  BOOLEAN DEFAULT TRUE);

  -- Returns the quantity on hand for a product code (raises -20011 if unknown).
  FUNCTION stock_of(p_stock_code IN VARCHAR2) RETURN NUMBER;
END pkg_sales;
/
SHOW ERRORS

CREATE OR REPLACE PACKAGE BODY pkg_sales AS

  -- -------------------------------------------------------------------
  -- RECORD_SALE
  -- Steps: validate inputs -> create invoice -> insert line (trigger
  -- checks and lowers stock) -> read remaining stock -> commit.
  -- Any error undoes the whole sale with ROLLBACK TO sp_sale.
  -- -------------------------------------------------------------------
  PROCEDURE record_sale(p_stock_code    IN  VARCHAR2,
                        p_quantity      IN  NUMBER,
                        p_customer_id   IN  NUMBER,
                        p_country       IN  VARCHAR2,
                        p_unit_price    IN  NUMBER,
                        p_invoice_no    OUT VARCHAR2,
                        p_stock_left    OUT NUMBER,
                        p_below_reorder OUT VARCHAR2,
                        p_commit        IN  BOOLEAN DEFAULT TRUE) IS
    v_code     product.stock_code%TYPE := UPPER(TRIM(p_stock_code));  -- normalise the code typed on the website
    v_cust     customer.customer_id%TYPE := NVL(p_customer_id, 0);    -- no customer = guest (id 0)
    v_prod     product.product_id%TYPE;
    v_price    product.unit_price%TYPE;
    v_level    product.reorder_level%TYPE;
    v_country  country.country_id%TYPE;
    v_inv      invoice.invoice_id%TYPE;
    v_count    NUMBER;
  BEGIN
    -- Mark the start of this sale so only its own changes are undone on error
    SAVEPOINT sp_sale;

    -- 1) Quantity must be a positive whole number
    IF p_quantity IS NULL OR p_quantity <= 0 OR p_quantity <> TRUNC(p_quantity) THEN
      RAISE_APPLICATION_ERROR(-20014, 'Quantity must be a whole number greater than zero.');
    END IF;

    -- 2) Product must exist; also fetch its list price and reorder level
    BEGIN
      SELECT product_id, unit_price, reorder_level
      INTO   v_prod, v_price, v_level
      FROM   product WHERE stock_code = v_code;
    EXCEPTION WHEN NO_DATA_FOUND THEN
      RAISE_APPLICATION_ERROR(-20011, 'Product ' || v_code || ' does not exist.');
    END;

    -- 3) Customer must exist (COUNT(*) never raises NO_DATA_FOUND)
    SELECT COUNT(*) INTO v_count FROM customer WHERE customer_id = v_cust;
    IF v_count = 0 THEN
      RAISE_APPLICATION_ERROR(-20012, 'Customer ' || v_cust || ' does not exist. Use 0 for a guest sale.');
    END IF;

    -- 4) Country name must exist; convert it to its id
    BEGIN
      SELECT country_id INTO v_country FROM country WHERE country_name = p_country;
    EXCEPTION WHEN NO_DATA_FOUND THEN
      RAISE_APPLICATION_ERROR(-20013, 'Country ' || p_country || ' does not exist.');
    END;

    -- 5) Use the price given by the website, otherwise the product's list price
    v_price := NVL(p_unit_price, v_price);
    IF v_price <= 0 THEN
      RAISE_APPLICATION_ERROR(-20016, 'The unit price must be greater than zero.');
    END IF;

    -- 6) Build the invoice number, e.g. WEB261211-00001
    p_invoice_no := 'WEB' || TO_CHAR(SYSDATE, 'YYMMDD') || '-' || LPAD(seq_web_invoice.NEXTVAL, 5, '0');

    -- 7) Create the invoice header and keep its generated id for the line
    INSERT INTO invoice (invoice_no, customer_id, country_id, invoice_date)
    VALUES (p_invoice_no, v_cust, v_country, SYSDATE)
    RETURNING invoice_id INTO v_inv;

    -- the trigger on INVOICE_LINE checks the stock, lowers it, logs the movement and opens alerts
    INSERT INTO invoice_line (invoice_id, product_id, quantity, unit_price)
    VALUES (v_inv, v_prod, p_quantity, v_price);

    -- 8) Report the new stock level back to the website
    SELECT qty_on_hand INTO p_stock_left FROM stock_level WHERE product_id = v_prod;
    p_below_reorder := CASE WHEN p_stock_left < v_level THEN 'Y' ELSE 'N' END;

    -- 9) Commit only when the caller asked for it (tests pass FALSE)
    IF p_commit THEN
      COMMIT;
    END IF;
  EXCEPTION
    WHEN pkg_errors.e_insufficient_stock THEN
      ROLLBACK TO sp_sale;        -- nothing of this sale is kept
      RAISE;                      -- the clear message from the trigger goes to the caller
    WHEN OTHERS THEN
      -- any other error (validation, constraint, ...): undo and pass it on unchanged
      ROLLBACK TO sp_sale;
      RAISE;
  END record_sale;

  -- -------------------------------------------------------------------
  -- RECORD_RETURN
  -- Steps: validate quantity -> find the original sale line with an
  -- explicit cursor -> insert the return (trigger checks the quantity
  -- and restocks) -> read remaining stock -> commit.
  -- -------------------------------------------------------------------
  PROCEDURE record_return(p_invoice_no IN  VARCHAR2,
                          p_stock_code IN  VARCHAR2,
                          p_quantity   IN  NUMBER,
                          p_reason     IN  VARCHAR2,
                          p_return_no  OUT VARCHAR2,
                          p_stock_left OUT NUMBER,
                          p_commit     IN  BOOLEAN DEFAULT TRUE) IS
    v_code  product.stock_code%TYPE := UPPER(TRIM(p_stock_code));
    v_inv   invoice.invoice_no%TYPE := UPPER(TRIM(p_invoice_no));

    -- explicit cursor with parameters: finds the sale line being returned
    -- (ORDER BY line_id: if the product appears on several lines, use the first one)
    CURSOR c_line(p_inv VARCHAR2, p_code VARCHAR2) IS
      SELECT l.line_id, l.product_id, l.unit_price, i.customer_id
      FROM   invoice_line l
      JOIN   invoice i ON i.invoice_id = l.invoice_id
      JOIN   product p ON p.product_id = l.product_id
      WHERE  i.invoice_no = p_inv AND p.stock_code = p_code
      ORDER  BY l.line_id;
    r  c_line%ROWTYPE;   -- one record shaped like a cursor row
  BEGIN
    SAVEPOINT sp_return;

    -- 1) Quantity must be a positive whole number
    IF p_quantity IS NULL OR p_quantity <= 0 OR p_quantity <> TRUNC(p_quantity) THEN
      RAISE_APPLICATION_ERROR(-20014, 'Quantity must be a whole number greater than zero.');
    END IF;

    -- 2) Find the sale line; close the cursor on both paths so it never stays open
    OPEN c_line(v_inv, v_code);
    FETCH c_line INTO r;
    IF c_line%NOTFOUND THEN
      CLOSE c_line;
      RAISE_APPLICATION_ERROR(-20015,
        'No sale line found for invoice ' || v_inv || ' and product ' || v_code || '.');
    END IF;
    CLOSE c_line;

    -- 3) Build the return number, e.g. RET261211-00001
    p_return_no := 'RET' || TO_CHAR(SYSDATE, 'YYMMDD') || '-' || LPAD(seq_web_return.NEXTVAL, 5, '0');

    -- 4) Insert the return at the original sale price.
    --    TRG_RETURN_RULES refuses it if too large (-20003) and puts the stock back.
    --    The reason is cut to 200 characters; a default is used when empty.
    INSERT INTO return_item (return_no, invoice_line_id, product_id, customer_id,
                             quantity, unit_price, return_date, reason)
    VALUES (p_return_no, r.line_id, r.product_id, r.customer_id,
            p_quantity, r.unit_price, SYSDATE, NVL(SUBSTR(p_reason, 1, 200), 'Customer return'));

    -- 5) Report the new stock level back to the website
    SELECT qty_on_hand INTO p_stock_left FROM stock_level WHERE product_id = r.product_id;

    IF p_commit THEN
      COMMIT;
    END IF;
  EXCEPTION
    WHEN pkg_errors.e_return_too_large THEN
      ROLLBACK TO sp_return;      -- undo the return, keep the trigger's message
      RAISE;
    WHEN OTHERS THEN
      ROLLBACK TO sp_return;
      RAISE;
  END record_return;

  -- -------------------------------------------------------------------
  -- STOCK_OF: quantity on hand for one product code (read-only)
  -- -------------------------------------------------------------------
  FUNCTION stock_of(p_stock_code IN VARCHAR2) RETURN NUMBER IS
    v_qty NUMBER;
  BEGIN
    SELECT s.qty_on_hand INTO v_qty
    FROM   stock_level s JOIN product p ON p.product_id = s.product_id
    WHERE  p.stock_code = UPPER(TRIM(p_stock_code));
    RETURN v_qty;
  EXCEPTION WHEN NO_DATA_FOUND THEN
    RAISE_APPLICATION_ERROR(-20011, 'Product ' || UPPER(TRIM(p_stock_code)) || ' does not exist.');
  END stock_of;

END pkg_sales;
/
SHOW ERRORS

-- ---------------------------------------------------------------------
-- Bulk alert refresh: BULK COLLECT (in batches of 500) + FORALL
-- Re-checks every product in one pass: opens missing alerts and closes
-- alerts whose stock has recovered. Bulk processing sends whole batches
-- between PL/SQL and SQL instead of one row at a time (fewer context switches).
-- ---------------------------------------------------------------------
CREATE OR REPLACE PACKAGE pkg_alerts AS
  -- OUT p_opened / p_closed : how many alerts were opened / closed
  PROCEDURE refresh_all(p_opened OUT NUMBER, p_closed OUT NUMBER, p_commit IN BOOLEAN DEFAULT TRUE);
END pkg_alerts;
/
SHOW ERRORS

CREATE OR REPLACE PACKAGE BODY pkg_alerts AS

  PROCEDURE refresh_all(p_opened OUT NUMBER, p_closed OUT NUMBER, p_commit IN BOOLEAN DEFAULT TRUE) IS
    -- Products below their reorder level that do not have an OPEN alert yet
    CURSOR c_low IS
      SELECT s.product_id, s.qty_on_hand, p.reorder_level
      FROM   stock_level s
      JOIN   product p ON p.product_id = s.product_id
      WHERE  s.qty_on_hand < p.reorder_level
        AND  NOT EXISTS (SELECT 1 FROM reorder_alert a
                         WHERE  a.product_id = s.product_id AND a.status = 'OPEN');

    -- OPEN alerts whose product is back at or above its reorder level
    CURSOR c_recovered IS
      SELECT a.alert_id
      FROM   reorder_alert a
      JOIN   stock_level s ON s.product_id = a.product_id
      JOIN   product p     ON p.product_id = a.product_id
      WHERE  a.status = 'OPEN' AND s.qty_on_hand >= p.reorder_level;

    -- Nested-table collections that hold one batch of fetched rows
    TYPE t_num IS TABLE OF NUMBER;
    v_pid    t_num;
    v_qty    t_num;
    v_level  t_num;
    v_alert  t_num;
  BEGIN
    p_opened := 0;
    p_closed := 0;

    -- 1) open an alert for every product below its reorder level that has none
    OPEN c_low;
    LOOP
      FETCH c_low BULK COLLECT INTO v_pid, v_qty, v_level LIMIT 500;  -- at most 500 rows per batch (limits memory)
      EXIT WHEN v_pid.COUNT = 0;                                      -- with LIMIT, test COUNT, not %NOTFOUND
      FORALL i IN 1 .. v_pid.COUNT                                    -- one INSERT for the whole batch
        INSERT INTO reorder_alert (product_id, stock_at_alert, reorder_level)
        VALUES (v_pid(i), v_qty(i), v_level(i));
      p_opened := p_opened + SQL%ROWCOUNT;                            -- rows inserted by this batch
    END LOOP;
    CLOSE c_low;

    -- 2) close the alerts of products whose stock has recovered
    OPEN c_recovered;
    LOOP
      FETCH c_recovered BULK COLLECT INTO v_alert LIMIT 500;
      EXIT WHEN v_alert.COUNT = 0;
      FORALL i IN 1 .. v_alert.COUNT
        UPDATE reorder_alert
        SET    status = 'CLOSED', closed_at = SYSDATE
        WHERE  alert_id = v_alert(i);
      p_closed := p_closed + SQL%ROWCOUNT;                            -- rows updated by this batch
    END LOOP;
    CLOSE c_recovered;

    IF p_commit THEN
      COMMIT;
    END IF;
  END refresh_all;

END pkg_alerts;
/
SHOW ERRORS

-- ---------------------------------------------------------------------
-- Printed report with a parameterised explicit cursor (also the "SQL Developer" way to use the system)
-- Example: EXEC pkg_reports.stock_report('Kitchen', 20);
-- ---------------------------------------------------------------------
CREATE OR REPLACE PACKAGE pkg_reports AS
  -- p_category : NULL = all categories; p_limit : maximum rows printed
  PROCEDURE stock_report(p_category IN VARCHAR2 DEFAULT NULL, p_limit IN NUMBER DEFAULT 10);
END pkg_reports;
/
SHOW ERRORS

CREATE OR REPLACE PACKAGE BODY pkg_reports AS

  PROCEDURE stock_report(p_category IN VARCHAR2 DEFAULT NULL, p_limit IN NUMBER DEFAULT 10) IS
    -- Low-stock products, worst shortage first.
    -- LEFT JOIN keeps products without a category; the category filter is
    -- skipped when p_cat is NULL and is case-insensitive otherwise.
    CURSOR c_stock(p_cat VARCHAR2) IS
      SELECT p.stock_code, p.description, c.category_name, s.qty_on_hand, p.reorder_level
      FROM   product p
      JOIN   stock_level s ON s.product_id = p.product_id
      LEFT   JOIN category c ON c.category_id = p.category_id
      WHERE  s.qty_on_hand < p.reorder_level
        AND  (p_cat IS NULL OR UPPER(c.category_name) = UPPER(p_cat))
      ORDER  BY p.reorder_level - s.qty_on_hand DESC;
    r    c_stock%ROWTYPE;
    v_n  NUMBER := 0;     -- rows printed so far
  BEGIN
    -- Report title and column headings (RPAD/LPAD give fixed-width columns)
    DBMS_OUTPUT.PUT_LINE('LOW STOCK REPORT' ||
                         CASE WHEN p_category IS NOT NULL THEN ' - category: ' || p_category END);
    DBMS_OUTPUT.PUT_LINE(RPAD('CODE', 10) || RPAD('PRODUCT', 34) || LPAD('IN STOCK', 10) || LPAD('REORDER AT', 12));
    DBMS_OUTPUT.PUT_LINE(RPAD('-', 66, '-'));

    -- Fetch row by row and stop at the end of the data or when p_limit is reached
    OPEN c_stock(p_category);
    LOOP
      FETCH c_stock INTO r;
      EXIT WHEN c_stock%NOTFOUND OR v_n >= p_limit;
      v_n := v_n + 1;
      DBMS_OUTPUT.PUT_LINE(RPAD(r.stock_code, 10) || RPAD(SUBSTR(r.description, 1, 32), 34) ||
                           LPAD(TO_CHAR(r.qty_on_hand, 'FM999,990'), 10) ||
                           LPAD(TO_CHAR(r.reorder_level, 'FM999,990'), 12));
    END LOOP;
    CLOSE c_stock;

    -- Footer with the number of rows shown
    DBMS_OUTPUT.PUT_LINE(RPAD('-', 66, '-'));
    DBMS_OUTPUT.PUT_LINE(v_n || ' product(s) shown.');
  END stock_report;

END pkg_reports;
/
SHOW ERRORS

-- ---------------------------------------------------------------------
-- Who may call what
-- Roles only get EXECUTE on the packages, not direct DML on the tables,
-- so every change must go through the validated procedures above.
-- ---------------------------------------------------------------------
GRANT EXECUTE ON pkg_sales   TO retail_cashier;      -- the manager inherits it
GRANT EXECUTE ON pkg_alerts  TO retail_manager, retail_admin;
GRANT EXECUTE ON pkg_reports TO retail_manager, retail_admin, retail_analyst;

-- Check: every package spec and body should show STATUS = VALID
SELECT object_type, object_name, status
FROM   user_objects
WHERE  object_name IN ('PKG_ERRORS', 'PKG_SALES', 'PKG_ALERTS', 'PKG_REPORTS')
ORDER  BY object_name, object_type;