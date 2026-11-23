-- 18_self_registration.sql
-- Step 8.6: a new person can create their own account from the website.
-- Run in the FINAL_PROJECT connection with F5, AFTER re-running 09_actions_pkg.sql
-- (09 now has ACTIONS_PKG.REGISTER_SELF and ACCESS_PKG.CLEAR_CURRENT_USER).
--
-- Rules in REGISTER_SELF (all in PL/SQL, the website only calls it):
--   -20055 username must be 3-20 characters: a letter first, then letters, digits or _
--   -20057 full name required (3-100 characters)
--   -20050 username must not exist already
--   -20056 only POLICYMAKER or LOCAL_MANUFACTURER can be self-chosen (never DATABASE_MANAGER)
--   The new account is active immediately.
-- CHATBOT_APP can already run it: it has EXECUTE on the whole ACTIONS_PKG.
--
-- Kept on purpose as demo data: maker3 (Claudine Uwimana), created by the test below.

------------------------------------------------------------------------------
-- 1. History trigger: a self-registered account is recorded as created by that person
------------------------------------------------------------------------------
CREATE OR REPLACE TRIGGER trg_hist_users
  AFTER INSERT OR UPDATE ON app_users
  FOR EACH ROW
BEGIN
  IF INSERTING THEN
    INSERT INTO change_history (user_id, table_name, action, record_key, new_value)
    VALUES (NVL(access_pkg.current_user_id, :NEW.user_id), 'APP_USERS', 'INSERT',
            'username=' || :NEW.username,
            CASE WHEN access_pkg.current_user_id IS NULL THEN 'Self-registered' ELSE 'Created' END ||
            ' with role_id ' || :NEW.role_id || ', active ' || :NEW.is_active);
  ELSIF UPDATING AND :OLD.is_active <> :NEW.is_active THEN
    INSERT INTO change_history (user_id, table_name, action, record_key, old_value, new_value)
    VALUES (access_pkg.current_user_id, 'APP_USERS', 'UPDATE',
            'username=' || :NEW.username,
            'active ' || :OLD.is_active, 'active ' || :NEW.is_active);
  END IF;
END;
/

------------------------------------------------------------------------------
-- 2. Tests
------------------------------------------------------------------------------
SET SERVEROUTPUT ON SIZE UNLIMITED

DECLARE
  PROCEDURE expect_error (p_label IN VARCHAR2, p_user IN VARCHAR2, p_name IN VARCHAR2, p_role IN VARCHAR2) IS
  BEGIN
    actions_pkg.register_self(p_user, p_name, p_role);
    DBMS_OUTPUT.PUT_LINE('FAIL  ' || p_label || ' was allowed');
  EXCEPTION WHEN OTHERS THEN
    DBMS_OUTPUT.PUT_LINE('PASS  ' || p_label);
    DBMS_OUTPUT.PUT_LINE('      -> ' || SQLERRM);
  END;
BEGIN
  DBMS_OUTPUT.PUT_LINE('============= SELF-REGISTRATION TESTS =============');

  actions_pkg.register_self('maker3', 'Claudine Uwimana', 'local_manufacturer');
  DBMS_OUTPUT.PUT_LINE('PASS  S1 maker3 (Claudine Uwimana) registered herself as LOCAL_MANUFACTURER');

  expect_error('S2 same username again (-20050)',        'maker3',  'Someone Else',   'POLICYMAKER');
  expect_error('S3 bad username "3 bad!" (-20055)',      '3 bad!',  'Bad Name',       'POLICYMAKER');
  expect_error('S4 no full name (-20057)',               'newuser', NULL,             'POLICYMAKER');
  expect_error('S5 choosing DATABASE_MANAGER (-20056)',  'boss1',   'Want To Be Boss','DATABASE_MANAGER');
  expect_error('S6 unknown role (-20056)',               'guest1',  'Guest Person',   'VISITOR');
END;
/

PROMPT ===== The new account =====
SELECT username, full_name, role_name, is_active FROM v_app_users WHERE username = 'maker3';

PROMPT ===== History: who created it =====
SELECT history_id, done_by, table_name, action, record_key, new_value
FROM   v_change_history
WHERE  history_id = (SELECT MAX(history_id) FROM v_change_history);
