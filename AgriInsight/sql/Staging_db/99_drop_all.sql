-- =====================================================================
-- 99_drop_all.sql  –  remove every AHS_STG object (DESTROYS ALL LOADED DATA)
-- Run as AHS_STG only if you want to rebuild from scratch.
-- =====================================================================
SET SERVEROUTPUT ON
BEGIN
    FOR v IN (SELECT view_name FROM user_views WHERE view_name LIKE 'V\_%' ESCAPE '\') LOOP
        EXECUTE IMMEDIATE 'DROP VIEW ' || v.view_name;
    END LOOP;
    FOR t IN (SELECT table_name FROM user_tables
              WHERE table_name LIKE 'STG\_%' ESCAPE '\' OR table_name LIKE 'ETL\_%' ESCAPE '\') LOOP
        EXECUTE IMMEDIATE 'DROP TABLE ' || t.table_name || ' CASCADE CONSTRAINTS PURGE';
    END LOOP;
    FOR p IN (SELECT object_name FROM user_objects WHERE object_type = 'PACKAGE' AND object_name = 'AHS_STG_CTL') LOOP
        EXECUTE IMMEDIATE 'DROP PACKAGE ' || p.object_name;
    END LOOP;
    DBMS_OUTPUT.PUT_LINE('All AHS_STG objects dropped.');
END;
/
