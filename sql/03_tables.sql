-- create country table 
CREATE TABLE country (country_id NUMBER CONSTRAINT pk_country PRIMARY KEY,
 country_name VARCHAR2(60) NOT NULL, country_code VARCHAR2(5) NOT NULL);

-- create border_point table
CREATE TABLE border_point (border_id NUMBER CONSTRAINT pk_border_point PRIMARY KEY,
border_name VARCHAR2(60) NOT NULL, country_id NUMBER NOT NULL
CONSTRAINT fk_border_country REFERENCES country(country_id),
CONSTRAINT uq_border_name UNIQUE (border_name, country_id));

-- create commodity table
CREATE TABLE commodity (commodity_id NUMBER CONSTRAINT pk_commodity PRIMARY KEY,
cpcv2_code VARCHAR2(20) NOT NULL CONSTRAINT uq_commodity_cpcv2 UNIQUE,
product_name VARCHAR2(100) NOT NULL);

-- create unity table
CREATE TABLE unit (unit_id NUMBER CONSTRAINT pk_unit PRIMARY KEY, unit_name VARCHAR2(60) NOT NULL
CONSTRAINT uq_unit_name UNIQUE, unit_type VARCHAR2(10) NOT NULL
CONSTRAINT ck_unit_type CHECK (unit_type IN ('Item','Volume','Weight')),
common_unit  VARCHAR2(5) NOT NULL CONSTRAINT ck_common_unit CHECK (common_unit IN ('ea','L','kg')));

-- create series table
drop table data_series;
CREATE TABLE data_series (series_id NUMBER CONSTRAINT pk_data_series PRIMARY KEY,
series_code VARCHAR2(20) NOT NULL CONSTRAINT uq_series_code UNIQUE, commodity_id NUMBER NOT NULL
CONSTRAINT fk_series_commodity REFERENCES commodity(commodity_id),
border_id NUMBER NOT NULL CONSTRAINT fk_series_border REFERENCES border_point(border_id),
source_country_id NUMBER NOT NULL CONSTRAINT fk_series_source REFERENCES country(country_id),
destination_country_id NUMBER NOT NULL CONSTRAINT fk_series_dest REFERENCES country(country_id),
unit_id NUMBER NOT NULL CONSTRAINT fk_series_unit REFERENCES unit(unit_id),
flow_type VARCHAR2(10) NOT NULL CONSTRAINT ck_flow_type CHECK (flow_type IN ('Export','Import','Transit')),
trade_type VARCHAR2(10) NOT NULL CONSTRAINT ck_trade_type CHECK (trade_type IN ('Formal','Informal')));

-- create trade_record table

CREATE TABLE trade_record (record_id NUMBER CONSTRAINT pk_trade_record PRIMARY KEY,
series_id NUMBER NOT NULL CONSTRAINT fk_trade_series REFERENCES data_series(series_id),
month_start DATE NOT NULL, trade_value NUMBER(18,4) NOT NULL CONSTRAINT ck_trade_value CHECK (trade_value >= 0),
common_quantity NUMBER(18,4) CONSTRAINT ck_common_quantity CHECK (common_quantity >= 0),
status VARCHAR2(12) NOT NULL CONSTRAINT ck_trade_status CHECK (status IN ('Aggregated','Collected','No Data')),
CONSTRAINT uq_trade_series_month UNIQUE (series_id, month_start));
