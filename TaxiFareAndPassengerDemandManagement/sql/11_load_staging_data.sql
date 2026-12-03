
-- ============================================================
-- TAXI FARE AND PASSENGER DEMAND MANAGEMENT SYSTEM
-- SCRIPT: 11_load_staging_data.sql
-- PURPOSE: Load the first 1,000 raw taxi records into staging
-- SOURCE: TAXI_TRIPS_EXT
-- DESTINATION: STG_TAXI_TRIPS
-- BATCH ID: 1
-- ============================================================

SET SERVEROUTPUT ON;

DECLARE
    -- Cursor to read the first 1,000 taxi records
    CURSOR c_source IS
        SELECT ROWNUM AS SOURCE_ROW_NUMBER, t.*
        FROM TAXI_TRIPS_EXT t
        WHERE ROWNUM <= 1000;

    -- Collection for bulk processing
    TYPE t_source_table IS TABLE OF c_source%ROWTYPE;

    v_records t_source_table;

    v_inserted NUMBER := 0;
    v_existing NUMBER;

BEGIN
    -- Prevent accidental duplicate imports
    SELECT COUNT(*)
    INTO v_existing
    FROM STG_TAXI_TRIPS
    WHERE BATCH_ID = 1;

    IF v_existing > 0 THEN
        RAISE_APPLICATION_ERROR(
            -20001,
            'Batch 1 already contains staging records.'
        );
    END IF;

    OPEN c_source;

    LOOP
        -- Fetch 250 records at a time
        FETCH c_source
        BULK COLLECT INTO v_records
        LIMIT 250;

        EXIT WHEN v_records.COUNT = 0;

        -- Insert collected records together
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
                1,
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
            'Records inserted in current batch: '
            || v_records.COUNT
        );

    END LOOP;

    CLOSE c_source;

    COMMIT;

    DBMS_OUTPUT.PUT_LINE(
        'TOTAL RECORDS INSERTED: ' || v_inserted
    );

EXCEPTION
    WHEN OTHERS THEN
        IF c_source%ISOPEN THEN
            CLOSE c_source;
        END IF;

        ROLLBACK;
        RAISE;
END;
/
