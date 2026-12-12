-- =============================================================================
-- 13_tm_run.sql  --  Connect as TM to TM_PRIMARY
-- TM_RUN package: experiment runs, replay loop, benchmark, report, AI chat
-- =============================================================================

CREATE OR REPLACE PACKAGE tm_run IS
  FUNCTION  start_run(
    p_routing  VARCHAR2,
    p_scaling  VARCHAR2,
    p_from     TIMESTAMP,
    p_to       TIMESTAMP,
    p_speed    NUMBER DEFAULT 10
  ) RETURN NUMBER;
  PROCEDURE stop_run(p_run_id IN NUMBER);       -- natural end: set ended_at, workers keep draining
  PROCEDURE force_stop_run(p_run_id IN NUMBER); -- hard stop: fail queue, set ended_at immediately
  PROCEDURE replay_loop(p_run_id IN NUMBER);
  PROCEDURE bench_tiers;
  PROCEDURE print_report(p_run_id IN NUMBER);
  PROCEDURE ask_system(p_question IN VARCHAR2);
END tm_run;
/

CREATE OR REPLACE PACKAGE BODY tm_run IS

  -- -------------------------------------------------------------------------
  -- start_run: register a new experiment run, return run_id
  -- -------------------------------------------------------------------------
  FUNCTION start_run(
    p_routing  VARCHAR2,
    p_scaling  VARCHAR2,
    p_from     TIMESTAMP,
    p_to       TIMESTAMP,
    p_speed    NUMBER DEFAULT 10
  ) RETURN NUMBER IS
    v_id     NUMBER;
    v_active NUMBER;
  BEGIN
    check_access('ADMIN,ANALYST');

    -- Enforce one run at a time: no active run AND no run still draining its queue
    SELECT COUNT(*) INTO v_active
    FROM   run r
    WHERE  r.ended_at IS NULL
        OR EXISTS (
             SELECT 1 FROM request_queue q
             WHERE  q.run_id  = r.run_id
               AND  q.status IN ('QUEUED','RUNNING'));
    IF v_active > 0 THEN
      RAISE_APPLICATION_ERROR(-20010,
        'A run is still active or processing. Wait for DONE, or use Reset System.');
    END IF;

    INSERT INTO run(routing_mode, scaling_mode, speed, window_from, window_to)
    VALUES (p_routing, p_scaling, p_speed, p_from, p_to)
    RETURNING run_id INTO v_id;
    COMMIT;

    -- Launch the replay job
    DBMS_SCHEDULER.CREATE_JOB(
      job_name   => 'TM_REPLAY_' || v_id,
      job_type   => 'PLSQL_BLOCK',
      job_action => 'BEGIN tm_run.replay_loop('||v_id||'); END;',
      enabled    => TRUE,
      auto_drop  => TRUE
    );

    tm_log('TM_RUN','Run '||v_id||' started ('||p_routing||'/'||p_scaling||')','INFO');
    RETURN v_id;
  END start_run;

  -- -------------------------------------------------------------------------
  -- stop_run: mark run ended and disable worker jobs
  -- -------------------------------------------------------------------------
  -- Natural end: set ended_at, let workers finish draining the queue
  PROCEDURE stop_run(p_run_id IN NUMBER) IS
  BEGIN
    check_access('ADMIN,ANALYST');
    UPDATE run SET ended_at = SYSTIMESTAMP WHERE run_id = p_run_id;
    COMMIT;
    tm_log('TM_RUN','Run '||p_run_id||' ended','INFO');
  END stop_run;

  -- Hard stop: immediately fail remaining QUEUED rows, then end the run
  PROCEDURE force_stop_run(p_run_id IN NUMBER) IS
  BEGIN
    check_access('ADMIN,ANALYST');
    UPDATE request_queue
    SET    status = 'FAILED'
    WHERE  run_id = p_run_id AND status IN ('QUEUED','RUNNING');
    UPDATE run SET ended_at = SYSTIMESTAMP WHERE run_id = p_run_id AND ended_at IS NULL;
    COMMIT;
    tm_log('TM_RUN','Run '||p_run_id||' force stopped','INFO');
  END force_stop_run;

  -- -------------------------------------------------------------------------
  -- replay_loop: submit log lines from the chosen window at scaled speed
  -- -------------------------------------------------------------------------
  PROCEDURE replay_loop(p_run_id IN NUMBER) IS
    v_run       run%ROWTYPE;
    v_wall_start TIMESTAMP := SYSTIMESTAMP;
    v_log_start  TIMESTAMP;
    v_elapsed_log INTERVAL DAY TO SECOND;
    v_elapsed_wall INTERVAL DAY TO SECOND;
    v_wait_sec   NUMBER;
    v_ended      TIMESTAMP;

    CURSOR c_log IS
      SELECT log_id, req_ts
      FROM   request_log
      WHERE  req_ts BETWEEN v_run.window_from AND v_run.window_to
      ORDER  BY req_ts;
  BEGIN
    SELECT * INTO v_run FROM run WHERE run_id = p_run_id;
    v_log_start := v_run.window_from;

    FOR r IN c_log LOOP
      -- Check if run has been stopped
      SELECT ended_at INTO v_ended FROM run WHERE run_id = p_run_id;
      EXIT WHEN v_ended IS NOT NULL;

      -- Pace the replay to match real-time scaled by p_speed
      v_elapsed_log  := r.req_ts - v_log_start;
      v_elapsed_wall := SYSTIMESTAMP - v_wall_start;
      v_wait_sec := (EXTRACT(DAY FROM v_elapsed_log) * 86400
                     + EXTRACT(HOUR   FROM v_elapsed_log) * 3600
                     + EXTRACT(MINUTE FROM v_elapsed_log) * 60
                     + EXTRACT(SECOND FROM v_elapsed_log))
                     / v_run.speed
                   - (EXTRACT(DAY FROM v_elapsed_wall) * 86400
                      + EXTRACT(HOUR   FROM v_elapsed_wall) * 3600
                      + EXTRACT(MINUTE FROM v_elapsed_wall) * 60
                      + EXTRACT(SECOND FROM v_elapsed_wall));

      IF v_wait_sec > 0.1 THEN
        DBMS_LOCK.SLEEP(LEAST(v_wait_sec, 10));
      END IF;

      tm_router.submit_request(p_run_id, r.log_id);
    END LOOP;

    stop_run(p_run_id);
  END replay_loop;

  -- -------------------------------------------------------------------------
  -- bench_tiers: measure active-only vs full-table query times
  -- -------------------------------------------------------------------------
  PROCEDURE bench_tiers IS
    v_start  TIMESTAMP;
    v_ms_active NUMBER;
    v_ms_all    NUMBER;
    v_dummy  NUMBER;
    v_from   DATE := ADD_MONTHS(TRUNC(SYSDATE,'MM'), -1);
    v_to     DATE := TRUNC(SYSDATE,'MM');
  BEGIN
    check_access('ADMIN,ANALYST');
    DBMS_OUTPUT.PUT_LINE('=== Tier Benchmark ===');
    DBMS_OUTPUT.PUT_LINE(RPAD('Query Type',20) || RPAD('Active (ms)',15) || 'All-tiers (ms)');

    -- Run each query type 20 times and average
    FOR qt IN (SELECT code, sql_template FROM request_type_cfg) LOOP
      v_ms_active := 0; v_ms_all := 0;
      FOR i IN 1..20 LOOP
        v_start := SYSTIMESTAMP;
        EXECUTE IMMEDIATE REPLACE(qt.sql_template, '{SRC}','trips_active')
        INTO v_dummy USING v_from, v_to;
        v_ms_active := v_ms_active +
          EXTRACT(SECOND FROM (SYSTIMESTAMP - v_start)) * 1000;

        v_start := SYSTIMESTAMP;
        EXECUTE IMMEDIATE REPLACE(qt.sql_template, '{SRC}','v_trips_all')
        INTO v_dummy USING v_from, v_to;
        v_ms_all := v_ms_all +
          EXTRACT(SECOND FROM (SYSTIMESTAMP - v_start)) * 1000;
      END LOOP;
      DBMS_OUTPUT.PUT_LINE(
        RPAD(qt.code,20) ||
        RPAD(ROUND(v_ms_active/20,1)||' ms',15) ||
        ROUND(v_ms_all/20,1)||' ms'
      );
    END LOOP;
  END bench_tiers;

  -- -------------------------------------------------------------------------
  -- print_report: formatted run summary to DBMS_OUTPUT
  -- -------------------------------------------------------------------------
  PROCEDURE print_report(p_run_id IN NUMBER) IS
    v_run run%ROWTYPE;
  BEGIN
    check_access('ADMIN,ANALYST,VIEWER');
    SELECT * INTO v_run FROM run WHERE run_id = p_run_id;

    DBMS_OUTPUT.PUT_LINE('================================================');
    DBMS_OUTPUT.PUT_LINE('RUN ' || p_run_id || '  |  '
      || v_run.routing_mode || ' / ' || v_run.scaling_mode
      || '  |  speed=' || v_run.speed || 'x');
    DBMS_OUTPUT.PUT_LINE('Window: '||v_run.window_from||' -> '||v_run.window_to);
    DBMS_OUTPUT.PUT_LINE('------------------------------------------------');

    -- Latency summary
    FOR r IN (SELECT * FROM v_report_latency WHERE run_id = p_run_id) LOOP
      DBMS_OUTPUT.PUT_LINE('Total requests : ' || r.total_req);
      DBMS_OUTPUT.PUT_LINE('p50 latency    : ' || ROUND(r.p50_ms,1) || ' ms');
      DBMS_OUTPUT.PUT_LINE('p95 latency    : ' || ROUND(r.p95_ms,1) || ' ms');
      DBMS_OUTPUT.PUT_LINE('Over 500 ms    : ' || r.over_500ms);
    END LOOP;

    -- Lost requests
    DECLARE v_lost NUMBER;
    BEGIN
      SELECT COUNT(*) INTO v_lost
      FROM   request_queue
      WHERE  run_id = p_run_id AND status NOT IN ('DONE','FAILED');
      DBMS_OUTPUT.PUT_LINE('Lost/pending   : ' || v_lost);
    END;

    -- Replica load distribution
    DBMS_OUTPUT.PUT_LINE('---- Replica load ----');
    FOR r IN (SELECT * FROM v_report_replica_load WHERE run_id = p_run_id) LOOP
      DBMS_OUTPUT.PUT_LINE(
        RPAD(r.pdb_name,15) || LPAD(r.total_requests,8) || ' req  '
        || ROUND(r.avg_service_ms,1) || ' ms avg');
    END LOOP;

    -- Scaling decisions
    DBMS_OUTPUT.PUT_LINE('---- Scaling decisions ----');
    FOR d IN (SELECT decided_at, current_replicas, desired_replicas, reason
              FROM   scaling_decision WHERE run_id = p_run_id ORDER BY decided_at) LOOP
      DBMS_OUTPUT.PUT_LINE(
        TO_CHAR(d.decided_at,'HH24:MI:SS') || '  ' ||
        d.current_replicas || '->' || d.desired_replicas || '  ' || d.reason);
    END LOOP;

    -- Model evaluation
    DBMS_OUTPUT.PUT_LINE('---- Model evaluation ----');
    FOR e IN (SELECT algorithm, mae, rmse FROM model_eval ORDER BY mae) LOOP
      DBMS_OUTPUT.PUT_LINE(
        RPAD(e.algorithm,20) || 'MAE=' || ROUND(e.mae,3)
        || '  RMSE=' || ROUND(e.rmse,3));
    END LOOP;

    DBMS_OUTPUT.PUT_LINE('================================================');
  END print_report;

  -- -------------------------------------------------------------------------
  -- ask_system: natural-language query answered by Ollama using DB views
  -- -------------------------------------------------------------------------
  PROCEDURE ask_system(p_question IN VARCHAR2) IS
    v_url     VARCHAR2(500);
    v_model   VARCHAR2(100);
    v_ctx     VARCHAR2(4000);
    v_payload VARCHAR2(8000);
    v_req     UTL_HTTP.REQ;
    v_resp    UTL_HTTP.RESP;
    v_buf     VARCHAR2(32767);
    v_answer  CLOB := EMPTY_CLOB();
    v_line    VARCHAR2(32767);
    v_tmp     VARCHAR2(32767);

    FUNCTION esc(p VARCHAR2) RETURN VARCHAR2 IS
    BEGIN RETURN REPLACE(REPLACE(p,'\','\\'),'"','\"'); END;
  BEGIN
    check_access('ADMIN,ANALYST,VIEWER');

    v_url   := tm_param_str('OLLAMA_URL');
    v_model := tm_param_str('OLLAMA_MODEL');

    -- Build data context from summary view
    FOR s IN (SELECT * FROM v_ai_summary) LOOP
      v_ctx :=
        'Database stats as of now: '
        || 'active_trips='    || NVL(TO_CHAR(s.active_trips),'?')
        || ', archive_trips='  || NVL(TO_CHAR(s.archive_trips),'?')
        || ', active_replicas='|| NVL(TO_CHAR(s.active_replicas),'?')
        || ', avg_fare=$'      || NVL(ROUND(s.avg_fare,2),'?')
        || ', total_revenue=$' || NVL(ROUND(s.total_revenue,2),'?')
        || ', zone_count='     || NVL(TO_CHAR(s.zone_count),'?')
        || ', avg_latency_1h=' || NVL(ROUND(s.avg_latency_1h_ms,1),'?') || 'ms';
    END LOOP;

    -- Top 5 zones by trips
    v_ctx := v_ctx || '. Top pickup zones: ';
    FOR z IN (SELECT zone_name, trip_count FROM (
                SELECT zone_name, trip_count FROM v_zone_stats
                WHERE trip_count > 0 ORDER BY trip_count DESC)
              WHERE ROWNUM <= 5) LOOP
      v_ctx := v_ctx || z.zone_name || '(' || z.trip_count || ') ';
    END LOOP;

    v_payload :=
      '{"model":"' || esc(v_model) || '",'
      || '"prompt":"Context: ' || esc(v_ctx)
      || '. User question: ' || esc(SUBSTR(p_question,1,1000))
      || '. Answer using only the provided data. Do not invent numbers.",'
      || '"stream":false}';

    UTL_HTTP.SET_TRANSFER_TIMEOUT(60);
    v_req := UTL_HTTP.BEGIN_REQUEST(v_url, 'POST', 'HTTP/1.1');
    UTL_HTTP.SET_HEADER(v_req, 'Content-Type', 'application/json');
    UTL_HTTP.SET_HEADER(v_req, 'Content-Length', LENGTH(v_payload));
    UTL_HTTP.WRITE_TEXT(v_req, v_payload);
    v_resp := UTL_HTTP.GET_RESPONSE(v_req);

    BEGIN
      LOOP
        UTL_HTTP.READ_LINE(v_resp, v_buf, FALSE);
        v_answer := v_answer || v_buf;
      END LOOP;
    EXCEPTION WHEN UTL_HTTP.END_OF_BODY THEN NULL;
    END;
    UTL_HTTP.END_RESPONSE(v_resp);

    -- Extract "response" field from JSON (simple parse; no JSON_TABLE needed)
    v_tmp := REGEXP_SUBSTR(v_answer,'"response"\s*:\s*"(.*?)"(?=\s*,|\s*})',1,1,'n',1);

    DBMS_OUTPUT.PUT_LINE('=== AI Answer ===');
    DBMS_OUTPUT.PUT_LINE(NVL(v_tmp, TO_CHAR(v_answer)));
  EXCEPTION
    WHEN OTHERS THEN
      DBMS_OUTPUT.PUT_LINE('AI unavailable: ' || SQLERRM);
      tm_log('TM_RUN','ask_system error: '||SQLERRM,'WARN');
  END ask_system;

END tm_run;
/
