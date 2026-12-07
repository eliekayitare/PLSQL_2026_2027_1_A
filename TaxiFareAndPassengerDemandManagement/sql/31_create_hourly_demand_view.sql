
-- ============================================================
-- TAXI FARE AND PASSENGER DEMAND MANAGEMENT SYSTEM
-- SCRIPT: 31_create_hourly_demand_view.sql
-- PURPOSE: Analyze hourly taxi demand, fares and revenue
-- DATABASE: Oracle Database 21c XE
-- ============================================================

-- ============================================================
-- 1. CREATE THE HOURLY DEMAND VIEW
-- ============================================================

CREATE OR REPLACE VIEW VW_ANALYTICS_HOURLY_PICKUPS AS

WITH ALL_HOURS AS (

    -- Generate all 24 hours (0 to 23).

    SELECT LEVEL - 1 AS HOUR_OF_DAY
    FROM DUAL
    CONNECT BY LEVEL <= 24

),

HOURLY_DATA AS (

    SELECT

        -- Extract pickup hour.
        EXTRACT(HOUR FROM PICKUP_DATETIME)
            AS HOUR_OF_DAY,

        -- Count taxi trips for each hour.
        COUNT(*) AS TOTAL_TRIPS,

        -- Number of distinct pickup zones.
        COUNT(DISTINCT PU_LOCATION_ID)
            AS ACTIVE_PICKUP_ZONES,

        -- Average fare per trip.
        ROUND(AVG(FARE_AMOUNT), 2)
            AS AVERAGE_FARE,

        -- Total recorded trip amounts.
        ROUND(SUM(NVL(TOTAL_AMOUNT, 0)), 2)
            AS RECORDED_REVENUE,

        -- Average distance in miles.
        ROUND(AVG(TRIP_DISTANCE), 2)
            AS AVERAGE_DISTANCE_MILES

    FROM TAXI_TRIPS

    GROUP BY
        EXTRACT(HOUR FROM PICKUP_DATETIME)

)

SELECT

    h.HOUR_OF_DAY,

    -- Display hour in a readable format.
    LPAD(TO_CHAR(h.HOUR_OF_DAY), 2, '0')
        || ':00' AS HOUR_LABEL,

    NVL(d.TOTAL_TRIPS, 0)
        AS TOTAL_TRIPS,

    NVL(d.ACTIVE_PICKUP_ZONES, 0)
        AS ACTIVE_PICKUP_ZONES,

    d.AVERAGE_FARE,

    NVL(d.RECORDED_REVENUE, 0)
        AS RECORDED_REVENUE,

    d.AVERAGE_DISTANCE_MILES

FROM ALL_HOURS h

LEFT JOIN HOURLY_DATA d
    ON h.HOUR_OF_DAY = d.HOUR_OF_DAY;
/

-- ============================================================
-- 2. VERIFY VIEW CREATION
-- ============================================================

SELECT
    OBJECT_NAME,
    OBJECT_TYPE,
    STATUS
FROM USER_OBJECTS
WHERE OBJECT_NAME = 'VW_ANALYTICS_HOURLY_PICKUPS';


-- ============================================================
-- 3. DISPLAY HOURLY ANALYTICS
-- ============================================================

SELECT
    HOUR_LABEL,
    TOTAL_TRIPS,
    ACTIVE_PICKUP_ZONES,
    AVERAGE_FARE,
    RECORDED_REVENUE,
    AVERAGE_DISTANCE_MILES
FROM VW_ANALYTICS_HOURLY_PICKUPS
ORDER BY HOUR_OF_DAY;


-- ============================================================
-- 4. IDENTIFY THE FIVE BUSIEST HOURS
-- ============================================================

SELECT
    HOUR_LABEL,
    TOTAL_TRIPS,
    RECORDED_REVENUE,
    AVERAGE_FARE
FROM VW_ANALYTICS_HOURLY_PICKUPS
ORDER BY TOTAL_TRIPS DESC, HOUR_OF_DAY
FETCH FIRST 5 ROWS ONLY;
