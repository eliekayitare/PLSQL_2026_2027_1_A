-- =============================================================================
-- 90_demo.sql  --  Connect as TM to TM_PRIMARY
-- Step-by-step demonstration script for the four experiment runs + failover
-- Run with SERVEROUTPUT ON
-- =============================================================================

SET SERVEROUTPUT ON SIZE UNLIMITED
SET LINESIZE 200

-- ============================================================
-- STEP 0: Verify data loaded
-- ============================================================
SELECT 'Zones'          AS entity, COUNT(*) AS cnt FROM taxi_zone    UNION ALL
SELECT 'Requests',               COUNT(*) FROM request_log           UNION ALL
SELECT 'Trips (active)',          COUNT(*) FROM trips_active          UNION ALL
SELECT 'Trips (archive)',         COUNT(*) FROM trips_archive         UNION ALL
SELECT 'Traffic buckets',         COUNT(*) FROM traffic_5min;

-- ============================================================
-- STEP 1: Identify the best 6-hour replay window
--         (steepest morning rise in August 1995 test month)
-- ============================================================
SELECT * FROM (
  SELECT bucket_ts, req_count,
         req_count - LAG(req_count,1,0) OVER (ORDER BY bucket_ts) AS delta
  FROM   traffic_5min
  WHERE  CAST(bucket_ts AS DATE) BETWEEN DATE '1995-08-04' AND DATE '1995-08-31'
    AND  is_gap = 0
  ORDER  BY delta DESC
) WHERE ROWNUM = 1;

-- ============================================================
-- STEP 2: Train and evaluate the OML model (run once)
-- ============================================================
BEGIN
  tm_ai.train_model('ALGO_GENERALIZED_LINEAR_MODEL');
  tm_ai.evaluate;
END;
/

-- Show evaluation results
SELECT algorithm, ROUND(mae,3) AS mae, ROUND(rmse,3) AS rmse, eval_at
FROM   model_eval
ORDER  BY mae;

-- ============================================================
-- STEP 3: Active-only vs full-table benchmark
-- ============================================================
BEGIN
  tm_run.bench_tiers;
END;
/

-- ============================================================
-- STEP 4: Run A -- ROUND_ROBIN / STATIC (baseline)
-- ============================================================
DECLARE
  v_run NUMBER;
  v_from TIMESTAMP := TIMESTAMP '1995-08-07 06:00:00';
  v_to   TIMESTAMP := TIMESTAMP '1995-08-07 12:00:00';
BEGIN
  v_run := tm_run.start_run('ROUND_ROBIN','STATIC', v_from, v_to, 10);
  DBMS_OUTPUT.PUT_LINE('Run A started: run_id=' || v_run);
  -- Wait ~4 minutes for the 36-min window to replay at 10x speed
  -- Then: EXEC tm_run.print_report(<run_id>);
END;
/

-- ============================================================
-- STEP 5: Run B -- LEAST_LOADED / STATIC
-- ============================================================
DECLARE
  v_run NUMBER;
BEGIN
  v_run := tm_run.start_run('LEAST_LOADED','STATIC',
            TIMESTAMP '1995-08-07 06:00:00',
            TIMESTAMP '1995-08-07 12:00:00', 10);
  DBMS_OUTPUT.PUT_LINE('Run B started: run_id=' || v_run);
END;
/

-- ============================================================
-- STEP 6: Run C -- LEAST_LOADED / REACTIVE
-- ============================================================
DECLARE
  v_run NUMBER;
BEGIN
  v_run := tm_run.start_run('LEAST_LOADED','REACTIVE',
            TIMESTAMP '1995-08-07 06:00:00',
            TIMESTAMP '1995-08-07 12:00:00', 10);
  DBMS_OUTPUT.PUT_LINE('Run C started: run_id=' || v_run);
END;
/

-- ============================================================
-- STEP 7: Run D -- LEAST_LOADED / AI (predictive scaling)
-- ============================================================
DECLARE
  v_run NUMBER;
BEGIN
  v_run := tm_run.start_run('LEAST_LOADED','AI',
            TIMESTAMP '1995-08-07 06:00:00',
            TIMESTAMP '1995-08-07 12:00:00', 10);
  DBMS_OUTPUT.PUT_LINE('Run D started: run_id=' || v_run);
END;
/

-- ============================================================
-- STEP 8: Failover test (at minute 20 of Run D)
-- Run as C##TM_OPS in root CDB
-- ============================================================
-- ALTER PLUGGABLE DATABASE TM_REP2 CLOSE IMMEDIATE;
-- Then observe: re-routing in REQUEST_QUEUE, reconciler cloning TM_REP2 back

-- Check re-routing
SELECT status, COUNT(*) AS cnt
FROM   request_queue
WHERE  replica_id = (SELECT replica_id FROM replica WHERE pdb_name='TM_REP2')
GROUP  BY status;

-- ============================================================
-- STEP 9: Print reports for all runs
-- ============================================================
BEGIN
  FOR r IN (SELECT run_id FROM run ORDER BY run_id) LOOP
    tm_run.print_report(r.run_id);
  END LOOP;
END;
/

-- ============================================================
-- STEP 10: Comparative metrics across runs
-- ============================================================
SELECT run_id, routing_mode, scaling_mode,
       total_req, ROUND(p50_ms,1) AS p50_ms, ROUND(p95_ms,1) AS p95_ms,
       over_500ms
FROM   v_report_latency
ORDER  BY run_id;

-- Forecast accuracy (AI run only)
SELECT sd.decided_at,
       ROUND(sd.observed_rpm,1)  AS actual_rpm,
       ROUND(sd.predicted_rpm,1) AS predicted_rpm,
       ABS(sd.observed_rpm - sd.predicted_rpm) AS abs_err
FROM   scaling_decision sd
JOIN   run r ON r.run_id = sd.run_id
WHERE  r.scaling_mode = 'AI'
ORDER  BY sd.decided_at;

-- Scale-up lead time (AI vs REACTIVE)
SELECT r.scaling_mode,
       sd.decided_at AS decision_time,
       sd.current_replicas,
       sd.desired_replicas,
       sd.reason
FROM   scaling_decision sd JOIN run r ON r.run_id = sd.run_id
WHERE  sd.desired_replicas > sd.current_replicas
ORDER  BY r.scaling_mode, sd.decided_at;

-- ============================================================
-- STEP 11: Ask your system (AI natural-language query)
-- ============================================================
BEGIN
  tm_run.ask_system('Which pickup zone had the highest average fare last month?');
END;
/

BEGIN
  tm_run.ask_system('How many trips were taken in total and what was the average tip?');
END;
/

BEGIN
  tm_run.ask_system('Is the system under high load right now?');
END;
/

-- ============================================================
-- STEP 12: Business findings queries
-- ============================================================

-- Finding 1: Peak traffic hour in August 1995
SELECT EXTRACT(HOUR FROM bucket_ts) AS hour_of_day,
       ROUND(AVG(req_count),1)      AS avg_requests_per_5min
FROM   traffic_5min
WHERE  CAST(bucket_ts AS DATE) BETWEEN DATE '1995-08-04' AND DATE '1995-08-31'
  AND  is_gap = 0
GROUP  BY EXTRACT(HOUR FROM bucket_ts)
ORDER  BY avg_requests_per_5min DESC;

-- Finding 2: Top 10 busiest pickup zones by trip count
SELECT zone_name, borough, trip_count, ROUND(avg_fare,2) AS avg_fare
FROM   (SELECT zone_name, borough, trip_count, avg_fare
        FROM   v_zone_stats
        WHERE  trip_count > 0
        ORDER  BY trip_count DESC)
WHERE  ROWNUM <= 10;

-- Finding 3: Revenue by borough
SELECT z.borough,
       COUNT(t.trip_id)   AS trips,
       ROUND(SUM(t.total),2) AS revenue,
       ROUND(AVG(t.fare),2)  AS avg_fare
FROM   trips_active t JOIN taxi_zone z ON z.zone_id = t.pu_zone
GROUP  BY z.borough
ORDER  BY revenue DESC;

-- Finding 4: Error rate by hour in NASA logs
SELECT EXTRACT(HOUR FROM req_ts)              AS hour_of_day,
       COUNT(*)                               AS total_requests,
       SUM(CASE WHEN status >= 400 THEN 1 ELSE 0 END) AS errors,
       ROUND(SUM(CASE WHEN status >= 400 THEN 1 ELSE 0 END) * 100.0 / COUNT(*),2) AS error_pct
FROM   request_log
GROUP  BY EXTRACT(HOUR FROM req_ts)
ORDER  BY error_pct DESC;

-- ============================================================
-- STEP 13: Prediction (OML model forecast for next hour)
-- ============================================================
SELECT
  SYSTIMESTAMP                                             AS now,
  ROUND(tm_ai.predict_rpm(SYSTIMESTAMP + INTERVAL '15' MINUTE),1) AS predicted_rpm_15min,
  ROUND(tm_ai.predict_rpm(SYSTIMESTAMP + INTERVAL '30' MINUTE),1) AS predicted_rpm_30min,
  ROUND(tm_ai.predict_rpm(SYSTIMESTAMP + INTERVAL '60' MINUTE),1) AS predicted_rpm_60min,
  tm_ai.desired_replicas(
    tm_ai.predict_rpm(SYSTIMESTAMP + INTERVAL '15' MINUTE)) AS replicas_needed
FROM DUAL;
