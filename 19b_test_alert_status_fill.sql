-- 19b_test_alert_status_fill.sql
-- Step 9.0 (extra test): proves trg_alert_status_fill with a case that really has a priority product.
-- In 19, the new 2021-2025 threshold happened to contain no priority product (expected 0, got 0).
-- Here: petroleum oils (2710) is marked as a priority first, then a 20% threshold for 2020-2024 is saved
-- (2710 is known to be an alert for that period), so its new alert must start as PRIORITY.
-- Everything is removed again at the end.
-- Run in the FINAL_PROJECT connection with F5 (Run Script).

SET SERVEROUTPUT ON SIZE UNLIMITED

DECLARE
  l_new_id NUMBER;
  l_status VARCHAR2(10);
BEGIN
  actions_pkg.mark_priority('policy1', '2710', 'Test of the status filled for new alerts.');
  actions_pkg.set_threshold('policy1', 20, 2020, 2024, l_new_id);

  SELECT status INTO l_status FROM alerts WHERE threshold_id = l_new_id AND hs_code = '2710';
  DBMS_OUTPUT.PUT_LINE(CASE WHEN l_status = 'PRIORITY' THEN 'PASS' ELSE 'FAIL' END ||
    '  A5 trg_alert_status_fill: new alert for priority product 2710 in threshold ' || l_new_id ||
    ' started as ' || l_status);

  actions_pkg.remove_threshold('policy1', l_new_id);
  actions_pkg.remove_priority('policy1', '2710');
  DBMS_OUTPUT.PUT_LINE('      (test threshold ' || l_new_id || ' and the 2710 priority removed again)');
END;
/
