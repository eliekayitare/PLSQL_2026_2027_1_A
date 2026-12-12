-- =====================================================================
-- Tests for script 08.  Every test prints PASS or FAIL.
-- Everything is rolled back at the end (p_commit => FALSE), your data is not changed.
-- =====================================================================
SET SERVEROUTPUT ON SIZE UNLIMITED

DECLARE
  v_code    VARCHAR2(20);
  v_stock   NUMBER;
  v_inv     VARCHAR2(30);
  v_left    NUMBER;
  v_below   VARCHAR2(1);
  v_ret     VARCHAR2(30);
  v_opened  NUMBER;
  v_closed  NUMBER;
  v_after   NUMBER;

  PROCEDURE report(p_name IN VARCHAR2, p_ok IN BOOLEAN) IS
  BEGIN
    DBMS_OUTPUT.PUT_LINE(RPAD(p_name, 62) || CASE WHEN p_ok THEN 'PASS' ELSE 'FAIL' END);
  END report;
BEGIN
  SELECT stock_code, qty_on_hand INTO v_code, v_stock
  FROM  (SELECT p.stock_code, s.qty_on_hand FROM product p JOIN stock_level s ON s.product_id = p.product_id
         WHERE s.qty_on_hand BETWEEN 30 AND 300 ORDER BY p.product_id)
  FETCH FIRST 1 ROW ONLY;
  DBMS_OUTPUT.PUT_LINE('Test product ' || v_code || ' with stock ' || v_stock);
  DBMS_OUTPUT.PUT_LINE('------------------------------------------------------------------');

  -- 1 valid sale
  pkg_sales.record_sale(v_code, 2, 0, 'United Kingdom', NULL, v_inv, v_left, v_below, p_commit => FALSE);
  report('1  Sale of 2 is recorded and stock falls by 2', v_left = v_stock - 2 AND v_inv LIKE 'WEB%');

  -- 2 function
  report('2  Function stock_of returns the new stock', pkg_sales.stock_of(v_code) = v_stock - 2);

  -- 3 oversell caught as a named exception
  BEGIN
    pkg_sales.record_sale(v_code, v_stock + 100, 0, 'United Kingdom', NULL, v_inv, v_left, v_below, p_commit => FALSE);
    report('3  Sale above the stock is refused', FALSE);
  EXCEPTION WHEN pkg_errors.e_insufficient_stock THEN
    report('3  Sale above the stock is refused (e_insufficient_stock)', TRUE);
    DBMS_OUTPUT.PUT_LINE('      message: ' || SQLERRM);
  END;

  -- 4 unknown product
  BEGIN
    pkg_sales.record_sale('NO-SUCH-CODE', 1, 0, 'United Kingdom', NULL, v_inv, v_left, v_below, p_commit => FALSE);
    report('4  Unknown product is refused', FALSE);
  EXCEPTION WHEN pkg_errors.e_unknown_product THEN
    report('4  Unknown product is refused (e_unknown_product)', TRUE);
    DBMS_OUTPUT.PUT_LINE('      message: ' || SQLERRM);
  END;

  -- 5 bad quantity
  BEGIN
    pkg_sales.record_sale(v_code, 0, 0, 'United Kingdom', NULL, v_inv, v_left, v_below, p_commit => FALSE);
    report('5  Quantity 0 is refused', FALSE);
  EXCEPTION WHEN pkg_errors.e_bad_quantity THEN
    report('5  Quantity 0 is refused (e_bad_quantity)', TRUE);
  END;

  -- 6 unknown customer
  BEGIN
    pkg_sales.record_sale(v_code, 1, 99999999, 'United Kingdom', NULL, v_inv, v_left, v_below, p_commit => FALSE);
    report('6  Unknown customer is refused', FALSE);
  EXCEPTION WHEN pkg_errors.e_unknown_customer THEN
    report('6  Unknown customer is refused (e_unknown_customer)', TRUE);
    DBMS_OUTPUT.PUT_LINE('      message: ' || SQLERRM);
  END;

  -- 7 valid return of 1 of the 2 sold
  SELECT pkg_sales.stock_of(v_code) INTO v_stock FROM dual;
  pkg_sales.record_sale(v_code, 3, 0, 'France', NULL, v_inv, v_left, v_below, p_commit => FALSE);
  pkg_sales.record_return(v_inv, v_code, 1, 'test return', v_ret, v_after, p_commit => FALSE);
  report('7  Return of 1 puts one unit back in stock', v_after = v_left + 1 AND v_ret LIKE 'RET%');

  -- 8 return above the quantity sold (1 + 3 > 3)
  BEGIN
    pkg_sales.record_return(v_inv, v_code, 3, 'too many', v_ret, v_after, p_commit => FALSE);
    report('8  Return above the quantity sold is refused', FALSE);
  EXCEPTION WHEN pkg_errors.e_return_too_large THEN
    report('8  Return above the quantity sold is refused (e_return_too_large)', TRUE);
    DBMS_OUTPUT.PUT_LINE('      message: ' || SQLERRM);
  END;

  -- 9 return for a sale that does not exist (explicit cursor finds nothing)
  BEGIN
    pkg_sales.record_return('WEB000000-00000', v_code, 1, NULL, v_ret, v_after, p_commit => FALSE);
    report('9  Return for an unknown invoice is refused', FALSE);
  EXCEPTION WHEN pkg_errors.e_unknown_invoice THEN
    report('9  Return for an unknown invoice is refused (e_unknown_invoice)', TRUE);
  END;

  -- 10 bulk alert refresh (BULK COLLECT + FORALL)
  pkg_alerts.refresh_all(v_opened, v_closed, p_commit => FALSE);
  report('10 pkg_alerts.refresh_all ran (opened ' || v_opened || ', closed ' || v_closed || ')',
         v_opened >= 0 AND v_closed >= 0);

  -- 11 printed report
  DBMS_OUTPUT.PUT_LINE('------------------------------------------------------------------');
  pkg_reports.stock_report(NULL, 3);

  ROLLBACK;
END;
/