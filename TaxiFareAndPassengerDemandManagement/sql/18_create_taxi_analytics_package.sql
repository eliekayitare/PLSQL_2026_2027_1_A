-- ============================================================
-- TAXI FARE AND PASSENGER DEMAND MANAGEMENT SYSTEM
-- SCRIPT: 18_create_taxi_analytics_package.sql
-- PURPOSE: Taxi analytics and dashboard calculations
-- ============================================================

-- ============================================================
-- PACKAGE SPECIFICATION
-- ============================================================

CREATE OR REPLACE PACKAGE PKG_TAXI_ANALYTICS AS

    -- Function 1: Total accepted taxi trips
    FUNCTION GET_TOTAL_TRIPS
    RETURN NUMBER;

    -- Function 2: Total recorded revenue
    FUNCTION GET_TOTAL_REVENUE
    RETURN NUMBER;

    -- Function 3: Average taxi fare
    FUNCTION GET_AVERAGE_FARE
    RETURN NUMBER;

    -- Function 4: Average trip distance
    FUNCTION GET_AVERAGE_DISTANCE
    RETURN NUMBER;

    -- Procedure: Retrieve busiest pickup locations.
    -- The reporting period includes the start and excludes the end.
    PROCEDURE GET_TOP_PICKUP_ZONES (
        p_limit      IN NUMBER,
        p_results    OUT SYS_REFCURSOR,
        p_start_time IN TIMESTAMP DEFAULT NULL,
        p_end_time   IN TIMESTAMP DEFAULT NULL
    );

END PKG_TAXI_ANALYTICS;
/

-- ============================================================
-- PACKAGE BODY
-- ============================================================

CREATE OR REPLACE PACKAGE BODY PKG_TAXI_ANALYTICS AS

    -- Function 1: Total accepted taxi trips
    FUNCTION GET_TOTAL_TRIPS
    RETURN NUMBER
    IS
        v_total NUMBER;
    BEGIN
        SELECT COUNT(*)
        INTO v_total
        FROM TAXI_TRIPS;

        RETURN v_total;
    END GET_TOTAL_TRIPS;

    -- Function 2: Total recorded revenue
    FUNCTION GET_TOTAL_REVENUE
    RETURN NUMBER
    IS
        v_revenue NUMBER;
    BEGIN
        SELECT NVL(SUM(TOTAL_AMOUNT), 0)
        INTO v_revenue
        FROM TAXI_TRIPS;

        RETURN ROUND(v_revenue, 2);
    END GET_TOTAL_REVENUE;

    -- Function 3: Average taxi fare
    FUNCTION GET_AVERAGE_FARE
    RETURN NUMBER
    IS
        v_average NUMBER;
    BEGIN
        SELECT NVL(ROUND(AVG(FARE_AMOUNT), 2), 0)
        INTO v_average
        FROM TAXI_TRIPS;

        RETURN v_average;
    END GET_AVERAGE_FARE;

    -- Function 4: Average trip distance
    FUNCTION GET_AVERAGE_DISTANCE
    RETURN NUMBER
    IS
        v_average NUMBER;
    BEGIN
        SELECT NVL(ROUND(AVG(TRIP_DISTANCE), 2), 0)
        INTO v_average
        FROM TAXI_TRIPS;

        RETURN v_average;
    END GET_AVERAGE_DISTANCE;

    -- Procedure: Retrieve busiest pickup locations
    PROCEDURE GET_TOP_PICKUP_ZONES (
        p_limit      IN NUMBER,
        p_results    OUT SYS_REFCURSOR,
        p_start_time IN TIMESTAMP DEFAULT NULL,
        p_end_time   IN TIMESTAMP DEFAULT NULL
    )
    IS
    BEGIN
        -- Allow a whole number of zones from 1 to 20.
        IF p_limit IS NULL
           OR p_limit < 1
           OR p_limit > 20
           OR p_limit <> TRUNC(p_limit) THEN

            RAISE_APPLICATION_ERROR(
                -20021,
                'Invalid result limit. Enter a whole number between 1 and 20.'
            );
        END IF;

        -- When both dates are supplied, the end must follow the start.
        IF p_start_time >= p_end_time THEN
            RAISE_APPLICATION_ERROR(
                -20022,
                'The end time must be later than the start time.'
            );
        END IF;

        OPEN p_results FOR
            SELECT
                LOCATION_ID,
                BOROUGH,
                ZONE_NAME,
                TRIP_COUNT
            FROM (
                SELECT
                    z.LOCATION_ID,
                    z.BOROUGH,
                    z.ZONE_NAME,
                    COUNT(t.TRIP_ID) AS TRIP_COUNT,
                    ROW_NUMBER() OVER (
                        ORDER BY COUNT(t.TRIP_ID) DESC, z.LOCATION_ID
                    ) AS RN
                FROM TAXI_ZONES z
                JOIN TAXI_TRIPS t
                    ON t.PU_LOCATION_ID = z.LOCATION_ID
                WHERE (p_start_time IS NULL OR t.PICKUP_DATETIME >= p_start_time)
                  AND (p_end_time   IS NULL OR t.PICKUP_DATETIME <  p_end_time)
                GROUP BY
                    z.LOCATION_ID,
                    z.BOROUGH,
                    z.ZONE_NAME
            )
            WHERE RN <= p_limit
            ORDER BY TRIP_COUNT DESC, LOCATION_ID;

    END GET_TOP_PICKUP_ZONES;

END PKG_TAXI_ANALYTICS;
/