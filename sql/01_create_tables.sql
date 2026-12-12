-- =============================================================================
-- Name         : Cyomoro Ruzigana Kenny
-- ID           : 29323
-- Document     : 01_create_tables.sql  —  Database Schema (DDL)
-- Course       : INSY 8311 – Database Development with PL/SQL
-- Instructor   : Elie Kayitare
-- Description  : Creates all tables, sequences, and constraints for the
--                Daily Public Bus Delay & Route Reliability Management System.
--                Run this script FIRST, connected as your project schema user 
--                in SQL Developer.
-- =============================================================================

BEGIN
    FOR t IN (
        SELECT table_name FROM user_tables
        WHERE  table_name IN (
            'AUDIT_LOG','SERVICE_ALERTS','DRIVER_ASSIGNMENTS',
            'DELAY_LOGS','TRIPS','REJECTED_RECORDS','STG_BUS_DELAYS',
            'SYSTEM_USERS','INCIDENT_TYPES','BUSES','DRIVERS','BUS_ROUTES'
        )
        ORDER BY table_name   -- alphabetical so FK children drop before parents
    ) LOOP
        EXECUTE IMMEDIATE 'DROP TABLE ' || t.table_name || ' CASCADE CONSTRAINTS';
    END LOOP;
END;
/

BEGIN
    FOR s IN (
        SELECT sequence_name FROM user_sequences
        WHERE  sequence_name IN (
            'SEQ_SYSTEM_USERS','SEQ_BUS_ROUTES','SEQ_BUSES','SEQ_DRIVERS',
            'SEQ_INCIDENT_TYPES','SEQ_TRIPS','SEQ_DELAY_LOGS',
            'SEQ_DRIVER_ASSIGNMENTS','SEQ_SERVICE_ALERTS',
            'SEQ_REJECTED_RECORDS','SEQ_AUDIT_LOG','SEQ_STG_BUS_DELAYS'
        )
    ) LOOP
        EXECUTE IMMEDIATE 'DROP SEQUENCE ' || s.sequence_name;
    END LOOP;
END;
/

CREATE SEQUENCE SEQ_SYSTEM_USERS       START WITH 1 INCREMENT BY 1 NOCACHE NOCYCLE;
CREATE SEQUENCE SEQ_BUS_ROUTES         START WITH 1 INCREMENT BY 1 NOCACHE NOCYCLE;
CREATE SEQUENCE SEQ_BUSES              START WITH 1 INCREMENT BY 1 NOCACHE NOCYCLE;
CREATE SEQUENCE SEQ_DRIVERS            START WITH 1 INCREMENT BY 1 NOCACHE NOCYCLE;
CREATE SEQUENCE SEQ_INCIDENT_TYPES     START WITH 1 INCREMENT BY 1 NOCACHE NOCYCLE;
CREATE SEQUENCE SEQ_TRIPS              START WITH 1 INCREMENT BY 1 NOCACHE NOCYCLE;
CREATE SEQUENCE SEQ_DELAY_LOGS         START WITH 1 INCREMENT BY 1 NOCACHE NOCYCLE;
CREATE SEQUENCE SEQ_DRIVER_ASSIGNMENTS START WITH 1 INCREMENT BY 1 NOCACHE NOCYCLE;
CREATE SEQUENCE SEQ_SERVICE_ALERTS     START WITH 1 INCREMENT BY 1 NOCACHE NOCYCLE;
CREATE SEQUENCE SEQ_REJECTED_RECORDS   START WITH 1 INCREMENT BY 1 NOCACHE NOCYCLE;
CREATE SEQUENCE SEQ_AUDIT_LOG          START WITH 1 INCREMENT BY 1 NOCACHE NOCYCLE;
CREATE SEQUENCE SEQ_STG_BUS_DELAYS     START WITH 1 INCREMENT BY 1 NOCACHE NOCYCLE;

-- =============================================================================
-- TABLE 1 – SYSTEM_USERS
-- Stores every person who interacts with the system.
-- Role codes: PASSENGER | DISPATCHER | ADMIN
-- Status    : ACTIVE    | INACTIVE
-- =============================================================================
CREATE TABLE SYSTEM_USERS (
    user_id        NUMBER          CONSTRAINT PK_SYSTEM_USERS PRIMARY KEY,
    username       VARCHAR2(50)    CONSTRAINT UQ_SU_USERNAME   UNIQUE NOT NULL,
    full_name      VARCHAR2(100)   NOT NULL,
    email          VARCHAR2(150)   CONSTRAINT UQ_SU_EMAIL       UNIQUE NOT NULL,
    phone          VARCHAR2(20),
    user_role      VARCHAR2(20)    NOT NULL,
    account_status VARCHAR2(10)    DEFAULT 'ACTIVE' NOT NULL,
    created_date   DATE            DEFAULT SYSDATE  NOT NULL,
    last_login     DATE,
    created_by     VARCHAR2(50),
    -- constraints
    CONSTRAINT CK_SU_ROLE   CHECK (user_role      IN ('PASSENGER','DISPATCHER','ADMIN')),
    CONSTRAINT CK_SU_STATUS CHECK (account_status IN ('ACTIVE','INACTIVE'))
);

-- =============================================================================
-- TABLE 2 – BUS_ROUTES
-- Master list of TTC bus routes.
-- =============================================================================
CREATE TABLE BUS_ROUTES (
    route_id        NUMBER          CONSTRAINT PK_BUS_ROUTES PRIMARY KEY,
    route_no        VARCHAR2(10)    NOT NULL,
    route_name      VARCHAR2(150),
    start_terminal  VARCHAR2(100),
    end_terminal    VARCHAR2(100),
    is_active       VARCHAR2(3)     DEFAULT 'YES' NOT NULL,
    created_date    DATE            DEFAULT SYSDATE NOT NULL,
    -- constraints
    CONSTRAINT UQ_BR_ROUTE_NO CHECK (route_no IS NOT NULL),
    CONSTRAINT CK_BR_ACTIVE   CHECK (is_active IN ('YES','NO'))
);

-- =============================================================================
-- TABLE 3 – BUSES
-- Fleet records.  fleet_status drives the maintenance lock rule.
-- =============================================================================
CREATE TABLE BUSES (
    bus_id          NUMBER          CONSTRAINT PK_BUSES PRIMARY KEY,
    vehicle_no      VARCHAR2(10)    CONSTRAINT UQ_BUSES_VEH_NO UNIQUE NOT NULL,
    bus_model       VARCHAR2(100),
    year_of_mfg     NUMBER(4),
    fleet_status    VARCHAR2(25)    DEFAULT 'ACTIVE' NOT NULL,
    last_service_dt DATE,
    created_date    DATE            DEFAULT SYSDATE NOT NULL,
    -- constraints
    CONSTRAINT CK_BUS_STATUS CHECK (
        fleet_status IN ('ACTIVE','UNDER_MAINTENANCE','NEEDS_INSPECTION','RETIRED')
    ),
    CONSTRAINT CK_BUS_YEAR   CHECK (year_of_mfg BETWEEN 1990 AND 2030)
);

-- =============================================================================
-- TABLE 4 – DRIVERS
-- Driver records.
-- =============================================================================
CREATE TABLE DRIVERS (
    driver_id       NUMBER          CONSTRAINT PK_DRIVERS PRIMARY KEY,
    employee_no     VARCHAR2(20)    CONSTRAINT UQ_DRV_EMP_NO UNIQUE NOT NULL,
    full_name       VARCHAR2(100)   NOT NULL,
    license_no      VARCHAR2(30)    NOT NULL,
    hire_date       DATE,
    driver_status   VARCHAR2(10)    DEFAULT 'ACTIVE' NOT NULL,
    created_date    DATE            DEFAULT SYSDATE NOT NULL,
    -- constraints
    CONSTRAINT CK_DRV_STATUS CHECK (driver_status IN ('ACTIVE','INACTIVE','SUSPENDED'))
);

-- =============================================================================
-- TABLE 5 – INCIDENT_TYPES
-- Lookup table for valid incident classification codes.
-- (Business Rule 6 – delays > 15 min must reference a valid incident type.)
-- =============================================================================
CREATE TABLE INCIDENT_TYPES (
    incident_type_id   NUMBER        CONSTRAINT PK_INCIDENT_TYPES PRIMARY KEY,
    incident_code      VARCHAR2(50)  CONSTRAINT UQ_IT_CODE UNIQUE NOT NULL,
    description        VARCHAR2(200),
    is_mechanical      VARCHAR2(3)   DEFAULT 'NO' NOT NULL,
    created_date       DATE          DEFAULT SYSDATE NOT NULL,
    -- constraints
    CONSTRAINT CK_IT_MECHANICAL CHECK (is_mechanical IN ('YES','NO'))
);

-- =============================================================================
-- TABLE 6 – TRIPS
-- One row per bus run on a given date.
-- =============================================================================
CREATE TABLE TRIPS (
    trip_id          NUMBER          CONSTRAINT PK_TRIPS PRIMARY KEY,
    route_id         NUMBER          NOT NULL,
    bus_id           NUMBER,
    trip_date        DATE            NOT NULL,
    scheduled_depart VARCHAR2(5),   -- HH24:MI stored as text (matches source data)
    actual_depart    VARCHAR2(5),
    actual_arrive    VARCHAR2(5),
    direction        VARCHAR2(10),
    trip_status      VARCHAR2(15)    DEFAULT 'SCHEDULED' NOT NULL,
    logged_by        NUMBER,         -- FK to SYSTEM_USERS
    created_date     DATE            DEFAULT SYSDATE NOT NULL,
    -- constraints
    CONSTRAINT FK_TRIPS_ROUTE CHECK (route_id IS NOT NULL),
    CONSTRAINT CK_TRIPS_STATUS CHECK (
        trip_status IN ('SCHEDULED','IN_PROGRESS','COMPLETED','CANCELLED')
    ),
    CONSTRAINT CK_TRIPS_DIR CHECK (
        direction IN ('N','S','E','W','NB','SB','EB','WB','UNKNOWN') OR direction IS NULL
    ),
    -- foreign keys
    CONSTRAINT FK_TRIPS_ROUTE_ID FOREIGN KEY (route_id)   REFERENCES BUS_ROUTES(route_id),
    CONSTRAINT FK_TRIPS_BUS_ID   FOREIGN KEY (bus_id)     REFERENCES BUSES(bus_id),
    CONSTRAINT FK_TRIPS_LOGGED   FOREIGN KEY (logged_by)  REFERENCES SYSTEM_USERS(user_id)
);

-- =============================================================================
-- TABLE 7 – DELAY_LOGS
-- Core operational table: one row per delay incident.
-- =============================================================================
CREATE TABLE DELAY_LOGS (
    delay_id          NUMBER         CONSTRAINT PK_DELAY_LOGS PRIMARY KEY,
    trip_id           NUMBER         NOT NULL,
    incident_type_id  NUMBER,        -- nullable; required only when min_delay > 15
    delay_date        DATE           NOT NULL,
    delay_time        VARCHAR2(5),   -- HH24:MI
    day_of_week       VARCHAR2(10),
    location          VARCHAR2(200),
    min_delay         NUMBER(6)      DEFAULT 0 NOT NULL,
    min_gap           NUMBER(6)      DEFAULT 0 NOT NULL,
    vehicle_no        VARCHAR2(10),
    logged_by         NUMBER         NOT NULL,
    created_date      DATE           DEFAULT SYSDATE NOT NULL,
    -- constraints
    CONSTRAINT CK_DL_DELAY   CHECK (min_delay >= 0),
    CONSTRAINT CK_DL_GAP     CHECK (min_gap   >= 0),
    CONSTRAINT CK_DL_DOW     CHECK (day_of_week IN (
        'Monday','Tuesday','Wednesday','Thursday',
        'Friday','Saturday','Sunday') OR day_of_week IS NULL
    ),
    -- foreign keys
    CONSTRAINT FK_DL_TRIP     FOREIGN KEY (trip_id)          REFERENCES TRIPS(trip_id),
    CONSTRAINT FK_DL_INCIDENT FOREIGN KEY (incident_type_id) REFERENCES INCIDENT_TYPES(incident_type_id),
    CONSTRAINT FK_DL_USER     FOREIGN KEY (logged_by)        REFERENCES SYSTEM_USERS(user_id)
);

-- =============================================================================
-- TABLE 8 – DRIVER_ASSIGNMENTS
-- Links a driver to a trip.
-- =============================================================================
CREATE TABLE DRIVER_ASSIGNMENTS (
    assignment_id  NUMBER          CONSTRAINT PK_DRIVER_ASSIGN PRIMARY KEY,
    trip_id        NUMBER          NOT NULL,
    driver_id      NUMBER          NOT NULL,
    assigned_by    NUMBER          NOT NULL,  -- FK to SYSTEM_USERS (must be ADMIN/DISPATCHER)
    assigned_date  DATE            DEFAULT SYSDATE NOT NULL,
    assignment_status VARCHAR2(10) DEFAULT 'ACTIVE' NOT NULL,
    -- constraints
    CONSTRAINT UQ_DA_TRIP_DRIVER  UNIQUE (trip_id, driver_id),
    CONSTRAINT CK_DA_STATUS       CHECK (assignment_status IN ('ACTIVE','CANCELLED')),
    -- foreign keys
    CONSTRAINT FK_DA_TRIP    FOREIGN KEY (trip_id)     REFERENCES TRIPS(trip_id),
    CONSTRAINT FK_DA_DRIVER  FOREIGN KEY (driver_id)   REFERENCES DRIVERS(driver_id),
    CONSTRAINT FK_DA_ASSIGNER FOREIGN KEY (assigned_by) REFERENCES SYSTEM_USERS(user_id)
);

-- =============================================================================
-- TABLE 9 – SERVICE_ALERTS
-- Auto-generated by trigger when a delay exceeds 30 minutes (Business Rule 7).
-- Also manually created by ADMIN/DISPATCHER for general advisories.
-- =============================================================================
CREATE TABLE SERVICE_ALERTS (
    alert_id       NUMBER          CONSTRAINT PK_SERVICE_ALERTS PRIMARY KEY,
    delay_id       NUMBER,         -- nullable for manual alerts
    route_id       NUMBER,
    alert_type     VARCHAR2(30)    DEFAULT 'HIGH_DELAY' NOT NULL,
    alert_message  VARCHAR2(500)   NOT NULL,
    alert_date     DATE            DEFAULT SYSDATE NOT NULL,
    is_resolved    VARCHAR2(3)     DEFAULT 'NO'  NOT NULL,
    resolved_date  DATE,
    created_by     VARCHAR2(50),
    -- constraints
    CONSTRAINT CK_SA_TYPE     CHECK (alert_type   IN ('HIGH_DELAY','MECHANICAL','DIVERSION','GENERAL')),
    CONSTRAINT CK_SA_RESOLVED CHECK (is_resolved  IN ('YES','NO')),
    -- foreign keys
    CONSTRAINT FK_SA_DELAY FOREIGN KEY (delay_id)  REFERENCES DELAY_LOGS(delay_id),
    CONSTRAINT FK_SA_ROUTE FOREIGN KEY (route_id)  REFERENCES BUS_ROUTES(route_id)
);

-- =============================================================================
-- TABLE 10 – AUDIT_LOG
-- Records every important INSERT / UPDATE / DELETE across the system.
-- Written to by AFTER triggers.  No application code should write here directly.
-- =============================================================================
CREATE TABLE AUDIT_LOG (
    audit_id       NUMBER          CONSTRAINT PK_AUDIT_LOG PRIMARY KEY,
    table_name     VARCHAR2(50)    NOT NULL,
    operation      VARCHAR2(10)    NOT NULL,  -- INSERT | UPDATE | DELETE
    record_id      NUMBER,
    changed_by     VARCHAR2(50)    DEFAULT USER NOT NULL,
    change_date    DATE            DEFAULT SYSDATE NOT NULL,
    old_values     VARCHAR2(2000),
    new_values     VARCHAR2(2000),
    -- constraints
    CONSTRAINT CK_AL_OP CHECK (operation IN ('INSERT','UPDATE','DELETE'))
);

-- =============================================================================
-- TABLE 11 – STG_BUS_DELAYS  (Staging Table)
-- Raw CSV data lands here before cleaning.  All columns are VARCHAR2 so that
-- no data is rejected at load time.
-- =============================================================================
CREATE TABLE STG_BUS_DELAYS (
    stg_id          NUMBER          CONSTRAINT PK_STG_BUS_DELAYS PRIMARY KEY,
    raw_delay_date  VARCHAR2(20),
    raw_route_no    VARCHAR2(20),
    raw_delay_time  VARCHAR2(10),
    raw_day         VARCHAR2(20),
    raw_location    VARCHAR2(200),
    raw_incident    VARCHAR2(100),
    raw_min_delay   VARCHAR2(10),
    raw_min_gap     VARCHAR2(10),
    raw_direction   VARCHAR2(10),
    raw_vehicle_no  VARCHAR2(20),
    load_date       DATE            DEFAULT SYSDATE NOT NULL,
    load_status     VARCHAR2(10)    DEFAULT 'NEW'   NOT NULL,  -- NEW | PROCESSED | REJECTED
    -- constraints
    CONSTRAINT CK_STG_STATUS CHECK (load_status IN ('NEW','PROCESSED','REJECTED'))
);

-- =============================================================================
-- TABLE 12 – REJECTED_RECORDS
-- Bad rows moved here during cleaning, with failure reasons (Business Rule).
-- "Bad rows must not be lost."
-- =============================================================================
CREATE TABLE REJECTED_RECORDS (
    rejected_id      NUMBER          CONSTRAINT PK_REJECTED_RECORDS PRIMARY KEY,
    stg_id           NUMBER,         -- original STG_BUS_DELAYS row
    raw_delay_date   VARCHAR2(20),
    raw_route_no     VARCHAR2(20),
    raw_delay_time   VARCHAR2(10),
    raw_day          VARCHAR2(20),
    raw_location     VARCHAR2(200),
    raw_incident     VARCHAR2(100),
    raw_min_delay    VARCHAR2(10),
    raw_min_gap      VARCHAR2(10),
    raw_direction    VARCHAR2(10),
    raw_vehicle_no   VARCHAR2(20),
    rejection_reason VARCHAR2(500)   NOT NULL,
    rejected_date    DATE            DEFAULT SYSDATE NOT NULL
);

-- =============================================================================
-- INDEXES  (aid query performance for the analytical questions)
-- =============================================================================
CREATE INDEX IDX_DL_DATE        ON DELAY_LOGS  (delay_date);
CREATE INDEX IDX_DL_TRIP        ON DELAY_LOGS  (trip_id);
CREATE INDEX IDX_DL_INCIDENT    ON DELAY_LOGS  (incident_type_id);
CREATE INDEX IDX_DL_MIN_DELAY   ON DELAY_LOGS  (min_delay);
CREATE INDEX IDX_TRIPS_ROUTE    ON TRIPS       (route_id);
CREATE INDEX IDX_TRIPS_DATE     ON TRIPS       (trip_date);
CREATE INDEX IDX_SA_ROUTE       ON SERVICE_ALERTS (route_id);
CREATE INDEX IDX_STG_STATUS     ON STG_BUS_DELAYS (load_status);

-- =============================================================================
-- CONFIRMATION
-- =============================================================================
SELECT table_name, num_rows
FROM   user_tables
WHERE  table_name IN (
    'SYSTEM_USERS','BUS_ROUTES','BUSES','DRIVERS','INCIDENT_TYPES',
    'TRIPS','DELAY_LOGS','DRIVER_ASSIGNMENTS','SERVICE_ALERTS',
    'AUDIT_LOG','STG_BUS_DELAYS','REJECTED_RECORDS'
)
ORDER BY table_name;

