-- ============================================================================
-- FILE: 00_drop_tables.sql
-- Drops every project table so 01_create_tables.sql can be re-run cleanly.
-- Ignores "table does not exist" (ORA-00942); raises any other error.
-- ============================================================================
BEGIN
    FOR t IN (
        SELECT column_value AS tname
        FROM TABLE(sys.odcivarchar2list(
            'AUDIT_LOGS', 'NOSHOW_PREDICTIONS', 'DEPARTMENT_STATS',
            'APPOINTMENT_ALERTS', 'APPOINTMENTS', 'PATIENTS', 'DOCTORS',
            'DEPARTMENTS', 'NEIGHBORHOODS', 'USERS', 'PERMISSIONS', 'ROLES',
            'REJECTED_ROWS', 'LOAD_LOG', 'STG_APPOINTMENTS_RAW'
        ))
    ) LOOP
        BEGIN
            EXECUTE IMMEDIATE 'DROP TABLE ' || t.tname || ' CASCADE CONSTRAINTS PURGE';
        EXCEPTION
            WHEN OTHERS THEN
                IF SQLCODE != -942 THEN
                    RAISE;
                END IF;
        END;
    END LOOP;
END;
/
