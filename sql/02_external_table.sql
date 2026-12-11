-- 02_external_table.sql
-- Purpose: read the raw CSV(rows) as a table, all columns as text

CREATE TABLE ext_trade_raw (reporting_country VARCHAR2(4000), reporting_country_code VARCHAR2(4000),
border_point VARCHAR2(4000), source VARCHAR2(4000),
source_country_code VARCHAR2(4000), destination VARCHAR2(4000),
destination_country_code VARCHAR2(4000), cpcv2 VARCHAR2(4000),
product VARCHAR2(4000), indicator_name VARCHAR2(4000),
start_date VARCHAR2(4000), period_date VARCHAR2(4000),
value VARCHAR2(4000), flow_type VARCHAR2(4000),
trade_type VARCHAR2(4000), collection_status VARCHAR2(4000),
source_organization VARCHAR2(4000), source_document VARCHAR2(4000),
dataseries_name VARCHAR2(4000), dataseries VARCHAR2(4000),
unit VARCHAR2(4000), unit_type VARCHAR2(4000),
unit_name VARCHAR2(4000), status VARCHAR2(4000),
common_unit VARCHAR2(4000), common_unit_quantity VARCHAR2(4000),
reporting_country_geographic_group VARCHAR2(4000),
reporting_country_fewsnet_region VARCHAR2(4000),
source_geographic_group VARCHAR2(4000),
source_fewsnet_region VARCHAR2(4000),
destination_geographic_group VARCHAR2(4000),
destination_fewsnet_region VARCHAR2(4000),
id VARCHAR2(4000), value_one_month_ago VARCHAR2(4000),
value_one_year_ago VARCHAR2(4000), value_two_years_ago VARCHAR2(4000),
value_three_years_ago VARCHAR2(4000), value_four_years_ago VARCHAR2(4000),
value_five_years_ago VARCHAR2(4000), two_year_average VARCHAR2(4000),
five_year_average VARCHAR2(4000),
pct_change_from_one_month_ago VARCHAR2(4000),
pct_change_from_one_year_ago VARCHAR2(4000),
pct_change_from_five_year_average VARCHAR2(4000),
collection_schedule VARCHAR2(4000), data_usage_policy VARCHAR2(4000))
ORGANIZATION EXTERNAL (
TYPE ORACLE_LOADER
DEFAULT DIRECTORY trade_dir
ACCESS PARAMETERS (
RECORDS DELIMITED BY NEWLINE
SKIP 1
FIELDS TERMINATED BY ',' OPTIONALLY ENCLOSED BY '"'
MISSING FIELD VALUES ARE NULL)
LOCATION ('SA_XBT_trade_dataset.csv'))
REJECT LIMIT UNLIMITED;


