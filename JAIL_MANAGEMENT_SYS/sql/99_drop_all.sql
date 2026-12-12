-- =====================================================================
-- JailWatch  |  99_drop_all.sql     (run as JAILWATCH)
-- Removes every JailWatch object so run_all.sql can start clean.
-- (Simpler alternative: re-run 00_setup_as_sys.sql as SYS, which drops
--  and recreates the whole JAILWATCH user.)
-- =====================================================================
SET SERVEROUTPUT ON
BEGIN
  FOR o IN (SELECT object_name, object_type FROM user_objects
             WHERE object_type IN ('VIEW','PACKAGE','TRIGGER','SEQUENCE','TABLE')
             ORDER BY DECODE(object_type, 'TRIGGER', 1, 'VIEW', 2, 'PACKAGE', 3, 'SEQUENCE', 4, 5)) LOOP
    BEGIN
      IF o.object_type = 'TABLE' THEN
        EXECUTE IMMEDIATE 'DROP TABLE "' || o.object_name || '" CASCADE CONSTRAINTS PURGE';
      ELSE
        EXECUTE IMMEDIATE 'DROP ' || o.object_type || ' "' || o.object_name || '"';
      END IF;
    EXCEPTION WHEN OTHERS THEN NULL;   -- already dropped with its table / identity sequence
    END;
  END LOOP;
  DBMS_OUTPUT.PUT_LINE('All JailWatch objects dropped.');
END;
/
