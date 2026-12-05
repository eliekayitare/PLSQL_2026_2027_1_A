-- Creates the analytics views: yearly performance, yield per year, year-on-year change, production shares, one view per proposal question, alerts and the load report.

CREATE OR REPLACE VIEW v_item_performance AS
SELECT i.item_id,
       i.item_name,
       i.item_type,
       p.year,
       CASE i.item_type WHEN 'CROP' THEN 'YIELD' WHEN 'LIVE_ANIMAL' THEN 'STOCKS' ELSE 'PRODUCTION' END AS measure,
       CASE i.item_type WHEN 'CROP' THEN p.yield WHEN 'LIVE_ANIMAL' THEN p.stocks ELSE p.production END AS value,
       i.main_unit AS unit,
       p.area_harvested,
       p.production,
       p.yield,
       p.stocks,
       p.status,
       p.record_id
FROM   production_records p
JOIN   items i ON i.item_id = p.item_id
WHERE  i.is_total = 'N';

CREATE OR REPLACE VIEW v_yield_per_year AS
SELECT item_id, item_name, year, area_harvested, production, yield, status
FROM   v_item_performance
WHERE  item_type = 'CROP';

CREATE OR REPLACE VIEW v_yoy_change AS
SELECT item_id, item_name, item_type, measure, unit, year, value, prev_year, prev_value,
       CASE WHEN prev_year = year - 1 AND prev_value > 0
            THEN ROUND((value - prev_value) / prev_value * 100, 2)
       END AS change_pct
FROM  (SELECT item_id, item_name, item_type, measure, unit, year, value,
              LAG(year)  OVER (PARTITION BY item_id ORDER BY year) AS prev_year,
              LAG(value) OVER (PARTITION BY item_id ORDER BY year) AS prev_value
       FROM   v_item_performance
       WHERE  value IS NOT NULL);

CREATE OR REPLACE VIEW v_production_share AS
SELECT item_id, item_name, item_type, year, production,
       ROUND(production / SUM(production) OVER (PARTITION BY year) * 100, 2) AS share_pct,
       RANK() OVER (PARTITION BY year ORDER BY production DESC) AS share_rank
FROM   v_item_performance
WHERE  item_type IN ('CROP', 'ANIMAL_PRODUCT')
AND    production > 0;

CREATE OR REPLACE VIEW v_five_year_change AS
SELECT e.item_id, e.item_name, e.item_type, e.measure, e.unit,
       s.year  AS start_year,
       s.value AS start_value,
       e.year  AS end_year,
       e.value AS end_value,
       ROUND((e.value - s.value) / s.value * 100, 2) AS change_pct,
       ROUND((POWER(e.value / s.value, 1 / 5) - 1) * 100, 2) AS yearly_growth_pct
FROM   v_item_performance e
JOIN   v_item_performance s ON s.item_id = e.item_id AND s.year = e.year - 5
WHERE  e.year = (SELECT MAX(year) FROM production_records)
AND    e.value IS NOT NULL
AND    s.value > 0;

CREATE OR REPLACE VIEW v_q1_next_year AS
SELECT f.item_id, i.item_name, i.item_type, f.measure, i.main_unit AS unit,
       l.year  AS last_year,
       l.value AS last_value,
       f.forecast_year,
       f.predicted_value,
       f.model_name,
       CASE WHEN l.value > 0 THEN ROUND((f.predicted_value - l.value) / l.value * 100, 2) END AS expected_change_pct
FROM   forecasts f
JOIN   items i ON i.item_id = f.item_id
LEFT JOIN v_item_performance l ON l.item_id = f.item_id AND l.year = f.forecast_year - 1;

CREATE OR REPLACE VIEW v_q2_five_year_declines AS
SELECT item_id, item_name, item_type, measure, unit, start_year, start_value, end_year, end_value, change_pct,
       RANK() OVER (ORDER BY change_pct) AS decline_rank
FROM   v_five_year_change
WHERE  change_pct < 0;

CREATE OR REPLACE VIEW v_q3_forecast_falls AS
SELECT item_id, item_name, item_type, measure, unit, last_year, last_value, forecast_year, predicted_value,
       model_name, expected_change_pct,
       RANK() OVER (ORDER BY expected_change_pct) AS fall_rank
FROM   v_q1_next_year
WHERE  expected_change_pct < 0;

CREATE OR REPLACE VIEW v_q4_fastest_growth AS
SELECT f.item_id, f.item_name, f.item_type, f.measure, f.unit,
       f.start_year, f.start_value, f.end_year, f.end_value, f.change_pct, f.yearly_growth_pct,
       y.avg_yoy_pct, y.best_yoy_pct,
       RANK() OVER (ORDER BY f.yearly_growth_pct DESC) AS growth_rank
FROM   v_five_year_change f
LEFT JOIN (SELECT item_id,
                  ROUND(AVG(change_pct), 2) AS avg_yoy_pct,
                  MAX(change_pct)           AS best_yoy_pct
           FROM   v_yoy_change
           WHERE  year > (SELECT MAX(year) - 5 FROM production_records)
           GROUP BY item_id) y ON y.item_id = f.item_id
WHERE  f.change_pct > 0;

CREATE OR REPLACE VIEW v_q5_dependence AS
SELECT year,
       COUNT(*) AS items_produced,
       SUM(CASE WHEN share_rank <= 3 THEN share_pct END) AS top3_share_pct,
       SUM(CASE WHEN share_rank <= 5 THEN share_pct END) AS top5_share_pct,
       ROUND(SUM(POWER(share_pct, 2))) AS concentration_index,
       MAX(CASE WHEN share_rank = 1 THEN item_name END) AS top_item,
       MAX(CASE WHEN share_rank = 1 THEN share_pct END) AS top_item_share_pct
FROM   v_production_share
GROUP BY year;

CREATE OR REPLACE VIEW v_q6_low_output_years AS
SELECT year,
       COUNT(*) AS items_compared,
       COUNT(CASE WHEN change_pct < 0 THEN 1 END) AS items_down,
       ROUND(COUNT(CASE WHEN change_pct < 0 THEN 1 END) / COUNT(*) * 100, 1) AS share_down_pct,
       ROUND(MEDIAN(change_pct), 2) AS median_change_pct,
       RANK() OVER (ORDER BY COUNT(CASE WHEN change_pct < 0 THEN 1 END) / COUNT(*) DESC) AS low_output_rank
FROM   v_yoy_change
WHERE  change_pct IS NOT NULL
GROUP BY year;

CREATE OR REPLACE VIEW v_alerts AS
SELECT a.alert_id, i.item_name, i.item_type, a.alert_year, a.alert_type, a.measure,
       a.compared_value, a.current_value, a.drop_pct, a.status, a.created_at,
       a.action_note, u.username AS closed_by, a.closed_at
FROM   alerts a
JOIN   items i ON i.item_id = a.item_id
LEFT JOIN users u ON u.user_id = a.closed_by;

CREATE OR REPLACE VIEW v_alert_counts AS
SELECT alert_type, measure, status, COUNT(*) AS alerts
FROM   alerts
GROUP BY alert_type, measure, status;

CREATE OR REPLACE VIEW v_load_report AS
SELECT l.run_id, l.started_at, l.finished_at, u.username AS run_by, l.status,
       l.rows_read, l.rows_loaded, l.rows_rejected, r.reason_code, COUNT(r.reject_id) AS rows_with_reason
FROM   load_runs l
JOIN   users u ON u.user_id = l.run_by
LEFT JOIN rejected_records r ON r.run_id = l.run_id
GROUP BY l.run_id, l.started_at, l.finished_at, u.username, l.status,
         l.rows_read, l.rows_loaded, l.rows_rejected, r.reason_code;

SELECT view_name FROM user_views ORDER BY view_name;
