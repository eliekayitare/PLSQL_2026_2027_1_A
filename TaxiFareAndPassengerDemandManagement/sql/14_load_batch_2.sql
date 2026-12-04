
-- ============================================================
-- TAXI FARE AND PASSENGER DEMAND MANAGEMENT SYSTEM
-- SCRIPT: 14_load_batch_2.sql
-- PURPOSE: Import source records 1001 to 10000
-- BATCH ID: 2
-- TOTAL RECORDS: 9000
-- ============================================================

SET SERVEROUTPUT ON;

DECLARE

    CURSOR c_source IS
        SELECT *
        FROM (
            SELECT
                ROWNUM AS SOURCE_ROW_NUMBER,
                t.*
            FROM TAXI_TRIPS_EXT t
            WHERE ROWNUM <= 10000
        )
        WHERE SOURCE_ROW_NUMBER BETWEEN 1001 AND 10000
        ORDER BY SOURCE_ROW_NUMBER;

    TYPE t_source_table IS TABLE OF c_source%ROWTYPE;

    v_records t_source_table;

    v_batch_status VARCHAR2(20);
    v_batch_count NUMBER;
    v_existing NUMBER;
    v_existing_source NUMBER;
    v_source_count NUMBER;

    v_max_field_length NUMBER;
    v_max_flag_length NUMBER;

    v_inserted NUMBER := 0;

BEGIN

    SAVEPOINT batch2_import_start;

    -- 1. Confirm Batch 2 exists
    SELECT COUNT(*)
    INTO v_batch_count
    FROM IMPORT_BATCHES
    WHERE BATCH_ID = 2;

    IF v_batch_count <> 1 THEN
        RAISE_APPLICATION_ERROR(
            -20001,
            'Import Batch 2 does not exist.'
        );
    END IF;

    -- 2. Lock and check the batch status
    SELECT BATCH_STATUS
    INTO v_batch_status
    FROM IMPORT_BATCHES
    WHERE BATCH_ID = 2
    FOR UPDATE;

    IF v_batch_status <> 'PENDING' THEN
        RAISE_APPLICATION_ERROR(
            -20002,
            'Batch 2 is not PENDING. Import cancelled.'
        );
    END IF;

    -- 3. Prevent duplicate imports into Batch 2
    SELECT COUNT(*)
    INTO v_existing
    FROM STG_TAXI_TRIPS
    WHERE BATCH_ID = 2;

    IF v_existing > 0 THEN
        RAISE_APPLICATION_ERROR(
            -20003,
            'Batch 2 already contains staging records.'
        );
    END IF;

    -- 4. Prevent source rows from being imported twice
    SELECT COUNT(*)
    INTO v_existing_source
    FROM STG_TAXI_TRIPS
    WHERE SOURCE_ROW_NUMBER BETWEEN 1001 AND 10000;

    IF v_existing_source > 0 THEN
        RAISE_APPLICATION_ERROR(
            -20004,
            'Some source rows have already been imported.'
        );
    END IF;

    -- 5. Confirm exactly 9000 source records are available
    SELECT COUNT(*)
    INTO v_source_count
    FROM (
        SELECT ROWNUM AS SOURCE_ROW_NUMBER
        FROM TAXI_TRIPS_EXT
        WHERE ROWNUM <= 10000
    )
    WHERE SOURCE_ROW_NUMBER BETWEEN 1001 AND 10000;

    IF v_source_count <> 9000 THEN
        RAISE_APPLICATION_ERROR(
            -20005,
            'Expected 9000 source records but found '
            || v_source_count
        );
    END IF;

    -- 6. Check staging column capacity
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
    INTO v_max_field_length, v_max_flag_length
    FROM (
        SELECT *
        FROM (
            SELECT ROWNUM AS SOURCE_ROW_NUMBER, t.*
            FROM TAXI_TRIPS_EXT t
            WHERE ROWNUM <= 10000
        )
        WHERE SOURCE_ROW_NUMBER BETWEEN 1001 AND 10000
    );

    IF NVL(v_max_field_length, 0) > 40
       OR NVL(v_max_flag_length, 0) > 10 THEN

        RAISE_APPLICATION_ERROR(
            -20006,
            'Source field exceeds staging column capacity.'
        );

    END IF;

    -- 7. Register the import as RUNNING
    UPDATE IMPORT_BATCHES
    SET TOTAL_RECORDS = 9000,
        PROCESSED_RECORDS = 0,
        ACCEPTED_RECORDS = 0,
        REJECTED_RECORDS = 0,
        BATCH_STATUS = 'RUNNING',
        IMPORT_COMPLETED_AT = NULL
    WHERE BATCH_ID = 2;

    OPEN c_source;

    LOOP

        -- Retrieve 250 records at a time
        FETCH c_source
        BULK COLLECT INTO v_records
        LIMIT 250;

        EXIT WHEN v_records.COUNT = 0;

        -- Insert the retrieved records together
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
                2,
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

        DBMS_OUTPUT.PUT_LINE(
            'Records imported: ' || v_inserted
        );

    END LOOP;

    CLOSE c_source;

    -- 8. Confirm the complete import
    IF v_inserted <> 9000 THEN
        RAISE_APPLICATION_ERROR(
            -20007,
            'Import incomplete. Expected 9000 but inserted '
            || v_inserted
        );
    END IF;

    COMMIT;

    DBMS_OUTPUT.PUT_LINE('------------------------------');
    DBMS_OUTPUT.PUT_LINE('BATCH 2 IMPORT SUCCESSFUL');
    DBMS_OUTPUT.PUT_LINE('Batch ID: 2');
    DBMS_OUTPUT.PUT_LINE('Records imported: ' || v_inserted);
    DBMS_OUTPUT.PUT_LINE('First source row: 1001');
    DBMS_OUTPUT.PUT_LINE('Last source row: 10000');
    DBMS_OUTPUT.PUT_LINE('Batch status: RUNNING');
    DBMS_OUTPUT.PUT_LINE('------------------------------');

EXCEPTION
    WHEN OTHERS THEN

        IF c_source%ISOPEN THEN
            CLOSE c_source;
        END IF;

        ROLLBACK TO batch2_import_start;

        DBMS_OUTPUT.PUT_LINE(
            'BATCH 2 IMPORT FAILED: ' || SQLERRM
        );

        RAISE;

END;
/
