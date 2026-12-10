-- =====================================================
-- Script 11: the rules in ONE place (pkg_rules) and a trip procedure
-- Run as BIKESHARE after script 10. Press F5.
-- Why: in the demo the instructor may say "change this rule". Now every
-- number of a rule lives in pkg_rules: change it, recompile, done.
-- Also: adding a trip by hand now gives OUR clear error messages
-- (ORA-20030...) instead of a raw Oracle error.
-- =====================================================

SET SERVEROUTPUT ON


-- ===== PART 1: PKG_RULES (only constants) =====
CREATE OR REPLACE PACKAGE pkg_rules AS
    c_min_trip_minutes     CONSTANT NUMBER := 1;     -- rule R3: shortest valid trip
    c_long_trip_minutes    CONSTANT NUMBER := 180;   -- rule R5: longer trips are flagged (3 hours)
    c_high_demand_percent  CONSTANT NUMBER := 120;   -- warning when demand is above 120% of a normal day
END pkg_rules;
/

-- The long trip limit now comes from pkg_rules (it was 180 inside the function)
CREATE OR REPLACE FUNCTION fn_long_trip_limit
RETURN NUMBER IS
BEGIN
    RETURN pkg_rules.c_long_trip_minutes;
END;
/


-- ===== PART 2: PKG_TRIPS =====
CREATE OR REPLACE PACKAGE pkg_trips IS
    -- the station manager or the admin records a trip by hand
    PROCEDURE add_trip (p_trip_id        NUMBER,
                        p_bike_id        NUMBER,
                        p_start_station  NUMBER,
                        p_end_station    NUMBER,
                        p_plan_id        NUMBER,
                        p_start          DATE,
                        p_end            DATE,
                        p_route          VARCHAR2);
    -- the station manager sees the prediction and the demand warning
    PROCEDURE show_forecast;
END pkg_trips;
/

CREATE OR REPLACE PACKAGE BODY pkg_trips IS

    PROCEDURE add_trip (p_trip_id        NUMBER,
                        p_bike_id        NUMBER,
                        p_start_station  NUMBER,
                        p_end_station    NUMBER,
                        p_plan_id        NUMBER,
                        p_start          DATE,
                        p_end            DATE,
                        p_route          VARCHAR2) IS
        v_count    NUMBER;
        v_minutes  NUMBER;
        v_fare     NUMBER;
    BEGIN
        -- rules R1 and R2: active account and allowed role
        pkg_access.check_role('STATION_MANAGER', 'ADMIN');

        -- rule R3: the times must make sense
        IF p_end <= p_start THEN
            RAISE_APPLICATION_ERROR(-20030, 'The end time must be after the start time (rule R3).');
        END IF;

        v_minutes := ROUND((p_end - p_start) * 24 * 60);
        IF v_minutes < pkg_rules.c_min_trip_minutes THEN
            RAISE_APPLICATION_ERROR(-20031, 'A trip must last at least ' ||
                                    pkg_rules.c_min_trip_minutes || ' minute (rule R3).');
        END IF;

        IF p_route IS NULL OR p_route NOT IN ('One Way', 'Round Trip') THEN
            RAISE_APPLICATION_ERROR(-20036, 'The route must be One Way or Round Trip.');
        END IF;

        -- the trip id must be new, and bike, stations and plan must exist
        SELECT COUNT(*) INTO v_count FROM trips WHERE trip_id = p_trip_id;
        IF v_count > 0 THEN
            RAISE_APPLICATION_ERROR(-20032, 'Trip ' || p_trip_id || ' already exists.');
        END IF;

        SELECT COUNT(*) INTO v_count FROM bikes WHERE bike_id = p_bike_id;
        IF v_count = 0 THEN
            RAISE_APPLICATION_ERROR(-20033, 'Bike ' || p_bike_id || ' does not exist.');
        END IF;

        SELECT COUNT(*) INTO v_count
        FROM stations
        WHERE station_id IN (p_start_station, p_end_station);
        IF v_count < CASE WHEN p_start_station = p_end_station THEN 1 ELSE 2 END THEN
            RAISE_APPLICATION_ERROR(-20034, 'The start or the end station does not exist.');
        END IF;

        SELECT COUNT(*) INTO v_count FROM pass_plans WHERE plan_id = p_plan_id;
        IF v_count = 0 THEN
            RAISE_APPLICATION_ERROR(-20035, 'Pass plan ' || p_plan_id || ' does not exist.');
        END IF;

        -- the triggers calculate the fare (R4) and flag a long trip (R5)
        INSERT INTO trips (trip_id, bike_id, start_station_id, end_station_id, plan_id,
                           start_time, end_time, duration_min, route_category)
        VALUES (p_trip_id, p_bike_id, p_start_station, p_end_station, p_plan_id,
                p_start, p_end, v_minutes, p_route);
        COMMIT;

        SELECT amount INTO v_fare FROM fares WHERE trip_id = p_trip_id;
        DBMS_OUTPUT.PUT_LINE('Trip ' || p_trip_id || ' saved. Duration: ' || v_minutes ||
                             ' min. Fare: ' || v_fare);
    END add_trip;

    PROCEDURE show_forecast IS
        CURSOR c_forecast IS
            SELECT forecast_date, method, predicted_trips, predicted_revenue
            FROM demand_forecast
            ORDER BY forecast_date, method;
    BEGIN
        pkg_access.check_role('STATION_MANAGER', 'ADMIN');

        FOR r IN c_forecast LOOP
            DBMS_OUTPUT.PUT_LINE(TO_CHAR(r.forecast_date, 'YYYY-MM-DD') || ' | ' ||
                                 RPAD(r.method, 13) || ' | trips: ' ||
                                 TO_CHAR(r.predicted_trips, 'FM99990.0') ||
                                 ' | revenue: ' || r.predicted_revenue);
        END LOOP;

        demand_warning;
    END show_forecast;

END pkg_trips;
/

-- CHECK: everything must be VALID
SELECT object_name, object_type, status
FROM user_objects
WHERE object_name IN ('PKG_RULES', 'PKG_TRIPS', 'FN_LONG_TRIP_LIMIT')
ORDER BY object_name, object_type;
