-- =====================================================================
-- ColdChain Watch - Phase 2: TEST that every cleaning rule works
-- The real Open-Meteo data has no errors, so we add 7 deliberately BAD rows
-- as a separate TEST load run. All 7 must be rejected; 0 may reach DISTRICT_WEATHER.
-- Run as COLDCHAIN with F5. Run it ONCE (the run is marked processed afterwards).
-- =====================================================================
SET SERVEROUTPUT ON

-- 1. Create a new load run and put 7 bad rows into staging
DECLARE
  v_run NUMBER;
BEGIN
  INSERT INTO load_runs (run_by) VALUES (1) RETURNING load_run_id INTO v_run;

  INSERT INTO weather_staging (load_run_id, raw_district, raw_time, raw_temp, raw_humidity)
  VALUES (v_run, 'Kigali',    '2024-05-17T14:00', NULL,   '60');             -- missing temperature
  INSERT INTO weather_staging (load_run_id, raw_district, raw_time, raw_temp, raw_humidity)
  VALUES (v_run, 'Gisenyi',   '2024-05-17T14:00', '21.5', '60');             -- district not in our list
  INSERT INTO weather_staging (load_run_id, raw_district, raw_time, raw_temp, raw_humidity)
  VALUES (v_run, 'Kigali',    '17/05/2024 14:00', '21.5', '60');             -- wrong date format
  INSERT INTO weather_staging (load_run_id, raw_district, raw_time, raw_temp, raw_humidity)
  VALUES (v_run, 'Kigali',    '2024-05-17T14:00', 'hot',  '60');             -- temperature is not a number
  INSERT INTO weather_staging (load_run_id, raw_district, raw_time, raw_temp, raw_humidity)
  VALUES (v_run, 'Musanze',   '2024-05-17T14:00', '95.0', '60');             -- impossible temperature
  INSERT INTO weather_staging (load_run_id, raw_district, raw_time, raw_temp, raw_humidity)
  VALUES (v_run, 'Musanze',   '2024-05-17T15:00', '18.0', '250');            -- impossible humidity
  INSERT INTO weather_staging (load_run_id, raw_district, raw_time, raw_temp, raw_humidity)
  VALUES (v_run, ' KIGALI ',  '2024-01-01T00:00', '16.4', '88');             -- same hour already loaded (spaces/capitals ignored)

  UPDATE load_runs SET rows_read = 7 WHERE load_run_id = v_run;
  COMMIT;
  DBMS_OUTPUT.PUT_LINE('Test load run id = ' || v_run);
END;
/

-- 2. Run the cleaning on it (it picks the newest unprocessed run = the test run)
EXEC pkg_load.run_load(p_user_id => 1);

-- 3. Show every rejected row with its reason
SELECT reject_id, reason, raw_district, raw_time, raw_temp, raw_humidity
FROM   weather_rejects
WHERE  load_run_id = (SELECT MAX(load_run_id) FROM load_runs)
ORDER  BY reject_id;

-- 4. The real data must be untouched: still 70176 rows
SELECT COUNT(*) AS district_weather_rows FROM district_weather;

-- 5. Both load runs, with who ran them
SELECT load_run_id, rows_read, rows_loaded, rows_rejected, run_by FROM load_runs ORDER BY load_run_id;
