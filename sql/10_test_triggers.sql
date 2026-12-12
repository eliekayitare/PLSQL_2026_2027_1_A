-- 10_test_triggers.sql
-- Purpose: try each trigger. 
-- Run as TRADE_APP.
-- Every test cleans up after itself, so the data stays at 9,029 records.

-- Trigger 1: audit (insert, update, delete are logged)
EXEC trade_pkg.add_trade_record('officer1', 1, DATE '2014-01-01', 100, 100, 'Collected');
UPDATE trade_record SET trade_value = 150 WHERE series_id = 1 AND month_start = DATE '2014-01-01';
DELETE FROM trade_record WHERE series_id = 1 AND month_start = DATE '2014-01-01';
COMMIT;
SELECT history_id, action, record_id, changed_by, old_value, new_value
FROM trade_history ORDER BY history_id;

-- Trigger 2: a record cannot change its month 
UPDATE trade_record SET month_start = DATE '2015-03-01'
WHERE series_id = 1 AND month_start = DATE '2015-01-01';

-- Trigger 3: a user cannot be deleted 
DELETE FROM app_user WHERE username = 'trader1';

-- Trigger 4: a big monthly change creates an alert
UPDATE trade_record SET trade_value = 690
WHERE series_id = 107 AND month_start = DATE '2016-06-01';
COMMIT;
SELECT * FROM alert;

-- Cleanup for trigger 4: restore the value and clear the alert
UPDATE trade_record SET trade_value = 56
WHERE series_id = 107 AND month_start = DATE '2016-06-01';
DELETE FROM alert;
COMMIT;