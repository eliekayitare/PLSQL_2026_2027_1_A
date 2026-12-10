-- =====================================================
-- Script 16: handle the word "NULL" in the pass type column
-- Run as BIKESHARE. Press F5. It reloads the data (1 to 3 minutes).
--
-- WHY: when I looked at the raw file, 1,480 trips have the TEXT "NULL" as
-- passholder_type (the pass type is missing). Our first load kept it as if
-- "NULL" was a real pass type. That is a data problem to fix.
-- DECISION: we keep these trips (they are real and valid in every other way)
-- and give them the pass type "Unknown". We do not delete 1,480 good trips.
-- =====================================================

SET SERVEROUTPUT ON

-- STEP 1: the cleaned view now turns "NULL" or an empty pass type into "Unknown"
CREATE OR REPLACE VIEW v_stg_clean AS
SELECT fn_to_number(trip_id)        AS trip_id_n,
       fn_to_number(duration)       AS duration_n,
       fn_to_time(start_time)       AS start_time_t,
       fn_to_time(end_time)         AS end_time_t,
       fn_to_number(start_station)  AS start_station_n,
       fn_to_number(start_lat)      AS start_lat_n,
       fn_to_number(start_lon)      AS start_lon_n,
       fn_to_number(end_station)    AS end_station_n,
       fn_to_number(end_lat)        AS end_lat_n,
       fn_to_number(end_lon)        AS end_lon_n,
       fn_to_number(bike_id)        AS bike_id_n,
       fn_to_number(plan_duration)  AS plan_days_n,
       INITCAP(TRIM(trip_route_category)) AS route_c,
       CASE WHEN passholder_type IS NULL OR UPPER(TRIM(passholder_type)) = 'NULL'
            THEN 'Unknown'
            ELSE TRIM(passholder_type)
       END                          AS passholder_c,
       LOWER(TRIM(bike_type))       AS bike_type_c,
       trip_id                      AS raw_trip_id,
       SUBSTR(trip_id || ',' || duration || ',' || start_time || ',' || end_time || ','
              || start_station || ',' || end_station || ',' || bike_id || ','
              || plan_duration || ',' || trip_route_category || ','
              || passholder_type || ',' || bike_type, 1, 1000) AS raw_row
FROM stg_trips;

-- STEP 2: how many trips are affected?
SELECT COUNT(*) AS trips_with_unknown_pass FROM v_stg_clean WHERE passholder_c = 'Unknown';

-- STEP 3: reload everything with the new rule
EXEC pkg_access.login('admin@bikeshare.test');
EXEC pkg_load.reset_data;

-- the old "NULL" pass plans are not used by any trip now: remove them
DELETE FROM pass_plans WHERE passholder_type = 'NULL';
COMMIT;

EXEC pkg_load.run_load;

-- STEP 4: check. There must be NO pass plan called NULL, and one called Unknown.
SELECT plan_id, passholder_type, plan_duration_days, base_fee
FROM pass_plans
ORDER BY passholder_type, plan_duration_days;
