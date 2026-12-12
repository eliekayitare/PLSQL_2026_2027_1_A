-- 13_report_pkg.sql
-- Purpose: text reports printed with DBMS_OUTPUT.
-- Run as TRADE_APP.

CREATE OR REPLACE PACKAGE report_pkg AS
PROCEDURE print_summary;
PROCEDURE print_top_commodities(p_n NUMBER DEFAULT 5);
PROCEDURE print_yearly_trend(p_flow VARCHAR2 DEFAULT 'Export');
END report_pkg;
/

CREATE OR REPLACE PACKAGE BODY report_pkg AS
PROCEDURE print_summary IS
v_n NUMBER;
v_txt VARCHAR2(40);
BEGIN
DBMS_OUTPUT.PUT_LINE('=== Rwanda cross-border food trade: summary ===');
SELECT COUNT(*) INTO v_n FROM trade_record;
DBMS_OUTPUT.PUT_LINE('Trade records loaded: ' || v_n);
SELECT COUNT(*) INTO v_n FROM trade_record WHERE status <> 'No Data';
DBMS_OUTPUT.PUT_LINE('Records with real data: ' || v_n);
SELECT COUNT(*) INTO v_n FROM rejected_row;
DBMS_OUTPUT.PUT_LINE('Rejected rows: ' || v_n);
SELECT COUNT(*) INTO v_n FROM data_series;
DBMS_OUTPUT.PUT_LINE('Series tracked: ' || v_n);
SELECT TO_CHAR(MIN(month_start), 'YYYY-MM') || ' to ' ||
TO_CHAR(MAX(month_start), 'YYYY-MM') INTO v_txt FROM trade_record;
DBMS_OUTPUT.PUT_LINE('Period covered:          ' || v_txt);
END print_summary;
PROCEDURE print_top_commodities(p_n NUMBER DEFAULT 5) IS
BEGIN
DBMS_OUTPUT.PUT_LINE('=== Top ' || p_n || ' commodities by weight (tonnes) ===');
FOR r IN (SELECT product_name, tonnes FROM v_top_commodities
ORDER BY tonnes DESC FETCH FIRST p_n ROWS ONLY) LOOP
DBMS_OUTPUT.PUT_LINE(RPAD(r.product_name, 34) || TO_CHAR(r.tonnes, '9,999,999'));
END LOOP;
END print_top_commodities;
PROCEDURE print_yearly_trend(p_flow VARCHAR2 DEFAULT 'Export') IS
v_max NUMBER;
v_cnt NUMBER := 0;
BEGIN
IF p_flow NOT IN ('Export', 'Import', 'Transit') THEN
RAISE_APPLICATION_ERROR(-20040, 'Flow must be Export, Import or Transit');
END IF;
SELECT MAX(tonnes) INTO v_max FROM v_yearly_totals WHERE flow_type = p_flow;
DBMS_OUTPUT.PUT_LINE('=== Yearly ' || LOWER(p_flow) || ' weight (tonnes) ===');
FOR r IN (SELECT trade_year, tonnes FROM v_yearly_totals
WHERE flow_type = p_flow ORDER BY trade_year) LOOP
v_cnt := v_cnt + 1;
DBMS_OUTPUT.PUT_LINE(r.trade_year || '  ' || TO_CHAR(r.tonnes, '9,999,999') || '  ' ||
RPAD('#', GREATEST(1, ROUND(r.tonnes / v_max * 30)), '#'));
END LOOP;
IF v_cnt = 0 THEN
DBMS_OUTPUT.PUT_LINE('No data for ' || p_flow);
END IF;
END print_yearly_trend;
END report_pkg;
/

