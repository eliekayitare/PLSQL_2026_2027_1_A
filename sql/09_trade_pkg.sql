-- 09_trade_pkg.sql
-- Purpose: the only way to add trade data. 
-- Checks the user, then the rules.
-- Run as TRADE_APP.

CREATE OR REPLACE PACKAGE trade_pkg AS
PROCEDURE add_trade_record(p_username VARCHAR2, p_series_id NUMBER,
p_month DATE, p_value NUMBER, p_common NUMBER, p_status VARCHAR2);
END trade_pkg;
/

CREATE OR REPLACE PACKAGE BODY trade_pkg AS
PROCEDURE add_trade_record(p_username VARCHAR2, p_series_id NUMBER,
p_month DATE, p_value NUMBER, p_common NUMBER, p_status VARCHAR2) IS
v_count NUMBER;
BEGIN
rules_pkg.check_user(p_username, 'WRITE');
SELECT COUNT(*) INTO v_count FROM data_series WHERE series_id = p_series_id;
IF v_count = 0 THEN
RAISE_APPLICATION_ERROR(-20005, 'Rule R5: series ' || p_series_id || ' does not exist');
END IF;
rules_pkg.validate_trade(p_series_id, p_month, p_value, p_common, p_status);
INSERT INTO trade_record (record_id, series_id, month_start, trade_value,
common_quantity, status)
VALUES (seq_trade_record.NEXTVAL, p_series_id, p_month, p_value, p_common, p_status);
COMMIT;
DBMS_OUTPUT.PUT_LINE('Record added for series ' || p_series_id);
END add_trade_record;
END trade_pkg;
/

