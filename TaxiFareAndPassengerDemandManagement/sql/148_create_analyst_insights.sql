-- Additional protected Analyst reports; start date is inclusive and end date exclusive.
CREATE OR REPLACE PACKAGE pkg_analyst_insights AUTHID DEFINER AS
    PROCEDURE get_daily_demand(p_start_day IN DATE, p_end_day IN DATE, p_results OUT SYS_REFCURSOR);
    PROCEDURE get_distance_fare(p_start_day IN DATE, p_end_day IN DATE, p_results OUT SYS_REFCURSOR);
    PROCEDURE get_long_trip_review(p_start_day IN DATE, p_end_day IN DATE, p_results OUT SYS_REFCURSOR);
    PROCEDURE get_charge_review(p_start_day IN DATE, p_end_day IN DATE, p_results OUT SYS_REFCURSOR);
END pkg_analyst_insights;
/
SHOW ERRORS PACKAGE pkg_analyst_insights

CREATE OR REPLACE PACKAGE BODY pkg_analyst_insights AS
    PROCEDURE require_analyst IS
        v_user_id user_accounts.user_id%TYPE;
    BEGIN
        BEGIN
            SELECT user_id INTO v_user_id FROM taxi_login_map
            WHERE oracle_user_id = TO_NUMBER(SYS_CONTEXT('USERENV', 'SESSION_USERID'));
        EXCEPTION WHEN NO_DATA_FOUND THEN
            RAISE_APPLICATION_ERROR(-20074, 'Oracle login is not linked to an application account.');
        END;
        pkg_user_security.require_role(v_user_id, 'ANALYST');
    END;

    PROCEDURE require_period(p_start_day DATE, p_end_day DATE) IS
    BEGIN
        IF p_start_day IS NULL OR p_end_day IS NULL
           OR p_start_day <> TRUNC(p_start_day) OR p_end_day <> TRUNC(p_end_day)
           OR p_end_day <= p_start_day THEN
            RAISE_APPLICATION_ERROR(-20230, 'Enter valid start and exclusive end dates.');
        END IF;
    END;

    PROCEDURE get_daily_demand(p_start_day IN DATE, p_end_day IN DATE, p_results OUT SYS_REFCURSOR) IS
    BEGIN
        require_analyst;
        require_period(p_start_day, p_end_day);
        OPEN p_results FOR
            WITH days AS (
                SELECT p_start_day + LEVEL - 1 AS pickup_day
                FROM dual CONNECT BY LEVEL <= p_end_day - p_start_day
            ), counts AS (
                SELECT TRUNC(pickup_datetime) AS pickup_day, COUNT(*) AS pickups
                FROM taxi_trips
                WHERE pickup_datetime >= p_start_day AND pickup_datetime < p_end_day
                GROUP BY TRUNC(pickup_datetime)
            )
            SELECT days.pickup_day, NVL(counts.pickups, 0) AS pickups
            FROM days LEFT JOIN counts ON counts.pickup_day = days.pickup_day
            ORDER BY days.pickup_day;
    END;

    PROCEDURE get_distance_fare(p_start_day IN DATE, p_end_day IN DATE, p_results OUT SYS_REFCURSOR) IS
    BEGIN
        require_analyst;
        require_period(p_start_day, p_end_day);
        OPEN p_results FOR
            WITH trips AS (
                SELECT trip_distance, fare_amount,
                       CASE WHEN trip_distance < 1 THEN 1 WHEN trip_distance < 3 THEN 2
                            WHEN trip_distance < 5 THEN 3 WHEN trip_distance < 10 THEN 4
                            WHEN trip_distance < 30 THEN 5 ELSE 6 END AS distance_group
                FROM taxi_trips
                WHERE pickup_datetime >= p_start_day AND pickup_datetime < p_end_day
                  AND trip_distance IS NOT NULL AND fare_amount IS NOT NULL
            )
            SELECT distance_group,
                   CASE distance_group WHEN 1 THEN '0 to under 1 mile'
                        WHEN 2 THEN '1 to under 3 miles' WHEN 3 THEN '3 to under 5 miles'
                        WHEN 4 THEN '5 to under 10 miles' WHEN 5 THEN '10 to under 30 miles'
                        ELSE '30 miles or more' END AS distance_band,
                   COUNT(*) AS trip_count, ROUND(AVG(trip_distance), 2) AS average_miles,
                   ROUND(AVG(fare_amount), 2) AS average_fare
            FROM trips GROUP BY distance_group ORDER BY distance_group;
    END;

    PROCEDURE get_long_trip_review(p_start_day IN DATE, p_end_day IN DATE, p_results OUT SYS_REFCURSOR) IS
    BEGIN
        require_analyst;
        require_period(p_start_day, p_end_day);
        -- The existing view owns the review rule. Its rows cover all dates.
        OPEN p_results FOR SELECT * FROM vw_long_trip_review FETCH FIRST 25 ROWS ONLY;
    END;

    PROCEDURE get_charge_review(p_start_day IN DATE, p_end_day IN DATE, p_results OUT SYS_REFCURSOR) IS
    BEGIN
        require_analyst;
        require_period(p_start_day, p_end_day);
        -- The existing view owns the review rule. Its rows cover all dates.
        OPEN p_results FOR SELECT * FROM vw_trip_charge_review FETCH FIRST 25 ROWS ONLY;
    END;
END pkg_analyst_insights;
/
SHOW ERRORS PACKAGE BODY pkg_analyst_insights
