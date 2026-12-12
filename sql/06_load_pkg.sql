-- 06_load_pkg.sql
-- Purpose: load clean data from ext_trade_raw into the real tables.
-- Run as TRADE_APP.

CREATE OR REPLACE PACKAGE load_pkg AS
PROCEDURE load_countries;
PROCEDURE load_border_points;
PROCEDURE load_commodities;
PROCEDURE load_units;
PROCEDURE load_data_series;
PROCEDURE load_trade_records;
END load_pkg;
/

CREATE OR REPLACE PACKAGE BODY load_pkg AS
PROCEDURE load_countries IS
v_before NUMBER;
v_after  NUMBER;
BEGIN
SELECT COUNT(*) INTO v_before FROM country;
INSERT INTO country (country_id, country_name, country_code)
SELECT seq_country.NEXTVAL, c.name, c.code FROM (SELECT name, MAX(code) AS code
FROM (SELECT TRIM(reporting_country) name, TRIM(reporting_country_code) code FROM ext_trade_raw
UNION ALL
SELECT TRIM(source), TRIM(source_country_code) FROM ext_trade_raw
UNION ALL
SELECT TRIM(destination), TRIM(destination_country_code) FROM ext_trade_raw)
WHERE name IS NOT NULL GROUP BY name) c
WHERE NOT EXISTS (SELECT 1 FROM country x WHERE x.country_name = c.name);
SELECT COUNT(*) INTO v_after FROM country;
COMMIT;
DBMS_OUTPUT.PUT_LINE('Countries loaded: ' || (v_after - v_before));
END load_countries;
PROCEDURE load_border_points IS
v_before NUMBER;
v_after  NUMBER;
BEGIN
SELECT COUNT(*) INTO v_before FROM border_point;
INSERT INTO border_point (border_id, border_name, country_id)
SELECT seq_border_point.NEXTVAL, b.border_name, b.country_id FROM
(SELECT DISTINCT TRIM(r.border_point) AS border_name, c.country_id
FROM ext_trade_raw r JOIN country c ON c.country_name = TRIM(r.reporting_country)
WHERE TRIM(r.border_point) IS NOT NULL) b WHERE NOT EXISTS (SELECT 1 FROM border_point x
WHERE x.border_name = b.border_name AND x.country_id = b.country_id);
SELECT COUNT(*) INTO v_after FROM border_point;
COMMIT;
DBMS_OUTPUT.PUT_LINE('Border points loaded: ' || (v_after - v_before));
END load_border_points;
PROCEDURE load_commodities IS
v_before NUMBER;
v_after  NUMBER;
BEGIN
SELECT COUNT(*) INTO v_before FROM commodity;
INSERT INTO commodity (commodity_id, cpcv2_code, product_name)
SELECT seq_commodity.NEXTVAL, c.code, c.product
FROM (SELECT DISTINCT TRIM(cpcv2) AS code, TRIM(product) AS product
FROM ext_trade_raw WHERE TRIM(cpcv2) IS NOT NULL AND TRIM(product) IS NOT NULL) c
WHERE NOT EXISTS (SELECT 1 FROM commodity x WHERE x.cpcv2_code = c.code);

SELECT COUNT(*) INTO v_after FROM commodity;
COMMIT;
DBMS_OUTPUT.PUT_LINE('Commodities loaded: ' || (v_after - v_before));
END load_commodities;

PROCEDURE load_units IS
v_before NUMBER;
v_after  NUMBER;
BEGIN
SELECT COUNT(*) INTO v_before FROM unit;
INSERT INTO unit (unit_id, unit_name, unit_type, common_unit)
SELECT seq_unit.NEXTVAL, u.unit_name, u.unit_type, u.common_unit
FROM (SELECT DISTINCT TRIM(unit_name) AS unit_name,
TRIM(unit_type) AS unit_type, TRIM(common_unit) AS common_unit
FROM ext_trade_raw WHERE TRIM(unit_name) IS NOT NULL) u
WHERE NOT EXISTS (SELECT 1 FROM unit x WHERE x.unit_name = u.unit_name);
SELECT COUNT(*) INTO v_after FROM unit;
COMMIT;
DBMS_OUTPUT.PUT_LINE('Units loaded: ' || (v_after - v_before));
END load_units;

PROCEDURE load_data_series IS
v_before NUMBER;
v_after  NUMBER;
BEGIN
SELECT COUNT(*) INTO v_before FROM data_series;
INSERT INTO data_series (series_id, series_code, commodity_id, border_id,
source_country_id, destination_country_id, unit_id, flow_type, trade_type)
SELECT seq_data_series.NEXTVAL, s.series_code, s.commodity_id, s.border_id,
s.source_id, s.dest_id, s.unit_id, s.flow_type, s.trade_type
FROM (SELECT DISTINCT TRIM(r.dataseries) AS series_code,
cm.commodity_id, bp.border_id, sc.country_id AS source_id,
dc.country_id AS dest_id, u.unit_id,
TRIM(r.flow_type) AS flow_type, TRIM(r.trade_type) AS trade_type
FROM ext_trade_raw r
JOIN commodity cm ON cm.cpcv2_code = TRIM(r.cpcv2)
JOIN country rc ON rc.country_name = TRIM(r.reporting_country)
JOIN border_point bp ON bp.border_name = TRIM(r.border_point)
AND bp.country_id = rc.country_id
JOIN country sc ON sc.country_name = TRIM(r.source)
JOIN country dc ON dc.country_name = TRIM(r.destination)
JOIN unit u ON u.unit_name = TRIM(r.unit_name)) s
WHERE NOT EXISTS (SELECT 1 FROM data_series x WHERE x.series_code = s.series_code);
SELECT COUNT(*) INTO v_after FROM data_series;
COMMIT;
DBMS_OUTPUT.PUT_LINE('Series loaded: ' || (v_after - v_before));
END load_data_series;

PROCEDURE load_trade_records IS
v_read       NUMBER;
v_before     NUMBER;
v_after      NUMBER;
v_rej_before NUMBER;
v_rej_after  NUMBER;
BEGIN
SELECT COUNT(*) INTO v_read FROM ext_trade_raw;
SELECT COUNT(*) INTO v_before FROM trade_record;
SELECT COUNT(*) INTO v_rej_before FROM rejected_row;

-- Step 1: keep the bad rows, with the reason
INSERT INTO rejected_row (reject_id, source_line, reject_reason)
SELECT seq_rejected_row.NEXTVAL, x.line, x.reason
FROM (SELECT 'dataseries=' || r.dataseries || '; month=' || r.start_date ||
'; value=' || r.value || '; common_quantity=' || r.common_unit_quantity AS line,
'Value is above 0 but common quantity is 0' AS reason
FROM ext_trade_raw r
WHERE TO_NUMBER(r.value) > 0
AND NVL(TO_NUMBER(r.common_unit_quantity DEFAULT NULL ON CONVERSION ERROR), -1) = 0) x
WHERE NOT EXISTS (SELECT 1 FROM rejected_row j
WHERE j.source_line = x.line AND j.reject_reason = x.reason);

-- Step 2: load the good rows
INSERT INTO trade_record (record_id, series_id, month_start, trade_value,
common_quantity, status)
SELECT seq_trade_record.NEXTVAL, t.series_id, t.month_start, t.trade_value,
t.common_quantity, t.status
FROM (SELECT ds.series_id,
TO_DATE(r.start_date, 'YYYY-MM-DD') AS month_start,
TO_NUMBER(r.value) AS trade_value,
TO_NUMBER(r.common_unit_quantity DEFAULT NULL ON CONVERSION ERROR) AS common_quantity,
TRIM(r.status) AS status
FROM ext_trade_raw r
JOIN data_series ds ON ds.series_code = TRIM(r.dataseries)
WHERE NOT (TO_NUMBER(r.value) > 0
AND NVL(TO_NUMBER(r.common_unit_quantity DEFAULT NULL ON CONVERSION ERROR), -1) = 0)) t
WHERE NOT EXISTS (SELECT 1 FROM trade_record x
WHERE x.series_id = t.series_id AND x.month_start = t.month_start);

SELECT COUNT(*) INTO v_after FROM trade_record;
SELECT COUNT(*) INTO v_rej_after FROM rejected_row;
COMMIT;

-- The load report
DBMS_OUTPUT.PUT_LINE('Rows read from file: ' || v_read);
DBMS_OUTPUT.PUT_LINE('Loaded this run: ' || (v_after - v_before));
DBMS_OUTPUT.PUT_LINE('Rejected this run: ' || (v_rej_after - v_rej_before));
FOR rec IN (SELECT reject_reason, COUNT(*) AS n FROM rejected_row
GROUP BY reject_reason) LOOP
DBMS_OUTPUT.PUT_LINE('  Reason: ' || rec.reject_reason || ' (' || rec.n || ' rows)');
END LOOP;
END load_trade_records;

END load_pkg;
/

