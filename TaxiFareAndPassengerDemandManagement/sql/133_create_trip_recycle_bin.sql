-- ============================================================
-- SCRIPT: 133_create_trip_recycle_bin.sql
-- PURPOSE:
--   Create an empty recycle-bin table for deleted taxi trips.
--   The table retains the original trip columns and adds
--   deletion, expiry, and actor information.
-- ============================================================

SET SERVEROUTPUT ON

DECLARE
    v_existing_objects NUMBER;
BEGIN
    -- Stop if any of the intended object names are already used.
    SELECT SUM(object_count)
    INTO v_existing_objects
    FROM (
        SELECT COUNT(*) AS object_count
        FROM user_objects
        WHERE object_name IN (
            'TAXI_TRIP_RECYCLE_BIN',
            'SEQ_TRIP_RECYCLE_BIN',
            'PK_TRIP_RECYCLE_BIN'
        )

        UNION ALL

        SELECT COUNT(*) AS object_count
        FROM user_constraints
        WHERE constraint_name = 'PK_TRIP_RECYCLE_BIN'
    );

    IF v_existing_objects > 0 THEN
        RAISE_APPLICATION_ERROR(
            -20200,
            'A recycle-bin object already exists. Inspect it before continuing.'
        );
    END IF;

    -- Copy the trip column definitions without copying any rows.
    -- Add fields that will identify each deletion and its expiry.
    EXECUTE IMMEDIATE q'[
        CREATE TABLE taxi_trip_recycle_bin AS
        SELECT
            t.*,
            CAST(NULL AS NUMBER(12)) AS recycle_id,
            CAST(NULL AS TIMESTAMP WITH TIME ZONE) AS deleted_at,
            CAST(NULL AS TIMESTAMP WITH TIME ZONE) AS expires_at,
            CAST(NULL AS NUMBER(12)) AS deleted_by_user_id,
            CAST(NULL AS VARCHAR2(128)) AS deleted_by_db_user
        FROM taxi_trips t
        WHERE 1 = 0
    ]';

    EXECUTE IMMEDIATE q'[
        ALTER TABLE taxi_trip_recycle_bin MODIFY (
            recycle_id NOT NULL,
            deleted_at NOT NULL,
            expires_at NOT NULL,
            deleted_by_db_user NOT NULL
        )
    ]';

    EXECUTE IMMEDIATE q'[
        ALTER TABLE taxi_trip_recycle_bin
        ADD CONSTRAINT pk_trip_recycle_bin
        PRIMARY KEY (recycle_id)
    ]';

    EXECUTE IMMEDIATE q'[
        CREATE SEQUENCE seq_trip_recycle_bin
        START WITH 1
        INCREMENT BY 1
        NOCACHE
        NOCYCLE
    ]';

    DBMS_OUTPUT.PUT_LINE(
        'PASS - Empty taxi trip recycle-bin table created.'
    );

    DBMS_OUTPUT.PUT_LINE(
        'PASS - Recycle-bin ID sequence created.'
    );
END;
/


-- Verify the new table columns.
COLUMN column_name FORMAT A32
COLUMN data_type FORMAT A30
COLUMN nullable FORMAT A8

PROMPT RECYCLE-BIN COLUMNS

SELECT
    column_id,
    column_name,
    data_type,
    nullable
FROM user_tab_columns
WHERE table_name = 'TAXI_TRIP_RECYCLE_BIN'
ORDER BY column_id;


-- The table should be empty.
PROMPT RECYCLE-BIN RECORD COUNT

SELECT COUNT(*) AS recycle_bin_records
FROM taxi_trip_recycle_bin;


-- Check whether this session can create a scheduled cleanup job.
COLUMN privilege FORMAT A30

PROMPT SCHEDULER PRIVILEGES AVAILABLE TO THIS SESSION

SELECT privilege
FROM session_privs
WHERE privilege IN (
    'CREATE JOB',
    'CREATE ANY JOB',
    'MANAGE SCHEDULER'
)
ORDER BY privilege;