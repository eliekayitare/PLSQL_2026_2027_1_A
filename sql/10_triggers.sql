-- 10_triggers.sql
-- Purpose: triggers that audit and protect the data.
-- Run as TRADE_APP.

CREATE OR REPLACE TRIGGER trg_trade_record_audit
AFTER INSERT OR UPDATE OR DELETE ON trade_record
FOR EACH ROW
DECLARE
v_action VARCHAR2(10);
BEGIN
IF INSERTING THEN
v_action := 'INSERT';
ELSIF UPDATING THEN
v_action := 'UPDATE';
ELSE
v_action := 'DELETE';
END IF;
INSERT INTO trade_history (history_id, table_name, record_id, action,
changed_by, changed_at, old_value, new_value)
VALUES (seq_trade_history.NEXTVAL, 'TRADE_RECORD',
NVL(:NEW.record_id, :OLD.record_id), v_action, USER, SYSDATE,
CASE WHEN v_action <> 'INSERT'
THEN 'value=' || :OLD.trade_value || '; status=' || :OLD.status END,
CASE WHEN v_action <> 'DELETE' THEN
'value=' || :NEW.trade_value || '; status=' || :NEW.status END);
END;
/

-- trigger2
CREATE OR REPLACE TRIGGER trg_trade_record_keys
BEFORE UPDATE ON trade_record
FOR EACH ROW
BEGIN
IF :NEW.series_id <> :OLD.series_id OR :NEW.month_start <> :OLD.month_start THEN
RAISE_APPLICATION_ERROR(-20020, 'A record cannot change its series or month. Delete it and add a new one.');
END IF;
END;
/

-- trigger 3
CREATE OR REPLACE TRIGGER trg_app_user_nodelete
BEFORE DELETE ON app_user
FOR EACH ROW
BEGIN
RAISE_APPLICATION_ERROR(-20021,
'Users cannot be deleted. Set is_active = ''N'' instead.');
END;
/
-- trigger4
-- This one compares a month with the previous month of the same series.
CREATE OR REPLACE TRIGGER trg_trade_record_alert
FOR INSERT OR UPDATE OF trade_value ON trade_record
COMPOUND TRIGGER
TYPE t_rec IS RECORD (series_id NUMBER, month_start DATE, new_value NUMBER);
TYPE t_tab IS TABLE OF t_rec INDEX BY PLS_INTEGER;
g_rows t_tab;
g_n    PLS_INTEGER := 0;
AFTER EACH ROW IS
BEGIN
g_n := g_n + 1;
g_rows(g_n).series_id := :NEW.series_id;
g_rows(g_n).month_start := :NEW.month_start;
g_rows(g_n).new_value := :NEW.trade_value;
END AFTER EACH ROW;
AFTER STATEMENT IS
v_prev NUMBER;
v_pct  NUMBER;
BEGIN
FOR i IN 1 .. g_n LOOP
BEGIN
SELECT trade_value INTO v_prev FROM trade_record WHERE series_id = g_rows(i).series_id
AND month_start = ADD_MONTHS(g_rows(i).month_start, -1);
EXCEPTION
WHEN NO_DATA_FOUND THEN v_prev := NULL;
END;
IF v_prev IS NOT NULL AND v_prev > 0 AND g_rows(i).new_value > 0 THEN
v_pct := ABS(g_rows(i).new_value - v_prev) / v_prev * 100;
IF v_pct > rules_pkg.c_alert_change_pct THEN
INSERT INTO alert (alert_id, series_id, month_start, alert_text, created_at)
VALUES (seq_alert.NEXTVAL, g_rows(i).series_id, g_rows(i).month_start,
'Trade changed by ' || ROUND(v_pct) || '% from the previous month (limit '
|| rules_pkg.c_alert_change_pct || '%)', SYSDATE);
END IF;
END IF;
END LOOP;
g_n := 0;
END AFTER STATEMENT;
END trg_trade_record_alert;
/

