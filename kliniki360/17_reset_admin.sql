/*
   Kliniki360 - 17_reset_admin.sql
   Run as: KLINIKI (the schema owner), with DBMS_OUTPUT on.

   Gives the administrator account a new random password and prints it once.
   It also re-activates the account, clears failed logins and the lock,
   and ends every open session of that account.
   The password is stored only as a salted SHA-256 hash (kl_security.hash_password).
   The change is recorded in AUDIT_LOG by trg_user_audit ("password changed").
*/
SET SERVEROUTPUT ON

DECLARE
  c_username CONSTANT VARCHAR2(50) := 'admin';
  v_user_id  app_user.user_id%TYPE;
  v_salt     VARCHAR2(32) := DBMS_RANDOM.STRING('X', 16);
  v_password VARCHAR2(30);
  v_ended    NUMBER;
BEGIN
  SELECT u.user_id INTO v_user_id
  FROM   app_user u JOIN app_role r ON r.role_id = u.role_id
  WHERE  u.username = c_username AND r.role_code = 'ADMIN';

  -- 14 characters: upper, lower, digits and a symbol
  v_password := 'K' || LOWER(DBMS_RANDOM.STRING('A', 5)) || '#'
             || TRUNC(DBMS_RANDOM.VALUE(1000, 9999)) || DBMS_RANDOM.STRING('U', 3);

  UPDATE app_user
  SET    password_salt = v_salt,
         password_hash = kl_security.hash_password(v_salt, v_password),
         is_active     = 'Y',
         failed_logins = 0,
         locked_until  = NULL
  WHERE  user_id = v_user_id;

  UPDATE user_session
  SET    ended_at = CAST(SYSTIMESTAMP AS TIMESTAMP)
  WHERE  user_id = v_user_id AND ended_at IS NULL;
  v_ended := SQL%ROWCOUNT;

  COMMIT;
  DBMS_OUTPUT.PUT_LINE('New administrator credentials (shown only once):');
  DBMS_OUTPUT.PUT_LINE('  username: ' || c_username);
  DBMS_OUTPUT.PUT_LINE('  password: ' || v_password);
  DBMS_OUTPUT.PUT_LINE(v_ended || ' open session(s) ended.');
EXCEPTION
  WHEN NO_DATA_FOUND THEN
    DBMS_OUTPUT.PUT_LINE('No administrator named "' || c_username || '" was found.');
END;
/
