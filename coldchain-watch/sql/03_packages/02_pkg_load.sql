-- =====================================================================
-- ColdChain Watch - Phase 2: pkg_load  (clean WEATHER_STAGING -> DISTRICT_WEATHER)
-- Run as COLDCHAIN with F5. Safe to run again (CREATE OR REPLACE).
--
-- HOW IT WORKS
--   1. pkg_security.check_access   -> only an ACTIVE ADMIN may load (Rule 1)
--   2. Read staging rows 1000 at a time           (BULK COLLECT ... LIMIT 1000)
--   3. Check each row with the cleaning rules below
--   4. Good rows  -> DISTRICT_WEATHER   (written 1000 at a time with FORALL)
--      Bad rows   -> WEATHER_REJECTS with a reason (kept, NEVER deleted)
--   5. Update LOAD_RUNS, write one AUDIT_LOG row, print a load report
--
-- CLEANING RULES (checked in this order; the first problem found is the reason)
--   MISSING_VALUE        district, time or temperature is empty
--   UNKNOWN_DISTRICT     district is not Kigali/Musanze/Rubavu/Nyagatare
--   BAD_DATE_FORMAT      time is not like 2024-05-17T14:00
--   BAD_NUMBER_FORMAT    temperature/humidity is not a number (e.g. "hot", "12,5C")
--   OUTLIER_TEMP         temperature outside -5 .. 45 C (impossible for Rwanda)
--   OUTLIER_HUMIDITY     humidity outside 0 .. 100 %
--   DUPLICATE_ROW        same district + same hour already loaded
--   (humidity empty = row is KEPT, humidity stays NULL: temperature is what we need)
-- =====================================================================

CREATE OR REPLACE PACKAGE pkg_load AS
  -- p_load_run_id empty = use the newest load run that is not processed yet
  PROCEDURE run_load (p_user_id IN NUMBER, p_load_run_id IN NUMBER DEFAULT NULL);
END pkg_load;
/

CREATE OR REPLACE PACKAGE BODY pkg_load AS

  c_batch_size CONSTANT PLS_INTEGER := 1000;
  c_min_temp   CONSTANT NUMBER      := -5;    -- same limits as ck_weather_temp
  c_max_temp   CONSTANT NUMBER      := 45;

  TYPE t_num   IS TABLE OF NUMBER        INDEX BY PLS_INTEGER;
  TYPE t_date  IS TABLE OF DATE          INDEX BY PLS_INTEGER;
  TYPE t_vc    IS TABLE OF VARCHAR2(100) INDEX BY PLS_INTEGER;
  TYPE t_dist  IS TABLE OF NUMBER        INDEX BY VARCHAR2(100);  -- district name -> id
  TYPE t_seen  IS TABLE OF PLS_INTEGER   INDEX BY VARCHAR2(60);   -- keys already loaded in this run
  TYPE t_count IS TABLE OF PLS_INTEGER   INDEX BY VARCHAR2(40);   -- reject reason -> how many

  -- Returns the date, or NULL if the text is not a valid date like 2024-05-17T14:00
  FUNCTION safe_date (p IN VARCHAR2) RETURN DATE IS
  BEGIN
    IF LENGTH(TRIM(p)) <> 16 THEN
      RETURN NULL;
    END IF;
    RETURN TO_DATE(TRIM(p), 'YYYY-MM-DD"T"HH24:MI');
  EXCEPTION
    WHEN OTHERS THEN RETURN NULL;
  END safe_date;

  -- Returns the number, or NULL if the text is not a number
  FUNCTION safe_num (p IN VARCHAR2) RETURN NUMBER IS
  BEGIN
    RETURN TO_NUMBER(TRIM(p));
  EXCEPTION
    WHEN OTHERS THEN RETURN NULL;
  END safe_num;

  PROCEDURE run_load (p_user_id IN NUMBER, p_load_run_id IN NUMBER DEFAULT NULL) IS
    v_t0        NUMBER := DBMS_UTILITY.GET_TIME;
    v_started   DATE   := SYSDATE;
    v_run_id    load_runs.load_run_id%TYPE;
    v_finished  load_runs.finished_at%TYPE;

    v_dist      t_dist;
    v_seen      t_seen;
    v_counts    t_count;

    CURSOR c_stg (p_run NUMBER) IS
      SELECT stg_id, raw_district, raw_time, raw_temp, raw_humidity
      FROM   weather_staging
      WHERE  load_run_id = p_run
      ORDER  BY stg_id;

    -- one batch of raw rows
    s_id t_num;  s_dist t_vc;  s_time t_vc;  s_temp t_vc;  s_hum t_vc;
    -- good rows waiting to be written
    g_dist t_num;  g_time t_date;  g_temp t_num;  g_hum t_num;  n_good PLS_INTEGER := 0;
    -- rejected rows waiting to be written
    r_stg t_num;  r_reason t_vc;  r_dist t_vc;  r_time t_vc;  r_temp t_vc;  r_hum t_vc;  n_rej PLS_INTEGER := 0;

    v_read      PLS_INTEGER := 0;
    v_loaded    PLS_INTEGER := 0;
    v_rejected  PLS_INTEGER := 0;

    v_reason    VARCHAR2(40);
    v_district  NUMBER;
    v_time      DATE;
    v_temp      NUMBER;
    v_hum       NUMBER;
    v_key       VARCHAR2(60);
    v_exists    PLS_INTEGER;
    v_r         VARCHAR2(40);

    -- remember a rejected row (and count its reason)
    PROCEDURE add_reject (i IN PLS_INTEGER, p_reason IN VARCHAR2) IS
    BEGIN
      n_rej := n_rej + 1;
      r_stg(n_rej)    := s_id(i);
      r_reason(n_rej) := p_reason;
      r_dist(n_rej)   := s_dist(i);
      r_time(n_rej)   := s_time(i);
      r_temp(n_rej)   := s_temp(i);
      r_hum(n_rej)    := s_hum(i);
      v_rejected := v_rejected + 1;
      IF v_counts.EXISTS(p_reason) THEN
        v_counts(p_reason) := v_counts(p_reason) + 1;
      ELSE
        v_counts(p_reason) := 1;
      END IF;
    END add_reject;

    -- write the waiting good rows and rejected rows to the database in ONE step each
    PROCEDURE flush IS
    BEGIN
      IF n_good > 0 THEN
        FORALL k IN 1 .. n_good
          INSERT INTO district_weather (district_id, obs_time, temp_c, humidity_pct)
          VALUES (g_dist(k), g_time(k), g_temp(k), g_hum(k));
        v_loaded := v_loaded + n_good;
        g_dist.DELETE;  g_time.DELETE;  g_temp.DELETE;  g_hum.DELETE;
        n_good := 0;
      END IF;
      IF n_rej > 0 THEN
        FORALL k IN 1 .. n_rej
          INSERT INTO weather_rejects (load_run_id, stg_id, reason, raw_district, raw_time, raw_temp, raw_humidity)
          VALUES (v_run_id, r_stg(k), r_reason(k), r_dist(k), r_time(k), r_temp(k), r_hum(k));
        r_stg.DELETE;  r_reason.DELETE;  r_dist.DELETE;  r_time.DELETE;  r_temp.DELETE;  r_hum.DELETE;
        n_rej := 0;
      END IF;
    END flush;

  BEGIN
    -- 1. Rule 1: only an active ADMIN may load data
    pkg_security.check_access(p_user_id, 'ADMIN');

    -- 2. Which load run are we cleaning?
    IF p_load_run_id IS NULL THEN
      SELECT MAX(load_run_id) INTO v_run_id FROM load_runs WHERE finished_at IS NULL;
      IF v_run_id IS NULL THEN
        RAISE_APPLICATION_ERROR(-20010, 'No unprocessed load run found. Load the staging table first.');
      END IF;
    ELSE
      v_run_id := p_load_run_id;
    END IF;

    BEGIN
      SELECT finished_at INTO v_finished FROM load_runs WHERE load_run_id = v_run_id;
    EXCEPTION
      WHEN NO_DATA_FOUND THEN
        RAISE_APPLICATION_ERROR(-20010, 'Load run ' || v_run_id || ' does not exist.');
    END;
    IF v_finished IS NOT NULL THEN
      RAISE_APPLICATION_ERROR(-20011, 'Load run ' || v_run_id || ' was already processed.');
    END IF;

    -- make sure "16.4" is read as sixteen point four on every computer
    EXECUTE IMMEDIATE q'[ALTER SESSION SET NLS_NUMERIC_CHARACTERS='.,']';

    -- 3. Keep the list of known districts in memory (name -> id)
    FOR d IN (SELECT district_id, district_name FROM districts) LOOP
      v_dist(UPPER(d.district_name)) := d.district_id;
    END LOOP;

    -- 4. Read, check, write - 1000 rows at a time
    BEGIN
      OPEN c_stg(v_run_id);
      LOOP
        FETCH c_stg BULK COLLECT INTO s_id, s_dist, s_time, s_temp, s_hum LIMIT c_batch_size;
        EXIT WHEN s_id.COUNT = 0;

        FOR i IN 1 .. s_id.COUNT LOOP
          v_read   := v_read + 1;
          v_reason := NULL;

          IF TRIM(s_dist(i)) IS NULL OR TRIM(s_time(i)) IS NULL OR TRIM(s_temp(i)) IS NULL THEN
            v_reason := 'MISSING_VALUE';

          ELSIF NOT v_dist.EXISTS(UPPER(TRIM(s_dist(i)))) THEN
            v_reason := 'UNKNOWN_DISTRICT';

          ELSE
            v_district := v_dist(UPPER(TRIM(s_dist(i))));
            v_time     := safe_date(s_time(i));
            v_temp     := safe_num(s_temp(i));
            v_hum      := safe_num(s_hum(i));

            IF v_time IS NULL THEN
              v_reason := 'BAD_DATE_FORMAT';
            ELSIF v_temp IS NULL OR (TRIM(s_hum(i)) IS NOT NULL AND v_hum IS NULL) THEN
              v_reason := 'BAD_NUMBER_FORMAT';
            ELSIF v_temp < c_min_temp OR v_temp > c_max_temp THEN
              v_reason := 'OUTLIER_TEMP';
            ELSIF v_hum IS NOT NULL AND (v_hum < 0 OR v_hum > 100) THEN
              v_reason := 'OUTLIER_HUMIDITY';
            ELSE
              -- duplicate? (same district + hour, in this run or already in DISTRICT_WEATHER)
              v_key := v_district || '|' || TO_CHAR(v_time, 'YYYYMMDDHH24MI');
              IF v_seen.EXISTS(v_key) THEN
                v_reason := 'DUPLICATE_ROW';
              ELSE
                SELECT COUNT(*) INTO v_exists
                FROM   district_weather
                WHERE  district_id = v_district AND obs_time = v_time;
                IF v_exists > 0 THEN
                  v_reason := 'DUPLICATE_ROW';
                ELSE
                  v_seen(v_key) := 1;
                  n_good := n_good + 1;
                  g_dist(n_good) := v_district;
                  g_time(n_good) := v_time;
                  g_temp(n_good) := ROUND(v_temp, 2);
                  g_hum(n_good)  := ROUND(v_hum, 2);
                END IF;
              END IF;
            END IF;
          END IF;

          IF v_reason IS NOT NULL THEN
            add_reject(i, v_reason);
          END IF;
        END LOOP;

        flush;   -- write this batch
      END LOOP;
      CLOSE c_stg;

      -- 5. Close the load run, write history
      UPDATE load_runs
      SET    finished_at = SYSDATE, rows_read = v_read,
             rows_loaded = v_loaded, rows_rejected = v_rejected
      WHERE  load_run_id = v_run_id;

      INSERT INTO audit_log (changed_by, action, table_name, record_id, old_value, new_value)
      VALUES (p_user_id, 'LOAD_WEATHER', 'LOAD_RUNS', v_run_id, NULL,
              'read=' || v_read || ', loaded=' || v_loaded || ', rejected=' || v_rejected);

      COMMIT;
    EXCEPTION
      WHEN OTHERS THEN
        IF c_stg%ISOPEN THEN CLOSE c_stg; END IF;
        ROLLBACK;
        RAISE;
    END;

    -- 6. The load report (turn on with:  SET SERVEROUTPUT ON)
    DBMS_OUTPUT.PUT_LINE('Load run ' || v_run_id || ' started ' || TO_CHAR(v_started, 'DD-MON-YYYY HH24:MI:SS'));
    DBMS_OUTPUT.PUT_LINE(RPAD('Rows read from staging ', 40, '.')           || ' ' || v_read);
    DBMS_OUTPUT.PUT_LINE(RPAD('Rows loaded into DISTRICT_WEATHER ', 40, '.') || ' ' || v_loaded);
    DBMS_OUTPUT.PUT_LINE(RPAD('Rows rejected ', 40, '.')                     || ' ' || v_rejected);
    IF v_rejected > 0 THEN
      DBMS_OUTPUT.PUT_LINE('Rejected by reason:');
      v_r := v_counts.FIRST;
      WHILE v_r IS NOT NULL LOOP
        DBMS_OUTPUT.PUT_LINE('  ' || RPAD(v_r || ' ', 36, '.') || ' ' || v_counts(v_r));
        v_r := v_counts.NEXT(v_r);
      END LOOP;
    END IF;
    DBMS_OUTPUT.PUT_LINE('Load finished in ' || ROUND((DBMS_UTILITY.GET_TIME - v_t0) / 100) ||
                         ' s (BULK COLLECT LIMIT ' || c_batch_size || ', FORALL)');
  END run_load;

END pkg_load;
/
