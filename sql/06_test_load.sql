-- Purpose: testing the load procedures to check the results.
-- Run as TRADE_APP
-- it tests packages in 06_load_pkg.sql 

SET SERVEROUTPUT ON

EXEC load_pkg.load_countries;
EXEC load_pkg.load_border_points;

SELECT COUNT(*) AS countries     FROM country;

SELECT COUNT(*) AS border_points FROM border_point;

EXEC load_pkg.load_countries;
EXEC load_pkg.load_border_points;

SET SERVEROUTPUT ON
EXEC load_pkg.load_commodities;
SELECT COUNT(*) FROM commodity;

SELECT COUNT(DISTINCT unit_name),
       COUNT(DISTINCT unit_name || unit_type || common_unit)
FROM ext_trade_raw;


SET SERVEROUTPUT ON
EXEC load_pkg.load_units;
SELECT COUNT(*) FROM unit;

EXEC load_pkg.load_units;

SET SERVEROUTPUT ON
EXEC load_pkg.load_data_series;
SELECT COUNT(*) FROM data_series;

SET SERVEROUTPUT ON
EXEC load_pkg.load_trade_records;
SELECT COUNT(*) FROM trade_record;
SELECT reject_reason, COUNT(*) FROM rejected_row GROUP BY reject_reason;