-- 11_test_views.sql
-- tests all 6 views respectively

SELECT COUNT(*) FROM v_trade_clean;
SELECT * FROM v_top_commodities ORDER BY tonnes DESC FETCH FIRST 10 ROWS ONLY;
SELECT * FROM v_border_totals ORDER BY tonnes DESC;
SELECT * FROM v_yearly_totals ORDER BY trade_year, flow_type;
SELECT * FROM v_formal_informal ORDER BY trade_year, trade_type;
SELECT * FROM v_seasonality ORDER BY trade_month;