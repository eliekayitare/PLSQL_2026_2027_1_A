-- =============================================================================
-- 02_config_seed.sql  --  Connect as TM to TM_PRIMARY
-- Seeds CONFIG, QUERY_TYPE, APP_USER, and REPLICA slot rows
-- =============================================================================

-- Configuration knobs
INSERT INTO config VALUES ('MIN_REPLICAS',        1,    NULL, 'Minimum replica count');
INSERT INTO config VALUES ('MAX_REPLICAS',        4,    NULL, 'Maximum replica count');
INSERT INTO config VALUES ('CAPACITY_RPM',        80,   NULL, 'Max req/min one replica handles at p95 <= 200 ms');
INSERT INTO config VALUES ('HEADROOM',            0.20, NULL, 'Safety margin added above AI forecast');
INSERT INTO config VALUES ('SCALE_DOWN_PATIENCE', 3,    NULL, 'Consecutive low-demand decisions before scale-down');
INSERT INTO config VALUES ('ACTIVE_MONTHS',       3,    NULL, 'Most-recent months kept in TRIPS_ACTIVE');
INSERT INTO config VALUES ('REPLAY_SPEED',        10,   NULL, 'Log replay speed multiplier (10 = 10x real time)');
INSERT INTO config VALUES ('STATIC_REPLICAS',     1,    NULL, 'Fixed replica count used by STATIC scaling mode');
INSERT INTO config VALUES ('CLONE_TIME_SEC',      120,  NULL, 'Measured seconds to clone one replica PDB');
INSERT INTO config VALUES ('OLLAMA_URL',          NULL, 'http://localhost:11434/api/generate', 'Ollama REST endpoint');
INSERT INTO config VALUES ('OLLAMA_MODEL',        NULL, 'llama3.2', 'Ollama model for natural-language queries');

-- Query type mappings (URL patterns mapped to data-tier queries)
INSERT INTO request_type_cfg VALUES (
  'HOUR_COUNT',
  '%(\.gif|\.jpg|\.xbm|\.png|\.ico|\.jpeg)%',
  'SELECT COUNT(*) FROM tm.{SRC} WHERE pickup_ts >= :d1 AND pickup_ts < :d2',
  'ACTIVE'
);
INSERT INTO request_type_cfg VALUES (
  'DAY_BOROUGH',
  '%/shuttle/%',
  'SELECT NVL(SUM(total),0) FROM tm.{SRC} WHERE pickup_ts >= :d1 AND pickup_ts < :d2',
  'ACTIVE'
);
INSERT INTO request_type_cfg VALUES (
  'WEEK_TOP_ZONES',
  '%(cgi-bin|search|query|htbin)%',
  'SELECT COUNT(*) FROM tm.{SRC} WHERE pickup_ts >= :d1 AND pickup_ts < :d2 AND pu_zone IS NOT NULL',
  'BOTH'
);
INSERT INTO request_type_cfg VALUES (
  'MONTH_SUMMARY',
  '%/history/%',
  'SELECT NVL(SUM(total),0) FROM tm.{SRC} WHERE pickup_ts >= :d1 AND pickup_ts < :d2',
  'ARCHIVE'
);

-- Application users (role-based access enforced in PL/SQL)
INSERT INTO app_user (username, role_name) VALUES ('TM',              'ADMIN');

-- Pre-register 4 replica slots (status REMOVED until provisioned by TM_OPS)
INSERT INTO replica (pdb_name, db_link, status) VALUES ('TM_REP1','TM_REP1_LINK','REMOVED');
INSERT INTO replica (pdb_name, db_link, status) VALUES ('TM_REP2','TM_REP2_LINK','REMOVED');
INSERT INTO replica (pdb_name, db_link, status) VALUES ('TM_REP3','TM_REP3_LINK','REMOVED');
INSERT INTO replica (pdb_name, db_link, status) VALUES ('TM_REP4','TM_REP4_LINK','REMOVED');

COMMIT;
