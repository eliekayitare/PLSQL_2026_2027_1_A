-- Existing validation rules are retained. Optional parameters support atomic form submissions.
CREATE OR REPLACE PROCEDURE PRC_CLEAN_TAXI_BATCH (
    p_batch_id IN NUMBER,
    p_auto_commit IN NUMBER DEFAULT 1,
    p_update_trip_id IN NUMBER DEFAULT NULL
)
IS
    CURSOR c_pending_trips IS
        SELECT *
        FROM STG_TAXI_TRIPS
        WHERE BATCH_ID = p_batch_id
          AND PROCESS_STATUS = 'PENDING'
        ORDER BY STAGING_ID;

    TYPE t_trip_records IS TABLE OF c_pending_trips%ROWTYPE;
    v_records t_trip_records;

    v_batch_status  IMPORT_BATCHES.BATCH_STATUS%TYPE;

    v_total_read    NUMBER := 0;
    v_new_accepted  NUMBER := 0;
    v_new_rejected  NUMBER := 0;
    v_total_reasons NUMBER := 0;
    v_issue_count   NUMBER := 0;
    v_reference_count NUMBER;

    v_total_records NUMBER;
    v_accepted_records NUMBER;
    v_rejected_records NUMBER;
    v_pending_records NUMBER;

    v_pickup_ts  TIMESTAMP;
    v_dropoff_ts TIMESTAMP;
    v_duration   NUMBER;

    v_vendor_id NUMBER;
    v_passengers NUMBER;
    v_distance NUMBER;
    v_ratecode_id NUMBER;
    v_pickup_zone NUMBER;
    v_dropoff_zone NUMBER;
    v_payment_id NUMBER;

    v_fare NUMBER;
    v_extra NUMBER;
    v_mta_tax NUMBER;
    v_tip NUMBER;
    v_tolls NUMBER;
    v_improvement NUMBER;
    v_total_amount NUMBER;
    v_congestion NUMBER;
    v_airport_fee NUMBER;
    v_cbd_fee NUMBER;

    v_flag VARCHAR2(10);


    -- Record one rejection reason.
    -- A staging record can have several reasons.
    PROCEDURE add_rejection (
        p_staging_id IN NUMBER,
        p_error_code IN VARCHAR2,
        p_column_name IN VARCHAR2,
        p_reason IN VARCHAR2
    )
    IS
    BEGIN
        INSERT INTO DATA_REJECTION_LOG (
            REJECTION_ID,
            STAGING_ID,
            ERROR_CODE,
            COLUMN_NAME,
            REJECTION_REASON
        )
        VALUES (
            SEQ_DATA_REJECTION_LOG.NEXTVAL,
            p_staging_id,
            p_error_code,
            p_column_name,
            p_reason
        );

        v_issue_count := v_issue_count + 1;
        v_total_reasons := v_total_reasons + 1;
    END add_rejection;


    -- Convert a raw value into a number.
    -- Invalid numeric values are recorded as rejection reasons.
    FUNCTION read_number (
        p_raw_value IN VARCHAR2,
        p_staging_id IN NUMBER,
        p_column_name IN VARCHAR2
    )
    RETURN NUMBER
    IS
        v_number NUMBER;
    BEGIN
        IF TRIM(p_raw_value) IS NULL THEN
            RETURN NULL;
        END IF;

        v_number := TO_NUMBER(
            TRIM(p_raw_value) DEFAULT NULL ON CONVERSION ERROR
        );

        IF v_number IS NULL THEN
            add_rejection(
                p_staging_id,
                'INVALID_NUMBER',
                p_column_name,
                'Value is not a valid number: ' || p_column_name
            );
        END IF;

        RETURN v_number;
    END read_number;


BEGIN
    IF p_auto_commit IS NULL OR p_auto_commit NOT IN (0, 1) THEN
        RAISE_APPLICATION_ERROR(-20301, 'Invalid transaction option.');
    END IF;
    IF p_update_trip_id IS NOT NULL AND p_auto_commit <> 0 THEN
        RAISE_APPLICATION_ERROR(-20302, 'A trip update must use caller-controlled transactions.');
    END IF;
    SAVEPOINT taxi_cleaning_start;

    -- Confirm that the requested import batch exists.
    -- Lock the batch to prevent simultaneous processing.
    SELECT BATCH_STATUS
    INTO v_batch_status
    FROM IMPORT_BATCHES
    WHERE BATCH_ID = p_batch_id
    FOR UPDATE;

    SELECT COUNT(*)
    INTO v_pending_records
    FROM STG_TAXI_TRIPS
    WHERE BATCH_ID = p_batch_id
      AND PROCESS_STATUS = 'PENDING';

    IF p_update_trip_id IS NOT NULL AND v_pending_records <> 1 THEN
        RAISE_APPLICATION_ERROR(-20303, 'A trip correction requires exactly one pending record.');
    END IF;

    IF v_pending_records = 0 THEN
        DBMS_OUTPUT.PUT_LINE(
            'No pending records in batch ' || p_batch_id
        );
        IF p_auto_commit = 1 THEN COMMIT; END IF;
        RETURN;
    END IF;

    IF v_batch_status = 'COMPLETED' THEN
        RAISE_APPLICATION_ERROR(
            -20001,
            'Completed batch contains unexpected pending records.'
        );
    END IF;

    UPDATE IMPORT_BATCHES
    SET BATCH_STATUS = 'RUNNING',
        IMPORT_COMPLETED_AT = NULL
    WHERE BATCH_ID = p_batch_id;


    OPEN c_pending_trips;

    LOOP
        FETCH c_pending_trips
        BULK COLLECT INTO v_records
        LIMIT 200;

        EXIT WHEN v_records.COUNT = 0;

        FOR i IN 1 .. v_records.COUNT LOOP

            -- Reset errors for the current record.
            v_issue_count := 0;

            -- ============================================
            -- RULE 1: Validate pickup and drop-off dates
            -- ============================================

            v_pickup_ts := NULL;
            v_dropoff_ts := NULL;
            v_duration := NULL;

            IF TRIM(v_records(i).RAW_PICKUP_DATETIME) IS NULL THEN
                add_rejection(
                    v_records(i).STAGING_ID,
                    'MISSING_PICKUP_DATE',
                    'RAW_PICKUP_DATETIME',
                    'Pickup datetime is required.'
                );
            ELSE
                v_pickup_ts := TO_TIMESTAMP(
                    TRIM(v_records(i).RAW_PICKUP_DATETIME)
                        DEFAULT NULL ON CONVERSION ERROR,
                    'YYYY-MM-DD HH24:MI:SS.FF'
                );

                IF v_pickup_ts IS NULL THEN
                    add_rejection(
                        v_records(i).STAGING_ID,
                        'INVALID_PICKUP_DATE',
                        'RAW_PICKUP_DATETIME',
                        'Pickup datetime has an invalid format.'
                    );
                END IF;
            END IF;

            IF TRIM(v_records(i).RAW_DROPOFF_DATETIME) IS NULL THEN
                add_rejection(
                    v_records(i).STAGING_ID,
                    'MISSING_DROPOFF_DATE',
                    'RAW_DROPOFF_DATETIME',
                    'Drop-off datetime is required.'
                );
            ELSE
                v_dropoff_ts := TO_TIMESTAMP(
                    TRIM(v_records(i).RAW_DROPOFF_DATETIME)
                        DEFAULT NULL ON CONVERSION ERROR,
                    'YYYY-MM-DD HH24:MI:SS.FF'
                );

                IF v_dropoff_ts IS NULL THEN
                    add_rejection(
                        v_records(i).STAGING_ID,
                        'INVALID_DROPOFF_DATE',
                        'RAW_DROPOFF_DATETIME',
                        'Drop-off datetime has an invalid format.'
                    );
                END IF;
            END IF;


            -- ============================================
            -- RULE 2: Validate trip chronology and duration
            -- ============================================

            IF v_pickup_ts IS NOT NULL
               AND v_dropoff_ts IS NOT NULL THEN

                IF v_dropoff_ts < v_pickup_ts THEN
                    add_rejection(
                        v_records(i).STAGING_ID,
                        'INVALID_TIME_ORDER',
                        'RAW_DROPOFF_DATETIME',
                        'Drop-off occurs before pickup.'
                    );

                ELSIF v_dropoff_ts = v_pickup_ts THEN
                    add_rejection(
                        v_records(i).STAGING_ID,
                        'ZERO_DURATION',
                        'RAW_DROPOFF_DATETIME',
                        'Pickup and drop-off times are identical.'
                    );

                ELSE
                    v_duration := ROUND(
                        (
                            CAST(v_dropoff_ts AS DATE)
                            - CAST(v_pickup_ts AS DATE)
                        ) * 1440,
                        2
                    );
                END IF;
            END IF;


            -- ============================================
            -- RULE 3: Convert and check numeric fields
            -- ============================================

            v_vendor_id := read_number(
                v_records(i).RAW_VENDOR_ID,
                v_records(i).STAGING_ID,
                'RAW_VENDOR_ID'
            );

            v_passengers := read_number(
                v_records(i).RAW_PASSENGER_COUNT,
                v_records(i).STAGING_ID,
                'RAW_PASSENGER_COUNT'
            );

            v_distance := read_number(
                v_records(i).RAW_TRIP_DISTANCE,
                v_records(i).STAGING_ID,
                'RAW_TRIP_DISTANCE'
            );

            v_ratecode_id := read_number(
                v_records(i).RAW_RATECODE_ID,
                v_records(i).STAGING_ID,
                'RAW_RATECODE_ID'
            );

            v_pickup_zone := read_number(
                v_records(i).RAW_PULOCATIONID,
                v_records(i).STAGING_ID,
                'RAW_PULOCATIONID'
            );

            v_dropoff_zone := read_number(
                v_records(i).RAW_DOLOCATIONID,
                v_records(i).STAGING_ID,
                'RAW_DOLOCATIONID'
            );

            v_payment_id := read_number(
                v_records(i).RAW_PAYMENT_TYPE,
                v_records(i).STAGING_ID,
                'RAW_PAYMENT_TYPE'
            );

            v_fare := read_number(
                v_records(i).RAW_FARE_AMOUNT,
                v_records(i).STAGING_ID,
                'RAW_FARE_AMOUNT'
            );

            v_extra := read_number(
                v_records(i).RAW_EXTRA,
                v_records(i).STAGING_ID,
                'RAW_EXTRA'
            );

            v_mta_tax := read_number(
                v_records(i).RAW_MTA_TAX,
                v_records(i).STAGING_ID,
                'RAW_MTA_TAX'
            );

            v_tip := read_number(
                v_records(i).RAW_TIP_AMOUNT,
                v_records(i).STAGING_ID,
                'RAW_TIP_AMOUNT'
            );

            v_tolls := read_number(
                v_records(i).RAW_TOLLS_AMOUNT,
                v_records(i).STAGING_ID,
                'RAW_TOLLS_AMOUNT'
            );

            v_improvement := read_number(
                v_records(i).RAW_IMPROVEMENT_SURCHARGE,
                v_records(i).STAGING_ID,
                'RAW_IMPROVEMENT_SURCHARGE'
            );

            v_total_amount := read_number(
                v_records(i).RAW_TOTAL_AMOUNT,
                v_records(i).STAGING_ID,
                'RAW_TOTAL_AMOUNT'
            );

            v_congestion := read_number(
                v_records(i).RAW_CONGESTION_SURCHARGE,
                v_records(i).STAGING_ID,
                'RAW_CONGESTION_SURCHARGE'
            );

            v_airport_fee := read_number(
                v_records(i).RAW_AIRPORT_FEE,
                v_records(i).STAGING_ID,
                'RAW_AIRPORT_FEE'
            );

            v_cbd_fee := read_number(
                v_records(i).RAW_CBD_CONGESTION_FEE,
                v_records(i).STAGING_ID,
                'RAW_CBD_CONGESTION_FEE'
            );


            -- ============================================
            -- RULE 4: Check distance, fare and passengers
            -- ============================================

            IF TRIM(v_records(i).RAW_TRIP_DISTANCE) IS NULL THEN
                add_rejection(
                    v_records(i).STAGING_ID,
                    'MISSING_DISTANCE',
                    'RAW_TRIP_DISTANCE',
                    'Trip distance is required.'
                );
            ELSIF v_distance IS NOT NULL AND v_distance <= 0 THEN
                add_rejection(
                    v_records(i).STAGING_ID,
                    'INVALID_DISTANCE',
                    'RAW_TRIP_DISTANCE',
                    'Trip distance must be greater than zero.'
                );
            END IF;

            IF TRIM(v_records(i).RAW_FARE_AMOUNT) IS NULL THEN
                add_rejection(
                    v_records(i).STAGING_ID,
                    'MISSING_FARE',
                    'RAW_FARE_AMOUNT',
                    'Fare amount is required.'
                );
            ELSIF v_fare IS NOT NULL AND v_fare < 0 THEN
                add_rejection(
                    v_records(i).STAGING_ID,
                    'NEGATIVE_FARE',
                    'RAW_FARE_AMOUNT',
                    'Negative fare excluded from trip analytics.'
                );
            END IF;

            IF TRIM(v_records(i).RAW_TOTAL_AMOUNT) IS NULL THEN
                add_rejection(
                    v_records(i).STAGING_ID,
                    'MISSING_TOTAL',
                    'RAW_TOTAL_AMOUNT',
                    'Total amount is required.'
                );
            END IF;

            IF v_passengers IS NOT NULL THEN
                IF v_passengers < 0
                   OR v_passengers > 999
                   OR v_passengers <> TRUNC(v_passengers) THEN
                    add_rejection(
                        v_records(i).STAGING_ID,
                        'INVALID_PASSENGERS',
                        'RAW_PASSENGER_COUNT',
                        'Passenger count must be a nonnegative integer within the database range.'
                    );
                END IF;
            END IF;


            -- ============================================
            -- RULE 5: Validate store-and-forward flag
            -- ============================================

            v_flag := UPPER(
                TRIM(v_records(i).RAW_STORE_AND_FWD_FLAG)
            );

            IF v_flag IS NOT NULL
               AND v_flag NOT IN ('Y', 'N') THEN
                add_rejection(
                    v_records(i).STAGING_ID,
                    'INVALID_FLAG',
                    'RAW_STORE_AND_FWD_FLAG',
                    'Store-and-forward flag must be Y or N.'
                );
            END IF;


            -- ============================================
            -- RULE 6: Validate reference-table IDs
            -- ============================================

            IF v_vendor_id IS NOT NULL THEN
                SELECT COUNT(*)
                INTO v_reference_count
                FROM VENDORS
                WHERE VENDOR_ID = v_vendor_id;

                IF v_reference_count = 0 THEN
                    add_rejection(
                        v_records(i).STAGING_ID,
                        'UNKNOWN_VENDOR',
                        'RAW_VENDOR_ID',
                        'Vendor ID does not exist in VENDORS.'
                    );
                END IF;
            END IF;

            IF v_ratecode_id IS NOT NULL THEN
                SELECT COUNT(*)
                INTO v_reference_count
                FROM RATE_CODES
                WHERE RATECODE_ID = v_ratecode_id;

                IF v_reference_count = 0 THEN
                    add_rejection(
                        v_records(i).STAGING_ID,
                        'UNKNOWN_RATECODE',
                        'RAW_RATECODE_ID',
                        'Rate code does not exist in RATE_CODES.'
                    );
                END IF;
            END IF;

            IF v_payment_id IS NOT NULL THEN
                SELECT COUNT(*)
                INTO v_reference_count
                FROM PAYMENT_TYPES
                WHERE PAYMENT_TYPE_ID = v_payment_id;

                IF v_reference_count = 0 THEN
                    add_rejection(
                        v_records(i).STAGING_ID,
                        'UNKNOWN_PAYMENT',
                        'RAW_PAYMENT_TYPE',
                        'Payment type does not exist in PAYMENT_TYPES.'
                    );
                END IF;
            END IF;

            IF TRIM(v_records(i).RAW_PULOCATIONID) IS NULL THEN
                add_rejection(
                    v_records(i).STAGING_ID,
                    'MISSING_PICKUP_ZONE',
                    'RAW_PULOCATIONID',
                    'Pickup location ID is required.'
                );
            ELSIF v_pickup_zone IS NOT NULL THEN
                SELECT COUNT(*)
                INTO v_reference_count
                FROM TAXI_ZONES
                WHERE LOCATION_ID = v_pickup_zone;

                IF v_reference_count = 0 THEN
                    add_rejection(
                        v_records(i).STAGING_ID,
                        'UNKNOWN_PICKUP_ZONE',
                        'RAW_PULOCATIONID',
                        'Pickup location does not exist.'
                    );
                END IF;
            END IF;

            IF TRIM(v_records(i).RAW_DOLOCATIONID) IS NULL THEN
                add_rejection(
                    v_records(i).STAGING_ID,
                    'MISSING_DROPOFF_ZONE',
                    'RAW_DOLOCATIONID',
                    'Drop-off location ID is required.'
                );
            ELSIF v_dropoff_zone IS NOT NULL THEN
                SELECT COUNT(*)
                INTO v_reference_count
                FROM TAXI_ZONES
                WHERE LOCATION_ID = v_dropoff_zone;

                IF v_reference_count = 0 THEN
                    add_rejection(
                        v_records(i).STAGING_ID,
                        'UNKNOWN_DROPOFF_ZONE',
                        'RAW_DOLOCATIONID',
                        'Drop-off location does not exist.'
                    );
                END IF;
            END IF;


            -- ============================================
            -- RULE 7: Accept or reject the record
            -- ============================================

            IF v_issue_count = 0 THEN

                IF p_update_trip_id IS NULL THEN
                INSERT INTO TAXI_TRIPS (
                    TRIP_ID,
                    STAGING_ID,
                    VENDOR_ID,
                    PICKUP_DATETIME,
                    DROPOFF_DATETIME,
                    PASSENGER_COUNT,
                    TRIP_DISTANCE,
                    RATECODE_ID,
                    STORE_AND_FWD_FLAG,
                    PU_LOCATION_ID,
                    DO_LOCATION_ID,
                    PAYMENT_TYPE_ID,
                    FARE_AMOUNT,
                    EXTRA,
                    MTA_TAX,
                    TIP_AMOUNT,
                    TOLLS_AMOUNT,
                    IMPROVEMENT_SURCHARGE,
                    TOTAL_AMOUNT,
                    CONGESTION_SURCHARGE,
                    AIRPORT_FEE,
                    CBD_CONGESTION_FEE,
                    TRIP_DURATION_MINUTES
                )
                VALUES (
                    SEQ_TAXI_TRIPS.NEXTVAL,
                    v_records(i).STAGING_ID,
                    v_vendor_id,
                    v_pickup_ts,
                    v_dropoff_ts,
                    v_passengers,
                    v_distance,
                    v_ratecode_id,
                    v_flag,
                    v_pickup_zone,
                    v_dropoff_zone,
                    v_payment_id,
                    v_fare,
                    v_extra,
                    v_mta_tax,
                    v_tip,
                    v_tolls,
                    v_improvement,
                    v_total_amount,
                    v_congestion,
                    v_airport_fee,
                    v_cbd_fee,
                    v_duration
                );
                ELSE
                    UPDATE TAXI_TRIPS
                        SET STAGING_ID = v_records(i).STAGING_ID,
                            VENDOR_ID = v_vendor_id,
                            PICKUP_DATETIME = v_pickup_ts,
                            DROPOFF_DATETIME = v_dropoff_ts,
                            PASSENGER_COUNT = v_passengers,
                            TRIP_DISTANCE = v_distance,
                            RATECODE_ID = v_ratecode_id,
                            STORE_AND_FWD_FLAG = v_flag,
                            PU_LOCATION_ID = v_pickup_zone,
                            DO_LOCATION_ID = v_dropoff_zone,
                            PAYMENT_TYPE_ID = v_payment_id,
                            FARE_AMOUNT = v_fare,
                            EXTRA = v_extra,
                            MTA_TAX = v_mta_tax,
                            TIP_AMOUNT = v_tip,
                            TOLLS_AMOUNT = v_tolls,
                            IMPROVEMENT_SURCHARGE = v_improvement,
                            TOTAL_AMOUNT = v_total_amount,
                            CONGESTION_SURCHARGE = v_congestion,
                            AIRPORT_FEE = v_airport_fee,
                            CBD_CONGESTION_FEE = v_cbd_fee,
                            TRIP_DURATION_MINUTES = v_duration
                    WHERE TRIP_ID = p_update_trip_id;
                    IF SQL%ROWCOUNT <> 1 THEN
                        RAISE_APPLICATION_ERROR(-20304, 'The active trip no longer exists.');
                    END IF;
                END IF;

                UPDATE STG_TAXI_TRIPS
                SET PROCESS_STATUS = 'ACCEPTED',
                    PROCESSED_AT = SYSTIMESTAMP
                WHERE STAGING_ID = v_records(i).STAGING_ID;

                v_new_accepted := v_new_accepted + 1;

            ELSE

                UPDATE STG_TAXI_TRIPS
                SET PROCESS_STATUS = 'REJECTED',
                    PROCESSED_AT = SYSTIMESTAMP
                WHERE STAGING_ID = v_records(i).STAGING_ID;

                v_new_rejected := v_new_rejected + 1;

            END IF;

        END LOOP;

        v_total_read := v_total_read + v_records.COUNT;

        DBMS_OUTPUT.PUT_LINE(
            'Records examined: ' || v_total_read
        );

    END LOOP;

    CLOSE c_pending_trips;


    -- ================================================
    -- RULE 8: Update import batch statistics
    -- ================================================

    SELECT
        COUNT(*),
        NVL(SUM(CASE
            WHEN PROCESS_STATUS = 'ACCEPTED'
            THEN 1 ELSE 0 END), 0),
        NVL(SUM(CASE
            WHEN PROCESS_STATUS = 'REJECTED'
            THEN 1 ELSE 0 END), 0),
        NVL(SUM(CASE
            WHEN PROCESS_STATUS = 'PENDING'
            THEN 1 ELSE 0 END), 0)
    INTO
        v_total_records,
        v_accepted_records,
        v_rejected_records,
        v_pending_records
    FROM STG_TAXI_TRIPS
    WHERE BATCH_ID = p_batch_id;

    UPDATE IMPORT_BATCHES
    SET TOTAL_RECORDS = v_total_records,
        PROCESSED_RECORDS =
            v_accepted_records + v_rejected_records,
        ACCEPTED_RECORDS = v_accepted_records,
        REJECTED_RECORDS = v_rejected_records,
        BATCH_STATUS = CASE
            WHEN v_pending_records = 0 THEN 'COMPLETED'
            ELSE 'RUNNING'
        END,
        IMPORT_COMPLETED_AT = CASE
            WHEN v_pending_records = 0 THEN SYSTIMESTAMP
            ELSE NULL
        END
    WHERE BATCH_ID = p_batch_id;

    IF p_auto_commit = 1 THEN COMMIT; END IF;


    -- ================================================
    -- Processing summary
    -- ================================================

    DBMS_OUTPUT.PUT_LINE('-------------------------------');
    DBMS_OUTPUT.PUT_LINE('BATCH CLEANING SUMMARY');
    DBMS_OUTPUT.PUT_LINE('-------------------------------');
    DBMS_OUTPUT.PUT_LINE('Batch ID: ' || p_batch_id);
    DBMS_OUTPUT.PUT_LINE('Records examined: ' || v_total_read);
    DBMS_OUTPUT.PUT_LINE('Newly accepted: ' || v_new_accepted);
    DBMS_OUTPUT.PUT_LINE('Newly rejected: ' || v_new_rejected);
    DBMS_OUTPUT.PUT_LINE('Rejection reasons logged: ' || v_total_reasons);
    DBMS_OUTPUT.PUT_LINE('Total accepted: ' || v_accepted_records);
    DBMS_OUTPUT.PUT_LINE('Total rejected: ' || v_rejected_records);
    DBMS_OUTPUT.PUT_LINE('Pending records: ' || v_pending_records);


EXCEPTION
    WHEN OTHERS THEN
        IF c_pending_trips%ISOPEN THEN
            CLOSE c_pending_trips;
        END IF;

        ROLLBACK TO taxi_cleaning_start;
        DBMS_OUTPUT.PUT_LINE(
            'Cleaning failed: ' || SQLERRM
        );
        RAISE;

END PRC_CLEAN_TAXI_BATCH;
/
SHOW ERRORS PROCEDURE PRC_CLEAN_TAXI_BATCH
