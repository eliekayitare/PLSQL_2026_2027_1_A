-- 08_rules_pkg.sql
-- Purpose: business rules with clear error messages.
--Run as TRADE_APP

CREATE OR REPLACE PACKAGE rules_pkg AS
c_alert_change_pct CONSTANT NUMBER := 200;
PROCEDURE check_user(p_username VARCHAR2, p_action VARCHAR2);
PROCEDURE validate_trade(p_series_id NUMBER, p_month DATE,
p_value NUMBER, p_common NUMBER, p_status VARCHAR2);
END rules_pkg;
/

CREATE OR REPLACE PACKAGE BODY rules_pkg AS
PROCEDURE check_user(p_username VARCHAR2, p_action VARCHAR2) IS
v_active VARCHAR2(1);
v_role VARCHAR2(30);
BEGIN
BEGIN
SELECT u.is_active, r.role_name INTO v_active, v_role
FROM app_user u JOIN app_role r ON r.role_id = u.role_id
WHERE u.username = p_username;
EXCEPTION
WHEN NO_DATA_FOUND THEN
RAISE_APPLICATION_ERROR(-20010, 'Access denied: user ' || p_username || ' does not exist');
END;
IF v_active = 'N' THEN
RAISE_APPLICATION_ERROR(-20011, 'Access denied: user ' || p_username || ' is inactive');
END IF;
IF p_action = 'WRITE' AND v_role NOT IN ('Administrator', 'Trade Officer') THEN
RAISE_APPLICATION_ERROR(-20012, 'Access denied: role ' || v_role || ' cannot change trade data');
END IF;
END check_user;
PROCEDURE validate_trade(p_series_id NUMBER, p_month DATE,
p_value NUMBER, p_common NUMBER, p_status VARCHAR2) IS
v_count NUMBER;
BEGIN
IF p_value < 0 THEN
RAISE_APPLICATION_ERROR(-20001, 'Rule R1: trade value cannot be negative');
END IF;
IF p_month > TRUNC(SYSDATE) THEN
RAISE_APPLICATION_ERROR(-20002, 'Rule R2: month cannot be in the future');
END IF;
IF p_value > 0 AND NVL(p_common, 0) = 0 THEN
RAISE_APPLICATION_ERROR(-20003, 'Rule R3: a value above 0 needs a common quantity above 0');
END IF;
SELECT COUNT(*) INTO v_count FROM trade_record
WHERE series_id = p_series_id AND month_start = p_month;
IF v_count > 0 THEN
RAISE_APPLICATION_ERROR(-20004, 'Rule R4: this series already has a record for this month');
END IF;
END validate_trade;

END rules_pkg;
/

