-- =====================================================
-- Script 12: run the load LIVE in the demo (pkg_load)
-- Run as BIKESHARE after script 11. Press F5.
-- In the demo you will do:
--   EXEC pkg_access.login('admin@bikeshare.test');
--   EXEC pkg_load.reset_data;     (empties trips, fares, flags, disputes, rejects)
--   EXEC pkg_load.run_load;       (cleans, loads, calculates fares, flags, prints report)
-- =====================================================

SET SERVEROUTPUT ON

CREATE OR REPLACE PACKAGE pkg_load IS
    PROCEDURE reset_data;     -- ADMIN only
    PROCEDURE run_load;       -- ADMIN only
    PROCEDURE show_report;    -- ADMIN or STATION_MANAGER
END pkg_load;
/

CREATE OR REPLACE PACKAGE BODY pkg_load IS

    -- Fills the small tables (bike types, pass plans, stations, bikes) with
    -- what is in the file. It only adds what is missing, so the prices you
    -- chose are never lost.
    PROCEDURE load_reference_data IS
    BEGIN
        INSERT INTO bike_types (bike_type_id, bike_type_name)
        SELECT seq_bike_types.NEXTVAL, x.bike_type_c
        FROM (SELECT DISTINCT bike_type_c
              FROM v_stg_clean
              WHERE bike_type_c IS NOT NULL
                AND bike_type_c NOT IN (SELECT bike_type_name FROM bike_types)) x;

        INSERT INTO pass_plans (plan_id, passholder_type, plan_duration_days)
        SELECT seq_pass_plans.NEXTVAL, x.passholder_c, x.plan_days_n
        FROM (SELECT DISTINCT s.passholder_c, s.plan_days_n
              FROM v_stg_clean s
              WHERE s.passholder_c IS NOT NULL
                AND s.plan_days_n > 0
                AND NOT EXISTS (SELECT 1 FROM pass_plans p
                                WHERE p.passholder_type = s.passholder_c
                                  AND p.plan_duration_days = s.plan_days_n)) x;

        INSERT INTO stations (station_id, latitude, longitude)
        SELECT s.station_id,
               ROUND(AVG(CASE WHEN s.lat BETWEEN -90 AND 90 AND s.lat <> 0 THEN s.lat END), 6),
               ROUND(AVG(CASE WHEN s.lon BETWEEN -180 AND 180 AND s.lon <> 0 THEN s.lon END), 6)
        FROM (SELECT start_station_n AS station_id, start_lat_n AS lat, start_lon_n AS lon
              FROM v_stg_clean
              UNION ALL
              SELECT end_station_n, end_lat_n, end_lon_n
              FROM v_stg_clean) s
        WHERE s.station_id > 0
          AND s.station_id NOT IN (SELECT station_id FROM stations)
        GROUP BY s.station_id;

        INSERT INTO bikes (bike_id, bike_type_id)
        SELECT g.bike_id_n, bt.bike_type_id
        FROM (SELECT bike_id_n, MAX(bike_type_c) AS bike_type_c
              FROM v_stg_clean
              WHERE bike_id_n > 0
                AND bike_type_c IS NOT NULL
                AND bike_id_n NOT IN (SELECT bike_id FROM bikes)
              GROUP BY bike_id_n) g
        JOIN bike_types bt ON bt.bike_type_name = g.bike_type_c;

        COMMIT;
    END load_reference_data;


    -- Empties the tables that the load fills again.
    -- Prices, users and roles are NOT touched.
    PROCEDURE reset_data IS
    BEGIN
        pkg_access.check_role('ADMIN');

        -- the history trigger on fares would write 100000 lines, so we pause it
        EXECUTE IMMEDIATE 'ALTER TRIGGER trigger_audit_fares DISABLE';

        DELETE FROM fare_disputes;
        DELETE FROM trip_flags;
        DELETE FROM fares;
        DELETE FROM trips;
        DELETE FROM rejected_trips;
        COMMIT;

        EXECUTE IMMEDIATE 'ALTER TRIGGER trigger_audit_fares ENABLE';
        DBMS_OUTPUT.PUT_LINE('Trips, fares, flags, disputes and rejected rows were emptied.');
    END reset_data;


    -- The load report: what was read, loaded, rejected, and why
    PROCEDURE show_report IS
        v_read      NUMBER;
        v_loaded    NUMBER;
        v_rejected  NUMBER;
        v_fares     NUMBER;
        v_flags     NUMBER;
        CURSOR c_reasons IS
            SELECT reject_reason, COUNT(*) AS total
            FROM rejected_trips
            GROUP BY reject_reason
            ORDER BY total DESC;
    BEGIN
        pkg_access.check_role('ADMIN', 'STATION_MANAGER');

        SELECT COUNT(*) INTO v_read     FROM stg_trips;
        SELECT COUNT(*) INTO v_loaded   FROM trips;
        SELECT COUNT(*) INTO v_rejected FROM rejected_trips;
        SELECT COUNT(*) INTO v_fares    FROM fares;
        SELECT COUNT(*) INTO v_flags    FROM trip_flags;

        DBMS_OUTPUT.PUT_LINE('===== LOAD REPORT =====');
        DBMS_OUTPUT.PUT_LINE(RPAD('Rows read from the CSV (staging) ', 42, '.') || TO_CHAR(v_read, 'FM999,999'));
        DBMS_OUTPUT.PUT_LINE(RPAD('Rows loaded into TRIPS ', 42, '.')           || TO_CHAR(v_loaded, 'FM999,999'));
        DBMS_OUTPUT.PUT_LINE(RPAD('Rows rejected (kept in REJECTED_TRIPS) ', 42, '.') || TO_CHAR(v_rejected, 'FM999,999'));
        DBMS_OUTPUT.PUT_LINE(RPAD('Fares calculated ', 42, '.')                 || TO_CHAR(v_fares, 'FM999,999'));
        DBMS_OUTPUT.PUT_LINE(RPAD('Trips flagged for review ', 42, '.')         || TO_CHAR(v_flags, 'FM999,999'));
        DBMS_OUTPUT.PUT_LINE('Rejected by reason:');
        FOR r IN c_reasons LOOP
            DBMS_OUTPUT.PUT_LINE('  ' || RPAD(r.reject_reason || ' ', 50, '.') || TO_CHAR(r.total, 'FM999,999'));
        END LOOP;
        IF v_loaded + v_rejected = v_read THEN
            DBMS_OUTPUT.PUT_LINE('Check: loaded + rejected = read. OK');
        ELSE
            DBMS_OUTPUT.PUT_LINE('Check: loaded + rejected is NOT equal to read. Something is wrong.');
        END IF;
    END show_report;


    -- Does the whole load
    PROCEDURE run_load IS
        v_count NUMBER;
    BEGIN
        pkg_access.check_role('ADMIN');

        SELECT COUNT(*) INTO v_count FROM trips;
        IF v_count > 0 THEN
            RAISE_APPLICATION_ERROR(-20040,
                'TRIPS already contains data. Run pkg_load.reset_data first.');
        END IF;

        DBMS_OUTPUT.PUT_LINE('Load started ' || TO_CHAR(SYSDATE, 'DD-MON-YYYY HH24:MI:SS'));

        load_reference_data;

        -- For a big load we switch off the two trip triggers and calculate
        -- the fares and the flags in one go (much faster). They are switched
        -- on again at the end and keep working for every new single trip.
        EXECUTE IMMEDIATE 'ALTER TRIGGER trigger_trip_fare DISABLE';
        EXECUTE IMMEDIATE 'ALTER TRIGGER trigger_trip_long_flag DISABLE';

        load_trips;
        calc_all_fares;
        flag_long_trips;
        flag_bike_overlaps;

        EXECUTE IMMEDIATE 'ALTER TRIGGER trigger_trip_fare ENABLE';
        EXECUTE IMMEDIATE 'ALTER TRIGGER trigger_trip_long_flag ENABLE';

        DBMS_OUTPUT.PUT_LINE('Load finished ' || TO_CHAR(SYSDATE, 'DD-MON-YYYY HH24:MI:SS'));
        show_report;
    EXCEPTION
        WHEN OTHERS THEN
            -- never leave the triggers switched off
            BEGIN
                EXECUTE IMMEDIATE 'ALTER TRIGGER trigger_trip_fare ENABLE';
                EXECUTE IMMEDIATE 'ALTER TRIGGER trigger_trip_long_flag ENABLE';
            EXCEPTION
                WHEN OTHERS THEN NULL;
            END;
            RAISE;
    END run_load;

END pkg_load;
/

-- CHECK
SELECT object_name, object_type, status
FROM user_objects
WHERE object_name = 'PKG_LOAD';

-- Example query for "show me some rejected rows" in the demo:
-- SELECT reject_reason, raw_trip_id, raw_row FROM rejected_trips FETCH FIRST 3 ROWS ONLY;
