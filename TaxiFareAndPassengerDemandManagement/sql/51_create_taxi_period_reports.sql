-- ============================================================
-- TAXI FARE AND PASSENGER DEMAND MANAGEMENT SYSTEM
-- SCRIPT: 51_create_taxi_period_reports.sql
-- PURPOSE: Report on accepted trips for a selected period
-- ============================================================

CREATE OR REPLACE PACKAGE PKG_TAXI_PERIOD_REPORTS AS

    -- All reports include the start day and exclude the end day.

    PROCEDURE GET_PEAK_HOURS (
        p_start_day IN DATE,
        p_end_day   IN DATE,
        p_results   OUT SYS_REFCURSOR
    );

    PROCEDURE GET_WEEKDAY_DEMAND (
        p_start_day IN DATE,
        p_end_day   IN DATE,
        p_results   OUT SYS_REFCURSOR
    );

    PROCEDURE GET_FARE_DISTANCE_SUMMARY (
        p_start_day IN DATE,
        p_end_day   IN DATE,
        p_results   OUT SYS_REFCURSOR
    );

    PROCEDURE GET_TOP_FARE_ZONES (
        p_start_day IN DATE,
        p_end_day   IN DATE,
        p_results   OUT SYS_REFCURSOR
    );

END PKG_TAXI_PERIOD_REPORTS;
/

CREATE OR REPLACE PACKAGE BODY PKG_TAXI_PERIOD_REPORTS AS

    -- Shared date checks for all four reports.
    PROCEDURE VALIDATE_PERIOD (
        p_start_day IN DATE,
        p_end_day   IN DATE
    )
    IS
    BEGIN
        IF p_start_day IS NULL OR p_end_day IS NULL THEN
            RAISE_APPLICATION_ERROR(
                -20061, 'Enter both a start day and an end day.'
            );
        END IF;

        IF p_start_day <> TRUNC(p_start_day)
           OR p_end_day <> TRUNC(p_end_day) THEN
            RAISE_APPLICATION_ERROR(
                -20062, 'Enter whole dates with the time set to midnight.'
            );
        END IF;

        IF p_end_day <= p_start_day THEN
            RAISE_APPLICATION_ERROR(
                -20063, 'The end day must be later than the start day.'
            );
        END IF;
    END VALIDATE_PERIOD;


    -- Report 1: Five busiest pickup hours.
    PROCEDURE GET_PEAK_HOURS (
        p_start_day IN DATE,
        p_end_day   IN DATE,
        p_results   OUT SYS_REFCURSOR
    )
    IS
    BEGIN
        VALIDATE_PERIOD(p_start_day, p_end_day);

        OPEN p_results FOR
            WITH hourly_totals AS (
                SELECT
                    TO_CHAR(pickup_hour, 'HH24:MI') AS hour_label,
                    SUM(pickup_trips) AS pickup_trips
                FROM vw_analytics_zone_hour
                WHERE pickup_hour >= p_start_day
                  AND pickup_hour <  p_end_day
                GROUP BY TO_CHAR(pickup_hour, 'HH24:MI')
            )
            SELECT
                hour_label,
                pickup_trips,
                ROUND(
                    100 * pickup_trips / SUM(pickup_trips) OVER (),
                    2
                ) AS pct_of_period,
                SUM(pickup_trips) OVER () AS period_total
            FROM hourly_totals
            ORDER BY pickup_trips DESC, hour_label
            FETCH FIRST 5 ROWS ONLY;
    END GET_PEAK_HOURS;


    -- Report 2: Weekdays ranked by average pickups per observed day.
    PROCEDURE GET_WEEKDAY_DEMAND (
        p_start_day IN DATE,
        p_end_day   IN DATE,
        p_results   OUT SYS_REFCURSOR
    )
    IS
    BEGIN
        VALIDATE_PERIOD(p_start_day, p_end_day);

        OPEN p_results FOR
            WITH daily_totals AS (
                SELECT
                    TRUNC(pickup_hour) AS pickup_day,
                    SUM(pickup_trips) AS daily_pickups
                FROM vw_analytics_zone_hour
                WHERE pickup_hour >= p_start_day
                  AND pickup_hour <  p_end_day
                GROUP BY TRUNC(pickup_hour)
            )
            SELECT
                TO_CHAR(pickup_day, 'FMDay', 'NLS_DATE_LANGUAGE=English')
                    AS weekday,
                COUNT(*)                  AS days_observed,
                SUM(daily_pickups)        AS total_pickups,
                ROUND(AVG(daily_pickups)) AS avg_daily_pickups
            FROM daily_totals
            GROUP BY TO_CHAR(pickup_day, 'FMDay', 'NLS_DATE_LANGUAGE=English')
            ORDER BY AVG(daily_pickups) DESC, weekday;
    END GET_WEEKDAY_DEMAND;


    -- Report 3: Trip count, average fare, average distance and total fare.
    PROCEDURE GET_FARE_DISTANCE_SUMMARY (
        p_start_day IN DATE,
        p_end_day   IN DATE,
        p_results   OUT SYS_REFCURSOR
    )
    IS
    BEGIN
        VALIDATE_PERIOD(p_start_day, p_end_day);

        OPEN p_results FOR
            SELECT
                NVL(SUM(pickup_trips), 0) AS total_trips,
                ROUND(
                    SUM(total_fare_usd) / NULLIF(SUM(trips_with_fare), 0),
                    2
                ) AS avg_fare_usd,
                ROUND(
                    SUM(total_distance_miles) / NULLIF(SUM(trips_with_distance), 0),
                    2
                ) AS avg_distance_miles,
                NVL(SUM(total_fare_usd), 0) AS total_fare_usd
            FROM vw_analytics_zone_hour
            WHERE pickup_hour >= p_start_day
              AND pickup_hour <  p_end_day;
    END GET_FARE_DISTANCE_SUMMARY;


    -- Report 4: Top 10 pickup zones ranked by recorded fare amount.
    PROCEDURE GET_TOP_FARE_ZONES (
        p_start_day IN DATE,
        p_end_day   IN DATE,
        p_results   OUT SYS_REFCURSOR
    )
    IS
    BEGIN
        VALIDATE_PERIOD(p_start_day, p_end_day);

        OPEN p_results FOR
            WITH zone_fares AS (
                SELECT
                    z.location_id,
                    z.borough,
                    z.zone_name,
                    SUM(h.pickup_trips) AS pickup_trips,
                    ROUND(
                        SUM(h.total_fare_usd) / NULLIF(SUM(h.trips_with_fare), 0),
                        2
                    ) AS avg_fare_usd,
                    SUM(h.total_fare_usd) AS zone_fare_usd
                FROM vw_analytics_zone_hour h
                JOIN taxi_zones z
                    ON z.location_id = h.pu_location_id
                WHERE h.pickup_hour >= p_start_day
                  AND h.pickup_hour <  p_end_day
                GROUP BY z.location_id, z.borough, z.zone_name
            )
            SELECT
                location_id,
                borough,
                zone_name,
                pickup_trips,
                avg_fare_usd,
                zone_fare_usd,
                SUM(zone_fare_usd) OVER () AS all_zones_fare_usd
            FROM zone_fares
            ORDER BY zone_fare_usd DESC NULLS LAST, location_id
            FETCH FIRST 10 ROWS ONLY;
    END GET_TOP_FARE_ZONES;

END PKG_TAXI_PERIOD_REPORTS;
/