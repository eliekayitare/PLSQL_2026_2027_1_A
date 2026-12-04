-- =====================================================================
-- Retail Sales and Inventory Control System
-- Script 03: business rules, stock handling, approvals, audit log
-- Run as RETAIL_APP in XEPDB1 , AFTER script 02.
--
-- RULES ENFORCED (error numbers shown to the user)
--   -20001  A sale cannot be bigger than the stock on hand
--   -20002  Product has no stock record
--   -20003  A return must match its sale line and cannot exceed what was sold
--   -20004  A price change above 20% needs manager approval
--   -20005  Invoice lines cannot be changed or deleted (record a return instead)
--   -20006  Price change request problems
--   -20007  Return approval problems
--   -20008  A purchase order that is not OPEN cannot change
-- Also: stock goes down on a sale, up on a return or delivery (stock_movement
-- is the ledger), reorder alerts open and close by themselves, and every
-- change to the main tables is written to AUDIT_LOG.
-- =====================================================================
SET SERVEROUTPUT ON SIZE UNLIMITED

-- ---------------------------------------------------------------------
-- PACKAGE 1: stock handling
-- ---------------------------------------------------------------------
CREATE OR REPLACE PACKAGE pkg_stock AS
  -- bulk mode switches the triggers off. Use it only for loading history:
  --   BEGIN pkg_stock.set_bulk(TRUE); pkg_retail_load.run_load; pkg_stock.set_bulk(FALSE); END;
  PROCEDURE set_bulk(p_on IN BOOLEAN);
  FUNCTION  is_bulk RETURN BOOLEAN;

  PROCEDURE sell(p_product_id IN NUMBER, p_qty IN NUMBER, p_line_id IN NUMBER);
  PROCEDURE add_stock(p_product_id IN NUMBER, p_qty IN NUMBER, p_type IN VARCHAR2,
                      p_return_id IN NUMBER DEFAULT NULL, p_po_id IN NUMBER DEFAULT NULL);
  PROCEDURE refresh_alert(p_product_id IN NUMBER);
END pkg_stock;
/
SHOW ERRORS

CREATE OR REPLACE PACKAGE BODY pkg_stock AS
  g_bulk BOOLEAN := FALSE;

  PROCEDURE set_bulk(p_on IN BOOLEAN) IS
  BEGIN
    g_bulk := p_on;
  END set_bulk;

  FUNCTION is_bulk RETURN BOOLEAN IS
  BEGIN
    RETURN g_bulk;
  END is_bulk;

  -- open an alert when stock is below the reorder level, close it when stock recovers
  PROCEDURE refresh_alert(p_product_id IN NUMBER) IS
    v_qty    NUMBER;
    v_level  NUMBER;
    v_open   NUMBER;
  BEGIN
    SELECT s.qty_on_hand, p.reorder_level
    INTO   v_qty, v_level
    FROM   stock_level s
    JOIN   product p ON p.product_id = s.product_id
    WHERE  s.product_id = p_product_id;

    SELECT COUNT(*) INTO v_open
    FROM   reorder_alert
    WHERE  product_id = p_product_id AND status = 'OPEN';

    IF v_qty < v_level AND v_open = 0 THEN
      INSERT INTO reorder_alert (product_id, stock_at_alert, reorder_level)
      VALUES (p_product_id, v_qty, v_level);
    ELSIF v_qty >= v_level AND v_open > 0 THEN
      UPDATE reorder_alert
      SET    status = 'CLOSED', closed_at = SYSDATE
      WHERE  product_id = p_product_id AND status = 'OPEN';
    END IF;
  EXCEPTION
    WHEN NO_DATA_FOUND THEN
      RAISE_APPLICATION_ERROR(-20002, 'Product ' || p_product_id || ' has no stock record.');
  END refresh_alert;

  -- a sale: check the stock (row is locked so two cashiers cannot sell the last item)
  PROCEDURE sell(p_product_id IN NUMBER, p_qty IN NUMBER, p_line_id IN NUMBER) IS
    v_qty   NUMBER;
    v_code  VARCHAR2(20);
  BEGIN
    SELECT s.qty_on_hand, p.stock_code
    INTO   v_qty, v_code
    FROM   stock_level s
    JOIN   product p ON p.product_id = s.product_id
    WHERE  s.product_id = p_product_id
    FOR UPDATE OF s.qty_on_hand;

    IF p_qty > v_qty THEN
      RAISE_APPLICATION_ERROR(-20001,
        'Sale refused: only ' || v_qty || ' unit(s) of product ' || v_code ||
        ' in stock, but ' || p_qty || ' requested.');
    END IF;

    UPDATE stock_level
    SET    qty_on_hand = qty_on_hand - p_qty, last_updated = SYSDATE
    WHERE  product_id = p_product_id;

    INSERT INTO stock_movement (product_id, movement_type, quantity, invoice_line_id)
    VALUES (p_product_id, 'SALE', p_qty, p_line_id);

    refresh_alert(p_product_id);
  EXCEPTION
    WHEN NO_DATA_FOUND THEN
      RAISE_APPLICATION_ERROR(-20002, 'Product ' || p_product_id || ' has no stock record.');
  END sell;

  -- a return or a delivery puts stock back
  PROCEDURE add_stock(p_product_id IN NUMBER, p_qty IN NUMBER, p_type IN VARCHAR2,
                      p_return_id IN NUMBER DEFAULT NULL, p_po_id IN NUMBER DEFAULT NULL) IS
  BEGIN
    UPDATE stock_level
    SET    qty_on_hand = qty_on_hand + p_qty, last_updated = SYSDATE
    WHERE  product_id = p_product_id;

    IF SQL%ROWCOUNT = 0 THEN
      RAISE_APPLICATION_ERROR(-20002, 'Product ' || p_product_id || ' has no stock record.');
    END IF;

    INSERT INTO stock_movement (product_id, movement_type, quantity, return_id, po_id)
    VALUES (p_product_id, p_type, p_qty, p_return_id, p_po_id);

    refresh_alert(p_product_id);
  END add_stock;
END pkg_stock;
/
SHOW ERRORS

-- ---------------------------------------------------------------------
-- PACKAGE 2: audit, price approval, return approval
-- ---------------------------------------------------------------------
CREATE OR REPLACE PACKAGE pkg_rules AS
  c_price_limit_pct  CONSTANT NUMBER := 20;   -- larger price changes need approval
  c_old_return_days  CONSTANT NUMBER := 30;   -- older returns need approval

  FUNCTION  who RETURN VARCHAR2;
  PROCEDURE audit(p_table IN VARCHAR2, p_record_id IN VARCHAR2, p_action IN VARCHAR2,
                  p_old IN VARCHAR2, p_new IN VARCHAR2);
  FUNCTION  price_change_approved(p_product_id IN NUMBER, p_new_price IN NUMBER) RETURN BOOLEAN;
  PROCEDURE request_price_change(p_product_id IN NUMBER, p_old IN NUMBER, p_new IN NUMBER,
                                 p_request_id OUT NUMBER);
  PROCEDURE approve_price(p_request_id IN NUMBER);
  PROCEDURE approve_return(p_return_id IN NUMBER);
END pkg_rules;
/
SHOW ERRORS

CREATE OR REPLACE PACKAGE BODY pkg_rules AS

  -- the website sets the logged-in app user with DBMS_SESSION.SET_IDENTIFIER
  FUNCTION who RETURN VARCHAR2 IS
  BEGIN
    RETURN NVL(SYS_CONTEXT('USERENV', 'CLIENT_IDENTIFIER'), USER);
  END who;

  PROCEDURE audit(p_table IN VARCHAR2, p_record_id IN VARCHAR2, p_action IN VARCHAR2,
                  p_old IN VARCHAR2, p_new IN VARCHAR2) IS
  BEGIN
    INSERT INTO audit_log (table_name, record_id, action, old_value, new_value, changed_by)
    VALUES (p_table, p_record_id, p_action, SUBSTR(p_old, 1, 4000), SUBSTR(p_new, 1, 4000), who);
  END audit;

  FUNCTION price_change_approved(p_product_id IN NUMBER, p_new_price IN NUMBER) RETURN BOOLEAN IS
    v_cnt NUMBER;
  BEGIN
    SELECT COUNT(*) INTO v_cnt
    FROM   price_change_request
    WHERE  product_id = p_product_id AND new_price = p_new_price AND status = 'APPROVED';
    RETURN v_cnt > 0;
  END price_change_approved;

  -- autonomous: the request is saved even though the price update itself is refused
  PROCEDURE request_price_change(p_product_id IN NUMBER, p_old IN NUMBER, p_new IN NUMBER,
                                 p_request_id OUT NUMBER) IS
    PRAGMA AUTONOMOUS_TRANSACTION;
  BEGIN
    SELECT MAX(request_id) INTO p_request_id
    FROM   price_change_request
    WHERE  product_id = p_product_id AND new_price = p_new AND status = 'PENDING';

    IF p_request_id IS NULL THEN
      INSERT INTO price_change_request (product_id, old_price, new_price)
      VALUES (p_product_id, p_old, p_new)
      RETURNING request_id INTO p_request_id;
    END IF;
    COMMIT;
  END request_price_change;

  PROCEDURE approve_price(p_request_id IN NUMBER) IS
    r price_change_request%ROWTYPE;
  BEGIN
    SELECT * INTO r FROM price_change_request WHERE request_id = p_request_id FOR UPDATE;

    IF r.status <> 'PENDING' THEN
      RAISE_APPLICATION_ERROR(-20006,
        'Price change request ' || p_request_id || ' is already ' || r.status || '.');
    END IF;

    UPDATE price_change_request
    SET    status = 'APPROVED', approved_by = who, approved_at = SYSDATE
    WHERE  request_id = p_request_id;

    UPDATE product SET unit_price = r.new_price WHERE product_id = r.product_id;
  EXCEPTION
    WHEN NO_DATA_FOUND THEN
      RAISE_APPLICATION_ERROR(-20006, 'Price change request ' || p_request_id || ' not found.');
  END approve_price;

  PROCEDURE approve_return(p_return_id IN NUMBER) IS
    r return_item%ROWTYPE;
  BEGIN
    SELECT * INTO r FROM return_item WHERE return_id = p_return_id FOR UPDATE;

    IF r.status <> 'PENDING' THEN
      RAISE_APPLICATION_ERROR(-20007,
        'Return ' || p_return_id || ' is already ' || r.status || '.');
    END IF;

    UPDATE return_item
    SET    status = 'APPROVED', approved_by = who
    WHERE  return_id = p_return_id;

    pkg_stock.add_stock(r.product_id, r.quantity, 'RETURN', r.return_id, NULL);
  EXCEPTION
    WHEN NO_DATA_FOUND THEN
      RAISE_APPLICATION_ERROR(-20007, 'Return ' || p_return_id || ' not found.');
  END approve_return;
END pkg_rules;
/
SHOW ERRORS

-- ---------------------------------------------------------------------
-- TRIGGERS: stock and business rules
-- ---------------------------------------------------------------------

-- A new sale line checks and lowers the stock
CREATE OR REPLACE TRIGGER trg_line_stock
AFTER INSERT ON invoice_line
FOR EACH ROW
BEGIN
  IF NOT pkg_stock.is_bulk THEN
    pkg_stock.sell(:NEW.product_id, :NEW.quantity, :NEW.line_id);
  END IF;
END trg_line_stock;
/
SHOW ERRORS

-- Sale lines are never edited or deleted: a mistake is corrected with a return
CREATE OR REPLACE TRIGGER trg_line_locked
BEFORE UPDATE OR DELETE ON invoice_line
FOR EACH ROW
BEGIN
  IF NOT pkg_stock.is_bulk THEN
    RAISE_APPLICATION_ERROR(-20005,
      'Invoice lines cannot be changed or deleted. Record a return instead.');
  END IF;
END trg_line_locked;
/
SHOW ERRORS

-- Returns: must match the sale line, cannot exceed the quantity sold (all returns
-- together), old returns wait for approval, approved returns put stock back.
-- A compound trigger is used because the total is checked after the statement
-- (reading RETURN_ITEM inside a row trigger would raise the mutating table error).
CREATE OR REPLACE TRIGGER trg_return_rules
FOR INSERT ON return_item
COMPOUND TRIGGER
  TYPE t_num IS TABLE OF NUMBER INDEX BY PLS_INTEGER;
  g_lines  t_num;
  g_cnt    PLS_INTEGER := 0;

  BEFORE EACH ROW IS
  BEGIN
    IF NOT pkg_stock.is_bulk AND :NEW.data_source = 'SYSTEM' THEN
      IF :NEW.return_date < SYSDATE - pkg_rules.c_old_return_days THEN
        :NEW.status := 'PENDING';
      END IF;
    END IF;
  END BEFORE EACH ROW;

  AFTER EACH ROW IS
    v_prod  NUMBER;
  BEGIN
    IF NOT pkg_stock.is_bulk AND :NEW.data_source = 'SYSTEM' THEN
      SELECT product_id INTO v_prod FROM invoice_line WHERE line_id = :NEW.invoice_line_id;
      IF v_prod <> :NEW.product_id THEN
        RAISE_APPLICATION_ERROR(-20003, 'Return refused: the product does not match the sale line.');
      END IF;

      g_cnt := g_cnt + 1;
      g_lines(g_cnt) := :NEW.invoice_line_id;

      IF :NEW.status = 'APPROVED' THEN
        pkg_stock.add_stock(:NEW.product_id, :NEW.quantity, 'RETURN', :NEW.return_id, NULL);
      END IF;
    END IF;
  END AFTER EACH ROW;

  AFTER STATEMENT IS
    v_sold      NUMBER;
    v_returned  NUMBER;
  BEGIN
    FOR i IN 1 .. g_cnt LOOP
      SELECT quantity INTO v_sold FROM invoice_line WHERE line_id = g_lines(i);

      SELECT NVL(SUM(quantity), 0) INTO v_returned
      FROM   return_item
      WHERE  invoice_line_id = g_lines(i) AND status <> 'REJECTED';

      IF v_returned > v_sold THEN
        RAISE_APPLICATION_ERROR(-20003,
          'Return refused: ' || v_returned || ' unit(s) would be returned for a sale line of ' ||
          v_sold || ' unit(s).');
      END IF;
    END LOOP;
  END AFTER STATEMENT;
END trg_return_rules;
/
SHOW ERRORS

-- Price changes above the limit need a manager (a request is saved for them)
CREATE OR REPLACE TRIGGER trg_product_price
BEFORE UPDATE OF unit_price ON product
FOR EACH ROW
DECLARE
  v_pct  NUMBER;
  v_req  NUMBER;
BEGIN
  IF NOT pkg_stock.is_bulk AND :NEW.unit_price <> :OLD.unit_price THEN
    v_pct := ABS(:NEW.unit_price - :OLD.unit_price) / :OLD.unit_price * 100;

    IF v_pct > pkg_rules.c_price_limit_pct
       AND NOT pkg_rules.price_change_approved(:OLD.product_id, :NEW.unit_price) THEN
      pkg_rules.request_price_change(:OLD.product_id, :OLD.unit_price, :NEW.unit_price, v_req);
      RAISE_APPLICATION_ERROR(-20004,
        'Price change of ' || ROUND(v_pct, 1) || '% needs manager approval. Request ' ||
        v_req || ' was created.');
    END IF;
  END IF;
END trg_product_price;
/
SHOW ERRORS

-- A purchase order marked RECEIVED adds the delivered quantity to the stock
CREATE OR REPLACE TRIGGER trg_po_receive
BEFORE UPDATE OF status ON purchase_order
FOR EACH ROW
BEGIN
  IF :OLD.status = 'OPEN' AND :NEW.status = 'RECEIVED' THEN
    :NEW.received_date := SYSDATE;
    pkg_stock.add_stock(:NEW.product_id, :NEW.qty_ordered, 'DELIVERY', NULL, :NEW.po_id);
  ELSIF :OLD.status <> 'OPEN' THEN
    RAISE_APPLICATION_ERROR(-20008,
      'Purchase order ' || :OLD.po_id || ' is already ' || :OLD.status || ' and cannot change.');
  END IF;
END trg_po_receive;
/
SHOW ERRORS

-- ---------------------------------------------------------------------
-- TRIGGERS: audit log (who did what, when, old and new values)
-- ---------------------------------------------------------------------
CREATE OR REPLACE TRIGGER trg_audit_invoice
AFTER INSERT OR UPDATE OR DELETE ON invoice
FOR EACH ROW
BEGIN
  IF NOT pkg_stock.is_bulk THEN
    IF INSERTING THEN
      pkg_rules.audit('INVOICE', :NEW.invoice_id, 'INSERT', NULL,
        'invoice_no=' || :NEW.invoice_no || ', customer=' || :NEW.customer_id);
    ELSIF UPDATING THEN
      pkg_rules.audit('INVOICE', :OLD.invoice_id, 'UPDATE',
        'customer=' || :OLD.customer_id || ', date=' || TO_CHAR(:OLD.invoice_date, 'YYYY-MM-DD'),
        'customer=' || :NEW.customer_id || ', date=' || TO_CHAR(:NEW.invoice_date, 'YYYY-MM-DD'));
    ELSE
      pkg_rules.audit('INVOICE', :OLD.invoice_id, 'DELETE', 'invoice_no=' || :OLD.invoice_no, NULL);
    END IF;
  END IF;
END trg_audit_invoice;
/
SHOW ERRORS

CREATE OR REPLACE TRIGGER trg_audit_product
AFTER INSERT OR DELETE OR UPDATE OF unit_price, reorder_level, is_active ON product
FOR EACH ROW
BEGIN
  IF NOT pkg_stock.is_bulk THEN
    IF INSERTING THEN
      pkg_rules.audit('PRODUCT', :NEW.product_id, 'INSERT', NULL,
        'code=' || :NEW.stock_code || ', price=' || :NEW.unit_price);
    ELSIF UPDATING THEN
      pkg_rules.audit('PRODUCT', :OLD.product_id, 'UPDATE',
        'price=' || :OLD.unit_price || ', reorder=' || :OLD.reorder_level || ', active=' || :OLD.is_active,
        'price=' || :NEW.unit_price || ', reorder=' || :NEW.reorder_level || ', active=' || :NEW.is_active);
    ELSE
      pkg_rules.audit('PRODUCT', :OLD.product_id, 'DELETE', 'code=' || :OLD.stock_code, NULL);
    END IF;
  END IF;
END trg_audit_product;
/
SHOW ERRORS

CREATE OR REPLACE TRIGGER trg_audit_return
AFTER INSERT OR UPDATE OR DELETE ON return_item
FOR EACH ROW
BEGIN
  IF NOT pkg_stock.is_bulk THEN
    IF INSERTING THEN
      pkg_rules.audit('RETURN_ITEM', :NEW.return_id, 'INSERT', NULL,
        'return_no=' || :NEW.return_no || ', qty=' || :NEW.quantity || ', status=' || :NEW.status);
    ELSIF UPDATING THEN
      pkg_rules.audit('RETURN_ITEM', :OLD.return_id, 'UPDATE',
        'status=' || :OLD.status, 'status=' || :NEW.status || ', approved_by=' || :NEW.approved_by);
    ELSE
      pkg_rules.audit('RETURN_ITEM', :OLD.return_id, 'DELETE', 'return_no=' || :OLD.return_no, NULL);
    END IF;
  END IF;
END trg_audit_return;
/
SHOW ERRORS

CREATE OR REPLACE TRIGGER trg_audit_po
AFTER INSERT OR UPDATE OR DELETE ON purchase_order
FOR EACH ROW
BEGIN
  IF NOT pkg_stock.is_bulk THEN
    IF INSERTING THEN
      pkg_rules.audit('PURCHASE_ORDER', :NEW.po_id, 'INSERT', NULL,
        'product=' || :NEW.product_id || ', qty=' || :NEW.qty_ordered || ', status=' || :NEW.status);
    ELSIF UPDATING THEN
      pkg_rules.audit('PURCHASE_ORDER', :OLD.po_id, 'UPDATE',
        'status=' || :OLD.status, 'status=' || :NEW.status);
    ELSE
      pkg_rules.audit('PURCHASE_ORDER', :OLD.po_id, 'DELETE', 'product=' || :OLD.product_id, NULL);
    END IF;
  END IF;
END trg_audit_po;
/
SHOW ERRORS

CREATE OR REPLACE TRIGGER trg_audit_price_request
AFTER INSERT OR UPDATE OR DELETE ON price_change_request
FOR EACH ROW
BEGIN
  IF NOT pkg_stock.is_bulk THEN
    IF INSERTING THEN
      pkg_rules.audit('PRICE_CHANGE_REQUEST', :NEW.request_id, 'INSERT', NULL,
        'product=' || :NEW.product_id || ', ' || :NEW.old_price || ' -> ' || :NEW.new_price);
    ELSIF UPDATING THEN
      pkg_rules.audit('PRICE_CHANGE_REQUEST', :OLD.request_id, 'UPDATE',
        'status=' || :OLD.status, 'status=' || :NEW.status || ', approved_by=' || :NEW.approved_by);
    ELSE
      pkg_rules.audit('PRICE_CHANGE_REQUEST', :OLD.request_id, 'DELETE',
        'product=' || :OLD.product_id, NULL);
    END IF;
  END IF;
END trg_audit_price_request;
/
SHOW ERRORS

-- ---------------------------------------------------------------------
-- PROOF: list the new objects 
-- ---------------------------------------------------------------------
SELECT object_type, object_name, status
FROM   user_objects
WHERE  object_type IN ('PACKAGE', 'PACKAGE BODY', 'TRIGGER')
ORDER  BY object_type, object_name;