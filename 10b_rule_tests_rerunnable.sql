-- 10b_rule_tests_rerunnable.sql
-- Step 9.1: the rule and role tests from 10_test_rules.sql that change nothing, so this script can
-- be run again at any time (for example during the demo). 10_test_rules.sql itself created test data
-- the first time it ran, so running it a second time would report false failures.
-- Each test prints PASS or FAIL, what was expected, and the message Oracle gave.
-- Run in the FINAL_PROJECT connection with F5 (Run Script).

SET SERVEROUTPUT ON SIZE UNLIMITED

DECLARE
  l_threshold_id  NUMBER;
  l_user_id       NUMBER;
  l_pass          PLS_INTEGER := 0;
  l_fail          PLS_INTEGER := 0;

  -- Prints one result. p_expected = 0 means "should succeed", otherwise the expected error code.
  PROCEDURE report (p_test IN VARCHAR2, p_expected IN NUMBER, p_actual IN NUMBER, p_message IN VARCHAR2) IS
  BEGIN
    IF p_expected = p_actual THEN
      l_pass := l_pass + 1;
      DBMS_OUTPUT.PUT_LINE('PASS  ' || p_test);
    ELSE
      l_fail := l_fail + 1;
      DBMS_OUTPUT.PUT_LINE('FAIL  ' || p_test || '  (expected ' || p_expected || ', got ' || p_actual || ')');
    END IF;
    DBMS_OUTPUT.PUT_LINE('      -> ' || NVL(p_message, 'OK'));
  END report;
BEGIN
  DBMS_OUTPUT.PUT_LINE('============ RULES AND ROLES TESTS (re-runnable) ============');

  -------------------------------------------------------------- Rules 5 and 6
  BEGIN
    actions_pkg.add_to_watchlist('maker2', '0901');
    report('T01 Rule 6: inactive maker2 adds to watchlist (refused)', -20002, 0, NULL);
  EXCEPTION WHEN OTHERS THEN
    report('T01 Rule 6: inactive maker2 adds to watchlist (refused)', -20002, SQLCODE, SQLERRM);
  END;

  BEGIN
    l_user_id := access_pkg.require_active('maker2');
    report('T02 Rule 6: inactive maker2 asks a question (refused)', -20002, 0, NULL);
  EXCEPTION WHEN OTHERS THEN
    report('T02 Rule 6: inactive maker2 asks a question (refused)', -20002, SQLCODE, SQLERRM);
  END;

  BEGIN
    l_user_id := access_pkg.require_active('maker1');
    report('T03 Rule 6: active maker1 asks a question (allowed)', 0, 0, NULL);
  EXCEPTION WHEN OTHERS THEN
    report('T03 Rule 6: active maker1 asks a question (allowed)', 0, SQLCODE, SQLERRM);
  END;

  BEGIN
    actions_pkg.set_threshold('maker1', 20, 2020, 2024, l_threshold_id);
    report('T04 Rule 5: manufacturer sets a threshold (refused)', -20003, 0, NULL);
  EXCEPTION WHEN OTHERS THEN
    report('T04 Rule 5: manufacturer sets a threshold (refused)', -20003, SQLCODE, SQLERRM);
  END;

  BEGIN
    actions_pkg.mark_priority('maker1', '0901', 'Trying to mark a priority as a manufacturer');
    report('T05 Rule 5: manufacturer marks a priority (refused)', -20003, 0, NULL);
  EXCEPTION WHEN OTHERS THEN
    report('T05 Rule 5: manufacturer marks a priority (refused)', -20003, SQLCODE, SQLERRM);
  END;

  BEGIN
    actions_pkg.add_to_watchlist('policy1', '0901');
    report('T06 Rule 5: policymaker adds to a watchlist (refused)', -20003, 0, NULL);
  EXCEPTION WHEN OTHERS THEN
    report('T06 Rule 5: policymaker adds to a watchlist (refused)', -20003, SQLCODE, SQLERRM);
  END;

  BEGIN
    actions_pkg.create_user('policy1', 'hacker', 'Not Allowed', 'DATABASE_MANAGER');
    report('T07 Rule 5: policymaker creates a user (refused)', -20003, 0, NULL);
  EXCEPTION WHEN OTHERS THEN
    report('T07 Rule 5: policymaker creates a user (refused)', -20003, SQLCODE, SQLERRM);
  END;

  BEGIN
    actions_pkg.set_threshold('policy1', 3, 2020, 2024, l_threshold_id);
    report('T08 Rule 4: threshold of 3% (refused)', -20020, 0, NULL);
  EXCEPTION WHEN OTHERS THEN
    report('T08 Rule 4: threshold of 3% (refused)', -20020, SQLCODE, SQLERRM);
  END;

  BEGIN
    actions_pkg.set_threshold('policy1', 600, 2020, 2024, l_threshold_id);
    report('T09 Rule 4: threshold of 600% (refused)', -20020, 0, NULL);
  EXCEPTION WHEN OTHERS THEN
    report('T09 Rule 4: threshold of 600% (refused)', -20020, SQLCODE, SQLERRM);
  END;

  BEGIN
    actions_pkg.set_threshold('policy1', 20, 2024, 2020, l_threshold_id);
    report('T10 Rule 4: start year after end year (refused)', -20021, 0, NULL);
  EXCEPTION WHEN OTHERS THEN
    report('T10 Rule 4: start year after end year (refused)', -20021, SQLCODE, SQLERRM);
  END;

  BEGIN
    actions_pkg.set_threshold('policy1', 20, 2010, 2024, l_threshold_id);
    report('T11 Rule 4: year outside 2014-2025 (refused)', -20022, 0, NULL);
  EXCEPTION WHEN OTHERS THEN
    report('T11 Rule 4: year outside 2014-2025 (refused)', -20022, SQLCODE, SQLERRM);
  END;

  BEGIN
    actions_pkg.create_user('dbmanager', 'policy2', 'Duplicate', 'POLICYMAKER');
    report('T14 Create a username that already exists (refused)', -20050, 0, NULL);
  EXCEPTION WHEN OTHERS THEN
    report('T14 Create a username that already exists (refused)', -20050, SQLCODE, SQLERRM);
  END;

  BEGIN
    actions_pkg.create_user('dbmanager', 'pilot1', 'Wrong Role', 'PILOT');
    report('T15 Create a user with an unknown role (refused)', -20051, 0, NULL);
  EXCEPTION WHEN OTHERS THEN
    report('T15 Create a user with an unknown role (refused)', -20051, SQLCODE, SQLERRM);
  END;

  BEGIN
    actions_pkg.set_user_active('dbmanager', 'dbmanager', 'N');
    report('T16 Rule 6: database manager deactivates own account (refused)', -20052, 0, NULL);
  EXCEPTION WHEN OTHERS THEN
    report('T16 Rule 6: database manager deactivates own account (refused)', -20052, SQLCODE, SQLERRM);
  END;

  BEGIN
    actions_pkg.set_user_active('dbmanager', 'ghost', 'N');
    report('T17 Deactivate a user that does not exist (refused)', -20053, 0, NULL);
  EXCEPTION WHEN OTHERS THEN
    report('T17 Deactivate a user that does not exist (refused)', -20053, SQLCODE, SQLERRM);
  END;

  BEGIN
    actions_pkg.set_user_active('dbmanager', 'maker1', 'X');
    report('T18 Active flag other than Y or N (refused)', -20054, 0, NULL);
  EXCEPTION WHEN OTHERS THEN
    report('T18 Active flag other than Y or N (refused)', -20054, SQLCODE, SQLERRM);
  END;

  BEGIN
    actions_pkg.mark_priority('policy1', '0000', 'This product code does not exist');
    report('T21 Priority on a product that does not exist (refused)', -20030, 0, NULL);
  EXCEPTION WHEN OTHERS THEN
    report('T21 Priority on a product that does not exist (refused)', -20030, SQLCODE, SQLERRM);
  END;

  BEGIN
    actions_pkg.mark_priority('policy1', '0901', '   ');
    report('T22 Priority with an empty decision note (refused)', -20031, 0, NULL);
  EXCEPTION WHEN OTHERS THEN
    report('T22 Priority with an empty decision note (refused)', -20031, SQLCODE, SQLERRM);
  END;

  -------------------------------------------------------------- Self-registration (18)
  BEGIN
    actions_pkg.register_self('maker1', 'Someone Else', 'POLICYMAKER');
    report('T30 Register with a username that exists (refused)', -20050, 0, NULL);
  EXCEPTION WHEN OTHERS THEN
    report('T30 Register with a username that exists (refused)', -20050, SQLCODE, SQLERRM);
  END;

  BEGIN
    actions_pkg.register_self('boss1', 'Want To Be Boss', 'DATABASE_MANAGER');
    report('T31 Register yourself as database manager (refused)', -20056, 0, NULL);
  EXCEPTION WHEN OTHERS THEN
    report('T31 Register yourself as database manager (refused)', -20056, SQLCODE, SQLERRM);
  END;

  -------------------------------------------------------------- Rule 1: read-only trade data (11)
  BEGIN
    UPDATE trade_records SET trade_value_usd = 0 WHERE ROWNUM = 1;
    report('T32 Rule 1: change a trade row (refused)', -20060, 0, NULL);
  EXCEPTION WHEN OTHERS THEN
    report('T32 Rule 1: change a trade row (refused)', -20060, SQLCODE, SQLERRM);
  END;

  ROLLBACK;   -- nothing should have changed; this makes sure of it
  DBMS_OUTPUT.PUT_LINE('');
  DBMS_OUTPUT.PUT_LINE('Result: ' || l_pass || ' passed, ' || l_fail || ' failed');
END;
/
