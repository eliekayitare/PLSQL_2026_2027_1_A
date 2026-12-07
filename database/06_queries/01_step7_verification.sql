-- ============================================================================
-- AgriHub Rwanda - Part 7: Verification & Analytical Queries (All Values in RWF)
-- ============================================================================

-- 1. Trigger Dry-Spell Alert Evaluation (14-Day Window)
SET SERVEROUTPUT ON SIZE UNLIMITED
DECLARE
    v_alerts_created NUMBER := 0;
    v_ref_date       DATE;
BEGIN
    SELECT MAX(obs_date) INTO v_ref_date FROM weather_observations;
    agrihub_climate_pkg.pr_evaluate_dry_spell(
        p_ref_date         => NVL(v_ref_date, TRUNC(SYSDATE)),
        p_window_days      => 14,
        p_dry_threshold_mm => 2.0,
        p_alerts_created   => v_alerts_created
    );
    COMMIT;
    DBMS_OUTPUT.PUT_LINE('Dry-spell evaluation completed. New alerts created: ' || v_alerts_created);
END;
/

-- 2. Crop & District Gross Sales Summary (RWF)
SELECT province,
       district,
       crop_name_en,
       crop_name_rw,
       harvest_entries,
       total_produced_kg,
       total_sold_kg,
       avg_price_per_kg_rwf,
       gross_sales_rwf,
       avg_moisture_pct,
       high_moisture_lots
  FROM vw_crop_district_summary_rwf
 ORDER BY gross_sales_rwf DESC NULLS LAST;

-- 3. Household Seasonal Net Profit Trend (RWF)
SELECT household_id,
       farmer_name,
       district,
       season_label,
       total_revenue_rwf,
       total_expense_rwf,
       net_profit_rwf
  FROM vw_household_seasonal_profit_rwf
 ORDER BY net_profit_rwf DESC NULLS LAST
 FETCH FIRST 25 ROWS ONLY;

-- 4. Predictive Irrigation Advisory (7-Day vs 14-Day Rainfall & ET0 Deficit)
SELECT plot_id,
       household_id,
       district,
       agro_zone,
       crop_name,
       irrigation_practiced,
       irrigation_technique,
       rain_last_7d_mm,
       rain_last_14d_mm,
       et0_last_7d_mm,
       water_deficit_7d_mm,
       predicted_action,
       recommended_water_mm
  FROM vw_irrigation_forecast_advisory
 ORDER BY recommended_water_mm DESC NULLS LAST, plot_id
 FETCH FIRST 25 ROWS ONLY;

-- 5. Autonomous Audit Trail & Blocked Violations
SELECT log_id,
       TO_CHAR(log_timestamp, 'YYYY-MM-DD HH24:MI:SS') AS log_timestamp,
       actor_user_id,
       table_name,
       action_type,
       status,
       SUBSTR(details, 1, 95) AS details_preview
  FROM audit_log
 ORDER BY log_id DESC
 FETCH FIRST 20 ROWS ONLY;
