-- ============================================================
-- SCRIPT: 140_create_operator_trip_list.sql
-- PURPOSE: Let an active Operator view active taxi trips.
-- ============================================================

CREATE OR REPLACE PACKAGE pkg_operator_trip_list
AUTHID DEFINER
AS
    PROCEDURE get_trips (
        p_trip_id IN NUMBER,
        p_limit   IN NUMBER,
        p_results OUT SYS_REFCURSOR
    );
END pkg_operator_trip_list;
/

SHOW ERRORS PACKAGE pkg_operator_trip_list


CREATE OR REPLACE PACKAGE BODY pkg_operator_trip_list AS

    PROCEDURE get_trips (
        p_trip_id IN NUMBER,
        p_limit   IN NUMBER,
        p_results OUT SYS_REFCURSOR
    )
    IS
        v_actor NUMBER;
    BEGIN
        -- This checks the mapped account and Operator role.
        v_actor := pkg_taxi_trip_recycle.require_operator();

        IF p_limit IS NULL
           OR p_limit <> TRUNC(p_limit)
           OR p_limit < 1
           OR p_limit > 100 THEN

            RAISE_APPLICATION_ERROR(
                -20220,
                'The row limit must be between 1 and 100.'
            );
        END IF;

        IF p_trip_id IS NOT NULL
           AND (
               p_trip_id <= 0
               OR p_trip_id <> TRUNC(p_trip_id)
           ) THEN

            RAISE_APPLICATION_ERROR(
                -20221,
                'Enter a positive whole-number trip ID.'
            );
        END IF;

        OPEN p_results FOR
            SELECT
                t.trip_id,
                t.staging_id,
                t.pickup_datetime,

                t.pu_location_id,
                pu.zone_name AS pickup_zone,

                t.do_location_id,
                dz.zone_name AS dropoff_zone,

                t.trip_distance,
                t.fare_amount,
                t.total_amount

            FROM taxi_trips t

            JOIN taxi_zones pu
                ON pu.location_id = t.pu_location_id

            JOIN taxi_zones dz
                ON dz.location_id = t.do_location_id

            WHERE p_trip_id IS NULL
               OR t.trip_id = p_trip_id

            ORDER BY t.trip_id DESC

            FETCH FIRST p_limit ROWS ONLY;

    END get_trips;

END pkg_operator_trip_list;
/

SHOW ERRORS PACKAGE BODY pkg_operator_trip_list