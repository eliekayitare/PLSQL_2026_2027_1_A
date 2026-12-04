-- =====================================================================
-- Retail Sales and Inventory Control System
-- Test script for 03_rules_and_triggers.sql
-- Run as RETAIL_APP with F5. Every test prints PASS or FAIL.
-- The test data is rolled back at the end, so your real data is not changed.
-- (Screenshot the output: it is your proof that the triggers work.)
-- =====================================================================
SET SERVEROUTPUT ON SIZE UNLIMITED

DECLARE
  v_prod     NUMBER;
  v_code     VARCHAR2(20);
  v_supplier NUMBER;
  v_stock    NUMBER;
  v_inv      NUMBER;
  v_line     NUMBER;
  v_ret      NUMBER;
  v_po       NUMBER;
  v_after    NUMBER;
  v_cnt      NUMBER;
  v_req      NUMBER;
  v_price    NUMBER;
  v_start    TIMESTAMP := SYSTIMESTAMP;

  PROCEDURE report(p_name IN VARCHAR2, p_ok IN BOOLEAN) IS
  BEGIN
    DBMS_OUTPUT.PUT_LINE(RPAD(p_name, 62) || CASE WHEN p_ok THEN 'PASS' ELSE 'FAIL' END);
  END report;
BEGIN
  -- a product with a normal amount of stock
  SELECT product_id, stock_code, supplier_id, qty_on_hand
  INTO   v_prod, v_code, v_supplier, v_stock
  FROM  (SELECT p.product_id, p.stock_code, p.supplier_id, s.qty_on_hand
         FROM   product p JOIN stock_level s ON s.product_id = p.product_id
         WHERE  s.qty_on_hand BETWEEN 30 AND 300
         ORDER  BY p.product_id)
  FETCH FIRST 1 ROW ONLY;
  DBMS_OUTPUT.PUT_LINE('Test product ' || v_code || ' with stock ' || v_stock);
  DBMS_OUTPUT.PUT_LINE('------------------------------------------------------------------');

  INSERT INTO invoice (invoice_no, customer_id, country_id, invoice_date)
  VALUES ('TEST-0001', 0, (SELECT MIN(country_id) FROM country), SYSDATE)
  RETURNING invoice_id INTO v_inv;

  -- TEST 1: selling more than the stock is refused
  BEGIN
    INSERT INTO invoice_line (invoice_id, product_id, quantity, unit_price)
    VALUES (v_inv, v_prod, v_stock + 1, 1);
    report('1  Sale above the stock is refused', FALSE);
  EXCEPTION WHEN OTHERS THEN
    report('1  Sale above the stock is refused', SQLCODE = -20001);
    DBMS_OUTPUT.PUT_LINE('      message: ' || SQLERRM);
  END;

  -- TEST 2: a valid sale lowers the stock and writes a stock movement
  INSERT INTO invoice_line (invoice_id, product_id, quantity, unit_price)
  VALUES (v_inv, v_prod, 10, 1)
  RETURNING line_id INTO v_line;
  SELECT qty_on_hand INTO v_after FROM stock_level WHERE product_id = v_prod;
  SELECT COUNT(*) INTO v_cnt FROM stock_movement
  WHERE  invoice_line_id = v_line AND movement_type = 'SALE';
  report('2  Sale of 10 lowers the stock by 10 and logs a movement',
         v_after = v_stock - 10 AND v_cnt = 1);

  -- TEST 3: a return within the quantity sold puts stock back
  INSERT INTO return_item (return_no, invoice_line_id, product_id, customer_id,
                           quantity, unit_price, return_date)
  VALUES ('TEST-R1', v_line, v_prod, 0, 4, 1, SYSDATE)
  RETURNING return_id INTO v_ret;
  SELECT qty_on_hand INTO v_after FROM stock_level WHERE product_id = v_prod;
  report('3  Return of 4 puts 4 units back in stock', v_after = v_stock - 10 + 4);

  -- TEST 4: returns together cannot exceed what was sold (4 + 7 > 10)
  BEGIN
    INSERT INTO return_item (return_no, invoice_line_id, product_id, customer_id,
                             quantity, unit_price, return_date)
    VALUES ('TEST-R2', v_line, v_prod, 0, 7, 1, SYSDATE);
    report('4  Returns above the quantity sold are refused', FALSE);
  EXCEPTION WHEN OTHERS THEN
    report('4  Returns above the quantity sold are refused', SQLCODE = -20003);
    DBMS_OUTPUT.PUT_LINE('      message: ' || SQLERRM);
  END;

  -- TEST 5: a reorder alert opens when stock falls below the reorder level
  UPDATE product SET reorder_level = v_stock + 1000 WHERE product_id = v_prod;
  INSERT INTO invoice_line (invoice_id, product_id, quantity, unit_price)
  VALUES (v_inv, v_prod, 1, 1);
  SELECT COUNT(*) INTO v_cnt FROM reorder_alert
  WHERE  product_id = v_prod AND status = 'OPEN';
  report('5  Reorder alert opens when stock is below the reorder level', v_cnt = 1);

  -- TEST 6: sale lines cannot be edited
  BEGIN
    UPDATE invoice_line SET quantity = 1 WHERE line_id = v_line;
    report('6  Editing a sale line is refused', FALSE);
  EXCEPTION WHEN OTHERS THEN
    report('6  Editing a sale line is refused', SQLCODE = -20005);
    DBMS_OUTPUT.PUT_LINE('      message: ' || SQLERRM);
  END;

  -- TEST 7: a price change above 20% needs manager approval
  SELECT unit_price INTO v_price FROM product WHERE product_id = v_prod;
  BEGIN
    UPDATE product SET unit_price = ROUND(v_price * 2, 2) WHERE product_id = v_prod;
    report('7a Price change of 100% is refused', FALSE);
  EXCEPTION WHEN OTHERS THEN
    report('7a Price change of 100% is refused', SQLCODE = -20004);
    DBMS_OUTPUT.PUT_LINE('      message: ' || SQLERRM);
  END;
  SELECT COUNT(*), MAX(request_id) INTO v_cnt, v_req
  FROM   price_change_request WHERE product_id = v_prod AND status = 'PENDING';
  report('7b A request is saved for the manager', v_cnt = 1);
  pkg_rules.approve_price(v_req);
  SELECT unit_price INTO v_after FROM product WHERE product_id = v_prod;
  report('7c Manager approval applies the new price', v_after = ROUND(v_price * 2, 2));

  -- TEST 8: receiving a purchase order adds the delivered stock
  SELECT qty_on_hand INTO v_stock FROM stock_level WHERE product_id = v_prod;
  INSERT INTO purchase_order (supplier_id, product_id, qty_ordered)
  VALUES (v_supplier, v_prod, 25)
  RETURNING po_id INTO v_po;
  UPDATE purchase_order SET status = 'RECEIVED' WHERE po_id = v_po;
  SELECT qty_on_hand INTO v_after FROM stock_level WHERE product_id = v_prod;
  SELECT COUNT(*) INTO v_cnt FROM stock_movement
  WHERE  po_id = v_po AND movement_type = 'DELIVERY';
  report('8  Received purchase order adds 25 units and logs a delivery',
         v_after = v_stock + 25 AND v_cnt = 1);

  -- TEST 9: the audit log recorded who did what
  SELECT COUNT(*) INTO v_cnt FROM audit_log WHERE changed_at >= v_start;
  report('9  Audit log has entries for these changes (' || v_cnt || ' rows)', v_cnt >= 6);

  -- show a few audit rows before cleaning up
  FOR r IN (SELECT table_name, action, changed_by,
                   SUBSTR(NVL(new_value, old_value), 1, 40) AS detail
            FROM   audit_log WHERE changed_at >= v_start ORDER BY audit_id
            FETCH FIRST 6 ROWS ONLY) LOOP
    DBMS_OUTPUT.PUT_LINE('      audit: ' || RPAD(r.table_name, 22) || RPAD(r.action, 8) ||
                         RPAD(r.changed_by, 12) || r.detail);
  END LOOP;

  ROLLBACK;   -- the test invoice, sale, return, price and stock changes disappear
END;
/

-- the price request is saved on its own, so remove it after the test
DELETE FROM price_change_request WHERE status = 'PENDING' AND requested_by = USER
  AND requested_at >= SYSDATE - 1;
COMMIT;