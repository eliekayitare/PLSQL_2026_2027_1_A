-- =====================================================
-- Script 03: clean the raw data and load it into the real tables
-- Run as BIKESHARE after script 02. Press F5.
-- Turn on the Dbms Output panel (green + on that panel) for BIKESHARE
-- to see the messages.
-- =====================================================

SET SERVEROUTPUT ON


-- ===== PART 1: TWO SMALL FUNCTIONS =====
-- The raw data is text. These functions turn text into a number or a
-- time, and return NULL (nothing) when the text is wrong.

CREATE OR REPLACE FUNCTION fn_to_number (p_text VARCHAR2) RETURN NUMBER IS
BEGIN
    RETURN TO_NUMBER(TRIM(p_text));
EXCEPTION
    WHEN OTHERS THEN
        RETURN NULL;
END;
/

-- It tries several ways of writing a date. If none works, it returns NULL.
-- If your file uses another format, add one more block like these.
CREATE OR REPLACE FUNCTION fn_to_time (p_text VARCHAR2) RETURN TIMESTAMP IS
    v_time TIMESTAMP;
BEGIN
    BEGIN
        v_time := TO_TIMESTAMP(TRIM(p_text), 'YYYY-MM-DD HH24:MI:SS');
        RETURN v_time;
    EXCEPTION WHEN OTHERS THEN NULL;
    END;

    BEGIN
        v_time := TO_TIMESTAMP(TRIM(p_text), 'YYYY-MM-DD"T"HH24:MI:SS');
        RETURN v_time;
    EXCEPTION WHEN OTHERS THEN NULL;
    END;

    BEGIN
        v_time := TO_TIMESTAMP(TRIM(p_text), 'MM/DD/YYYY HH24:MI:SS');
        RETURN v_time;
    EXCEPTION WHEN OTHERS THEN NULL;
    END;

    BEGIN
        v_time := TO_TIMESTAMP(TRIM(p_text), 'MM/DD/YYYY HH24:MI');
        RETURN v_time;
    EXCEPTION WHEN OTHERS THEN NULL;
    END;

    BEGIN
        v_time := TO_TIMESTAMP(TRIM(p_text), 'YYYY-MM-DD HH24:MI');
        RETURN v_time;
    EXCEPTION WHEN OTHERS THEN NULL;
    END;

    RETURN NULL;
END;
/


-- ===== PART 2: A VIEW THAT SHOWS THE CLEANED VERSION OF THE RAW DATA =====
-- Same rows as stg_trips, but numbers are real numbers, times are real
-- times, and text is trimmed. Wrong values show as NULL.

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
       TRIM(passholder_type)        AS passholder_c,
       LOWER(TRIM(bike_type))       AS bike_type_c,
       trip_id                      AS raw_trip_id,
       SUBSTR(trip_id || ',' || duration || ',' || start_time || ',' || end_time || ','
              || start_station || ',' || end_station || ',' || bike_id || ','
              || plan_duration || ',' || trip_route_category || ','
              || passholder_type || ',' || bike_type, 1, 1000) AS raw_row
FROM stg_trips;


-- ===== PART 3: LOOK FOR THE PROBLEMS IN THE RAW DATA =====
-- These counts are your "data problems found" for the report.

SELECT COUNT(*) AS total_rows FROM v_stg_clean;

SELECT COUNT(*) AS bad_trip_id         FROM v_stg_clean WHERE trip_id_n IS NULL OR trip_id_n <= 0;
SELECT COUNT(*) AS bad_start_time      FROM v_stg_clean WHERE start_time_t IS NULL;
SELECT COUNT(*) AS bad_end_time        FROM v_stg_clean WHERE end_time_t IS NULL;
SELECT COUNT(*) AS end_before_start    FROM v_stg_clean WHERE end_time_t <= start_time_t;
SELECT COUNT(*) AS bad_duration        FROM v_stg_clean WHERE duration_n IS NULL OR duration_n <= 0;
SELECT COUNT(*) AS missing_bike_or_type FROM v_stg_clean WHERE bike_id_n IS NULL OR bike_type_c IS NULL;
SELECT COUNT(*) AS missing_station     FROM v_stg_clean WHERE start_station_n IS NULL OR end_station_n IS NULL;
SELECT COUNT(*) AS missing_coordinates FROM v_stg_clean WHERE start_lat_n IS NULL OR start_lon_n IS NULL;
SELECT COUNT(*) AS zero_coordinates    FROM v_stg_clean WHERE start_lat_n = 0 OR start_lon_n = 0;

SELECT COUNT(*) AS duplicate_trip_ids
FROM (SELECT trip_id_n FROM v_stg_clean GROUP BY trip_id_n HAVING COUNT(*) > 1);

SELECT MIN(duration_n) AS shortest_min, MAX(duration_n) AS longest_min FROM v_stg_clean;


-- ===== PART 4: FILL THE SMALL TABLES FIRST =====
-- (the sequence is used in the outer SELECT, that is why we use a sub-select)

-- bike types (standard, electric...)
INSERT INTO bike_types (bike_type_id, bike_type_name)
SELECT seq_bike_types.NEXTVAL, x.bike_type_c
FROM (SELECT DISTINCT bike_type_c
      FROM v_stg_clean
      WHERE bike_type_c IS NOT NULL) x;

-- pass plans (pass type + duration in days)
INSERT INTO pass_plans (plan_id, passholder_type, plan_duration_days)
SELECT seq_pass_plans.NEXTVAL, x.passholder_c, x.plan_days_n
FROM (SELECT DISTINCT passholder_c, plan_days_n
      FROM v_stg_clean
      WHERE passholder_c IS NOT NULL AND plan_days_n > 0) x;

-- stations: one row per station id. The same station can have slightly
-- different coordinates in different rows, so we take the average.
-- Coordinates equal to 0 are wrong, so we ignore them.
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
GROUP BY s.station_id;

-- bikes: one row per bike id with its bike type
INSERT INTO bikes (bike_id, bike_type_id)
SELECT g.bike_id_n, bt.bike_type_id
FROM (SELECT bike_id_n, MAX(bike_type_c) AS bike_type_c
      FROM v_stg_clean
      WHERE bike_id_n > 0 AND bike_type_c IS NOT NULL
      GROUP BY bike_id_n) g
JOIN bike_types bt ON bt.bike_type_name = g.bike_type_c;

COMMIT;


-- ===== PART 5: THE LOAD PROCEDURE =====
-- Reads the cleaned rows in groups of 5000 (BULK COLLECT).
-- Good rows go into TRIPS, bad rows go into REJECTED_TRIPS with the reason.
-- Each group is inserted with ONE command (FORALL), which is much faster
-- than inserting row by row.

CREATE OR REPLACE PROCEDURE load_trips IS
    CURSOR c_raw IS
        SELECT * FROM v_stg_clean;

    TYPE t_raw   IS TABLE OF c_raw%ROWTYPE;
    TYPE t_trips IS TABLE OF trips%ROWTYPE;
    TYPE t_ids   IS TABLE OF VARCHAR2(50);
    TYPE t_rows  IS TABLE OF VARCHAR2(1000);
    TYPE t_why   IS TABLE OF VARCHAR2(200);
    TYPE t_seen  IS TABLE OF NUMBER INDEX BY VARCHAR2(30);

    v_raw      t_raw;
    v_good     t_trips;
    v_bad_id   t_ids;
    v_bad_row  t_rows;
    v_bad_why  t_why;
    v_seen     t_seen;          -- trip ids already seen (to find duplicates)

    v_why      VARCHAR2(200);
    v_plan_id  NUMBER;
    v_read     NUMBER := 0;
    v_loaded   NUMBER := 0;
    v_rejected NUMBER := 0;
BEGIN
    OPEN c_raw;
    LOOP
        FETCH c_raw BULK COLLECT INTO v_raw LIMIT 5000;
        EXIT WHEN v_raw.COUNT = 0;

        v_good    := t_trips();
        v_bad_id  := t_ids();
        v_bad_row := t_rows();
        v_bad_why := t_why();

        FOR i IN 1 .. v_raw.COUNT LOOP
            v_why := NULL;
            v_plan_id := NULL;

            -- the checks: the first one that fails gives the reason
            IF v_raw(i).trip_id_n IS NULL OR v_raw(i).trip_id_n <= 0 THEN
                v_why := 'trip_id missing or not a number';
            ELSIF v_seen.EXISTS(TO_CHAR(v_raw(i).trip_id_n)) THEN
                v_why := 'duplicate trip_id';
            ELSIF v_raw(i).bike_id_n IS NULL OR v_raw(i).bike_type_c IS NULL THEN
                v_why := 'bike id or bike type missing';
            ELSIF v_raw(i).start_station_n IS NULL OR v_raw(i).end_station_n IS NULL THEN
                v_why := 'station id missing or not a number';
            ELSIF v_raw(i).start_time_t IS NULL OR v_raw(i).end_time_t IS NULL THEN
                v_why := 'start or end time missing or in a wrong format';
            ELSIF v_raw(i).end_time_t <= v_raw(i).start_time_t THEN
                v_why := 'end time is not after start time';
            ELSIF v_raw(i).duration_n IS NULL OR v_raw(i).duration_n <= 0 THEN
                v_why := 'duration missing or not above zero';
            ELSIF v_raw(i).route_c IS NULL OR v_raw(i).route_c NOT IN ('One Way', 'Round Trip') THEN
                v_why := 'route category is not One Way or Round Trip';
            ELSE
                -- find the pass plan of this trip
                BEGIN
                    SELECT plan_id
                    INTO v_plan_id
                    FROM pass_plans
                    WHERE passholder_type = v_raw(i).passholder_c
                      AND plan_duration_days = v_raw(i).plan_days_n;
                EXCEPTION
                    WHEN NO_DATA_FOUND THEN
                        v_why := 'pass type or plan duration missing or unknown';
                END;
            END IF;

            IF v_why IS NULL THEN
                -- good row: add it to the list of good trips
                v_good.EXTEND;
                v_good(v_good.LAST).trip_id          := v_raw(i).trip_id_n;
                v_good(v_good.LAST).bike_id          := v_raw(i).bike_id_n;
                v_good(v_good.LAST).start_station_id := v_raw(i).start_station_n;
                v_good(v_good.LAST).end_station_id   := v_raw(i).end_station_n;
                v_good(v_good.LAST).plan_id          := v_plan_id;
                v_good(v_good.LAST).start_time       := v_raw(i).start_time_t;
                v_good(v_good.LAST).end_time         := v_raw(i).end_time_t;
                v_good(v_good.LAST).duration_min     := v_raw(i).duration_n;
                v_good(v_good.LAST).route_category   := v_raw(i).route_c;
                v_seen(TO_CHAR(v_raw(i).trip_id_n))  := 1;
            ELSE
                -- bad row: keep it with the reason
                v_bad_id.EXTEND;
                v_bad_row.EXTEND;
                v_bad_why.EXTEND;
                v_bad_id(v_bad_id.LAST)   := v_raw(i).raw_trip_id;
                v_bad_row(v_bad_row.LAST) := v_raw(i).raw_row;
                v_bad_why(v_bad_why.LAST) := v_why;
            END IF;
        END LOOP;

        -- insert the whole group of good rows with one command
        FORALL i IN 1 .. v_good.COUNT
            INSERT INTO trips VALUES v_good(i);

        -- insert the whole group of bad rows with one command
        FORALL i IN 1 .. v_bad_id.COUNT
            INSERT INTO rejected_trips (reject_id, raw_trip_id, raw_row, reject_reason)
            VALUES (seq_rejected.NEXTVAL, v_bad_id(i), v_bad_row(i), v_bad_why(i));

        v_read     := v_read + v_raw.COUNT;
        v_loaded   := v_loaded + v_good.COUNT;
        v_rejected := v_rejected + v_bad_id.COUNT;
    END LOOP;
    CLOSE c_raw;

    COMMIT;

    DBMS_OUTPUT.PUT_LINE('Rows read     : ' || v_read);
    DBMS_OUTPUT.PUT_LINE('Rows loaded   : ' || v_loaded);
    DBMS_OUTPUT.PUT_LINE('Rows rejected : ' || v_rejected);
END;
/


-- ===== PART 6: RUN IT =====

BEGIN
    load_trips;
END;
/


-- ===== PART 7: THE LOAD REPORT =====
-- loaded + rejected must be equal to the rows read

SELECT COUNT(*) AS trips_loaded FROM trips;

SELECT COUNT(*) AS trips_rejected FROM rejected_trips;

SELECT reject_reason, COUNT(*) AS total
FROM rejected_trips
GROUP BY reject_reason
ORDER BY total DESC;

SELECT * FROM rejected_trips FETCH FIRST 10 ROWS ONLY;


-- =====================================================
-- ONLY IF YOU MUST LOAD AGAIN: remove the "--" in front of these lines,
-- run them, then run PART 4, PART 5 (not needed again) and PART 6.
-- =====================================================
-- DELETE FROM rejected_trips;
-- DELETE FROM trips;
-- DELETE FROM bikes;
-- DELETE FROM stations;
-- DELETE FROM pass_plans;
-- DELETE FROM bike_types;
-- COMMIT;
