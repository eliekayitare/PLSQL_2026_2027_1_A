-- MindCheck Rwanda - 05_register_citizen.sql
-- Find or create a CITIZEN user by email. Run after 01-03.
CREATE OR REPLACE PROCEDURE register_citizen (
  p_name    IN  VARCHAR2,
  p_email   IN  VARCHAR2,
  p_user_id OUT NUMBER) IS
BEGIN
  IF p_name IS NULL OR p_email IS NULL OR INSTR(p_email, '@') = 0 THEN
    RAISE_APPLICATION_ERROR(-20011, 'Please enter your name and a valid email.');
  END IF;
  BEGIN
    SELECT user_id INTO p_user_id FROM users WHERE email = LOWER(TRIM(p_email));
  EXCEPTION WHEN NO_DATA_FOUND THEN
    INSERT INTO users (full_name, email, role_id)
    VALUES (TRIM(p_name), LOWER(TRIM(p_email)),
            (SELECT role_id FROM roles WHERE role_name = 'CITIZEN'))
    RETURNING user_id INTO p_user_id;
  END;
END register_citizen;
/
SHOW ERRORS
