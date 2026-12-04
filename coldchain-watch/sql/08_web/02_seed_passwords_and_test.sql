-- Phase 8 Part A, step 2.  Run as COLDCHAIN_XEPDB1, F5.
-- 1) gives EVERY existing user the demo password  Cold#2026  (through the real procedure,
--    so each change is also written to the audit history)
-- 2) tests the login. Safe to run again.
SET SERVEROUTPUT ON

BEGIN
  FOR u IN (SELECT user_id FROM app_users) LOOP
    pkg_security.set_password(1, u.user_id, 'Cold#2026');
  END LOOP;
  DBMS_OUTPUT.PUT_LINE('Passwords set for all users.');
END;
/

-- Proof: only salt + hash are stored (no readable password)
SELECT user_id, username, SUBSTR(pw_salt,1,8) || '...' AS salt,
       SUBSTR(pw_hash,1,16) || '...' AS hash
FROM   app_users ORDER BY user_id;

DECLARE
  v_id NUMBER;
  PROCEDURE try (p_label VARCHAR2, p_user VARCHAR2, p_pw VARCHAR2) IS
  BEGIN
    v_id := pkg_security.login(p_user, p_pw);
    DBMS_OUTPUT.PUT_LINE(p_label || ' -> LOGIN OK, user_id = ' || v_id);
  EXCEPTION WHEN OTHERS THEN
    DBMS_OUTPUT.PUT_LINE(p_label || ' -> ' || SQLERRM);
  END;
BEGIN
  try('1 right password        ', 'farmer_jean',   'Cold#2026');
  try('2 wrong password        ', 'farmer_jean',   'wrong-pass');
  try('3 inactive user         ', 'farmer_samuel', 'Cold#2026');
  try('4 unknown user          ', 'nobody',        'Cold#2026');
  try('5 upper-case username   ', 'FARMER_JEAN',   'Cold#2026');
END;
/

-- password rules
BEGIN
  pkg_security.set_password(1, 2, 'short');
EXCEPTION WHEN OTHERS THEN DBMS_OUTPUT.PUT_LINE('6 too short password   -> ' || SQLERRM);
END;
/
BEGIN
  pkg_security.set_password(2, 3, 'Another#2026');   -- user 2 is a farmer, not an admin
EXCEPTION WHEN OTHERS THEN DBMS_OUTPUT.PUT_LINE('7 farmer sets password -> ' || SQLERRM);
END;
/
