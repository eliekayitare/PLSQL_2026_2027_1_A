--Table1:region
--table are created
CREATE TABLE region (
    region_id   NUMBER       PRIMARY KEY,
    region_name VARCHAR2(50) NOT NULL
);

--Table2:country
CREATE TABLE country (
    country_id   NUMBER       PRIMARY KEY,
    country_name VARCHAR2(50) NOT NULL,
    region_id    NUMBER,
    CONSTRAINT fk_country_region FOREIGN KEY (region_id) REFERENCES region (region_id)
);

--Table3:year_ref
CREATE TABLE year_ref (
    year_value NUMBER(4) PRIMARY KEY
);

--Table4:sex_ref
CREATE TABLE sex_ref (
    sex_id   NUMBER       PRIMARY KEY,
    sex_name VARCHAR2(20) NOT NULL UNIQUE
);

--Table 5: DATA_TYPE_REF
CREATE TABLE data_type_ref (
    data_type_code VARCHAR2(10)  PRIMARY KEY,
    description    VARCHAR2(200) NOT NULL
);


--Table6
CREATE TABLE migrant_note (
    note_id   NUMBER         PRIMARY KEY,
    note_text VARCHAR2(1000) NOT NULL
);

---Table7
CREATE TABLE migrant_stock (
    stock_id       NUMBER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    destination_id NUMBER       NOT NULL,
    origin_id      NUMBER       NOT NULL,
    year_value     NUMBER(4)    NOT NULL,
    sex_id         NUMBER       NOT NULL,
    migrants       NUMBER       NOT NULL,
    data_type_code VARCHAR2(10) NOT NULL,
    note_id        NUMBER,
    CONSTRAINT fk_stock_destination FOREIGN KEY (destination_id) REFERENCES country (country_id),
    CONSTRAINT fk_stock_origin      FOREIGN KEY (origin_id)      REFERENCES country (country_id),
    CONSTRAINT fk_stock_year        FOREIGN KEY (year_value)     REFERENCES year_ref (year_value),
    CONSTRAINT fk_stock_sex         FOREIGN KEY (sex_id)         REFERENCES sex_ref (sex_id),
    CONSTRAINT fk_stock_datatype    FOREIGN KEY (data_type_code) REFERENCES data_type_ref (data_type_code),
    CONSTRAINT fk_stock_note        FOREIGN KEY (note_id)        REFERENCES migrant_note (note_id),
    CONSTRAINT ck_stock_migrants    CHECK (migrants >= 0),
    CONSTRAINT ck_stock_different   CHECK (destination_id <> origin_id),
    CONSTRAINT uq_stock_row         UNIQUE (destination_id, origin_id, year_value, sex_id)
);

--Table8:Rejected_record

CREATE TABLE rejected_records (
    reject_id     NUMBER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    stg_id        NUMBER,
    dest_code     VARCHAR2(10),
    dest_name     VARCHAR2(200),
    origin_code   VARCHAR2(10),
    origin_name   VARCHAR2(200),
    year_value    VARCHAR2(10),
    sex_name      VARCHAR2(20),
    value_raw     VARCHAR2(30),
    reject_code   VARCHAR2(30)  NOT NULL,
    reject_reason VARCHAR2(200) NOT NULL,
    reject_date   DATE DEFAULT SYSDATE NOT NULL,
    status        VARCHAR2(20)  DEFAULT 'NEW' NOT NULL,
    CONSTRAINT ck_reject_status CHECK (status IN ('NEW', 'CORRECTED', 'RESUBMITTED'))
);

--Table9:audit_log
CREATE TABLE audit_log (
    log_id     NUMBER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    table_name VARCHAR2(30)  NOT NULL,
    action     VARCHAR2(10)  NOT NULL,
    record_id  NUMBER,
    old_value  VARCHAR2(500),
    new_value  VARCHAR2(500),
    changed_by VARCHAR2(50)  NOT NULL,
    changed_at DATE DEFAULT SYSDATE NOT NULL,
    CONSTRAINT ck_audit_action CHECK (action IN ('INSERT', 'UPDATE', 'DELETE'))
);





--Table10:arrival_alert
CREATE TABLE arrival_alert (
    alert_id       NUMBER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    destination_id NUMBER    NOT NULL,
    origin_id      NUMBER    NOT NULL,
    year_from      NUMBER(4) NOT NULL,
    year_to        NUMBER(4) NOT NULL,
    old_value      NUMBER    NOT NULL,
    new_value      NUMBER    NOT NULL,
    increase_pct   NUMBER(10,2),
    alert_date     DATE DEFAULT SYSDATE NOT NULL,
    status         VARCHAR2(20) DEFAULT 'NEW' NOT NULL,
    CONSTRAINT fk_alert_destination FOREIGN KEY (destination_id) REFERENCES country (country_id),
    CONSTRAINT fk_alert_origin      FOREIGN KEY (origin_id)      REFERENCES country (country_id),
    CONSTRAINT fk_alert_year_from   FOREIGN KEY (year_from)      REFERENCES year_ref (year_value),
    CONSTRAINT fk_alert_year_to     FOREIGN KEY (year_to)        REFERENCES year_ref (year_value),
    CONSTRAINT ck_alert_status      CHECK (status IN ('NEW', 'REVIEWED', 'CLOSED'))
);

---Table11:App_user
CREATE TABLE app_user (
    user_id    NUMBER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    username   VARCHAR2(50)  NOT NULL UNIQUE,
    full_name  VARCHAR2(100),
    role_name  VARCHAR2(30)  NOT NULL,
    created_at DATE DEFAULT SYSDATE NOT NULL,
    CONSTRAINT ck_user_role CHECK (role_name IN ('MIGRATION_ADMIN', 'DATA_ENTRY_USER', 'ANALYST_USER'))
);

--Sequence to six table 
CREATE SEQUENCE seq_migrant_stock     START WITH 1 INCREMENT BY 1;
CREATE SEQUENCE seq_stg_migrant_stock START WITH 1 INCREMENT BY 1;
CREATE SEQUENCE seq_rejected_records  START WITH 1 INCREMENT BY 1;
CREATE SEQUENCE seq_audit_log         START WITH 1 INCREMENT BY 1;
CREATE SEQUENCE seq_arrival_alert     START WITH 1 INCREMENT BY 1;
CREATE SEQUENCE seq_app_user          START WITH 1 INCREMENT BY 1;