-- =====================================================================
-- 99_drop_all.sql  –  remove every AGRI object (DESTROYS ALL DATA AND THE AUDIT LOG)
-- Run as AGRI only to rebuild from scratch; then run install.sql again.
-- =====================================================================
SET SERVEROUTPUT ON
BEGIN
    FOR o IN (SELECT object_name, object_type FROM user_objects
               WHERE object_type IN ('VIEW', 'PACKAGE', 'SEQUENCE')
               ORDER BY DECODE(object_type, 'VIEW', 1, 'PACKAGE', 2, 3)) LOOP
        EXECUTE IMMEDIATE 'DROP ' || o.object_type || ' ' || o.object_name;
    END LOOP;
    FOR t IN (SELECT table_name FROM user_tables) LOOP
        EXECUTE IMMEDIATE 'DROP TABLE ' || t.table_name || ' CASCADE CONSTRAINTS PURGE';
    END LOOP;
    DBMS_OUTPUT.PUT_LINE('All AGRI objects dropped.');
END;
/
