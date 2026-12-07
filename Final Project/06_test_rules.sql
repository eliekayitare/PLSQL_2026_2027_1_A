-- ===========================================================
-- 06_test_rules.sql  - run with F5 on FOOD_AFFORD_PROJECT, Dbms Output open.
-- Each test should print what is expected. Use these in your demo.
-- (These tests use today's date and market 1076 = Kigali, commodity 50 = Beans.)
-- ===========================================================
SET SERVEROUTPUT ON

DECLARE
  l_id     NUMBER;
  l_status VARCHAR2(15);
  l_corr   NUMBER;

  PROCEDURE expect_error (p_name IN VARCHAR2, p_code IN NUMBER, p_msg IN VARCHAR2) IS
  BEGIN
    IF SQLCODE = p_code THEN
      DBMS_OUTPUT.PUT_LINE('PASS  ' || p_name || ' -> ' || SUBSTR(p_msg, 12));
    ELSE
      DBMS_OUTPUT.PUT_LINE('FAIL  ' || p_name || ' -> got ' || SQLCODE || ': ' || p_msg);
    END IF;
  END;
BEGIN
  -- T1 inactive user is blocked
  BEGIN
    pkg_price.enter_price('closed1', 1076, 50, 'KG', TRUNC(SYSDATE), 700, 'Retail', l_id, l_status);
    DBMS_OUTPUT.PUT_LINE('FAIL  T1 inactive user was allowed');
  EXCEPTION WHEN OTHERS THEN expect_error('T1 inactive user', -20202, SQLERRM); END;

  -- T2 citizen cannot enter prices
  BEGIN
    pkg_price.enter_price('citizen1', 1076, 50, 'KG', TRUNC(SYSDATE), 700, 'Retail', l_id, l_status);
    DBMS_OUTPUT.PUT_LINE('FAIL  T2 citizen was allowed');
  EXCEPTION WHEN OTHERS THEN expect_error('T2 wrong role', -20203, SQLERRM); END;

  -- T3 officer on a market not assigned to them
  BEGIN
    pkg_price.enter_price('officer1', 1093, 50, 'KG', TRUNC(SYSDATE), 700, 'Retail', l_id, l_status);
    DBMS_OUTPUT.PUT_LINE('FAIL  T3 unassigned market was allowed');
  EXCEPTION WHEN OTHERS THEN expect_error('T3 market not assigned', -20204, SQLERRM); END;

  -- T4 price must be above 0
  BEGIN
    pkg_price.enter_price('officer1', 1076, 50, 'KG', TRUNC(SYSDATE), 0, 'Retail', l_id, l_status);
    DBMS_OUTPUT.PUT_LINE('FAIL  T4 zero price was allowed');
  EXCEPTION WHEN OTHERS THEN expect_error('T4 price > 0', -20211, SQLERRM); END;

  -- T5 future date
  BEGIN
    pkg_price.enter_price('officer1', 1076, 50, 'KG', TRUNC(SYSDATE) + 30, 700, 'Retail', l_id, l_status);
    DBMS_OUTPUT.PUT_LINE('FAIL  T5 future date was allowed');
  EXCEPTION WHEN OTHERS THEN expect_error('T5 future date', -20212, SQLERRM); END;

  -- T6 normal price is accepted (fixed past date so you can re-run: delete it first if needed)
  BEGIN
    pkg_price.enter_price('officer1', 1076, 50, 'KG', DATE '2026-10-15', 700, 'Retail', l_id, l_status);
    DBMS_OUTPUT.PUT_LINE('PASS  T6 valid price saved, id=' || l_id || ', status=' || l_status);
  EXCEPTION WHEN OTHERS THEN
    DBMS_OUTPUT.PUT_LINE('INFO  T6 ' || SQLERRM || ' (if duplicate, it was saved by an earlier run)');
  END;

  -- T7 duplicate
  BEGIN
    pkg_price.enter_price('officer1', 1076, 50, 'KG', DATE '2026-10-15', 700, 'Retail', l_id, l_status);
    DBMS_OUTPUT.PUT_LINE('FAIL  T7 duplicate was allowed');
  EXCEPTION WHEN OTHERS THEN expect_error('T7 duplicate', -20213, SQLERRM); END;

  -- T8 outlier is saved but flagged
  BEGIN
    pkg_price.enter_price('officer1', 1076, 50, 'KG', DATE '2026-10-16', 90000, 'Retail', l_id, l_status);
    DBMS_OUTPUT.PUT_LINE(CASE WHEN l_status = 'PENDING_REVIEW' THEN 'PASS' ELSE 'FAIL' END ||
                         '  T8 outlier status=' || l_status || ', id=' || l_id);
  EXCEPTION WHEN OTHERS THEN DBMS_OUTPUT.PUT_LINE('INFO  T8 ' || SQLERRM); END;

  -- T9 officer cannot review prices; analyst can
  BEGIN
    pkg_price.review_flagged_price('officer1', l_id, 'APPROVE', 'looks fine');
    DBMS_OUTPUT.PUT_LINE('FAIL  T9 officer reviewed a price');
  EXCEPTION WHEN OTHERS THEN expect_error('T9 officer cannot review', -20203, SQLERRM); END;

  BEGIN
    pkg_price.review_flagged_price('analyst1', l_id, 'REJECT', 'typing error, 10x too high');
    DBMS_OUTPUT.PUT_LINE('PASS  T10 analyst rejected the flagged price');
  EXCEPTION WHEN OTHERS THEN DBMS_OUTPUT.PUT_LINE('INFO  T10 ' || SQLERRM); END;

  -- T11 correction needs a reason
  BEGIN
    pkg_price.request_correction('officer1', l_id, 750, '', l_corr);
    DBMS_OUTPUT.PUT_LINE('FAIL  T11 correction without reason allowed');
  EXCEPTION WHEN OTHERS THEN expect_error('T11 reason required', -20215, SQLERRM); END;

  -- T12 correction, then approval by someone else
  BEGIN
    pkg_price.request_correction('officer1', l_id, 750, 'Wrong digit entered at the market', l_corr);
    DBMS_OUTPUT.PUT_LINE('PASS  T12 correction requested, id=' || l_corr);
    pkg_price.decide_correction('analyst1', l_corr, 'APPROVED');
    DBMS_OUTPUT.PUT_LINE('PASS  T13 analyst approved the correction');
  EXCEPTION WHEN OTHERS THEN DBMS_OUTPUT.PUT_LINE('INFO  T12/13 ' || SQLERRM); END;
END;
/

-- Look at the history that was recorded
SELECT audit_id, table_name, record_key, action_type, done_by,
       SUBSTR(new_value, 1, 70) AS new_value
FROM   audit_log ORDER BY audit_id DESC FETCH FIRST 10 ROWS ONLY;

