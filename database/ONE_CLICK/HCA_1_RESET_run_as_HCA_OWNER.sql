-- Run as HCA_OWNER to delete EVERYTHING it owns (use before re-running HCA_2_FULL_SETUP.sql). F5.
SET SERVEROUTPUT ON
BEGIN
  FOR o IN (SELECT object_name, object_type FROM user_objects
             WHERE object_type IN ('TRIGGER','VIEW','PACKAGE','PROCEDURE','FUNCTION')) LOOP
    BEGIN EXECUTE IMMEDIATE 'DROP '||o.object_type||' "'||o.object_name||'"'; EXCEPTION WHEN OTHERS THEN NULL; END;
  END LOOP;
  FOR t IN (SELECT table_name FROM user_tables) LOOP
    BEGIN EXECUTE IMMEDIATE 'DROP TABLE "'||t.table_name||'" CASCADE CONSTRAINTS PURGE'; EXCEPTION WHEN OTHERS THEN NULL; END;
  END LOOP;
  DBMS_OUTPUT.PUT_LINE('All objects dropped.');
END;
/
SELECT COUNT(*) AS remaining_objects FROM user_objects;
