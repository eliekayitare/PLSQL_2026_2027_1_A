-- =====================================================
-- Metro Bike Share Trip, Fare and Station Management
-- Student: Cadeau Fabrice Kelly (20252SEN042)
-- Script 01: sequences and tables (simple version)
-- Run as BIKESHARE with F5 (Run Script)
-- =====================================================


-- ===== PART 1: SEQUENCES =====
-- A sequence gives the next number (1, 2, 3...) for an id column.
-- We use seq_name.NEXTVAL when we insert a row.

CREATE SEQUENCE seq_roles        START WITH 1 INCREMENT BY 1;
CREATE SEQUENCE seq_users        START WITH 1 INCREMENT BY 1;
CREATE SEQUENCE seq_pass_plans   START WITH 1 INCREMENT BY 1;
CREATE SEQUENCE seq_bike_types   START WITH 1 INCREMENT BY 1;
CREATE SEQUENCE seq_fares        START WITH 1 INCREMENT BY 1;
CREATE SEQUENCE seq_trip_flags   START WITH 1 INCREMENT BY 1;
CREATE SEQUENCE seq_disputes     START WITH 1 INCREMENT BY 1;
CREATE SEQUENCE seq_maintenance  START WITH 1 INCREMENT BY 1;
CREATE SEQUENCE seq_rejected     START WITH 1 INCREMENT BY 1;
CREATE SEQUENCE seq_audit        START WITH 1 INCREMENT BY 1;


-- ===== PART 2: TABLES =====
-- Order matters: a table must exist before another table points to it.

-- 1. ROLES: the 4 kinds of users
CREATE TABLE roles (
    role_id    NUMBER PRIMARY KEY,
    role_name  VARCHAR2(30) NOT NULL UNIQUE
);

-- 2. USERS: people who use the system (status is used by rule R1)
CREATE TABLE users (
    user_id    NUMBER PRIMARY KEY,
    full_name  VARCHAR2(100) NOT NULL,
    email      VARCHAR2(120) NOT NULL UNIQUE,
    role_id    NUMBER NOT NULL REFERENCES roles(role_id),
    status     VARCHAR2(10) DEFAULT 'ACTIVE' CHECK (status IN ('ACTIVE', 'INACTIVE'))
);

-- 3. PASS_PLANS: the pass types found in the data
CREATE TABLE pass_plans (
    plan_id             NUMBER PRIMARY KEY,
    passholder_type     VARCHAR2(40) NOT NULL,
    plan_duration_days  NUMBER NOT NULL,
    base_fee            NUMBER(8,2) DEFAULT 0 CHECK (base_fee >= 0)
);

-- 4. BIKE_TYPES: standard or electric, with the price per minute
CREATE TABLE bike_types (
    bike_type_id     NUMBER PRIMARY KEY,
    bike_type_name   VARCHAR2(20) NOT NULL UNIQUE,
    rate_per_minute  NUMBER(6,2) DEFAULT 0 CHECK (rate_per_minute >= 0)
);

-- 5. STATIONS: station id comes from the data
CREATE TABLE stations (
    station_id  NUMBER PRIMARY KEY,
    latitude    NUMBER(9,6),
    longitude   NUMBER(9,6)
);

-- 6. BIKES: bike id comes from the data
CREATE TABLE bikes (
    bike_id       NUMBER PRIMARY KEY,
    bike_type_id  NUMBER NOT NULL REFERENCES bike_types(bike_type_id)
);

-- 7. TRIPS: the real trip data (one row = one trip)
CREATE TABLE trips (
    trip_id           NUMBER PRIMARY KEY,
    bike_id           NUMBER NOT NULL REFERENCES bikes(bike_id),
    start_station_id  NUMBER NOT NULL REFERENCES stations(station_id),
    end_station_id    NUMBER NOT NULL REFERENCES stations(station_id),
    plan_id           NUMBER NOT NULL REFERENCES pass_plans(plan_id),
    start_time        TIMESTAMP NOT NULL,
    end_time          TIMESTAMP NOT NULL,
    duration_min      NUMBER NOT NULL CHECK (duration_min > 0),
    route_category    VARCHAR2(20) NOT NULL CHECK (route_category IN ('One Way', 'Round Trip')),
    CHECK (end_time > start_time)
);

-- 8. FARES: one fare per trip (rule R4)
CREATE TABLE fares (
    fare_id        NUMBER PRIMARY KEY,
    trip_id        NUMBER NOT NULL UNIQUE REFERENCES trips(trip_id),
    amount         NUMBER(10,2) NOT NULL CHECK (amount >= 0),
    calculated_at  TIMESTAMP DEFAULT SYSTIMESTAMP
);

-- 9. TRIP_FLAGS: trips that need review (rules R5 and R6)
CREATE TABLE trip_flags (
    flag_id      NUMBER PRIMARY KEY,
    trip_id      NUMBER NOT NULL REFERENCES trips(trip_id),
    flag_type    VARCHAR2(20) NOT NULL CHECK (flag_type IN ('LONG_TRIP', 'BIKE_OVERLAP')),
    status       VARCHAR2(10) DEFAULT 'OPEN' CHECK (status IN ('OPEN', 'REVIEWED')),
    created_at   TIMESTAMP DEFAULT SYSTIMESTAMP,
    reviewed_by  NUMBER REFERENCES users(user_id)
);

-- 10. FARE_DISPUTES: a rider disputes a trip fare, finance decides
CREATE TABLE fare_disputes (
    dispute_id     NUMBER PRIMARY KEY,
    trip_id        NUMBER NOT NULL REFERENCES trips(trip_id),
    user_id        NUMBER NOT NULL REFERENCES users(user_id),
    reason         VARCHAR2(500) NOT NULL,
    status         VARCHAR2(10) DEFAULT 'OPEN' CHECK (status IN ('OPEN', 'APPROVED', 'REJECTED')),
    decided_by     NUMBER REFERENCES users(user_id),
    created_at     TIMESTAMP DEFAULT SYSTIMESTAMP,
    decided_at     TIMESTAMP
);

-- 11. MAINTENANCE_REQUESTS: a station manager marks a bike for repair
CREATE TABLE maintenance_requests (
    request_id    NUMBER PRIMARY KEY,
    bike_id       NUMBER NOT NULL REFERENCES bikes(bike_id),
    requested_by  NUMBER NOT NULL REFERENCES users(user_id),
    reason        VARCHAR2(500) NOT NULL,
    status        VARCHAR2(10) DEFAULT 'OPEN' CHECK (status IN ('OPEN', 'DONE')),
    created_at    TIMESTAMP DEFAULT SYSTIMESTAMP
);

-- 12. REJECTED_TRIPS: bad rows are kept here with the reason
CREATE TABLE rejected_trips (
    reject_id      NUMBER PRIMARY KEY,
    raw_trip_id    VARCHAR2(50),
    raw_row        VARCHAR2(1000),
    reject_reason  VARCHAR2(200) NOT NULL,
    rejected_at    TIMESTAMP DEFAULT SYSTIMESTAMP
);

-- 13. AUDIT_LOG: history of changes (who, what, when)
CREATE TABLE audit_log (
    audit_id    NUMBER PRIMARY KEY,
    table_name  VARCHAR2(30),
    record_id   VARCHAR2(50),
    action      VARCHAR2(10) NOT NULL,
    old_value   VARCHAR2(500),
    new_value   VARCHAR2(500),
    changed_by  VARCHAR2(100),
    changed_at  TIMESTAMP DEFAULT SYSTIMESTAMP
);


-- ===== PART 3: STARTING DATA =====
-- The 4 roles from the proposal

INSERT INTO roles VALUES (seq_roles.NEXTVAL, 'RIDER');
INSERT INTO roles VALUES (seq_roles.NEXTVAL, 'STATION_MANAGER');
INSERT INTO roles VALUES (seq_roles.NEXTVAL, 'FINANCE_OFFICER');
INSERT INTO roles VALUES (seq_roles.NEXTVAL, 'ADMIN');

COMMIT;


-- ===== PART 4: CHECK THAT EVERYTHING WAS CREATED =====

SET PAGESIZE 100
SET LINESIZE 150

SELECT table_name
FROM user_tables
ORDER BY table_name;

SELECT sequence_name
FROM user_sequences
ORDER BY sequence_name;

SELECT * FROM roles;
