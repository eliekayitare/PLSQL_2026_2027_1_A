-- =============================================================================
-- 10_tm_data.sql  --  Connect as TM to TM_PRIMARY
-- TM_DATA package: data loading, cleaning, bucketing, archiving
-- =============================================================================

CREATE OR REPLACE PACKAGE tm_data IS
  PROCEDURE load_all;
  PROCEDURE build_traffic_buckets;
  PROCEDURE archive_old_months;
  FUNCTION  tier_for_range(p_from DATE, p_to DATE) RETURN VARCHAR2;
  PROCEDURE map_request(p_log_id NUMBER,
                        o_type OUT VARCHAR2,
                        o_from OUT DATE,
                        o_to   OUT DATE);
END tm_data;
/

CREATE OR REPLACE PACKAGE BODY tm_data IS

  -- Custom exceptions
  e_no_data EXCEPTION;
  PRAGMA EXCEPTION_INIT(e_no_data, -20010);

  -- -------------------------------------------------------------------------
  -- load_all: external tables -> real tables (BULK COLLECT + FORALL)
  -- -------------------------------------------------------------------------
  PROCEDURE load_all IS
    -- zones
    TYPE t_zone_id IS TABLE OF taxi_zone.zone_id%TYPE;
    TYPE t_borough IS TABLE OF taxi_zone.borough%TYPE;
    TYPE t_zname   IS TABLE OF taxi_zone.zone_name%TYPE;
    v_zids t_zone_id; v_bors t_borough; v_znms t_zname;

    -- requests
    TYPE t_host    IS TABLE OF request_log.host%TYPE;
    TYPE t_ts      IS TABLE OF request_log.req_ts%TYPE;
    TYPE t_method  IS TABLE OF request_log.method%TYPE;
    TYPE t_url     IS TABLE OF request_log.url%TYPE;
    TYPE t_status  IS TABLE OF request_log.status%TYPE;
    TYPE t_bytes   IS TABLE OF request_log.bytes%TYPE;
    v_hosts t_host; v_tss t_ts; v_methods t_method;
    v_urls t_url; v_statuses t_status; v_bytess t_bytes;

    v_loaded   NUMBER := 0;
    v_rejected NUMBER := 0;

    PROCEDURE log_reject(p_src VARCHAR2, p_raw VARCHAR2, p_reason VARCHAR2) IS
      PRAGMA AUTONOMOUS_TRANSACTION;
    BEGIN
      INSERT INTO load_rejection(source_tbl, raw_data, reason)
      VALUES (p_src, SUBSTR(p_raw,1,2000), p_reason);
      COMMIT;
    END;
  BEGIN
    check_access('ADMIN');

    -- 1. Zones (small; bulk load entire table)
    EXECUTE IMMEDIATE 'TRUNCATE TABLE taxi_zone';
    SELECT TO_NUMBER(zone_id), borough, zone_name
    BULK COLLECT INTO v_zids, v_bors, v_znms
    FROM ext_zones WHERE zone_id IS NOT NULL AND REGEXP_LIKE(zone_id,'^\d+$');

    FORALL i IN 1..v_zids.COUNT
      INSERT INTO taxi_zone VALUES (v_zids(i), v_bors(i), v_znms(i));
    v_loaded := SQL%ROWCOUNT;
    tm_log('TM_DATA','Loaded '||v_loaded||' zones','INFO');
    COMMIT;

    -- 2. Request log (bulk with error skip)
    SELECT
      host,
      TO_TIMESTAMP(req_ts, 'YYYY-MM-DD HH24:MI:SS'),
      method,
      SUBSTR(url,1,1000),
      TO_NUMBER(status),
      NVL(TO_NUMBER(NULLIF(resp_bytes,'-')),0)
    BULK COLLECT INTO v_hosts, v_tss, v_methods, v_urls, v_statuses, v_bytess
    FROM ext_requests
    WHERE host IS NOT NULL AND req_ts IS NOT NULL;

    BEGIN
      FORALL i IN 1..v_hosts.COUNT SAVE EXCEPTIONS
        INSERT INTO request_log(host,req_ts,method,url,status,bytes)
        VALUES (v_hosts(i), v_tss(i), v_methods(i), v_urls(i), v_statuses(i), v_bytess(i));
    EXCEPTION
      WHEN OTHERS THEN
        v_rejected := SQL%BULK_EXCEPTIONS.COUNT;
        FOR j IN 1..SQL%BULK_EXCEPTIONS.COUNT LOOP
          log_reject('REQUEST_LOG',
            v_hosts(SQL%BULK_EXCEPTIONS(j).ERROR_INDEX),
            SQLERRM(SQL%BULK_EXCEPTIONS(j).ERROR_CODE));
        END LOOP;
    END;
    v_loaded := SQL%ROWCOUNT;
    tm_log('TM_DATA','Loaded '||v_loaded||' requests; rejected '||v_rejected,'INFO');
    COMMIT;

    -- 3. Trips (stream through cursor to handle type conversions safely)
    v_loaded   := 0;
    v_rejected := 0;
    FOR r IN (
      SELECT pickup_ts, dropoff_ts, passengers, distance,
             pu_zone, do_zone, payment_type, fare, tip, total
      FROM   ext_trips
      WHERE  pickup_ts IS NOT NULL AND total IS NOT NULL
    ) LOOP
      BEGIN
        INSERT INTO trips_active(
          pickup_ts, dropoff_ts, passengers, distance,
          pu_zone, do_zone, payment_type, fare, tip, total)
        VALUES (
          TO_TIMESTAMP(r.pickup_ts,  'YYYY-MM-DD HH24:MI:SS'),
          TO_TIMESTAMP(r.dropoff_ts, 'YYYY-MM-DD HH24:MI:SS'),
          TO_NUMBER(r.passengers),
          TO_NUMBER(r.distance),
          CASE WHEN REGEXP_LIKE(r.pu_zone,'^\d+$') THEN TO_NUMBER(r.pu_zone) END,
          CASE WHEN REGEXP_LIKE(r.do_zone,'^\d+$') THEN TO_NUMBER(r.do_zone) END,
          TO_NUMBER(r.payment_type),
          TO_NUMBER(r.fare),
          TO_NUMBER(r.tip),
          TO_NUMBER(r.total)
        );
        v_loaded := v_loaded + 1;
      EXCEPTION
        WHEN OTHERS THEN
          v_rejected := v_rejected + 1;
          log_reject('TRIPS_ACTIVE', r.pickup_ts||','||r.total, SQLERRM);
      END;
      IF MOD(v_loaded, 50000) = 0 THEN COMMIT; END IF;
    END LOOP;
    COMMIT;
    tm_log('TM_DATA','Loaded '||v_loaded||' trips; rejected '||v_rejected,'INFO');
  END load_all;

  -- -------------------------------------------------------------------------
  -- build_traffic_buckets: REQUEST_LOG -> TRAFFIC_5MIN
  -- -------------------------------------------------------------------------
  PROCEDURE build_traffic_buckets IS
    v_min_ts TIMESTAMP;
    v_max_ts TIMESTAMP;
    v_cur_ts TIMESTAMP;
    v_cnt    NUMBER;
    v_err    NUMBER;
    v_bytes  NUMBER;
    -- Hurricane Erin gap: 1995-08-01 14:52 to 1995-08-03 04:36
    c_gap_from CONSTANT TIMESTAMP := TIMESTAMP '1995-08-01 14:52:00';
    c_gap_to   CONSTANT TIMESTAMP := TIMESTAMP '1995-08-03 04:36:00';
  BEGIN
    check_access('ADMIN');
    EXECUTE IMMEDIATE 'TRUNCATE TABLE traffic_5min';

    SELECT MIN(req_ts), MAX(req_ts) INTO v_min_ts, v_max_ts FROM request_log;
    IF v_min_ts IS NULL THEN
      RAISE_APPLICATION_ERROR(-20010, 'No request log data loaded');
    END IF;

    -- Round down to nearest 5-minute boundary
    v_cur_ts := TRUNC(CAST(v_min_ts AS DATE),'HH24') +
                FLOOR(EXTRACT(MINUTE FROM v_min_ts)/5)*5/1440;

    WHILE v_cur_ts <= v_max_ts LOOP
      SELECT COUNT(*), SUM(CASE WHEN status >= 400 THEN 1 ELSE 0 END),
             NVL(SUM(bytes),0)
      INTO   v_cnt, v_err, v_bytes
      FROM   request_log
      WHERE  req_ts >= v_cur_ts
        AND  req_ts <  v_cur_ts + INTERVAL '5' MINUTE;

      INSERT INTO traffic_5min(bucket_ts, req_count, err_count, bytes, is_gap)
      VALUES (
        v_cur_ts, v_cnt, v_err, v_bytes,
        CASE WHEN v_cur_ts BETWEEN c_gap_from AND c_gap_to THEN 1 ELSE 0 END
      );

      v_cur_ts := v_cur_ts + INTERVAL '5' MINUTE;
      IF MOD(EXTRACT(MINUTE FROM v_cur_ts), 60) = 0 THEN COMMIT; END IF;
    END LOOP;
    COMMIT;
    tm_log('TM_DATA','Built traffic buckets','INFO');
  END build_traffic_buckets;

  -- -------------------------------------------------------------------------
  -- archive_old_months: moves old partitions from TRIPS_ACTIVE to TRIPS_ARCHIVE
  -- Keeps the last ACTIVE_MONTHS months in TRIPS_ACTIVE
  -- -------------------------------------------------------------------------
  PROCEDURE archive_old_months IS
    v_keep_from DATE;

    TYPE t_trip_rec IS RECORD (
      trip_id NUMBER, pickup_ts TIMESTAMP, dropoff_ts TIMESTAMP,
      passengers NUMBER, distance NUMBER, pu_zone NUMBER, do_zone NUMBER,
      payment_type NUMBER, fare NUMBER, tip NUMBER, total NUMBER
    );
    TYPE t_trips IS TABLE OF t_trip_rec;
    v_batch t_trips;

    CURSOR c_old IS
      SELECT trip_id, pickup_ts, dropoff_ts, passengers, distance,
             pu_zone, do_zone, payment_type, fare, tip, total
      FROM   trips_active
      WHERE  pickup_ts < CAST(v_keep_from AS TIMESTAMP);
  BEGIN
    check_access('ADMIN');
    v_keep_from := ADD_MONTHS(TRUNC(SYSDATE,'MM'), -TRUNC(tm_param('ACTIVE_MONTHS')));

    OPEN c_old;
    LOOP
      FETCH c_old BULK COLLECT INTO v_batch LIMIT 10000;
      EXIT WHEN v_batch.COUNT = 0;

      FORALL i IN 1..v_batch.COUNT
        INSERT INTO trips_archive(
          trip_id, pickup_ts, dropoff_ts, passengers, distance,
          pu_zone, do_zone, payment_type, fare, tip, total)
        VALUES (
          v_batch(i).trip_id,   v_batch(i).pickup_ts,  v_batch(i).dropoff_ts,
          v_batch(i).passengers, v_batch(i).distance,   v_batch(i).pu_zone,
          v_batch(i).do_zone,   v_batch(i).payment_type,v_batch(i).fare,
          v_batch(i).tip,       v_batch(i).total);

      FORALL i IN 1..v_batch.COUNT
        DELETE FROM trips_active
        WHERE  trip_id = v_batch(i).trip_id
          AND  pickup_ts = v_batch(i).pickup_ts;

      COMMIT;
    END LOOP;
    CLOSE c_old;
    tm_log('TM_DATA','Archived trips older than '||v_keep_from,'INFO');
  END archive_old_months;

  -- -------------------------------------------------------------------------
  -- tier_for_range: returns 'ACTIVE', 'ARCHIVE', or 'BOTH'
  -- -------------------------------------------------------------------------
  FUNCTION tier_for_range(p_from DATE, p_to DATE) RETURN VARCHAR2 IS
    v_active_from DATE;
  BEGIN
    v_active_from := ADD_MONTHS(TRUNC(SYSDATE,'MM'), -TRUNC(tm_param('ACTIVE_MONTHS')));
    IF p_from >= v_active_from               THEN RETURN 'ACTIVE';
    ELSIF p_to < v_active_from               THEN RETURN 'ARCHIVE';
    ELSE                                          RETURN 'BOTH';
    END IF;
  END tier_for_range;

  -- -------------------------------------------------------------------------
  -- map_request: maps a NASA log line to a query type and date range
  -- -------------------------------------------------------------------------
  PROCEDURE map_request(
    p_log_id NUMBER,
    o_type   OUT VARCHAR2,
    o_from   OUT DATE,
    o_to     OUT DATE
  ) IS
    v_url    request_log.url%TYPE;
    v_ts     TIMESTAMP;
    v_code   VARCHAR2(20) := 'HOUR_COUNT';
    v_tier   VARCHAR2(10);
    v_host_hash NUMBER;
  BEGIN
    SELECT url, req_ts INTO v_url, v_ts FROM request_log WHERE log_id = p_log_id;

    -- Match URL pattern to query type (first match wins)
    BEGIN
      EXECUTE IMMEDIATE
        'SELECT code, default_tier FROM '
        || '(SELECT code, default_tier FROM request_type_cfg '
        || 'WHERE REGEXP_LIKE(:1, url_pattern, ''i'') ORDER BY code) '
        || 'WHERE ROWNUM = 1'
      INTO v_code, v_tier USING v_url;
    EXCEPTION WHEN NO_DATA_FOUND THEN v_code := 'HOUR_COUNT'; v_tier := 'ACTIVE';
    END;

    -- Derive date range; use log_id mod 10 as lightweight host-hash approximation
    v_host_hash := MOD(p_log_id, 10);

    o_type := v_code;
    o_from := TRUNC(CAST(v_ts AS DATE), 'HH24');  -- this hour

    CASE v_code
      WHEN 'HOUR_COUNT'    THEN o_to := o_from + 1/24;
      WHEN 'DAY_BOROUGH'   THEN o_from := TRUNC(o_from); o_to := o_from + 1;
      WHEN 'WEEK_TOP_ZONES'THEN o_from := TRUNC(o_from,'IW'); o_to := o_from + 7;
      WHEN 'MONTH_SUMMARY' THEN
        -- 80% hit active months, 20% hit older months
        IF v_host_hash < 2 THEN
          o_from := ADD_MONTHS(TRUNC(SYSDATE,'MM'), -4);  -- older month
        ELSE
          o_from := TRUNC(SYSDATE,'MM');
        END IF;
        o_to := ADD_MONTHS(o_from, 1);
      ELSE o_to := o_from + 1/24;
    END CASE;
  END map_request;

END tm_data;
/
