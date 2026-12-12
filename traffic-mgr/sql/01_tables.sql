-- =============================================================================
-- 01_tables.sql
-- Connect as TM to TM_PRIMARY: localhost:1521/TM_PRIMARY
-- Creates all tables, external tables, views, and indexes
-- =============================================================================

-- ============================================================
-- DATA TABLES
-- ============================================================

CREATE TABLE request_log (
  log_id   NUMBER        GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  host     VARCHAR2(255) NOT NULL,
  req_ts   TIMESTAMP     NOT NULL,
  method   VARCHAR2(10),
  url      VARCHAR2(1000),
  status   NUMBER(3),
  bytes    NUMBER        DEFAULT 0
);
CREATE INDEX idx_rl_ts ON request_log(req_ts);

CREATE TABLE taxi_zone (
  zone_id   NUMBER(4)    PRIMARY KEY,
  borough   VARCHAR2(50) NOT NULL,
  zone_name VARCHAR2(100) NOT NULL
);

CREATE TABLE trips_active (
  trip_id      NUMBER       GENERATED ALWAYS AS IDENTITY,
  pickup_ts    TIMESTAMP    NOT NULL,
  dropoff_ts   TIMESTAMP    NOT NULL,
  passengers   NUMBER(2),
  distance     NUMBER(8,2),
  pu_zone      NUMBER(4)    REFERENCES taxi_zone(zone_id),
  do_zone      NUMBER(4)    REFERENCES taxi_zone(zone_id),
  payment_type NUMBER(1),
  fare         NUMBER(8,2),
  tip          NUMBER(8,2),
  total        NUMBER(8,2),
  CONSTRAINT pk_trips_active PRIMARY KEY (trip_id, pickup_ts),
  CONSTRAINT chk_ta_fare   CHECK (fare  >= 0),
  CONSTRAINT chk_ta_total  CHECK (total >= 0)
)
PARTITION BY RANGE (pickup_ts)
INTERVAL (NUMTOYMINTERVAL(1,'MONTH'))
(PARTITION p_start VALUES LESS THAN (TIMESTAMP '2025-11-01 00:00:00'));

CREATE INDEX idx_ta_pickup ON trips_active(pickup_ts)         LOCAL;
CREATE INDEX idx_ta_zone   ON trips_active(pu_zone,pickup_ts) LOCAL;

CREATE TABLE trips_archive (
  trip_id      NUMBER       NOT NULL,
  pickup_ts    TIMESTAMP    NOT NULL,
  dropoff_ts   TIMESTAMP    NOT NULL,
  passengers   NUMBER(2),
  distance     NUMBER(8,2),
  pu_zone      NUMBER(4),
  do_zone      NUMBER(4),
  payment_type NUMBER(1),
  fare         NUMBER(8,2),
  tip          NUMBER(8,2),
  total        NUMBER(8,2),
  CONSTRAINT pk_trips_archive PRIMARY KEY (trip_id, pickup_ts)
)
PARTITION BY RANGE (pickup_ts) (
  PARTITION p_2024 VALUES LESS THAN (TIMESTAMP '2025-01-01 00:00:00'),
  PARTITION p_2025 VALUES LESS THAN (TIMESTAMP '2026-01-01 00:00:00'),
  PARTITION p_max  VALUES LESS THAN (MAXVALUE)
);
CREATE INDEX idx_ar_pickup ON trips_archive(pickup_ts)         LOCAL;
CREATE INDEX idx_ar_zone   ON trips_archive(pu_zone,pickup_ts) LOCAL;

CREATE TABLE trips_stage (           -- swap table for partition exchange
  trip_id      NUMBER,
  pickup_ts    TIMESTAMP,
  dropoff_ts   TIMESTAMP,
  passengers   NUMBER(2),
  distance     NUMBER(8,2),
  pu_zone      NUMBER(4),
  do_zone      NUMBER(4),
  payment_type NUMBER(1),
  fare         NUMBER(8,2),
  tip          NUMBER(8,2),
  total        NUMBER(8,2)
);

CREATE TABLE traffic_5min (
  bucket_ts  TIMESTAMP  PRIMARY KEY,
  req_count  NUMBER     DEFAULT 0,
  err_count  NUMBER     DEFAULT 0,
  bytes      NUMBER     DEFAULT 0,
  is_gap     NUMBER(1)  DEFAULT 0 CHECK (is_gap IN (0,1))
);

-- ============================================================
-- CONTROL TABLES
-- ============================================================

CREATE TABLE config (
  name        VARCHAR2(50)   PRIMARY KEY,
  num_value   NUMBER,
  str_value   VARCHAR2(500),
  description VARCHAR2(500)
);

CREATE TABLE request_type_cfg (
  code          VARCHAR2(20)   PRIMARY KEY,
  url_pattern   VARCHAR2(200)  NOT NULL,
  sql_template  VARCHAR2(1000) NOT NULL,
  default_tier  VARCHAR2(10)   DEFAULT 'ACTIVE'
                               CHECK (default_tier IN ('ACTIVE','ARCHIVE','BOTH'))
);

CREATE TABLE app_user (
  user_id    NUMBER        GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  username   VARCHAR2(50)  NOT NULL UNIQUE,
  role_name  VARCHAR2(10)  NOT NULL CHECK (role_name IN ('ADMIN','ANALYST','VIEWER')),
  is_active  NUMBER(1)     DEFAULT 1 CHECK (is_active IN (0,1)),
  created_at TIMESTAMP     DEFAULT SYSTIMESTAMP
);

CREATE TABLE replica (
  replica_id     NUMBER        GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  pdb_name       VARCHAR2(30)  NOT NULL UNIQUE,
  db_link        VARCHAR2(50)  NOT NULL UNIQUE,
  status         VARCHAR2(15)  DEFAULT 'REMOVED'
                               CHECK (status IN ('PROVISIONING','ACTIVE',
                                                 'DOWN','DRAINING','REMOVED')),
  workers        NUMBER(2)     DEFAULT 2,
  created_at     TIMESTAMP     DEFAULT SYSTIMESTAMP,
  last_heartbeat TIMESTAMP,
  down_since     TIMESTAMP
);

CREATE TABLE run (
  run_id       NUMBER        GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  routing_mode VARCHAR2(15)  NOT NULL CHECK (routing_mode IN ('ROUND_ROBIN','LEAST_LOADED')),
  scaling_mode VARCHAR2(10)  NOT NULL CHECK (scaling_mode IN ('STATIC','REACTIVE','AI')),
  speed        NUMBER(4,1)   DEFAULT 10,
  window_from  TIMESTAMP     NOT NULL,
  window_to    TIMESTAMP     NOT NULL,
  started_at   TIMESTAMP     DEFAULT SYSTIMESTAMP,
  ended_at     TIMESTAMP
);

CREATE TABLE request_queue (
  req_id     NUMBER        GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  run_id     NUMBER        NOT NULL REFERENCES run(run_id),
  log_id     NUMBER        NOT NULL REFERENCES request_log(log_id),
  arrived_at TIMESTAMP     DEFAULT SYSTIMESTAMP,
  query_type VARCHAR2(20)  REFERENCES request_type_cfg(code),
  date_from  DATE,
  date_to    DATE,
  tier       VARCHAR2(10),
  replica_id NUMBER        REFERENCES replica(replica_id),
  status     VARCHAR2(10)  DEFAULT 'QUEUED'
                           CHECK (status IN ('QUEUED','RUNNING','DONE','FAILED')),
  started_at TIMESTAMP,
  finished_at TIMESTAMP,
  wait_ms    NUMBER,
  service_ms NUMBER,
  retries    NUMBER        DEFAULT 0,
  result_val NUMBER
);
CREATE INDEX idx_rq_replica_status ON request_queue(replica_id, status);
CREATE INDEX idx_rq_run_status     ON request_queue(run_id, status);
CREATE INDEX idx_rq_status         ON request_queue(status);

CREATE TABLE scaling_decision (
  decision_id      NUMBER        GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  run_id           NUMBER        REFERENCES run(run_id),
  decided_at       TIMESTAMP     DEFAULT SYSTIMESTAMP,
  observed_rpm     NUMBER(10,2),
  predicted_rpm    NUMBER(10,2),
  current_replicas NUMBER(2),
  desired_replicas NUMBER(2),
  scaling_mode     VARCHAR2(10),
  reason           VARCHAR2(500)
);

-- ============================================================
-- AUDIT TABLES
-- ============================================================

CREATE TABLE replica_event (
  event_id   NUMBER        GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  replica_id NUMBER        NOT NULL,
  old_status VARCHAR2(15),
  new_status VARCHAR2(15),
  changed_at TIMESTAMP     DEFAULT SYSTIMESTAMP,
  changed_by VARCHAR2(50)  DEFAULT SYS_CONTEXT('USERENV','SESSION_USER')
);

CREATE TABLE config_history (
  hist_id    NUMBER        GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  name       VARCHAR2(50)  NOT NULL,
  old_num    NUMBER,
  new_num    NUMBER,
  old_str    VARCHAR2(500),
  new_str    VARCHAR2(500),
  changed_at TIMESTAMP     DEFAULT SYSTIMESTAMP,
  changed_by VARCHAR2(50)  DEFAULT SYS_CONTEXT('USERENV','SESSION_USER')
);

CREATE TABLE model_eval (
  eval_id    NUMBER        GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  algorithm  VARCHAR2(50)  NOT NULL,
  mae        NUMBER(10,4),
  rmse       NUMBER(10,4),
  train_from DATE,
  train_to   DATE,
  test_from  DATE,
  test_to    DATE,
  eval_at    TIMESTAMP     DEFAULT SYSTIMESTAMP
);

CREATE TABLE event_log (
  log_id    NUMBER        GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  source    VARCHAR2(100),
  message   VARCHAR2(2000),
  log_level VARCHAR2(10)  DEFAULT 'INFO',
  logged_at TIMESTAMP     DEFAULT SYSTIMESTAMP
);

CREATE TABLE load_rejection (
  rej_id     NUMBER        GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  source_tbl VARCHAR2(30)  NOT NULL,
  raw_data   VARCHAR2(2000),
  reason     VARCHAR2(500),
  rejected_at TIMESTAMP    DEFAULT SYSTIMESTAMP
);

-- ============================================================
-- EXTERNAL TABLES (CSV staging)
-- ============================================================

CREATE TABLE ext_requests (
  host       VARCHAR2(255),
  req_ts     VARCHAR2(30),
  method     VARCHAR2(10),
  url        VARCHAR2(1000),
  status     VARCHAR2(5),
  resp_bytes VARCHAR2(15)
)
ORGANIZATION EXTERNAL (
  TYPE ORACLE_LOADER DEFAULT DIRECTORY TM_DATA_DIR
  ACCESS PARAMETERS (
    RECORDS DELIMITED BY NEWLINE SKIP 1
    FIELDS TERMINATED BY ',' OPTIONALLY ENCLOSED BY '"'
    MISSING FIELD VALUES ARE NULL
    (host, req_ts, method, url, status, resp_bytes)
  )
  LOCATION ('requests.csv')
) REJECT LIMIT UNLIMITED;

CREATE TABLE ext_zones (
  zone_id   VARCHAR2(10),
  borough   VARCHAR2(50),
  zone_name VARCHAR2(100)
)
ORGANIZATION EXTERNAL (
  TYPE ORACLE_LOADER DEFAULT DIRECTORY TM_DATA_DIR
  ACCESS PARAMETERS (
    RECORDS DELIMITED BY NEWLINE SKIP 1
    FIELDS TERMINATED BY ',' OPTIONALLY ENCLOSED BY '"'
    MISSING FIELD VALUES ARE NULL
    (zone_id, borough, zone_name)
  )
  LOCATION ('zones.csv')
) REJECT LIMIT UNLIMITED;

CREATE TABLE ext_trips (
  pickup_ts    VARCHAR2(30),
  dropoff_ts   VARCHAR2(30),
  passengers   VARCHAR2(5),
  distance     VARCHAR2(15),
  pu_zone      VARCHAR2(10),
  do_zone      VARCHAR2(10),
  payment_type VARCHAR2(5),
  fare         VARCHAR2(15),
  tip          VARCHAR2(15),
  total        VARCHAR2(15)
)
ORGANIZATION EXTERNAL (
  TYPE ORACLE_LOADER DEFAULT DIRECTORY TM_DATA_DIR
  ACCESS PARAMETERS (
    RECORDS DELIMITED BY NEWLINE SKIP 1
    FIELDS TERMINATED BY ',' OPTIONALLY ENCLOSED BY '"'
    MISSING FIELD VALUES ARE NULL
    (pickup_ts, dropoff_ts, passengers, distance,
     pu_zone, do_zone, payment_type, fare, tip, total)
  )
  LOCATION ('trips.csv')
) REJECT LIMIT UNLIMITED;

-- ============================================================
-- DB LINKS (one per replica slot; fail gracefully when PDB absent)
-- ============================================================

CREATE DATABASE LINK tm_rep1_link
  CONNECT TO TM IDENTIFIED BY "ChangeMe_123"
  USING '(DESCRIPTION=(ADDRESS=(PROTOCOL=TCP)(HOST=localhost)(PORT=1521))(CONNECT_DATA=(SERVICE_NAME=TM_REP1)))';

CREATE DATABASE LINK tm_rep2_link
  CONNECT TO TM IDENTIFIED BY "ChangeMe_123"
  USING '(DESCRIPTION=(ADDRESS=(PROTOCOL=TCP)(HOST=localhost)(PORT=1521))(CONNECT_DATA=(SERVICE_NAME=TM_REP2)))';

CREATE DATABASE LINK tm_rep3_link
  CONNECT TO TM IDENTIFIED BY "ChangeMe_123"
  USING '(DESCRIPTION=(ADDRESS=(PROTOCOL=TCP)(HOST=localhost)(PORT=1521))(CONNECT_DATA=(SERVICE_NAME=TM_REP3)))';

CREATE DATABASE LINK tm_rep4_link
  CONNECT TO TM IDENTIFIED BY "ChangeMe_123"
  USING '(DESCRIPTION=(ADDRESS=(PROTOCOL=TCP)(HOST=localhost)(PORT=1521))(CONNECT_DATA=(SERVICE_NAME=TM_REP4)))';

-- ============================================================
-- VIEWS
-- ============================================================

CREATE OR REPLACE VIEW v_trips_all AS
  SELECT trip_id, pickup_ts, dropoff_ts, passengers, distance,
         pu_zone, do_zone, payment_type, fare, tip, total, 'ACTIVE' AS tier
  FROM   trips_active
  UNION ALL
  SELECT trip_id, pickup_ts, dropoff_ts, passengers, distance,
         pu_zone, do_zone, payment_type, fare, tip, total, 'ARCHIVE' AS tier
  FROM   trips_archive;

CREATE OR REPLACE VIEW v_load_features AS
  SELECT
    bucket_ts,
    EXTRACT(HOUR FROM bucket_ts)                              AS hour_of_day,
    MOD(TO_NUMBER(TO_CHAR(CAST(bucket_ts AS DATE),'J')), 7)  AS day_of_week,
    CASE WHEN TO_CHAR(CAST(bucket_ts AS DATE),'DY',
              'NLS_DATE_LANGUAGE=ENGLISH') IN ('SAT','SUN')
         THEN 1 ELSE 0 END                                    AS is_weekend,
    LAG(req_count,1,0) OVER (ORDER BY bucket_ts)             AS lag_1,
    LAG(req_count,2,0) OVER (ORDER BY bucket_ts)             AS lag_2,
    LAG(req_count,3,0) OVER (ORDER BY bucket_ts)             AS lag_3,
    AVG(req_count) OVER (ORDER BY bucket_ts
      ROWS BETWEEN 11 PRECEDING AND CURRENT ROW)             AS avg_last_hour,
    LAG(req_count,288,0) OVER (ORDER BY bucket_ts)           AS same_time_yesterday,
    is_gap,
    LEAD(req_count,3,NULL) OVER (ORDER BY bucket_ts) / 5.0   AS target_rpm
  FROM   traffic_5min;

CREATE OR REPLACE VIEW v_report_latency AS
  SELECT r.run_id, r.routing_mode, r.scaling_mode,
         PERCENTILE_CONT(0.50) WITHIN GROUP
           (ORDER BY rq.wait_ms + rq.service_ms) AS p50_ms,
         PERCENTILE_CONT(0.95) WITHIN GROUP
           (ORDER BY rq.wait_ms + rq.service_ms) AS p95_ms,
         COUNT(CASE WHEN rq.wait_ms + rq.service_ms > 500 THEN 1 END) AS over_500ms,
         COUNT(*) AS total_req
  FROM   run r JOIN request_queue rq ON rq.run_id = r.run_id
  WHERE  rq.status = 'DONE'
  GROUP  BY r.run_id, r.routing_mode, r.scaling_mode;

CREATE OR REPLACE VIEW v_report_replica_load AS
  SELECT rq.run_id, rq.replica_id, rep.pdb_name,
         COUNT(*)           AS total_requests,
         AVG(rq.service_ms) AS avg_service_ms
  FROM   request_queue rq JOIN replica rep ON rep.replica_id = rq.replica_id
  WHERE  rq.status = 'DONE'
  GROUP  BY rq.run_id, rq.replica_id, rep.pdb_name;

CREATE OR REPLACE VIEW v_report_forecast AS
  SELECT sd.run_id, sd.decided_at, sd.observed_rpm,
         sd.predicted_rpm, sd.current_replicas, sd.desired_replicas, sd.reason
  FROM   scaling_decision sd;

CREATE OR REPLACE VIEW v_zone_stats AS
  SELECT z.zone_id, z.zone_name, z.borough,
         COUNT(t.trip_id)   AS trip_count,
         AVG(t.fare)        AS avg_fare,
         AVG(t.distance)    AS avg_distance,
         SUM(t.total)       AS total_revenue
  FROM   taxi_zone z
         LEFT JOIN trips_active t ON t.pu_zone = z.zone_id
  GROUP  BY z.zone_id, z.zone_name, z.borough;

CREATE OR REPLACE VIEW v_ai_summary AS
  SELECT
    (SELECT COUNT(*) FROM trips_active)                              AS active_trips,
    (SELECT COUNT(*) FROM trips_archive)                             AS archive_trips,
    (SELECT COUNT(*) FROM replica WHERE status = 'ACTIVE')           AS active_replicas,
    (SELECT ROUND(AVG(wait_ms + service_ms),1)
       FROM request_queue
      WHERE status = 'DONE'
        AND arrived_at > SYSTIMESTAMP - INTERVAL '1' HOUR)          AS avg_latency_1h_ms,
    (SELECT AVG(fare)   FROM trips_active)                           AS avg_fare,
    (SELECT SUM(total)  FROM trips_active)                           AS total_revenue,
    (SELECT COUNT(*)    FROM taxi_zone)                              AS zone_count
  FROM DUAL;
