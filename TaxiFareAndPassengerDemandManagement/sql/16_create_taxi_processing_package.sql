
-- ============================================================
-- TAXI FARE AND PASSENGER DEMAND MANAGEMENT SYSTEM
-- SCRIPT: 16_create_taxi_processing_package.sql
-- PURPOSE: Create the taxi processing package
-- ============================================================


-- ============================================================
-- PACKAGE SPECIFICATION
-- Defines public functions, procedures and exceptions
-- ============================================================

CREATE OR REPLACE PACKAGE PKG_TAXI_PROCESSING AS

    -- Custom exceptions
    e_invalid_batch_id EXCEPTION;
    PRAGMA EXCEPTION_INIT(e_invalid_batch_id, -20010);

    e_invalid_trip_time EXCEPTION;
    PRAGMA EXCEPTION_INIT(e_invalid_trip_time, -20011);

    -- Function 1: Calculate trip duration
    FUNCTION CALCULATE_TRIP_DURATION (
        p_pickup_datetime IN TIMESTAMP,
        p_dropoff_datetime IN TIMESTAMP
    )
    RETURN NUMBER;

    -- Function 2: Validate store-and-forward flag
    FUNCTION IS_VALID_STORE_FLAG (
        p_flag IN VARCHAR2
    )
    RETURN NUMBER;

    -- Function 3: Validate passenger count
    FUNCTION IS_VALID_PASSENGER_COUNT (
        p_passenger_count IN NUMBER
    )
    RETURN NUMBER;

    -- Procedure: Process an import batch
    PROCEDURE PROCESS_BATCH (
        p_batch_id IN NUMBER
    );

END PKG_TAXI_PROCESSING;
/

-- ============================================================
-- PACKAGE BODY
-- Contains the actual implementation
-- ============================================================

CREATE OR REPLACE PACKAGE BODY PKG_TAXI_PROCESSING AS


    -- Function 1: Calculate trip duration in minutes

    FUNCTION CALCULATE_TRIP_DURATION (
        p_pickup_datetime IN TIMESTAMP,
        p_dropoff_datetime IN TIMESTAMP
    )
    RETURN NUMBER
    IS
    BEGIN

        IF p_pickup_datetime IS NULL
           OR p_dropoff_datetime IS NULL THEN

            RAISE_APPLICATION_ERROR(
                -20011,
                'Pickup and drop-off timestamps are required.'
            );

        END IF;

        IF p_dropoff_datetime <= p_pickup_datetime THEN

            RAISE_APPLICATION_ERROR(
                -20011,
                'Drop-off must occur after pickup.'
            );

        END IF;

        RETURN ROUND(
            (
                CAST(p_dropoff_datetime AS DATE)
                - CAST(p_pickup_datetime AS DATE)
            ) * 1440,
            2
        );

    END CALCULATE_TRIP_DURATION;


    -- Function 2: Validate store-and-forward flag

    FUNCTION IS_VALID_STORE_FLAG (
        p_flag IN VARCHAR2
    )
    RETURN NUMBER
    IS
        v_flag VARCHAR2(10);
    BEGIN

        v_flag := UPPER(TRIM(p_flag));

        IF v_flag IS NULL
           OR v_flag IN ('Y', 'N') THEN

            RETURN 1;

        ELSE

            RETURN 0;

        END IF;

    END IS_VALID_STORE_FLAG;


    -- Function 3: Validate passenger count

    FUNCTION IS_VALID_PASSENGER_COUNT (
        p_passenger_count IN NUMBER
    )
    RETURN NUMBER
    IS
    BEGIN

        IF p_passenger_count IS NULL THEN
            RETURN 1;
        END IF;

        IF p_passenger_count >= 0
           AND p_passenger_count <= 999
           AND p_passenger_count = TRUNC(p_passenger_count) THEN

            RETURN 1;

        ELSE

            RETURN 0;

        END IF;

    END IS_VALID_PASSENGER_COUNT;


    -- Procedure: Process an import batch

    PROCEDURE PROCESS_BATCH (
        p_batch_id IN NUMBER
    )
    IS
        v_batch_count NUMBER;
    BEGIN

        IF p_batch_id IS NULL OR p_batch_id <= 0 THEN

            RAISE_APPLICATION_ERROR(
                -20010,
                'Invalid batch ID. Enter a positive batch ID.'
            );

        END IF;

        SELECT COUNT(*)
        INTO v_batch_count
        FROM IMPORT_BATCHES
        WHERE BATCH_ID = p_batch_id;

        IF v_batch_count = 0 THEN

            RAISE_APPLICATION_ERROR(
                -20010,
                'Import batch ' || p_batch_id || ' does not exist.'
            );

        END IF;

        DBMS_OUTPUT.PUT_LINE(
            'Starting processing through PKG_TAXI_PROCESSING.'
        );

        -- Reuse the existing tested cleaning procedure
        PRC_CLEAN_TAXI_BATCH(p_batch_id);

    END PROCESS_BATCH;


END PKG_TAXI_PROCESSING;
/
