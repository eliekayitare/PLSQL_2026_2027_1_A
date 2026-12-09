-- ==========================================================
-- 01_schema_tables.sql
-- Smart Water Infrastructure Fault Reporting & Maintenance
-- Student: Uwimbabazi Alliance | ID: 28756 | Group: A
-- ==========================================================

-- 1. STAGING & REJECT TABLES (ETL Layer)
CREATE TABLE staging_water_points (
    wpdx_id           VARCHAR2(50),
    country_name      VARCHAR2(100),
    region_name       VARCHAR2(100),
    district_name     VARCHAR2(100),
    latitude          NUMBER(10,6),
    longitude         NUMBER(10,6),
    facility_type     VARCHAR2(100),
    water_source      VARCHAR2(100),
    status_clean      VARCHAR2(50),
    install_year      NUMBER(4)
);

CREATE TABLE load_rejects (
    reject_id         NUMBER GENERATED ALWAYS AS IDENTITY,
    load_run_id       NUMBER NOT NULL,
    reason            VARCHAR2(100) NOT NULL,
    raw_wpdx_id       VARCHAR2(50),
    raw_district      VARCHAR2(100),
    raw_type          VARCHAR2(100),
    rejected_at       TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT pk_load_rejects PRIMARY KEY (reject_id)
);

-- 2. USERS, ROLES & SECURITY
CREATE TABLE user_roles (
    role_id           NUMBER GENERATED ALWAYS AS IDENTITY,
    role_name         VARCHAR2(50) NOT NULL,
    CONSTRAINT pk_user_roles PRIMARY KEY (role_id),
    CONSTRAINT uq_role_name UNIQUE (role_name)
);

CREATE TABLE app_users (
    user_id           NUMBER GENERATED ALWAYS AS IDENTITY,
    role_id           NUMBER NOT NULL,
    username          VARCHAR2(50) NOT NULL,
    full_name         VARCHAR2(100) NOT NULL,
    status            VARCHAR2(20) DEFAULT 'ACTIVE' NOT NULL,
    CONSTRAINT pk_app_users PRIMARY KEY (user_id),
    CONSTRAINT fk_users_role FOREIGN KEY (role_id) REFERENCES user_roles(role_id),
    CONSTRAINT ck_user_status CHECK (status IN ('ACTIVE', 'INACTIVE'))
);

-- 3. INFRASTRUCTURE TABLES
CREATE TABLE locations (
    location_id       NUMBER GENERATED ALWAYS AS IDENTITY,
    country           VARCHAR2(100) NOT NULL,
    region            VARCHAR2(100),
    district          VARCHAR2(100),
    latitude          NUMBER(10,6),
    longitude         NUMBER(10,6),
    CONSTRAINT pk_locations PRIMARY KEY (location_id)
);

CREATE TABLE facility_types (
    type_id           NUMBER GENERATED ALWAYS AS IDENTITY,
    type_name         VARCHAR2(100) NOT NULL,
    water_source      VARCHAR2(100),
    CONSTRAINT pk_facility_types PRIMARY KEY (type_id),
    CONSTRAINT uq_facility_type UNIQUE (type_name)
);

CREATE TABLE water_facilities (
    facility_id       NUMBER GENERATED ALWAYS AS IDENTITY,
    wpdx_code         VARCHAR2(50),
    type_id           NUMBER NOT NULL,
    location_id       NUMBER NOT NULL,
    status            VARCHAR2(30) DEFAULT 'FUNCTIONAL' NOT NULL,
    population_served NUMBER DEFAULT 100,
    install_year      NUMBER(4),
    last_maintained   DATE DEFAULT SYSDATE - 180,
    CONSTRAINT pk_water_facilities PRIMARY KEY (facility_id),
    CONSTRAINT uq_wpdx_code UNIQUE (wpdx_code),
    CONSTRAINT fk_fac_type FOREIGN KEY (type_id) REFERENCES facility_types(type_id),
    CONSTRAINT fk_fac_loc FOREIGN KEY (location_id) REFERENCES locations(location_id),
    CONSTRAINT ck_fac_status CHECK (status IN ('FUNCTIONAL', 'PARTIAL', 'NON_FUNCTIONAL')),
    CONSTRAINT ck_fac_pop CHECK (population_served >= 0)
);

-- 4. FAULTS, MAINTENANCE & REPAIRS
CREATE TABLE fault_types (
    fault_type_id     NUMBER GENERATED ALWAYS AS IDENTITY,
    fault_name        VARCHAR2(100) NOT NULL,
    CONSTRAINT pk_fault_types PRIMARY KEY (fault_type_id)
);

CREATE TABLE fault_reports (
    report_id         NUMBER GENERATED ALWAYS AS IDENTITY,
    facility_id       NUMBER NOT NULL,
    reported_by       NUMBER NOT NULL,
    fault_type_id     NUMBER NOT NULL,
    severity          NUMBER(1) NOT NULL,
    priority_score    NUMBER DEFAULT 0,
    status            VARCHAR2(30) DEFAULT 'PENDING_VERIFICATION' NOT NULL,
    description       VARCHAR2(500),
    reported_at       TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT pk_fault_reports PRIMARY KEY (report_id),
    CONSTRAINT fk_rep_fac FOREIGN KEY (facility_id) REFERENCES water_facilities(facility_id),
    CONSTRAINT fk_rep_user FOREIGN KEY (reported_by) REFERENCES app_users(user_id),
    CONSTRAINT fk_rep_ftype FOREIGN KEY (fault_type_id) REFERENCES fault_types(fault_type_id),
    CONSTRAINT ck_rep_sev CHECK (severity BETWEEN 1 AND 5),
    CONSTRAINT ck_rep_status CHECK (status IN ('PENDING_VERIFICATION', 'CONFIRMED', 'REJECTED', 'IN_PROGRESS', 'RESOLVED'))
);

CREATE TABLE technicians (
    tech_id           NUMBER GENERATED ALWAYS AS IDENTITY,
    user_id           NUMBER NOT NULL,
    availability      VARCHAR2(20) DEFAULT 'AVAILABLE' NOT NULL,
    CONSTRAINT pk_technicians PRIMARY KEY (tech_id),
    CONSTRAINT fk_tech_user FOREIGN KEY (user_id) REFERENCES app_users(user_id),
    CONSTRAINT ck_tech_avail CHECK (availability IN ('AVAILABLE', 'BUSY'))
);

CREATE TABLE maintenance_tasks (
    task_id           NUMBER GENERATED ALWAYS AS IDENTITY,
    report_id         NUMBER NOT NULL,
    tech_id           NUMBER NOT NULL,
    assigned_by       NUMBER NOT NULL,
    task_status       VARCHAR2(20) DEFAULT 'ACTIVE' NOT NULL,
    assigned_at       TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT pk_maintenance_tasks PRIMARY KEY (task_id),
    CONSTRAINT fk_task_rep FOREIGN KEY (report_id) REFERENCES fault_reports(report_id),
    CONSTRAINT fk_task_tech FOREIGN KEY (tech_id) REFERENCES technicians(tech_id),
    CONSTRAINT fk_task_off FOREIGN KEY (assigned_by) REFERENCES app_users(user_id),
    CONSTRAINT ck_task_status CHECK (task_status IN ('ACTIVE', 'COMPLETED'))
);

CREATE TABLE repair_records (
    repair_id         NUMBER GENERATED ALWAYS AS IDENTITY,
    task_id           NUMBER NOT NULL,
    repair_cost       NUMBER(10,2) NOT NULL,
    work_notes        VARCHAR2(500) NOT NULL,
    completed_at      TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT pk_repair_records PRIMARY KEY (repair_id),
    CONSTRAINT fk_repair_task FOREIGN KEY (task_id) REFERENCES maintenance_tasks(task_id),
    CONSTRAINT ck_repair_cost CHECK (repair_cost >= 0)
);

-- 5. ALERTS, PREDICTIONS & AUDIT LOG
CREATE TABLE fault_alerts (
    alert_id          NUMBER GENERATED ALWAYS AS IDENTITY,
    report_id         NUMBER NOT NULL,
    facility_id       NUMBER NOT NULL,
    message           VARCHAR2(300) NOT NULL,
    created_at        TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT pk_fault_alerts PRIMARY KEY (alert_id),
    CONSTRAINT fk_alert_rep FOREIGN KEY (report_id) REFERENCES fault_reports(report_id)
);

CREATE TABLE prediction_eval (
    method            VARCHAR2(50) PRIMARY KEY,
    test_months       NUMBER,
    mae_faults        NUMBER(10,2)
);

CREATE TABLE maintenance_predictions (
    pred_id           NUMBER GENERATED ALWAYS AS IDENTITY,
    facility_id       NUMBER NOT NULL,
    risk_score        NUMBER(10,2) NOT NULL,
    predicted_window  VARCHAR2(50),
    CONSTRAINT pk_maint_predictions PRIMARY KEY (pred_id),
    CONSTRAINT fk_pred_fac FOREIGN KEY (facility_id) REFERENCES water_facilities(facility_id)
);

CREATE TABLE audit_log (
    audit_id          NUMBER GENERATED ALWAYS AS IDENTITY,
    changed_at        TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    changed_by        VARCHAR2(50) NOT NULL,
    action            VARCHAR2(30) NOT NULL,
    table_name        VARCHAR2(50) NOT NULL,
    record_id         NUMBER NOT NULL,
    new_value         VARCHAR2(300),
    CONSTRAINT pk_audit_log PRIMARY KEY (audit_id)
);
