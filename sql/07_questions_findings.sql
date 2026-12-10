-- =====================================================
-- Script 07: the 6 questions of the proposal, and 3 findings
-- Run as BIKESHARE after script 06. Press F5.
-- A VIEW is a saved SELECT. Each question gets one view.
-- =====================================================

SET PAGESIZE 100
SET LINESIZE 150


-- ===== Q1: Which stations are busiest, and at which hours? =====
CREATE OR REPLACE VIEW v_q1_busy_stations_hours AS
SELECT start_station_id AS station_id,
       EXTRACT(HOUR FROM start_time) AS hour_of_day,
       COUNT(*) AS trips
FROM trips
GROUP BY start_station_id, EXTRACT(HOUR FROM start_time);

-- the 10 busiest station + hour combinations
SELECT * FROM v_q1_busy_stations_hours
ORDER BY trips DESC
FETCH FIRST 10 ROWS ONLY;

-- trips for each hour of the day (good for a chart)
SELECT hour_of_day, SUM(trips) AS trips
FROM v_q1_busy_stations_hours
GROUP BY hour_of_day
ORDER BY hour_of_day;


-- ===== Q2: How does revenue split by pass type? =====
CREATE OR REPLACE VIEW v_q2_revenue_by_pass AS
SELECT p.passholder_type,
       p.plan_duration_days,
       COUNT(*) AS trips,
       SUM(f.amount) AS total_revenue,
       ROUND(AVG(f.amount), 2) AS average_fare
FROM trips t
JOIN fares f      ON f.trip_id = t.trip_id
JOIN pass_plans p ON p.plan_id = t.plan_id
GROUP BY p.passholder_type, p.plan_duration_days;

SELECT * FROM v_q2_revenue_by_pass ORDER BY total_revenue DESC;


-- ===== Q3: Electric versus standard bikes =====
CREATE OR REPLACE VIEW v_q3_bike_types AS
SELECT bt.bike_type_name,
       COUNT(*) AS trips,
       ROUND(AVG(t.duration_min), 1) AS average_minutes,
       ROUND(100 * COUNT(*) / (SELECT COUNT(*) FROM trips), 1) AS percent_of_trips
FROM trips t
JOIN bikes b       ON b.bike_id = t.bike_id
JOIN bike_types bt ON bt.bike_type_id = b.bike_type_id
GROUP BY bt.bike_type_name;

SELECT * FROM v_q3_bike_types;


-- ===== Q4: Most used routes (start station to end station) =====
CREATE OR REPLACE VIEW v_q4_top_routes AS
SELECT start_station_id, end_station_id, COUNT(*) AS trips
FROM trips
GROUP BY start_station_id, end_station_id;

SELECT * FROM v_q4_top_routes
ORDER BY trips DESC
FETCH FIRST 10 ROWS ONLY;


-- ===== Q5: Bikes with many very short or very long trips =====
-- very short = 2 minutes or less, very long = more than the long trip limit
CREATE OR REPLACE VIEW v_q5_bike_problems AS
SELECT bike_id,
       COUNT(*) AS total_trips,
       SUM(CASE WHEN duration_min <= 2 THEN 1 ELSE 0 END) AS very_short_trips,
       SUM(CASE WHEN duration_min > fn_long_trip_limit THEN 1 ELSE 0 END) AS very_long_trips
FROM trips
GROUP BY bike_id;

SELECT * FROM v_q5_bike_problems
ORDER BY very_short_trips + very_long_trips DESC
FETCH FIRST 10 ROWS ONLY;


-- ===== Q6: Round trips versus one way trips, by pass type =====
CREATE OR REPLACE VIEW v_q6_route_by_pass AS
SELECT p.passholder_type,
       t.route_category,
       COUNT(*) AS trips,
       ROUND(AVG(t.duration_min), 1) AS average_minutes
FROM trips t
JOIN pass_plans p ON p.plan_id = t.plan_id
GROUP BY p.passholder_type, t.route_category;

SELECT * FROM v_q6_route_by_pass ORDER BY passholder_type, route_category;


-- =====================================================
-- 3 FINDINGS: run each query, look at the result, and write ONE sentence
-- in your report in your own words. Example: "The busiest hour is 17:00
-- with X trips" (use the real numbers you get).
-- =====================================================

-- Finding 1: the busiest hour of the day
SELECT hour_of_day, SUM(trips) AS trips
FROM v_q1_busy_stations_hours
GROUP BY hour_of_day
ORDER BY trips DESC
FETCH FIRST 3 ROWS ONLY;

-- Finding 2: which pass type brings the most revenue
SELECT passholder_type, SUM(total_revenue) AS revenue
FROM v_q2_revenue_by_pass
GROUP BY passholder_type
ORDER BY revenue DESC;

-- Finding 3: how much longer are electric bike trips (or shorter)?
SELECT bike_type_name, trips, average_minutes, percent_of_trips
FROM v_q3_bike_types
ORDER BY average_minutes DESC;
