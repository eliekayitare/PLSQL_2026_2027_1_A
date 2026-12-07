
-- ============================================================
-- TAXI FARE AND PASSENGER DEMAND MANAGEMENT SYSTEM
-- SCRIPT: 37_create_automated_batch_import.sql
-- PURPOSE: Automatically stage and clean the next source batch
-- ============================================================

CREATE OR REPLACE PROCEDURE PRC_IMPORT_NEXT_TAXI_BATCH (
    p_batch_size IN PLS_INTEGER DEFAULT 100000
)
IS
    -- Total records verified in the numbered CSV.
    c_source_total CONSTANT NUMBER := 3475226;

    -- Stop before approaching the 5120 MB schema quota.
    c_storage_limit_mb CONSTANT NUMBER := 4000;

    -- Read records using permanent source-row numbers.
    CURSOR c_source (
        p_first NUMBER,
        p_last NUMBER
    ) IS
        SELECT *
        FROM TAXI_TRIPS_NUMBERED_EXT
        WHERE SOURCE_ROW_NUMBER BETWEEN p_first AND p_last
        ORDER BY SOURCE_ROW_NUMBER;

    TYPE t_source_table IS TABLE OF c_source%ROWTYPE;

    v_records t_source_table;

    v_first_source NUMBER;
    v_last_source NUMBER;
    v_expected NUMBER;

    v_min_staged NUMBER;
    v_max_staged NUMBER;
    v_total_staged NUMBER;
    v_distinct_staged NUMBER;

    v_unfinished NUMBER;
    v_pending NUMBER;
    v_available NUMBER;
    v_source_min NUMBER;
    v_source_max NUMBER;

    v_batch_id NUMBER;
    v_inserted NUMBER := 0;

    v_batch_status IMPORT_BATCHES.BATCH_STATUS%TYPE;
    v_total_records NUMBER;
    v_processed NUMBER;
    v_accepted NUMBER;
    v_rejected NUMBER;

    v_storage_mb NUMBER;

    v_savepoint_set BOOLEAN := FALSE;
    v_staging_committed BOOLEAN := FALSE;

BEGIN

    -- ========================================================
    -- 1. VALIDATE BATCH SIZE
    -- ========================================================

    IF p_batch_size IS NULL
       OR p_batch_size < 1000
       OR p_batch_size > 100000 THEN

        RAISE_APPLICATION_ERROR(
            -20101,
            'Batch size must be between 1000 and 100000.'
        );

    END IF;

    -- ========================================================
    -- 2. CHECK FOR UNFINISHED IMPORTS
    -- ========================================================

    SELECT COUNT(*)
    INTO v_unfinished
    FROM IMPORT_BATCHES
    WHERE BATCH_STATUS = 'RUNNING';

    SELECT COUNT(*)
    INTO v_pending
    FROM STG_TAXI_TRIPS
    WHERE PROCESS_STATUS = 'PENDING';

    IF v_unfinished > 0 OR v_pending > 0 THEN

        RAISE_APPLICATION_ERROR(
            -20102,
            'An unfinished batch exists. ' ||
            'Verify or complete it before importing more data.'
        );

    END IF;

    -- ========================================================
    -- 3. FIND THE NEXT SOURCE-ROW RANGE
    -- ========================================================

    SELECT
        NVL(MIN(SOURCE_ROW_NUMBER), 0),
        NVL(MAX(SOURCE_ROW_NUMBER), 0),
        COUNT(*),
        COUNT(DISTINCT SOURCE_ROW_NUMBER)
    INTO
        v_min_staged,
        v_max_staged,
        v_total_staged,
        v_distinct_staged
    FROM STG_TAXI_TRIPS;

    -- Ensure previous source rows are unique and consecutive.
    IF v_total_staged <> v_distinct_staged
       OR (
            v_total_staged > 0
            AND (
                v_min_staged <> 1
                OR v_max_staged <> v_total_staged
            )
       ) THEN

        RAISE_APPLICATION_ERROR(
            -20103,
            'Existing source-row numbers contain ' ||
            'duplicates or gaps.'
        );

    END IF;

    v_first_source := v_max_staged + 1;

    IF v_first_source > c_source_total THEN

        DBMS_OUTPUT.PUT_LINE(
            'All source records have already been staged.'
        );

        RETURN;

    END IF;

    v_last_source := LEAST(
        v_first_source + p_batch_size - 1,
        c_source_total
    );

    v_expected := v_last_source - v_first_source + 1;

    DBMS_OUTPUT.PUT_LINE('------------------------------');
    DBMS_OUTPUT.PUT_LINE('NEXT IMPORT BATCH');
    DBMS_OUTPUT.PUT_LINE(
        'First source row: ' || v_first_source
    );
    DBMS_OUTPUT.PUT_LINE(
        'Last source row: ' || v_last_source
    );
    DBMS_OUTPUT.PUT_LINE(
        'Expected records: ' || v_expected
    );

    -- ========================================================
    -- 4. CHECK SCHEMA STORAGE
    -- ========================================================

    SELECT NVL(
        ROUND(SUM(BYTES) / 1024 / 1024, 2),
        0
    )
    INTO v_storage_mb
    FROM USER_SEGMENTS;

    DBMS_OUTPUT.PUT_LINE(
        'Current schema storage: ' || v_storage_mb || ' MB'
    );

    IF v_storage_mb >= c_storage_limit_mb THEN

        RAISE_APPLICATION_ERROR(
            -20104,
            'Schema storage reached the safety threshold.'
        );

    END IF;

    -- ========================================================
    -- 5. VERIFY SOURCE RANGE
    -- ========================================================

    SELECT
        COUNT(*),
        MIN(SOURCE_ROW_NUMBER),
        MAX(SOURCE_ROW_NUMBER)
    INTO
        v_available,
        v_source_min,
        v_source_max
    FROM TAXI_TRIPS_NUMBERED_EXT
    WHERE SOURCE_ROW_NUMBER
          BETWEEN v_first_source AND v_last_source;

    IF v_available <> v_expected
       OR v_source_min <> v_first_source
       OR v_source_max <> v_last_source THEN

        RAISE_APPLICATION_ERROR(
            -20105,
            'Source range verification failed.'
        );

    END IF;

    DBMS_OUTPUT.PUT_LINE(
        'Source range verification passed.'
    );

    -- ========================================================
    -- 6. REGISTER THE NEW BATCH
    -- ========================================================

    SAVEPOINT next_batch_import_start;
    v_savepoint_set := TRUE;

    INSERT INTO IMPORT_BATCHES (
        BATCH_ID,
        FILE_NAME,
        SOURCE_NAME,
        SOURCE_URL,
        FILE_FORMAT,
        IMPORT_STARTED_AT,
        TOTAL_RECORDS,
        PROCESSED_RECORDS,
        ACCEPTED_RECORDS,
        REJECTED_RECORDS,
        BATCH_STATUS
    )
    VALUES (
        SEQ_IMPORT_BATCHES.NEXTVAL,
        'yellow_tripdata_2025-01_numbered.csv',
        'NYC TLC Yellow Taxi',
        'https://www.nyc.gov/site/tlc/about/tlc-trip-record-data.page',
        'CSV',
        SYSTIMESTAMP,
        v_expected,
        0,
        0,
        0,
        'RUNNING'
    )
    RETURNING BATCH_ID INTO v_batch_id;

    DBMS_OUTPUT.PUT_LINE(
        'Created import batch: ' || v_batch_id
    );

    -- ========================================================
    -- 7. BULK LOAD RECORDS INTO STAGING
    -- ========================================================

    OPEN c_source(v_first_source, v_last_source);

    LOOP

        FETCH c_source
        BULK COLLECT INTO v_records
        LIMIT 500;

        EXIT WHEN v_records.COUNT = 0;

        FORALL i IN 1 .. v_records.COUNT

            INSERT INTO STG_TAXI_TRIPS (
                STAGING_ID,
                BATCH_ID,
                SOURCE_ROW_NUMBER,
                RAW_VENDOR_ID,
                RAW_PICKUP_DATETIME,
                RAW_DROPOFF_DATETIME,
                RAW_PASSENGER_COUNT,
                RAW_TRIP_DISTANCE,
                RAW_RATECODE_ID,
                RAW_STORE_AND_FWD_FLAG,
                RAW_PULOCATIONID,
                RAW_DOLOCATIONID,
                RAW_PAYMENT_TYPE,
                RAW_FARE_AMOUNT,
                RAW_EXTRA,
                RAW_MTA_TAX,
                RAW_TIP_AMOUNT,
                RAW_TOLLS_AMOUNT,
                RAW_IMPROVEMENT_SURCHARGE,
                RAW_TOTAL_AMOUNT,
                RAW_CONGESTION_SURCHARGE,
                RAW_AIRPORT_FEE,
                RAW_CBD_CONGESTION_FEE
            )
            VALUES (
                SEQ_STG_TAXI_TRIPS.NEXTVAL,
                v_batch_id,
                v_records(i).SOURCE_ROW_NUMBER,
                v_records(i).VENDORID,
                v_records(i).TPEP_PICKUP_DATETIME,
                v_records(i).TPEP_DROPOFF_DATETIME,
                v_records(i).PASSENGER_COUNT,
                v_records(i).TRIP_DISTANCE,
                v_records(i).RATECODEID,
                v_records(i).STORE_AND_FWD_FLAG,
                v_records(i).PULOCATIONID,
                v_records(i).DOLOCATIONID,
                v_records(i).PAYMENT_TYPE,
                v_records(i).FARE_AMOUNT,
                v_records(i).EXTRA,
                v_records(i).MTA_TAX,
                v_records(i).TIP_AMOUNT,
                v_records(i).TOLLS_AMOUNT,
                v_records(i).IMPROVEMENT_SURCHARGE,
                v_records(i).TOTAL_AMOUNT,
                v_records(i).CONGESTION_SURCHARGE,
                v_records(i).AIRPORT_FEE,
                v_records(i).CBD_CONGESTION_FEE
            );

        v_inserted := v_inserted + SQL%ROWCOUNT;

        IF MOD(v_inserted, 10000) = 0 THEN

            DBMS_OUTPUT.PUT_LINE(
                'Staged records: ' || v_inserted
            );

        END IF;

    END LOOP;

    CLOSE c_source;

    -- ========================================================
    -- 8. VERIFY STAGING BEFORE COMMIT
    -- ========================================================

    IF v_inserted <> v_expected THEN

        RAISE_APPLICATION_ERROR(
            -20106,
            'Staging incomplete. Expected ' ||
            v_expected || ', inserted ' || v_inserted
        );

    END IF;

    COMMIT;
    v_staging_committed := TRUE;

    DBMS_OUTPUT.PUT_LINE(
        'Staging completed and committed.'
    );

    -- ========================================================
    -- 9. PROCESS USING THE EXISTING PL/SQL PACKAGE
    -- ========================================================

    DBMS_OUTPUT.PUT_LINE(
        'Starting PL/SQL cleaning for batch ' || v_batch_id
    );

    PKG_TAXI_PROCESSING.PROCESS_BATCH(v_batch_id);

    -- ========================================================
    -- 10. VERIFY FINAL BATCH RESULTS
    -- ========================================================

    SELECT
        BATCH_STATUS,
        TOTAL_RECORDS,
        PROCESSED_RECORDS,
        ACCEPTED_RECORDS,
        REJECTED_RECORDS
    INTO
        v_batch_status,
        v_total_records,
        v_processed,
        v_accepted,
        v_rejected
    FROM IMPORT_BATCHES
    WHERE BATCH_ID = v_batch_id;

    IF v_batch_status <> 'COMPLETED'
       OR v_total_records <> v_expected
       OR v_processed <> v_expected
       OR v_accepted + v_rejected <> v_expected THEN

        RAISE_APPLICATION_ERROR(
            -20107,
            'Batch processing verification failed.'
        );

    END IF;

    -- ========================================================
    -- 11. PRINT FINAL SUMMARY
    -- ========================================================

    SELECT NVL(
        ROUND(SUM(BYTES) / 1024 / 1024, 2),
        0
    )
    INTO v_storage_mb
    FROM USER_SEGMENTS;

    DBMS_OUTPUT.PUT_LINE('------------------------------');
    DBMS_OUTPUT.PUT_LINE('AUTOMATED BATCH COMPLETED');
    DBMS_OUTPUT.PUT_LINE(
        'Batch ID: ' || v_batch_id
    );
    DBMS_OUTPUT.PUT_LINE(
        'Source rows: ' || v_first_source ||
        ' to ' || v_last_source
    );
    DBMS_OUTPUT.PUT_LINE(
        'Staged: ' || v_inserted
    );
    DBMS_OUTPUT.PUT_LINE(
        'Accepted: ' || v_accepted
    );
    DBMS_OUTPUT.PUT_LINE(
        'Rejected: ' || v_rejected
    );
    DBMS_OUTPUT.PUT_LINE(
        'Batch status: ' || v_batch_status
    );
    DBMS_OUTPUT.PUT_LINE(
        'Schema storage: ' || v_storage_mb || ' MB'
    );
    DBMS_OUTPUT.PUT_LINE('------------------------------');

EXCEPTION

    WHEN OTHERS THEN

        IF c_source%ISOPEN THEN
            CLOSE c_source;
        END IF;

        -- Roll back staging only if it was not committed.
        IF v_savepoint_set AND NOT v_staging_committed THEN
            ROLLBACK TO next_batch_import_start;
        END IF;

        DBMS_OUTPUT.PUT_LINE(
            'AUTOMATED IMPORT ERROR: ' || SQLERRM
        );

        RAISE;

END PRC_IMPORT_NEXT_TAXI_BATCH;
/

-- ============================================================
-- 12. VERIFY PROCEDURE COMPILATION
-- ============================================================

SELECT
    OBJECT_NAME,
    OBJECT_TYPE,
    STATUS
FROM USER_OBJECTS
WHERE OBJECT_NAME = 'PRC_IMPORT_NEXT_TAXI_BATCH';

-- Display compilation errors if any.
SELECT
    LINE,
    POSITION,
    TEXT
FROM USER_ERRORS
WHERE NAME = 'PRC_IMPORT_NEXT_TAXI_BATCH'
ORDER BY SEQUENCE;
