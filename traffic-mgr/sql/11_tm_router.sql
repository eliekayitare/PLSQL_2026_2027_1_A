-- =============================================================================
-- 11_tm_router.sql  --  Connect as TM to TM_PRIMARY
-- TM_ROUTER package: replica selection, request submission, worker loop,
--                    health checking, and failover
-- =============================================================================

CREATE OR REPLACE PACKAGE tm_router IS
  FUNCTION  pick_replica(p_mode IN VARCHAR2) RETURN NUMBER;
  PROCEDURE submit_request(p_run_id IN NUMBER, p_log_id IN NUMBER);
  PROCEDURE execute_request(p_req_id IN NUMBER);
  PROCEDURE worker_loop(p_slot IN NUMBER);
  PROCEDURE health_check;
  PROCEDURE mark_replica(p_id IN NUMBER, p_status IN VARCHAR2);
END tm_router;
/

CREATE OR REPLACE PACKAGE BODY tm_router IS

  -- Package-level round-robin counter (persists for the session lifetime)
  g_rr_idx NUMBER := 0;

  -- Custom exceptions
  e_no_replica EXCEPTION;
  PRAGMA EXCEPTION_INIT(e_no_replica, -20003);

  -- -------------------------------------------------------------------------
  -- pick_replica: returns replica_id based on routing mode
  -- -------------------------------------------------------------------------
  FUNCTION pick_replica(p_mode IN VARCHAR2) RETURN NUMBER IS
    TYPE t_ids  IS TABLE OF replica.replica_id%TYPE;
    TYPE t_load IS TABLE OF NUMBER;
    v_ids  t_ids;
    v_best NUMBER;
    v_min  NUMBER := 999999;
    v_load NUMBER;
  BEGIN
    SELECT replica_id
    BULK COLLECT INTO v_ids
    FROM   replica
    WHERE  status = 'ACTIVE'
    ORDER  BY replica_id;

    IF v_ids.COUNT = 0 THEN
      RAISE_APPLICATION_ERROR(-20003, 'No ACTIVE replicas available');
    END IF;

    IF p_mode = 'ROUND_ROBIN' THEN
      g_rr_idx := MOD(g_rr_idx, v_ids.COUNT) + 1;
      RETURN v_ids(g_rr_idx);
    ELSE
      -- LEAST_LOADED: fewest QUEUED+RUNNING requests; ties broken by avg service time
      FOR i IN 1..v_ids.COUNT LOOP
        SELECT COUNT(*) INTO v_load
        FROM   request_queue
        WHERE  replica_id = v_ids(i) AND status IN ('QUEUED','RUNNING');

        IF v_load < v_min THEN
          v_min  := v_load;
          v_best := v_ids(i);
        END IF;
      END LOOP;
      RETURN v_best;
    END IF;
  END pick_replica;

  -- -------------------------------------------------------------------------
  -- submit_request: map a log line to a query and enqueue it
  -- -------------------------------------------------------------------------
  PROCEDURE submit_request(p_run_id IN NUMBER, p_log_id IN NUMBER) IS
    v_type VARCHAR2(20);
    v_from DATE;
    v_to   DATE;
    v_tier VARCHAR2(10);
    v_rep  NUMBER;
    v_mode VARCHAR2(15);
  BEGIN
    SELECT routing_mode INTO v_mode FROM run WHERE run_id = p_run_id;

    tm_data.map_request(p_log_id, v_type, v_from, v_to);
    v_tier := tm_data.tier_for_range(v_from, v_to);

    BEGIN
      v_rep := pick_replica(v_mode);
    EXCEPTION
      WHEN OTHERS THEN v_rep := NULL;  -- no replica yet; request stays QUEUED
    END;

    INSERT INTO request_queue(run_id, log_id, query_type, date_from, date_to,
                              tier, replica_id, status)
    VALUES (p_run_id, p_log_id, v_type, v_from, v_to, v_tier, v_rep, 'QUEUED');
    COMMIT;
  END submit_request;

  -- -------------------------------------------------------------------------
  -- execute_request: run a queued request on its assigned replica via DB link
  -- -------------------------------------------------------------------------
  PROCEDURE execute_request(p_req_id IN NUMBER) IS
    v_req  request_queue%ROWTYPE;
    v_qt   request_type_cfg%ROWTYPE;
    v_link VARCHAR2(50);
    v_src  VARCHAR2(200);
    v_sql  VARCHAR2(2000);
    v_res  NUMBER;
  BEGIN
    SELECT * INTO v_req FROM request_queue WHERE req_id = p_req_id;
    SELECT * INTO v_qt  FROM request_type_cfg    WHERE code = v_req.query_type;

    SELECT db_link INTO v_link FROM replica WHERE replica_id = v_req.replica_id;
    v_link := DBMS_ASSERT.SIMPLE_SQL_NAME(REPLACE(v_link,'_LINK',''));
    v_link := v_link || '_LINK';   -- restore suffix after validation

    v_src := CASE v_req.tier
               WHEN 'ACTIVE'  THEN 'trips_active@'  || v_link
               WHEN 'ARCHIVE' THEN 'trips_archive@' || v_link
               ELSE                'v_trips_all@'   || v_link
             END;

    v_sql := REPLACE(v_qt.sql_template, '{SRC}', v_src);

    UPDATE request_queue SET status = 'RUNNING' WHERE req_id = p_req_id;
    COMMIT;

    EXECUTE IMMEDIATE v_sql INTO v_res USING v_req.date_from, v_req.date_to;

    UPDATE request_queue
    SET    status = 'DONE', result_val = v_res, finished_at = SYSTIMESTAMP
    WHERE  req_id = p_req_id;
    COMMIT;
  EXCEPTION
    WHEN OTHERS THEN
      -- Put request back in queue on a different replica, mark this one DOWN
      UPDATE request_queue
      SET    status = 'QUEUED', replica_id = NULL, retries = retries + 1
      WHERE  req_id = p_req_id;
      COMMIT;
      IF v_req.replica_id IS NOT NULL THEN
        mark_replica(v_req.replica_id, 'DOWN');
      END IF;
      tm_log('TM_ROUTER', 'execute_request '||p_req_id||' failed: '||SQLERRM, 'WARN');
  END execute_request;

  -- -------------------------------------------------------------------------
  -- worker_loop: continuous loop body for each worker scheduler job
  -- p_slot identifies which replica slot this worker handles
  -- -------------------------------------------------------------------------
  PROCEDURE worker_loop(p_slot IN NUMBER) IS
    CURSOR c_work IS
      SELECT req_id FROM request_queue
      WHERE  status = 'QUEUED'
        AND  (replica_id IS NULL OR replica_id IN (
               SELECT replica_id FROM replica WHERE status = 'ACTIVE'))
      FOR UPDATE SKIP LOCKED;
    v_req_id request_queue.req_id%TYPE;
    v_rep_id NUMBER;
    v_mode   VARCHAR2(15);
    v_start  TIMESTAMP := SYSTIMESTAMP;
  BEGIN
    -- Drain the queue until empty (or ~50s), instead of one request per scheduler tick.
    -- The cursor is reopened each pass because COMMIT invalidates a FOR UPDATE cursor.
    LOOP
      EXIT WHEN SYSTIMESTAMP - v_start > INTERVAL '50' SECOND;
      OPEN c_work;
      FETCH c_work INTO v_req_id;
      IF c_work%NOTFOUND THEN
        CLOSE c_work;
        EXIT;
      END IF;
      BEGIN
        SELECT run.routing_mode INTO v_mode
        FROM   request_queue rq JOIN run ON run.run_id = rq.run_id
        WHERE  rq.req_id = v_req_id;

        v_rep_id := pick_replica(v_mode);
        UPDATE request_queue SET replica_id = v_rep_id WHERE req_id = v_req_id;
        COMMIT;
        CLOSE c_work;
        execute_request(v_req_id);
      EXCEPTION
        WHEN OTHERS THEN
          ROLLBACK;
          IF c_work%ISOPEN THEN CLOSE c_work; END IF;
          tm_log('TM_ROUTER','worker_loop slot '||p_slot||': '||SQLERRM,'WARN');
          EXIT;
      END;
    END LOOP;
  EXCEPTION
    WHEN OTHERS THEN
      IF c_work%ISOPEN THEN CLOSE c_work; END IF;
      tm_log('TM_ROUTER','worker_loop slot '||p_slot||' fatal: '||SQLERRM,'ERROR');
  END worker_loop;

  -- -------------------------------------------------------------------------
  -- health_check: ping each active replica's DB link; mark DOWN on failure
  -- -------------------------------------------------------------------------
  PROCEDURE health_check IS
    v_dummy NUMBER;
    v_sql   VARCHAR2(200);
  BEGIN
    FOR r IN (SELECT replica_id, db_link FROM replica WHERE status IN ('ACTIVE','DRAINING')) LOOP
      BEGIN
        v_sql := 'SELECT 1 FROM DUAL@' || r.db_link;
        EXECUTE IMMEDIATE v_sql INTO v_dummy;
        UPDATE replica SET last_heartbeat = SYSTIMESTAMP WHERE replica_id = r.replica_id;
        COMMIT;
      EXCEPTION
        WHEN OTHERS THEN
          mark_replica(r.replica_id, 'DOWN');
          tm_log('TM_ROUTER','Replica '||r.replica_id||' heartbeat failed; marked DOWN','WARN');
      END;
    END LOOP;
  END health_check;

  -- -------------------------------------------------------------------------
  -- mark_replica: change status and re-route queued requests on DOWN
  -- -------------------------------------------------------------------------
  PROCEDURE mark_replica(p_id IN NUMBER, p_status IN VARCHAR2) IS
    TYPE t_reqs IS TABLE OF request_queue.req_id%TYPE;
    v_reqs t_reqs;
  BEGIN
    UPDATE replica
    SET    status     = p_status,
           down_since = CASE WHEN p_status = 'DOWN' THEN SYSTIMESTAMP END
    WHERE  replica_id = p_id;
    COMMIT;

    -- Re-queue any QUEUED/RUNNING requests on a downed replica
    IF p_status = 'DOWN' THEN
      SELECT req_id BULK COLLECT INTO v_reqs
      FROM   request_queue
      WHERE  replica_id = p_id AND status IN ('QUEUED','RUNNING');

      FORALL i IN 1..v_reqs.COUNT
        UPDATE request_queue
        SET    status = 'QUEUED', replica_id = NULL, retries = retries + 1
        WHERE  req_id = v_reqs(i);
      COMMIT;
      tm_log('TM_ROUTER', v_reqs.COUNT||' requests re-queued from replica '||p_id,'INFO');
    END IF;
  END mark_replica;

END tm_router;
/
