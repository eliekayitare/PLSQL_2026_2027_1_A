-- Phase 8 Part A, step 1.  Run as COLDCHAIN_XEPDB1, F5.
-- Adds two columns to app_users: a random salt and the password hash (never the password).
-- Safe to run twice (the second run just says the column already exists).
BEGIN
  EXECUTE IMMEDIATE 'ALTER TABLE app_users ADD (pw_salt VARCHAR2(64), pw_hash VARCHAR2(64))';
  DBMS_OUTPUT.PUT_LINE('Columns pw_salt and pw_hash added.');
EXCEPTION
  WHEN OTHERS THEN
    IF SQLCODE = -1430 THEN DBMS_OUTPUT.PUT_LINE('Columns already exist - nothing to do.');
    ELSE RAISE; END IF;
END;
/
-- Check: must show PW_SALT and PW_HASH
SELECT column_name, data_type FROM user_tab_columns
WHERE table_name = 'APP_USERS' AND column_name IN ('PW_SALT','PW_HASH');
