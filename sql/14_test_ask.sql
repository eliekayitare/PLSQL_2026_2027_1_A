-- 14_test_ask.sql
-- Purpose: try the ask package as the read-only user.
-- Run as ASK_READER.

SET SERVEROUTPUT ON
EXEC trade_app.ask_pkg.ask('Which commodities move the most weight?');
EXEC trade_app.ask_pkg.ask('Which border points are busiest?');
EXEC trade_app.ask_pkg.ask('How much informal trade was there in 2019?');
EXEC trade_app.ask_pkg.ask('How much was imported in 2019?');
EXEC trade_app.ask_pkg.ask('What will the weather be tomorrow?');

--this user cannot read the tables
SELECT * FROM trade_app.trade_record;