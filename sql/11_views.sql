-- 11_views.sql
-- Purpose: clean analysis views.
-- Run as TRADE_APP.

CREATE OR REPLACE VIEW v_trade_clean AS
SELECT tr.record_id, tr.month_start,
EXTRACT(YEAR FROM tr.month_start)  AS trade_year,
EXTRACT(MONTH FROM tr.month_start) AS trade_month,
cm.product_name, bp.border_name,
sc.country_name AS source_country, dc.country_name AS destination_country,
ds.flow_type, ds.trade_type, u.common_unit,
tr.common_quantity, tr.trade_value, tr.status
FROM trade_record tr
JOIN data_series ds ON ds.series_id = tr.series_id
JOIN commodity cm   ON cm.commodity_id = ds.commodity_id
JOIN border_point bp ON bp.border_id = ds.border_id
JOIN country sc     ON sc.country_id = ds.source_country_id
JOIN country dc     ON dc.country_id = ds.destination_country_id
JOIN unit u         ON u.unit_id = ds.unit_id
WHERE tr.status <> 'No Data';


-- Q1: which commodities move the most weight?
CREATE OR REPLACE VIEW v_top_commodities AS
SELECT product_name, ROUND(SUM(common_quantity) / 1000) AS tonnes
FROM v_trade_clean WHERE common_unit = 'kg'
GROUP BY product_name;

-- Q2: formal against informal trade, by year
CREATE OR REPLACE VIEW v_formal_informal AS
SELECT trade_year, trade_type, ROUND(SUM(common_quantity) / 1000) AS tonnes
FROM v_trade_clean WHERE common_unit = 'kg'
GROUP BY trade_year, trade_type;

-- Q3: which border points handle the most?
CREATE OR REPLACE VIEW v_border_totals AS
SELECT border_name, ROUND(SUM(common_quantity) / 1000) AS tonnes
FROM v_trade_clean WHERE common_unit = 'kg'
GROUP BY border_name;

-- Q4: how does trade change year by year (exports, imports, transit)?
CREATE OR REPLACE VIEW v_yearly_totals AS
SELECT trade_year, flow_type, ROUND(SUM(common_quantity) / 1000) AS tonnes
FROM v_trade_clean WHERE common_unit = 'kg'
GROUP BY trade_year, flow_type;

-- Q5: which months are the busiest (average tonnes per year)?
CREATE OR REPLACE VIEW v_seasonality AS
SELECT trade_month,
ROUND(SUM(common_quantity) / 1000 / COUNT(DISTINCT trade_year)) AS avg_tonnes_per_year
FROM v_trade_clean WHERE common_unit = 'kg'
GROUP BY trade_month;