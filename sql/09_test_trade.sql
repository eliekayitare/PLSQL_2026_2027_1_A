-- 09_test_trade.sql
-- Purpose: try add_trade_record with good and bad input. 
-- Run as TRADE_APP.

SET SERVEROUTPUT ON
EXEC trade_pkg.add_trade_record('officer1', 1, DATE '2014-01-01', 100, 100, 'Collected');
EXEC trade_pkg.add_trade_record('oldofficer', 1, DATE '2014-02-01', 100, 100, 'Collected');
EXEC trade_pkg.add_trade_record('trader1', 1, DATE '2014-02-01', 100, 100, 'Collected');
EXEC trade_pkg.add_trade_record('officer1', 99999, DATE '2014-02-01', 100, 100, 'Collected');

DELETE FROM trade_record WHERE series_id = 1 AND month_start = DATE '2014-01-01';
COMMIT;
SELECT COUNT(*) FROM trade_record;