-- Protected entry points for the existing Analyst reports.

CREATE OR REPLACE PACKAGE pkg_analyst_reports
AUTHID DEFINER
AS
    PROCEDURE get_top_pickup_zones (
        p_limit      IN NUMBER,
        p_results    OUT SYS_REFCURSOR,
        p_start_time IN TIMESTAMP DEFAULT NULL,
        p_end_time   IN TIMESTAMP DEFAULT NULL
    );

    PROCEDURE get_peak_hours (
        p_start_day IN DATE,
        p_end_day   IN DATE,
        p_results   OUT SYS_REFCURSOR
    );

    PROCEDURE get_weekday_demand (
        p_start_day IN DATE,
        p_end_day   IN DATE,
        p_results   OUT SYS_REFCURSOR
    );

    PROCEDURE get_fare_distance_summary (
        p_start_day IN DATE,
        p_end_day   IN DATE,
        p_results   OUT SYS_REFCURSOR
    );

    PROCEDURE get_top_fare_zones (
        p_start_day IN DATE,
        p_end_day   IN DATE,
        p_results   OUT SYS_REFCURSOR
    );
END pkg_analyst_reports;
/
SHOW ERRORS PACKAGE pkg_analyst_reports


CREATE OR REPLACE PACKAGE BODY pkg_analyst_reports
AS
    PROCEDURE get_top_pickup_zones (
        p_limit      IN NUMBER,
        p_results    OUT SYS_REFCURSOR,
        p_start_time IN TIMESTAMP,
        p_end_time   IN TIMESTAMP
    )
    IS
    BEGIN
        prc_require_session_role('ANALYST');

        pkg_taxi_analytics.get_top_pickup_zones(
            p_limit      => p_limit,
            p_results    => p_results,
            p_start_time => p_start_time,
            p_end_time   => p_end_time
        );
    END get_top_pickup_zones;


    PROCEDURE get_peak_hours (
        p_start_day IN DATE,
        p_end_day   IN DATE,
        p_results   OUT SYS_REFCURSOR
    )
    IS
    BEGIN
        prc_require_session_role('ANALYST');

        pkg_taxi_period_reports.get_peak_hours(
            p_start_day => p_start_day,
            p_end_day   => p_end_day,
            p_results   => p_results
        );
    END get_peak_hours;


    PROCEDURE get_weekday_demand (
        p_start_day IN DATE,
        p_end_day   IN DATE,
        p_results   OUT SYS_REFCURSOR
    )
    IS
    BEGIN
        prc_require_session_role('ANALYST');

        pkg_taxi_period_reports.get_weekday_demand(
            p_start_day => p_start_day,
            p_end_day   => p_end_day,
            p_results   => p_results
        );
    END get_weekday_demand;


    PROCEDURE get_fare_distance_summary (
        p_start_day IN DATE,
        p_end_day   IN DATE,
        p_results   OUT SYS_REFCURSOR
    )
    IS
    BEGIN
        prc_require_session_role('ANALYST');

        pkg_taxi_period_reports.get_fare_distance_summary(
            p_start_day => p_start_day,
            p_end_day   => p_end_day,
            p_results   => p_results
        );
    END get_fare_distance_summary;


    PROCEDURE get_top_fare_zones (
        p_start_day IN DATE,
        p_end_day   IN DATE,
        p_results   OUT SYS_REFCURSOR
    )
    IS
    BEGIN
        prc_require_session_role('ANALYST');

        pkg_taxi_period_reports.get_top_fare_zones(
            p_start_day => p_start_day,
            p_end_day   => p_end_day,
            p_results   => p_results
        );
    END get_top_fare_zones;
END pkg_analyst_reports;
/
SHOW ERRORS PACKAGE BODY pkg_analyst_reports