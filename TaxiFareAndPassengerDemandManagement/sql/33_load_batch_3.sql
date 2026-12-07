
-- ============================================================
-- TAXI FARE AND PASSENGER DEMAND MANAGEMENT SYSTEM
-- SCRIPT: 33_load_batch_3.sql
-- PURPOSE: Pilot import of 100,000 additional taxi records
-- SOURCE ROWS: 10001 to 110000
-- ============================================================

SET SERVEROUTPUT ON SIZE UNLIMITED;

DECLARE

    -- Read the next 100,000 source records.
    CURSOR c_source IS
        SELECT *
        FROM (
            SELECT
                ROWNUM AS SOURCE_ROW_NUMBER,
                t.*
            FROM TAXI_TRIPS_EXT t
            WHERE ROWNUM <= 110000
        )
        WHERE SOURCE_ROW_NUMBER
              BETWEEN 10001 AND 110000
        ORDER BY SOURCE_ROW_NUMBER;

    TYPE t_source_table IS TABLE OF c_source%ROWTYPE;

    v_records t_source_table;

    v_batch_id NUMBER;
    v_existing_source NUMBER;
    v_source_count NUMBER;

    v_max_field_length NUMBER;
    v_max_flag_length NUMBER;

    v_inserted NUMBER := 0;

    v_expected CONSTANT NUMBER := 100000;

BEGIN

    SAVEPOINT batch3_import_start;

    -- ========================================================
    -- 1. PREVENT DUPLICATE SOURCE ROWS
    -- ========================================================

    SELECT COUNT(*)
    INTO v_existing_source
    FROM STG_TAXI_TRIPS
    WHERE SOURCE_ROW_NUMBER
          BETWEEN 10001 AND 110000;

    IF v_existing_source > 0 THEN

        RAISE_APPLICATION_ERROR(
            -20071,
            'Some source rows have already been staged. ' ||
            'Import cancelled to prevent duplicates.'
        );

    END IF;

    DBMS_OUTPUT.PUT_LINE(
        'Source-row duplicate check passed.'
    );

    -- ========================================================
    -- 2. VERIFY SOURCE RECORD COUNT
    -- ========================================================

    SELECT COUNT(*)
    INTO v_source_count
    FROM (
        SELECT ROWNUM AS SOURCE_ROW_NUMBER
        FROM TAXI_TRIPS_EXT
        WHERE ROWNUM <= 110000
    )
    WHERE SOURCE_ROW_NUMBER
          BETWEEN 10001 AND 110000;

    IF v_source_count <> v_expected THEN

        RAISE_APPLICATION_ERROR(
            -20072,
            'Expected 100000 source records, found ' ||
            v_source_count
        );

    END IF;

    DBMS_OUTPUT.PUT_LINE(
        'Source record count verified: ' || v_source_count
    );

    -- ========================================================
    -- 3. VERIFY STAGING COLUMN CAPACITY
    -- ========================================================

    SELECT
        MAX(
            GREATEST(
                NVL(LENGTH(VENDORID), 0),
                NVL(LENGTH(TPEP_PICKUP_DATETIME), 0),
                NVL(LENGTH(TPEP_DROPOFF_DATETIME), 0),
                NVL(LENGTH(PASSENGER_COUNT), 0),
                NVL(LENGTH(TRIP_DISTANCE), 0),
                NVL(LENGTH(RATECODEID), 0),
                NVL(LENGTH(PULOCATIONID), 0),
                NVL(LENGTH(DOLOCATIONID), 0),
                NVL(LENGTH(PAYMENT_TYPE), 0),
                NVL(LENGTH(FARE_AMOUNT), 0),
                NVL(LENGTH(EXTRA), 0),
                NVL(LENGTH(MTA_TAX), 0),
                NVL(LENGTH(TIP_AMOUNT), 0),
                NVL(LENGTH(TOLLS_AMOUNT), 0),
                NVL(LENGTH(IMPROVEMENT_SURCHARGE), 0),
                NVL(LENGTH(TOTAL_AMOUNT), 0),
                NVL(LENGTH(CONGESTION_SURCHARGE), 0),
                NVL(LENGTH(AIRPORT_FEE), 0),
                NVL(LENGTH(CBD_CONGESTION_FEE), 0)
            )
        ),
        MAX(NVL(LENGTH(STORE_AND_FWD_FLAG), 0))
    INTO
        v_max_field_length,
        v_max_flag_length
    FROM (
        SELECT *
        FROM (
            SELECT
                ROWNUM AS SOURCE_ROW_NUMBER,
                t.*
            FROM TAXI_TRIPS_EXT t
            WHERE ROWNUM <= 110000
        )
        WHERE SOURCE_ROW_NUMBER
              BETWEEN 10001 AND 110000
    );

    IF NVL(v_max_field_length, 0) > 40
       OR NVL(v_max_flag_length, 0) > 10 THEN

        RAISE_APPLICATION_ERROR(
            -20073,
            'Source field exceeds staging column capacity.'
        );

    END IF;

    DBMS_OUTPUT.PUT_LINE(
        'Staging field-length verification passed.'
    );

    -- ========================================================
    -- 4. REGISTER A NEW IMPORT BATCH
    -- ========================================================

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
        'yellow_tripdata_2025-01.csv',
        'NYC TLC Yellow Taxi',
        'https://www.nyc.gov/site/tlc/about/tlc-trip-record-data.page',
        'CSV',
        SYSTIMESTAMP,
        v_expected,
        0,
        0,
        0,
        'PENDING'
    )
    RETURNING BATCH_ID INTO v_batch_id;

    DBMS_OUTPUT.PUT_LINE(
        'New batch registered with ID: ' || v_batch_id
    );

    -- Mark batch as running while staging begins.
    UPDATE IMPORT_BATCHES
    SET BATCH_STATUS = 'RUNNING'
    WHERE BATCH_ID = v_batch_id;

    -- ========================================================
    -- 5. IMPORT RECORDS WITH BULK COLLECT AND FORALL
    -- ========================================================

    OPEN c_source;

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
                'Records staged: ' || v_inserted
            );
        END IF;

    END LOOP;

    CLOSE c_source;

    -- ========================================================
    -- 6. VERIFY THE COMPLETE IMPORT
    -- ========================================================

    IF v_inserted <> v_expected THEN

        RAISE_APPLICATION_ERROR(
            -20074,
            'Import incomplete. Expected ' ||
            v_expected || ', inserted ' || v_inserted
        );

    END IF;

    -- Save the entire staging import.
    COMMIT;

    DBMS_OUTPUT.PUT_LINE(
        '----------------------------------------'
    );

    DBMS_OUTPUT.PUT_LINE(
        'BATCH 3 PILOT IMPORT SUCCESSFUL'
    );

    DBMS_OUTPUT.PUT_LINE(
        'Actual batch ID: ' || v_batch_id
    );

    DBMS_OUTPUT.PUT_LINE(
        'Records staged: ' || v_inserted
    );

    DBMS_OUTPUT.PUT_LINE(
        'First source row: 10001'
    );

    DBMS_OUTPUT.PUT_LINE(
        'Last source row: 110000'
    );

    DBMS_OUTPUT.PUT_LINE(
        'Batch status: RUNNING'
    );

    DBMS_OUTPUT.PUT_LINE(
        'Cleaning has not yet been executed.'
    );

    DBMS_OUTPUT.PUT_LINE(
        '----------------------------------------'
    );

EXCEPTION

    WHEN OTHERS THEN

        IF c_source%ISOPEN THEN
            CLOSE c_source;
        END IF;

        ROLLBACK TO batch3_import_start;

        DBMS_OUTPUT.PUT_LINE(
            'BATCH 3 IMPORT FAILED: ' || SQLERRM
        );

        RAISE;

END;
/

-- ============================================================
-- 7. VERIFY STAGED RECORDS
-- ============================================================

SELECT
    b.BATCH_ID,
    b.BATCH_STATUS,
    b.TOTAL_RECORDS AS EXPECTED_RECORDS,
    COUNT(*) AS STAGED_RECORDS,
    MIN(s.SOURCE_ROW_NUMBER) AS FIRST_SOURCE_ROW,
    MAX(s.SOURCE_ROW_NUMBER) AS LAST_SOURCE_ROW
FROM IMPORT_BATCHES b
JOIN STG_TAXI_TRIPS s
    ON b.BATCH_ID = s.BATCH_ID
WHERE s.SOURCE_ROW_NUMBER BETWEEN 10001 AND 110000
GROUP BY
    b.BATCH_ID,
    b.BATCH_STATUS,
    b.TOTAL_RECORDS
ORDER BY b.BATCH_ID;


-- ============================================================
-- 8. VERIFY PROCESS STATUS
-- ============================================================

SELECT
    s.BATCH_ID,
    s.PROCESS_STATUS,
    COUNT(*) AS TOTAL_RECORDS
FROM STG_TAXI_TRIPS s
WHERE s.SOURCE_ROW_NUMBER BETWEEN 10001 AND 110000
GROUP BY
    s.BATCH_ID,
    s.PROCESS_STATUS
ORDER BY s.BATCH_ID, s.PROCESS_STATUS;
