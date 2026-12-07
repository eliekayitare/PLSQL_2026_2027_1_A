-- ============================================================================
-- AgriHub Rwanda - Step 7: Analytical & Predictive Views (All Values in RWF)
-- ============================================================================

-- 1. Crop & District Harvest Revenue and Post-Harvest Risk Summary (RWF)
CREATE OR REPLACE VIEW vw_crop_district_summary_rwf AS
SELECT f.province,
       f.district,
       h.crop_name_en,
       h.crop_name_rw,
       COUNT(h.harvest_id) AS harvest_entries,
       ROUND(SUM(h.produced_kg), 2) AS total_produced_kg,
       ROUND(SUM(h.sold_kg), 2) AS total_sold_kg,
       ROUND(SUM(h.stored_kg), 2) AS total_stored_kg,
       ROUND(SUM(h.post_harvest_loss_kg), 2) AS total_loss_kg,
       ROUND(AVG(h.price_per_kg_rwf), 2) AS avg_price_per_kg_rwf,
       ROUND(SUM(h.sold_kg * h.price_per_kg_rwf), 2) AS gross_sales_rwf,
       ROUND(AVG(h.moisture_pct), 2) AS avg_moisture_pct,
       SUM(CASE WHEN h.moisture_pct > 13.0 THEN 1 ELSE 0 END) AS high_moisture_lots
  FROM harvest_records h
  JOIN farmers f ON f.household_id = h.household_id
 GROUP BY f.province, f.district, h.crop_name_en, h.crop_name_rw;

-- 2. Household Seasonal Net Profit & Progress Trend (RWF)
CREATE OR REPLACE VIEW vw_household_seasonal_profit_rwf AS
SELECT ff.household_id,
       u.full_name AS farmer_name,
       f.district,
       ff.season_label,
       ROUND(SUM(CASE WHEN ff.entry_type = 'REVENUE' THEN ff.amount_rwf ELSE 0 END), 2) AS total_revenue_rwf,
       ROUND(SUM(CASE WHEN ff.entry_type = 'EXPENSE' THEN ff.amount_rwf ELSE 0 END), 2) AS total_expense_rwf,
       ROUND(SUM(CASE WHEN ff.entry_type = 'REVENUE' THEN ff.amount_rwf ELSE -ff.amount_rwf END), 2) AS net_profit_rwf
  FROM farm_finances ff
  JOIN farmers f ON f.household_id = ff.household_id
  LEFT JOIN app_users u ON u.user_id = f.user_id
 GROUP BY ff.household_id, u.full_name, f.district, ff.season_label;

-- 3. Plot Soil Acidity & Active Irrigation Alert Monitor
CREATE OR REPLACE VIEW vw_plot_agronomy_climate_risk AS
WITH latest_soil AS (
    SELECT plot_id,
           soil_ph,
           lime_applied,
           ROW_NUMBER() OVER (PARTITION BY plot_id ORDER BY soil_test_id DESC) AS rn
      FROM soil_tests
),
latest_alert AS (
    SELECT plot_id,
           severity_level,
           dry_spell_days,
           alert_message,
           ROW_NUMBER() OVER (PARTITION BY plot_id ORDER BY alert_id DESC) AS rn
      FROM irrigation_alerts
     WHERE acknowledged = 'N'
)
SELECT p.plot_id,
       f.district,
       p.primary_crop_a,
       ls.soil_ph AS latest_soil_ph,
       ls.lime_applied,
       CASE WHEN ls.soil_ph < 5.5 THEN 'ACIDIC_NEEDS_LIME' ELSE 'OPTIMAL' END AS soil_status,
       la.severity_level AS alert_severity,
       la.dry_spell_days,
       la.alert_message
  FROM farm_plots p
  JOIN farmers f ON f.household_id = p.household_id
  LEFT JOIN latest_soil ls
         ON ls.plot_id = p.plot_id AND ls.rn = 1
  LEFT JOIN latest_alert la
         ON la.plot_id = p.plot_id AND la.rn = 1;

-- 4. Predictive Irrigation Advisory View (7-Day vs 14-Day Rainfall & ET0 Deficit)
CREATE OR REPLACE VIEW vw_irrigation_forecast_advisory AS
WITH latest_obs AS (
    SELECT MAX(obs_date) AS max_date FROM weather_observations
),
recent_weather AS (
    SELECT ROUND(SUM(CASE WHEN w.obs_date > lo.max_date - 7  THEN w.precipitation_mm ELSE 0 END), 2) AS rain_last_7d_mm,
           ROUND(SUM(CASE WHEN w.obs_date > lo.max_date - 14 THEN w.precipitation_mm ELSE 0 END), 2) AS rain_last_14d_mm,
           ROUND(SUM(CASE WHEN w.obs_date > lo.max_date - 7  THEN NVL(w.et0_mm, 4.0) ELSE 0 END), 2) AS et0_last_7d_mm,
           ROUND(AVG(CASE WHEN w.obs_date > lo.max_date - 7  THEN w.temp_max_c END), 1) AS avg_max_temp_7d_c
      FROM weather_observations w
      CROSS JOIN latest_obs lo
     WHERE w.obs_date > lo.max_date - 14
)
SELECT p.plot_id,
       f.household_id,
       f.district,
       p.agro_zone,
       p.primary_crop_a AS crop_name,
       p.irrigation_practiced,
       p.irrigation_technique,
       rw.rain_last_7d_mm,
       rw.rain_last_14d_mm,
       rw.et0_last_7d_mm,
       rw.avg_max_temp_7d_c,
       GREATEST(ROUND(rw.et0_last_7d_mm - rw.rain_last_7d_mm, 1), 0) AS water_deficit_7d_mm,
       CASE
           WHEN rw.rain_last_7d_mm < 5.0 AND (rw.et0_last_7d_mm - rw.rain_last_7d_mm) > 15.0 THEN 'IMMEDIATE_IRRIGATION'
           WHEN rw.rain_last_14d_mm < 15.0 THEN 'SCHEDULE_WITHIN_48H'
           ELSE 'ADEQUATE_RAINFALL'
       END AS predicted_action,
       GREATEST(ROUND(rw.et0_last_7d_mm - rw.rain_last_7d_mm, 1), 0) AS recommended_water_mm
  FROM farm_plots p
  JOIN farmers f ON f.household_id = p.household_id
  CROSS JOIN recent_weather rw;
