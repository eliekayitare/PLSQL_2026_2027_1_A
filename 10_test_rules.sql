-- 10_test_rules.sql
-- Step 4.3: tests every role check and business rule, both allowed and refused.
-- Each test prints PASS or FAIL, what was expected, and the message Oracle gave.
-- Run in the FINAL_PROJECT connection with F5 (Run Script).
--
-- Side effects (kept on purpose): a new policymaker account "policy2" (fictional) is created
-- for the "own only" tests. Test thresholds, priorities and watchlist items are removed at the end.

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
  DBMS_OUTPUT.PUT_LINE('================ RULES AND ROLES TESTS ================');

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

  -------------------------------------------------------------- Rule 4: thresholds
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
    actions_pkg.set_threshold('policy1', 20, 2020, 2024, l_threshold_id);
    report('T12 Rule 4: valid threshold 20%, 2020-2024 (allowed)', 0, 0,
           'Threshold ' || l_threshold_id || ' saved');
  EXCEPTION WHEN OTHERS THEN
    report('T12 Rule 4: valid threshold 20%, 2020-2024 (allowed)', 0, SQLCODE, SQLERRM);
  END;

  -------------------------------------------------------------- Accounts
  BEGIN
    actions_pkg.create_user('dbmanager', 'policy2', 'Jean Bosco Nkurunziza', 'POLICYMAKER');
    report('T13 Database manager creates policymaker policy2 (allowed)', 0, 0, NULL);
  EXCEPTION WHEN OTHERS THEN
    report('T13 Database manager creates policymaker policy2 (allowed)', 0, SQLCODE, SQLERRM);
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

  -------------------------------------------------------------- Own only
  BEGIN
    actions_pkg.remove_threshold('policy2', l_threshold_id);
    report('T19 Own only: policy2 removes policy1''s threshold (refused)', -20023, 0, NULL);
  EXCEPTION WHEN OTHERS THEN
    report('T19 Own only: policy2 removes policy1''s threshold (refused)', -20023, SQLCODE, SQLERRM);
  END;

  BEGIN
    actions_pkg.remove_threshold('policy1', l_threshold_id);
    report('T20 Own only: policy1 removes own threshold (allowed)', 0, 0, NULL);
  EXCEPTION WHEN OTHERS THEN
    report('T20 Own only: policy1 removes own threshold (allowed)', 0, SQLCODE, SQLERRM);
  END;

  -------------------------------------------------------------- Priorities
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

  BEGIN
    actions_pkg.mark_priority('policy1', '0901', 'Coffee: Rwanda exports it, so local supply can grow.');
    report('T23 Valid priority on coffee 0901 (allowed)', 0, 0, NULL);
  EXCEPTION WHEN OTHERS THEN
    report('T23 Valid priority on coffee 0901 (allowed)', 0, SQLCODE, SQLERRM);
  END;

  BEGIN
    actions_pkg.mark_priority('policy2', '0901', 'Marking the same product again');
    report('T24 Duplicate: the same product marked twice (refused)', -20033, 0, NULL);
  EXCEPTION WHEN OTHERS THEN
    report('T24 Duplicate: the same product marked twice (refused)', -20033, SQLCODE, SQLERRM);
  END;

  BEGIN
    actions_pkg.remove_priority('policy2', '0901');
    report('T25 Own only: policy2 removes policy1''s priority (refused)', -20032, 0, NULL);
  EXCEPTION WHEN OTHERS THEN
    report('T25 Own only: policy2 removes policy1''s priority (refused)', -20032, SQLCODE, SQLERRM);
  END;

  -------------------------------------------------------------- Watchlist
  BEGIN
    actions_pkg.add_to_watchlist('maker1', '0901');
    report('T26 Manufacturer adds coffee to watchlist (allowed)', 0, 0, NULL);
  EXCEPTION WHEN OTHERS THEN
    report('T26 Manufacturer adds coffee to watchlist (allowed)', 0, SQLCODE, SQLERRM);
  END;

  BEGIN
    actions_pkg.add_to_watchlist('maker1', '0901');
    report('T27 Duplicate: same product twice in a watchlist (refused)', -20040, 0, NULL);
  EXCEPTION WHEN OTHERS THEN
    report('T27 Duplicate: same product twice in a watchlist (refused)', -20040, SQLCODE, SQLERRM);
  END;

  BEGIN
    actions_pkg.remove_from_watchlist('maker1', '3923');
    report('T28 Remove a product that is not in the watchlist (refused)', -20041, 0, NULL);
  EXCEPTION WHEN OTHERS THEN
    report('T28 Remove a product that is not in the watchlist (refused)', -20041, SQLCODE, SQLERRM);
  END;

  -------------------------------------------------------------- Clean up the test items
  BEGIN
    actions_pkg.remove_priority('policy1', '0901');
    actions_pkg.remove_from_watchlist('maker1', '0901');
    report('T29 Clean-up: remove the test priority and watchlist item (allowed)', 0, 0, NULL);
  EXCEPTION WHEN OTHERS THEN
    report('T29 Clean-up: remove the test priority and watchlist item (allowed)', 0, SQLCODE, SQLERRM);
  END;

  DBMS_OUTPUT.PUT_LINE('=======================================================');
  DBMS_OUTPUT.PUT_LINE('Passed: ' || l_pass || '   Failed: ' || l_fail);
END;
/
