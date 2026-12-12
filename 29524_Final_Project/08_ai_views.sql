-- =====================================================================
-- Urban Waste & Recycling Monitoring System
-- 08_ai_views.sql : the ONLY views the "Ask your system" AI may read
-- Run with F5 after 07_analysis.sql.
-- The AI notebook may read only these views (SELECT only, read-only
-- transaction). It never sees the base tables and can never change data.
-- =====================================================================
SET DEFINE OFF

CREATE OR REPLACE VIEW v_ai_city_summary AS
SELECT city_name, state_name, city_category, records,
       avg_daily_tons, avg_recycling_pct, avg_landfill_pct, avg_landfill_remaining
FROM v_city_summary;

CREATE OR REPLACE VIEW v_ai_yearly AS
SELECT record_year, avg_tons AS avg_daily_tons, avg_recycling_pct, avg_landfill_pct
FROM v_yearly_avg;

CREATE OR REPLACE VIEW v_ai_waste_type AS
SELECT waste_type, avg_daily_tons, avg_recycling_pct, avg_composting_pct, avg_landfill_pct
FROM v_waste_type_summary;

CREATE OR REPLACE VIEW v_ai_city_category AS
SELECT city_category, avg_daily_tons, avg_recycling_pct, avg_landfill_pct,
       avg_collection_eff_pct, avg_cost_per_ton_inr
FROM v_category_summary;

CREATE OR REPLACE VIEW v_ai_city_warnings AS
SELECT c.city_name, c.state_name, w.warning_level, w.reason,
       w.predicted_2027 AS predicted_daily_tons_2027, w.growth_pct, w.remaining_pct AS landfill_remaining_pct
FROM city_warnings w JOIN cities c ON c.city_id = w.city_id;

CREATE OR REPLACE VIEW v_ai_forecast AS
SELECT forecast_year, moving_avg_forecast, linear_forecast FROM v_forecast_2027;

CREATE OR REPLACE VIEW v_ai_bins AS
SELECT b.bin_code, a.area_name, w.category_name AS waste_category,
       b.fill_level_pct, b.status AS bin_status
FROM bins b JOIN areas a ON a.area_id = b.area_id
            JOIN waste_categories w ON w.category_id = b.category_id;

CREATE OR REPLACE VIEW v_ai_load_report AS
SELECT target_table, rows_in_staging, rows_loaded, rows_rejected FROM v_load_report;

-- check: all 8 views answer
SELECT 'v_ai_city_summary' AS view_name, COUNT(*) AS n FROM v_ai_city_summary
UNION ALL SELECT 'v_ai_yearly', COUNT(*) FROM v_ai_yearly
UNION ALL SELECT 'v_ai_waste_type', COUNT(*) FROM v_ai_waste_type
UNION ALL SELECT 'v_ai_city_category', COUNT(*) FROM v_ai_city_category
UNION ALL SELECT 'v_ai_city_warnings', COUNT(*) FROM v_ai_city_warnings
UNION ALL SELECT 'v_ai_forecast', COUNT(*) FROM v_ai_forecast
UNION ALL SELECT 'v_ai_bins', COUNT(*) FROM v_ai_bins
UNION ALL SELECT 'v_ai_load_report', COUNT(*) FROM v_ai_load_report;
