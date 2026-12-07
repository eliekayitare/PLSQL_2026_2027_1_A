-- Phase 9 / demo step 4. Run as COLDCHAIN_XEPDB1, F5.
-- Each statement is a deliberate mistake. Every one must be REFUSED by a table constraint.
-- Nothing is changed (everything is rolled back at the end).
SET SERVEROUTPUT ON

DECLARE
  PROCEDURE attempt (p_label VARCHAR2, p_sql VARCHAR2) IS
  BEGIN
    EXECUTE IMMEDIATE p_sql;
    DBMS_OUTPUT.PUT_LINE('NOT REFUSED (problem!) - ' || p_label);
  EXCEPTION WHEN OTHERS THEN
    DBMS_OUTPUT.PUT_LINE('REFUSED - ' || p_label || CHR(10) || '      ' || SQLERRM);
  END;
BEGIN
  attempt('1 UNIQUE: a second FARMER role',
          'INSERT INTO roles (role_name) VALUES (''FARMER'')');
  attempt('2 CHECK: milk limit of 99 C',
          'UPDATE produce_types SET max_temp_c = 99 WHERE produce_name = ''MILK''');
  attempt('3 CHECK: a batch of -5 kg',
          'UPDATE batches SET quantity_kg = -5 WHERE batch_id = (SELECT MIN(batch_id) FROM batches)');
  attempt('4 CHECK: status SPOILED without the spoiled flag',
          'UPDATE batches SET status = ''SPOILED'', is_spoiled = ''N'' WHERE batch_id = (SELECT MIN(batch_id) FROM batches)');
  attempt('5 FOREIGN KEY: an alert for a batch that does not exist',
          'INSERT INTO alerts (batch_id, alert_type, message) VALUES (999999, ''SPOILED'', ''x'')');
  attempt('6 NOT NULL: a user without a username',
          'INSERT INTO app_users (username, full_name, role_id) VALUES (NULL, ''x'', 1)');
END;
/
ROLLBACK;
