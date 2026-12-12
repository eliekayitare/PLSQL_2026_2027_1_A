-- 14_ask_pkg.sql
-- Purpose: answer questions using only the views. Run as TRADE_APP.
-- AUTHID CURRENT_USER: it runs with the rights of whoever calls it.

CREATE OR REPLACE PACKAGE ask_pkg AUTHID CURRENT_USER AS
PROCEDURE ask(p_question VARCHAR2);
END ask_pkg;
/

CREATE OR REPLACE PACKAGE BODY ask_pkg AS
PROCEDURE ask(p_question VARCHAR2) IS
v_q VARCHAR2(500) := LOWER(p_question);
v_year NUMBER := TO_NUMBER(REGEXP_SUBSTR(v_q, '(19|20)[0-9]{2}'));
v_flow VARCHAR2(10);
v_n NUMBER := 0;
BEGIN
DBMS_OUTPUT.PUT_LINE('Question: ' || p_question);
IF INSTR(v_q, 'import') > 0 THEN v_flow := 'Import';
ELSIF INSTR(v_q, 'transit') > 0 THEN v_flow := 'Transit';
ELSIF INSTR(v_q, 'export') > 0 THEN v_flow := 'Export';
END IF;
IF INSTR(v_q, 'commodit') > 0 OR INSTR(v_q, 'product') > 0 THEN
FOR r IN (SELECT product_name, tonnes FROM trade_app.v_top_commodities
ORDER BY tonnes DESC FETCH FIRST 5 ROWS ONLY) LOOP
v_n := v_n + 1;
DBMS_OUTPUT.PUT_LINE(RPAD(r.product_name, 34) || TO_CHAR(r.tonnes, '9,999,999') || ' t');
END LOOP;
ELSIF INSTR(v_q, 'border') > 0 THEN
FOR r IN (SELECT border_name, tonnes FROM trade_app.v_border_totals
ORDER BY tonnes DESC FETCH FIRST 5 ROWS ONLY) LOOP
v_n := v_n + 1;
DBMS_OUTPUT.PUT_LINE(RPAD(r.border_name, 34) || TO_CHAR(r.tonnes, '9,999,999') || ' t');
END LOOP;
ELSIF INSTR(v_q, 'formal') > 0 THEN
FOR r IN (SELECT trade_year, trade_type, tonnes FROM trade_app.v_formal_informal
WHERE v_year IS NULL OR trade_year = v_year
ORDER BY trade_year, trade_type) LOOP
v_n := v_n + 1;
DBMS_OUTPUT.PUT_LINE(r.trade_year || ' ' || RPAD(r.trade_type, 10) ||
TO_CHAR(r.tonnes, '9,999,999') || ' t');
END LOOP;
ELSIF INSTR(v_q, 'season') > 0 OR INSTR(v_q, 'month') > 0 THEN
FOR r IN (SELECT trade_month, avg_tonnes_per_year FROM trade_app.v_seasonality
ORDER BY trade_month) LOOP
v_n := v_n + 1;
DBMS_OUTPUT.PUT_LINE('Month ' || LPAD(r.trade_month, 2) || '  ' ||
TO_CHAR(r.avg_tonnes_per_year, '9,999,999') || ' t per year');
END LOOP;
ELSIF v_year IS NOT NULL OR v_flow IS NOT NULL THEN
FOR r IN (SELECT trade_year, flow_type, tonnes FROM trade_app.v_yearly_totals
WHERE (v_year IS NULL OR trade_year = v_year)
AND (v_flow IS NULL OR flow_type = v_flow)
 ORDER BY trade_year, flow_type) LOOP
v_n := v_n + 1;
DBMS_OUTPUT.PUT_LINE(r.trade_year || ' ' || RPAD(r.flow_type, 10) ||
TO_CHAR(r.tonnes, '9,999,999') || ' t');
END LOOP;
ELSE
DBMS_OUTPUT.PUT_LINE('I cannot answer that. I can answer about: commodities, ' ||
'border points, formal vs informal trade, seasons, and exports/imports/transit by year.');
RETURN;
END IF;
IF v_n = 0 THEN
DBMS_OUTPUT.PUT_LINE('No data found for this question in the database.');
END IF;
END ask;
END ask_pkg;
/


