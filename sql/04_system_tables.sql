-- Purpose:tables for users, roles and rejected rows.
-- Run as TRADE_APP.
-- create app_role table
CREATE TABLE app_role (role_id NUMBER CONSTRAINT pk_app_role PRIMARY KEY,
role_name VARCHAR2(30) NOT NULL CONSTRAINT uq_role_name UNIQUE
CONSTRAINT ck_role_name CHECK (role_name IN ('Administrator','Trade Officer','Food Security Analyst','Trader')));

-- create app_user
CREATE TABLE app_user (user_id NUMBER CONSTRAINT pk_app_user PRIMARY KEY,
username VARCHAR2(30) NOT NULL CONSTRAINT uq_username UNIQUE, role_id NUMBER NOT NULL
CONSTRAINT fk_user_role REFERENCES app_role(role_id), is_active CHAR(1) DEFAULT 'Y' NOT NULL
CONSTRAINT ck_user_active CHECK (is_active IN ('Y','N')));

-- create rejected_row table
CREATE TABLE rejected_row (reject_id NUMBER CONSTRAINT pk_rejected_row PRIMARY KEY,
source_line VARCHAR2(4000), reject_reason VARCHAR2(200) NOT NULL,
rejected_at DATE DEFAULT SYSDATE NOT NULL);

-- create table trade_history
CREATE TABLE trade_history (history_id NUMBER CONSTRAINT pk_trade_history PRIMARY KEY,
table_name VARCHAR2(30) NOT NULL, record_id NUMBER, action VARCHAR2(10) NOT NULL
CONSTRAINT ck_history_action CHECK (action IN ('INSERT','UPDATE','DELETE')),
changed_by VARCHAR2(30) NOT NULL, changed_at DATE DEFAULT SYSDATE NOT NULL,
old_value VARCHAR2(4000), new_value VARCHAR2(4000));

-- create alert table
CREATE TABLE alert (alert_id NUMBER CONSTRAINT pk_alert PRIMARY KEY,
series_id NUMBER NOT NULL CONSTRAINT fk_alert_series REFERENCES data_series(series_id),
month_start  DATE NOT NULL, alert_text VARCHAR2(500) NOT NULL, created_at DATE DEFAULT SYSDATE NOT NULL);

-- create forecast table
CREATE TABLE forecast (forecast_id NUMBER CONSTRAINT pk_forecast PRIMARY KEY,
series_id NUMBER NOT NULL CONSTRAINT fk_forecast_series REFERENCES data_series(series_id),
month_start DATE NOT NULL, method VARCHAR2(20) NOT NULL CONSTRAINT ck_forecast_method
CHECK (method IN ('Moving Average','Linear Regression')), predicted_value  NUMBER(18,4) NOT NULL);


