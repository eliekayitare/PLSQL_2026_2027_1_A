-- Creates the v_ai_ views that the ask feature may read, describes each one for Gemini, and gives AI_READER SELECT on these views only.

CREATE OR REPLACE VIEW v_ai_item_yearly AS
SELECT item_name, item_type, year, measure, value, unit,
       area_harvested AS area_harvested_ha,
       production     AS production_tonnes,
       yield          AS yield_t_per_ha,
       stocks         AS live_animals,
       status         AS record_status
FROM   v_item_performance;

CREATE OR REPLACE VIEW v_ai_yearly_change AS
SELECT item_name, item_type, measure, unit, year, value,
       prev_value AS previous_year_value,
       change_pct
FROM   v_yoy_change
WHERE  change_pct IS NOT NULL;

CREATE OR REPLACE VIEW v_ai_five_year_change AS
SELECT item_name, item_type, measure, unit, start_year, start_value, end_year, end_value,
       change_pct, yearly_growth_pct
FROM   v_five_year_change;

CREATE OR REPLACE VIEW v_ai_forecasts AS
SELECT q.item_name, q.item_type, q.measure, q.unit, q.last_year, q.last_value,
       q.forecast_year, q.predicted_value, q.expected_change_pct,
       q.model_name AS method,
       e.mae        AS test_error_mae,
       e.test_start_year,
       e.test_end_year
FROM   v_q1_next_year q
LEFT JOIN prediction_eval e
       ON e.item_id = q.item_id AND e.measure = q.measure AND e.is_chosen = 'Y';

CREATE OR REPLACE VIEW v_ai_production_share AS
SELECT year, item_name, item_type,
       production AS production_tonnes,
       share_pct, share_rank
FROM   v_production_share;

CREATE OR REPLACE VIEW v_ai_dependence AS
SELECT year, items_produced, top3_share_pct, top5_share_pct, top_item, top_item_share_pct
FROM   v_q5_dependence;

CREATE OR REPLACE VIEW v_ai_low_output_years AS
SELECT year, items_compared, items_down, share_down_pct, median_change_pct, low_output_rank
FROM   v_q6_low_output_years;

CREATE OR REPLACE VIEW v_ai_alerts AS
SELECT item_name, item_type, alert_year, alert_type, measure,
       compared_value, current_value,
       drop_pct AS gap_pct,
       status
FROM   v_alerts;

COMMENT ON TABLE v_ai_item_yearly IS
  'One row per item and year from 1961 to 2024 (FAOSTAT, Rwanda). measure/value is the main figure: YIELD in t/ha for crops, STOCKS (number of animals) for live animals, PRODUCTION in tonnes for animal and processed products.';
COMMENT ON TABLE v_ai_yearly_change IS
  'Change of each item''s main measure from the previous year, in percent (negative means it fell).';
COMMENT ON TABLE v_ai_five_year_change IS
  'Change of each item''s main measure over the last five years (2019 to 2024), total and per year, in percent.';
COMMENT ON TABLE v_ai_forecasts IS
  'Forecast of each item''s main measure for next year (2025), the method chosen (linear regression or random forest), its test error (MAE on 2020 to 2024) and the expected change from the last actual year.';
COMMENT ON TABLE v_ai_production_share IS
  'Each crop''s and animal product''s share of total production in tonnes per year, in percent, with its rank (1 = largest).';
COMMENT ON TABLE v_ai_dependence IS
  'Per year, how much of total production comes from the top 3 and top 5 items, and the largest item.';
COMMENT ON TABLE v_ai_low_output_years IS
  'Per year, how many items fell compared with the previous year and the median change. low_output_rank 1 is the year when the largest share of items fell.';
COMMENT ON TABLE v_ai_alerts IS
  'Alerts raised by the system: YEARLY_DROP when a value fell more than the admin''s threshold from the previous year, BELOW_FORECAST when it is far below the stored forecast. gap_pct is the size of the fall. status is OPEN or CLOSED.';

GRANT SELECT ON v_ai_item_yearly      TO ai_reader;
GRANT SELECT ON v_ai_yearly_change    TO ai_reader;
GRANT SELECT ON v_ai_five_year_change TO ai_reader;
GRANT SELECT ON v_ai_forecasts        TO ai_reader;
GRANT SELECT ON v_ai_production_share TO ai_reader;
GRANT SELECT ON v_ai_dependence       TO ai_reader;
GRANT SELECT ON v_ai_low_output_years TO ai_reader;
GRANT SELECT ON v_ai_alerts           TO ai_reader;

SELECT grantee, table_name, privilege
FROM   user_tab_privs_made
WHERE  grantee = 'AI_READER'
ORDER BY table_name;
