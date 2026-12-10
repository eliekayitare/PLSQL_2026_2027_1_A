-- =====================================================
-- Script 14: the views the AI chatbox may read (v_ai_*)
-- Run as BIKESHARE after script 14a (which was run as SYSTEM).
-- RULES FOR THE AI FEATURE (from the brief):
--   * the AI reads ONLY from views you create
--   * the AI never changes data
--   * the AI never invents information
-- So: small summary views, and a user (AI_READER) that can only SELECT them.
-- =====================================================

SET PAGESIZE 100
SET LINESIZE 150

-- Overview of the whole data
CREATE OR REPLACE VIEW v_ai_overview AS
SELECT (SELECT COUNT(*) FROM trips)                              AS total_trips,
       (SELECT TO_CHAR(MIN(start_time), 'YYYY-MM-DD') FROM trips) AS first_trip_date,
       (SELECT TO_CHAR(MAX(start_time), 'YYYY-MM-DD') FROM trips) AS last_trip_date,
       (SELECT ROUND(SUM(amount), 2) FROM fares)                 AS total_revenue,
       (SELECT ROUND(AVG(amount), 2) FROM fares)                 AS average_fare,
       (SELECT ROUND(AVG(duration_min), 1) FROM trips)           AS average_trip_minutes,
       (SELECT COUNT(*) FROM stations)                           AS stations,
       (SELECT COUNT(*) FROM bikes)                              AS bikes
FROM dual;

-- Trips and revenue for each month
CREATE OR REPLACE VIEW v_ai_monthly AS
SELECT TO_CHAR(trip_date, 'YYYY-MM') AS month,
       SUM(trips) AS trips,
       ROUND(SUM(revenue), 2) AS revenue
FROM v_daily_trips
GROUP BY TO_CHAR(trip_date, 'YYYY-MM');

-- Trips and revenue for each day
CREATE OR REPLACE VIEW v_ai_daily AS
SELECT TO_CHAR(trip_date, 'YYYY-MM-DD') AS trip_date,
       TO_CHAR(trip_date, 'DY', 'NLS_DATE_LANGUAGE=ENGLISH') AS weekday,
       trips,
       ROUND(revenue, 2) AS revenue
FROM v_daily_trips;

-- Average trips for each day of the week
CREATE OR REPLACE VIEW v_ai_weekday AS
SELECT TO_CHAR(trip_date, 'DY', 'NLS_DATE_LANGUAGE=ENGLISH') AS weekday,
       ROUND(AVG(trips), 0) AS average_trips_per_day
FROM v_daily_trips
GROUP BY TO_CHAR(trip_date, 'DY', 'NLS_DATE_LANGUAGE=ENGLISH');

-- Trips for each hour of the day
CREATE OR REPLACE VIEW v_ai_hourly AS
SELECT EXTRACT(HOUR FROM start_time) AS hour_of_day,
       COUNT(*) AS trips
FROM trips
GROUP BY EXTRACT(HOUR FROM start_time);

-- The 30 busiest start stations
CREATE OR REPLACE VIEW v_ai_stations AS
SELECT *
FROM (SELECT t.start_station_id AS station_id,
             COUNT(*) AS trips_started,
             s.latitude,
             s.longitude
      FROM trips t
      JOIN stations s ON s.station_id = t.start_station_id
      GROUP BY t.start_station_id, s.latitude, s.longitude
      ORDER BY trips_started DESC)
FETCH FIRST 30 ROWS ONLY;

-- The 20 most used routes
CREATE OR REPLACE VIEW v_ai_routes AS
SELECT *
FROM (SELECT start_station_id, end_station_id, COUNT(*) AS trips
      FROM trips
      GROUP BY start_station_id, end_station_id
      ORDER BY trips DESC)
FETCH FIRST 20 ROWS ONLY;

-- Revenue by pass type
CREATE OR REPLACE VIEW v_ai_pass_revenue AS
SELECT p.passholder_type,
       p.plan_duration_days,
       COUNT(*) AS trips,
       ROUND(SUM(f.amount), 2) AS total_revenue,
       ROUND(AVG(f.amount), 2) AS average_fare,
       ROUND(AVG(t.duration_min), 1) AS average_minutes
FROM trips t
JOIN fares f      ON f.trip_id = t.trip_id
JOIN pass_plans p ON p.plan_id = t.plan_id
GROUP BY p.passholder_type, p.plan_duration_days;

-- Electric versus standard bikes
CREATE OR REPLACE VIEW v_ai_bike_types AS
SELECT bt.bike_type_name,
       COUNT(*) AS trips,
       ROUND(AVG(t.duration_min), 1) AS average_minutes,
       ROUND(AVG(f.amount), 2) AS average_fare
FROM trips t
JOIN fares f       ON f.trip_id = t.trip_id
JOIN bikes b       ON b.bike_id = t.bike_id
JOIN bike_types bt ON bt.bike_type_id = b.bike_type_id
GROUP BY bt.bike_type_name;

-- One way versus round trip
CREATE OR REPLACE VIEW v_ai_route_types AS
SELECT route_category,
       COUNT(*) AS trips,
       ROUND(AVG(duration_min), 1) AS average_minutes
FROM trips
GROUP BY route_category;

-- The prediction and how good each method was
CREATE OR REPLACE VIEW v_ai_forecast AS
SELECT TO_CHAR(forecast_date, 'YYYY-MM-DD') AS forecast_date,
       method,
       predicted_trips,
       predicted_revenue
FROM demand_forecast;

CREATE OR REPLACE VIEW v_ai_prediction_error AS
SELECT method, test_days, mae_trips AS average_error_trips_per_day
FROM prediction_eval;

-- How many trips are flagged
CREATE OR REPLACE VIEW v_ai_flags AS
SELECT flag_type, status, COUNT(*) AS total
FROM trip_flags
GROUP BY flag_type, status;

-- Give the read-only user the right to read ONLY these views
GRANT SELECT ON v_ai_overview         TO ai_reader;
GRANT SELECT ON v_ai_monthly          TO ai_reader;
GRANT SELECT ON v_ai_daily            TO ai_reader;
GRANT SELECT ON v_ai_weekday          TO ai_reader;
GRANT SELECT ON v_ai_hourly           TO ai_reader;
GRANT SELECT ON v_ai_stations         TO ai_reader;
GRANT SELECT ON v_ai_routes           TO ai_reader;
GRANT SELECT ON v_ai_pass_revenue     TO ai_reader;
GRANT SELECT ON v_ai_bike_types       TO ai_reader;
GRANT SELECT ON v_ai_route_types      TO ai_reader;
GRANT SELECT ON v_ai_forecast         TO ai_reader;
GRANT SELECT ON v_ai_prediction_error TO ai_reader;
GRANT SELECT ON v_ai_flags            TO ai_reader;

-- CHECKS
SELECT * FROM v_ai_overview;
SELECT * FROM v_ai_monthly ORDER BY month;
SELECT * FROM v_ai_weekday;
SELECT view_name FROM user_views WHERE view_name LIKE 'V\_AI\_%' ESCAPE '\' ORDER BY view_name;
