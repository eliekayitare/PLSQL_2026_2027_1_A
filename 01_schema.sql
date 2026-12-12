-- ============================================================
-- IVACMS - 01_schema.sql  (run as the project schema user, e.g. IVACMS)
-- Tables, keys, constraints, sequences, seed reference data
-- ============================================================
SET SERVEROUTPUT ON

-- Sequences (unique IDs)
BEGIN
  FOR s IN (SELECT column_value n FROM TABLE(sys.odcivarchar2list(
      'LOCATION','POINT','ROLE','USER','VISITOR','HOST','VISIT','LOG',
      'DENIED','AUDIT','ALERT','FORECAST','REJECT','ASK'))) LOOP
    EXECUTE IMMEDIATE 'CREATE SEQUENCE seq_'||s.n||' START WITH 1 INCREMENT BY 1 NOCACHE';
  END LOOP;
END;
/

CREATE TABLE roles (
  role_id    NUMBER PRIMARY KEY,
  role_name  VARCHAR2(30) NOT NULL UNIQUE,
  description VARCHAR2(200)
);

CREATE TABLE locations (
  location_id    NUMBER PRIMARY KEY,
  location_name  VARCHAR2(100) NOT NULL UNIQUE,
  location_type  VARCHAR2(20) NOT NULL CHECK (location_type IN ('HOTEL','COMPOUND','PRISON')),
  daily_capacity NUMBER DEFAULT 200 NOT NULL CHECK (daily_capacity > 0)
);

CREATE TABLE access_points (
  point_id     NUMBER PRIMARY KEY,
  location_id  NUMBER NOT NULL REFERENCES locations(location_id),
  point_name   VARCHAR2(60) NOT NULL,
  CONSTRAINT uq_point UNIQUE (location_id, point_name)
);

CREATE TABLE app_users (
  user_id     NUMBER PRIMARY KEY,
  username    VARCHAR2(40) NOT NULL UNIQUE,
  full_name   VARCHAR2(100) NOT NULL,
  role_id     NUMBER NOT NULL REFERENCES roles(role_id),
  location_id NUMBER REFERENCES locations(location_id),
  status      VARCHAR2(10) DEFAULT 'ACTIVE' NOT NULL CHECK (status IN ('ACTIVE','INACTIVE')),
  created_at  DATE DEFAULT SYSDATE NOT NULL
);

CREATE TABLE visitors (                       -- Rule 1: unique visitor ID + unique national ID
  visitor_id  NUMBER PRIMARY KEY,
  full_name   VARCHAR2(100) NOT NULL,
  national_id VARCHAR2(16) NOT NULL UNIQUE,
  phone       VARCHAR2(15),
  email       VARCHAR2(100),
  created_at  DATE DEFAULT SYSDATE NOT NULL
);

CREATE TABLE hosts (                          -- resident / hotel guest / inmate
  host_id     NUMBER PRIMARY KEY,
  full_name   VARCHAR2(100) NOT NULL,
  host_type   VARCHAR2(10) NOT NULL CHECK (host_type IN ('RESIDENT','GUEST','INMATE')),
  location_id NUMBER NOT NULL REFERENCES locations(location_id),
  status      VARCHAR2(10) DEFAULT 'ACTIVE' NOT NULL CHECK (status IN ('ACTIVE','INACTIVE'))
);

CREATE TABLE visits (
  visit_id      NUMBER PRIMARY KEY,
  visitor_id    NUMBER NOT NULL REFERENCES visitors(visitor_id),   -- Rule 2
  host_id       NUMBER NOT NULL REFERENCES hosts(host_id),         -- Rule 2
  location_id   NUMBER NOT NULL REFERENCES locations(location_id),
  purpose       VARCHAR2(200),
  visit_date    DATE NOT NULL,
  valid_from    DATE NOT NULL,
  valid_until   DATE NOT NULL,
  status        VARCHAR2(10) DEFAULT 'PENDING' NOT NULL
                CHECK (status IN ('PENDING','APPROVED','REJECTED','EXPIRED','COMPLETED')),
  requested_by  NUMBER NOT NULL REFERENCES app_users(user_id),
  decided_by    NUMBER REFERENCES app_users(user_id),
  decided_at    DATE,
  reject_reason VARCHAR2(200),
  source_raw_id NUMBER,                                            -- traceability to staging row
  created_at    DATE DEFAULT SYSDATE NOT NULL,
  CONSTRAINT ck_visit_window CHECK (valid_until > valid_from)
);

CREATE TABLE access_logs (
  log_id        NUMBER PRIMARY KEY,
  visit_id      NUMBER NOT NULL REFERENCES visits(visit_id),
  visitor_id    NUMBER NOT NULL REFERENCES visitors(visitor_id),
  point_id      NUMBER NOT NULL REFERENCES access_points(point_id),
  guard_id      NUMBER NOT NULL REFERENCES app_users(user_id),     -- Rule 5
  entry_time    DATE NOT NULL,
  exit_time     DATE,
  exit_guard_id NUMBER REFERENCES app_users(user_id),
  duration_min  NUMBER,                                            -- calculated by trigger
  CONSTRAINT ck_exit_after_entry CHECK (exit_time IS NULL OR exit_time >= entry_time)
);
-- Rule 6: a visitor can have only ONE open entry (exit_time IS NULL) at a time
CREATE UNIQUE INDEX ux_one_open_visitor ON access_logs (CASE WHEN exit_time IS NULL THEN visitor_id END);
CREATE INDEX ix_access_entry ON access_logs(entry_time);

CREATE TABLE denied_attempts (
  attempt_id   NUMBER PRIMARY KEY,
  visit_id     NUMBER REFERENCES visits(visit_id),
  visitor_id   NUMBER REFERENCES visitors(visitor_id),
  guard_id     NUMBER,
  attempt_time DATE DEFAULT SYSDATE NOT NULL,
  reason       VARCHAR2(200) NOT NULL
);

CREATE TABLE audit_log (                      -- Rule 10 / History
  audit_id   NUMBER PRIMARY KEY,
  table_name VARCHAR2(30) NOT NULL,
  record_id  NUMBER,
  action     VARCHAR2(10) NOT NULL,
  old_value  VARCHAR2(200),
  new_value  VARCHAR2(200),
  changed_by NUMBER,
  changed_at DATE DEFAULT SYSDATE NOT NULL
);

CREATE TABLE alerts (
  alert_id    NUMBER PRIMARY KEY,
  alert_type  VARCHAR2(30) NOT NULL,
  message     VARCHAR2(300) NOT NULL,
  location_id NUMBER REFERENCES locations(location_id),
  created_at  DATE DEFAULT SYSDATE NOT NULL,
  is_read     CHAR(1) DEFAULT 'N' CHECK (is_read IN ('Y','N'))
);

CREATE TABLE visit_forecast (
  forecast_id   NUMBER PRIMARY KEY,
  location_id   NUMBER NOT NULL REFERENCES locations(location_id),
  forecast_date DATE NOT NULL,
  method        VARCHAR2(20) NOT NULL,
  predicted     NUMBER NOT NULL,
  mae           NUMBER,
  is_best       CHAR(1) DEFAULT 'N',
  created_at    DATE DEFAULT SYSDATE
);

CREATE TABLE ask_log (
  ask_id   NUMBER PRIMARY KEY,
  question VARCHAR2(500),
  answer   VARCHAR2(4000),
  asked_at DATE DEFAULT SYSDATE
);

-- ---------- Data-loading tables ----------
CREATE TABLE stg_visits_raw (                 -- everything VARCHAR2 on purpose (raw data)
  raw_id         NUMBER PRIMARY KEY,
  full_name      VARCHAR2(200),
  national_id    VARCHAR2(50),
  phone          VARCHAR2(50),
  host_name      VARCHAR2(200),
  purpose        VARCHAR2(200),
  visit_date_raw VARCHAR2(50),
  check_in_raw   VARCHAR2(20),
  check_out_raw  VARCHAR2(20),
  load_status    VARCHAR2(10),               -- OK / REJECTED / LOADED
  reject_reason  VARCHAR2(200)
);

CREATE TABLE rejected_rows (                  -- bad rows are NEVER lost
  reject_id     NUMBER PRIMARY KEY,
  raw_id        NUMBER,
  raw_line      VARCHAR2(600),
  reject_reason VARCHAR2(200),
  rejected_at   DATE DEFAULT SYSDATE
);

CREATE TABLE load_report (
  report_id   NUMBER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  run_at      DATE DEFAULT SYSDATE,
  rows_read   NUMBER, rows_loaded NUMBER, rows_rejected NUMBER,
  notes       VARCHAR2(500)
);

-- ---------- Seed reference data ----------
INSERT INTO roles VALUES (seq_role.NEXTVAL,'ADMIN','Manages users, roles, locations');
INSERT INTO roles VALUES (seq_role.NEXTVAL,'RECEPTIONIST','Registers visitors, submits visit requests');
INSERT INTO roles VALUES (seq_role.NEXTVAL,'APPROVER','Approves or rejects visits');
INSERT INTO roles VALUES (seq_role.NEXTVAL,'GUARD','Records entry and exit');
INSERT INTO roles VALUES (seq_role.NEXTVAL,'VISITOR','Can only check own visit status');

INSERT INTO locations VALUES (seq_location.NEXTVAL,'Kigali City Hotel','HOTEL',150);
INSERT INTO locations VALUES (seq_location.NEXTVAL,'Nyarutarama Residential Compound','COMPOUND',100);
INSERT INTO locations VALUES (seq_location.NEXTVAL,'Mageragere Correctional Facility','PRISON',60);

INSERT INTO access_points SELECT seq_point.NEXTVAL, location_id, 'Main Gate'   FROM locations;
INSERT INTO access_points SELECT seq_point.NEXTVAL, location_id, 'Side Gate'   FROM locations;

INSERT INTO app_users (user_id,username,full_name,role_id,status)
  SELECT seq_user.NEXTVAL,'admin1','System Admin',role_id,'ACTIVE' FROM roles WHERE role_name='ADMIN';
INSERT INTO app_users (user_id,username,full_name,role_id,status)
  SELECT seq_user.NEXTVAL,'reception1','Front Desk Officer',role_id,'ACTIVE' FROM roles WHERE role_name='RECEPTIONIST';
INSERT INTO app_users (user_id,username,full_name,role_id,status)
  SELECT seq_user.NEXTVAL,'approver1','Hotel Manager',role_id,'ACTIVE' FROM roles WHERE role_name='APPROVER';
INSERT INTO app_users (user_id,username,full_name,role_id,status)
  SELECT seq_user.NEXTVAL,'approver2','Prison Officer',role_id,'ACTIVE' FROM roles WHERE role_name='APPROVER';
INSERT INTO app_users (user_id,username,full_name,role_id,status)
  SELECT seq_user.NEXTVAL,'guard1','Guard One',role_id,'ACTIVE' FROM roles WHERE role_name='GUARD';
INSERT INTO app_users (user_id,username,full_name,role_id,status)
  SELECT seq_user.NEXTVAL,'guard2','Guard Two',role_id,'ACTIVE' FROM roles WHERE role_name='GUARD';
INSERT INTO app_users (user_id,username,full_name,role_id,status)
  SELECT seq_user.NEXTVAL,'guard3','Guard Three (suspended)',role_id,'INACTIVE' FROM roles WHERE role_name='GUARD';
COMMIT;
