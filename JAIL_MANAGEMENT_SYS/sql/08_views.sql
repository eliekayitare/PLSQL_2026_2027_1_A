
-- =====================================================================
-- JailWatch | 08_views.sql (Run as JAILWATCH)
--
-- This script creates views that make it easier to analyze jail data
-- and answer the main questions in the project.
--
-- Analysis views:
-- Used by the application and Python notebook to display reports
-- and analyze population trends.
--
-- AI views:
-- These are the only views that the AI user is allowed to access.
-- They are read-only and only have SELECT permission granted to
-- JW_AI_READER.
-- =====================================================================

SET DEFINE OFF


-- ---------------------------------------------------------------------
-- BASIC DATA VIEWS
-- ---------------------------------------------------------------------

-- Combines daily population records with facility information.
-- It also shows whether a record has been marked as an outlier.
CREATE OR REPLACE VIEW v_clean_counts AS
SELECT dc.count_id, dc.facility_id, f.roster_id, f.facility_name, f.state_code, f.facility_type,
       dc.count_date, dc.population, dc.admissions, dc.releases, dc.net_flow, dc.is_interpolated,
       CASE WHEN EXISTS (SELECT 1 FROM data_quality_flags q
                          WHERE q.count_id = dc.count_id AND q.rule_code = 'OUTLIER_MODERATE')
            THEN 'Y' ELSE 'N' END AS is_outlier
  FROM daily_counts dc
  JOIN facilities f ON f.facility_id = dc.facility_id;


-- Provides the cleaned daily population data for the Python notebook.
CREATE OR REPLACE VIEW v_nb_daily_counts AS
SELECT roster_id, state_code, facility_type, count_date, population, admissions, releases,
       is_interpolated, is_outlier
  FROM v_clean_counts;


-- ---------------------------------------------------------------------
-- FACILITY STATUS
-- ---------------------------------------------------------------------

-- Shows the current status of each facility, including its population,
-- capacity, occupancy percentage, recent averages, and open alerts.
CREATE OR REPLACE VIEW v_facility_status AS
SELECT f.facility_id, f.roster_id, f.facility_name, f.state_code, s.state_name, s.region,
       f.facility_type, f.status, f.first_scraped, f.last_scraped, f.days_reported,
       f.latest_count_date, f.latest_population,
       f.rated_capacity, f.baseline_capacity,
       NVL(f.rated_capacity, f.baseline_capacity)                                   AS capacity,
       CASE WHEN f.rated_capacity IS NOT NULL THEN 'RATED' ELSE 'BASELINE_P95' END   AS capacity_source,
       ROUND(100 * f.latest_population / NULLIF(NVL(f.rated_capacity, f.baseline_capacity), 0), 1) AS occupancy_pct,
       a30.avg_pop_30d, a30.avg_adm_30d, a30.avg_rel_30d,
       ROUND(100 * (f.latest_population - y.pop_1y_ago) / NULLIF(y.pop_1y_ago, 0), 1) AS change_1y_pct,
       NVL(al.open_alerts, 0) AS open_alerts,
       ROUND(f.median_population, 1) AS median_population
  FROM facilities f
  JOIN states s ON s.state_code = f.state_code
  LEFT JOIN (SELECT dc.facility_id,
                    ROUND(AVG(dc.population), 1) AS avg_pop_30d,
                    ROUND(AVG(dc.admissions), 2) AS avg_adm_30d,
                    ROUND(AVG(dc.releases), 2)   AS avg_rel_30d
               FROM daily_counts dc JOIN facilities fx ON fx.facility_id = dc.facility_id
              WHERE dc.count_date > fx.latest_count_date - 30
              GROUP BY dc.facility_id) a30 ON a30.facility_id = f.facility_id
  LEFT JOIN (SELECT dc.facility_id,
                    MAX(dc.population) KEEP (DENSE_RANK LAST ORDER BY dc.count_date) AS pop_1y_ago
               FROM daily_counts dc JOIN facilities fx ON fx.facility_id = dc.facility_id
              WHERE dc.count_date <= fx.latest_count_date - 365
                AND dc.count_date >  fx.latest_count_date - 395
              GROUP BY dc.facility_id) y ON y.facility_id = f.facility_id
  LEFT JOIN (SELECT facility_id, COUNT(*) AS open_alerts FROM alerts
              WHERE status <> 'CLOSED' GROUP BY facility_id) al ON al.facility_id = f.facility_id;


-- ---------------------------------------------------------------------
-- Q1: WHICH STATES CURRENTLY HAVE THE HIGHEST JAIL POPULATION PRESSURE?
-- ---------------------------------------------------------------------

-- Summarizes active local jails in each state.
-- Shows total population, average occupancy, overcrowded jails,
-- and the number of open alerts.
CREATE OR REPLACE VIEW v_state_summary AS
SELECT v.state_code, v.state_name, v.region,
       COUNT(*)                                             AS active_jails,
       SUM(v.latest_population)                             AS total_population,
       ROUND(AVG(v.occupancy_pct), 1)                       AS avg_occupancy_pct,
       SUM(CASE WHEN v.occupancy_pct >= 100 THEN 1 ELSE 0 END) AS jails_over_100,
       SUM(CASE WHEN v.occupancy_pct >= 90  THEN 1 ELSE 0 END) AS jails_over_90,
       SUM(v.open_alerts)                                   AS open_alerts
  FROM v_facility_status v
 WHERE v.status = 'ACTIVE' AND v.facility_type = 'LOCAL'
 GROUP BY v.state_code, v.state_name, v.region;


-- ---------------------------------------------------------------------
-- Q2: HOW HAS THE JAIL POPULATION CHANGED OVER TIME?
-- ---------------------------------------------------------------------

-- Selects a fixed group of local jails for a fair population comparison.
-- A jail must have reported data in January 2021 and during the latest
-- month of available data.
CREATE OR REPLACE VIEW v_panel_facilities AS
SELECT f.facility_id
  FROM facilities f
 WHERE f.facility_type = 'LOCAL'
   AND f.first_scraped IS NOT NULL
   AND EXISTS (SELECT 1 FROM daily_counts d WHERE d.facility_id = f.facility_id
                AND d.count_date < DATE '2021-02-01')
   AND f.latest_count_date >= (SELECT MAX(data_as_of) FROM facilities) - 31;


-- Calculates the average monthly population for each jail and state.
CREATE OR REPLACE VIEW v_panel_monthly AS
SELECT m.month_start, m.state_code, COUNT(*) AS jails, ROUND(SUM(m.avg_pop), 0) AS total_population
  FROM (SELECT dc.facility_id, f.state_code, TRUNC(dc.count_date, 'MM') AS month_start,
               AVG(dc.population) AS avg_pop
          FROM daily_counts dc
          JOIN facilities f ON f.facility_id = dc.facility_id
         WHERE dc.facility_id IN (SELECT facility_id FROM v_panel_facilities)
         GROUP BY dc.facility_id, f.state_code, TRUNC(dc.count_date, 'MM')) m
 GROUP BY m.month_start, m.state_code;


-- Combines monthly population figures to show the national trend.
CREATE OR REPLACE VIEW v_panel_national_monthly AS
SELECT month_start, SUM(jails) AS jails, SUM(total_population) AS total_population
  FROM v_panel_monthly GROUP BY month_start;


-- Compares each state's population in January 2021 with its latest
-- available monthly population.
CREATE OR REPLACE VIEW v_panel_state_change AS
SELECT b.state_code, b.jails,
       b.total_population AS pop_jan_2021,
       e.total_population AS pop_latest_month,
       ROUND(100 * (e.total_population - b.total_population) / NULLIF(b.total_population, 0), 1) AS change_pct
  FROM v_panel_monthly b
  JOIN v_panel_monthly e ON e.state_code = b.state_code
 WHERE b.month_start = DATE '2021-01-01'
   AND e.month_start = (SELECT MAX(month_start) FROM v_panel_monthly
                         WHERE month_start <= ADD_MONTHS(TRUNC((SELECT MAX(data_as_of) FROM facilities), 'MM'), -1));


-- ---------------------------------------------------------------------
-- Q3: WHICH DAYS OF THE WEEK HAVE THE MOST ADMISSIONS?
-- ---------------------------------------------------------------------

-- Calculates average admissions and releases for each day of the week.
-- Interpolated records are excluded to use actual reported values.
CREATE OR REPLACE VIEW v_weekday_admissions AS
SELECT MOD(dc.count_date - DATE '2023-01-02', 7) + 1 AS day_order,      -- 1 = Monday (2 Jan 2023 was a Monday)
       ROUND(AVG(dc.admissions), 2) AS avg_admissions,
       ROUND(AVG(dc.releases), 2)   AS avg_releases,
       COUNT(*)                     AS observed_days,
       DECODE(MOD(dc.count_date - DATE '2023-01-02', 7) + 1,
              1, 'Monday', 2, 'Tuesday', 3, 'Wednesday', 4, 'Thursday',
              5, 'Friday', 6, 'Saturday', 'Sunday') AS day_name
  FROM daily_counts dc
  JOIN facilities f ON f.facility_id = dc.facility_id
 WHERE f.facility_type = 'LOCAL' AND dc.is_interpolated = 'N'
 GROUP BY MOD(dc.count_date - DATE '2023-01-02', 7) + 1;


-- ---------------------------------------------------------------------
-- Q4: HOW DOES POPULATION TURNOVER DIFFER BY JAIL SIZE?
-- ---------------------------------------------------------------------

-- Groups jails according to their average population.
-- Calculates the median daily turnover rate and estimated days
-- needed for the population to turn over.
CREATE OR REPLACE VIEW v_turnover_by_size AS
SELECT size_band, COUNT(*) AS jails,
       ROUND(MEDIAN(turnover_pct), 2)        AS median_daily_turnover_pct,
       ROUND(MEDIAN(100 / turnover_pct), 1)  AS median_days_to_turn_over
  FROM (SELECT dc.facility_id,
               CASE WHEN AVG(dc.population) < 50   THEN '1: under 50'
                    WHEN AVG(dc.population) < 200  THEN '2: 50-199'
                    WHEN AVG(dc.population) < 1000 THEN '3: 200-999'
                    ELSE '4: 1000+' END AS size_band,
               100 * AVG(dc.admissions) / NULLIF(AVG(dc.population), 0) AS turnover_pct
          FROM daily_counts dc JOIN facilities f ON f.facility_id = dc.facility_id
         WHERE f.facility_type = 'LOCAL' AND dc.is_interpolated = 'N'
         GROUP BY dc.facility_id)
 WHERE turnover_pct > 0
 GROUP BY size_band;


-- ---------------------------------------------------------------------
-- Q5: HOW RELIABLE IS THE AVAILABLE POPULATION DATA?
-- ---------------------------------------------------------------------

-- Shows the amount of reported data for each state and the percentage
-- of records that were filled in using interpolation.
CREATE OR REPLACE VIEW v_data_reliability AS
SELECT f.state_code,
       COUNT(*) AS days,
       ROUND(100 * AVG(CASE WHEN dc.is_interpolated = 'Y' THEN 1 ELSE 0 END), 1) AS interpolated_pct
  FROM daily_counts dc JOIN facilities f ON f.facility_id = dc.facility_id
 GROUP BY f.state_code;


-- ---------------------------------------------------------------------
-- ALERTS, FORECASTS, AND DATA LOADING
-- ---------------------------------------------------------------------

-- Displays all alerts that are still open or acknowledged.
-- Includes the alert type, severity, facility, date, and message.
CREATE OR REPLACE VIEW v_open_alerts AS
SELECT a.alert_id, a.status, r.severity, a.rule_code, f.roster_id, f.facility_name, f.state_code,
       a.alert_date, a.observed_value, a.threshold_value, a.message, a.created_at
  FROM alerts a
  JOIN alert_rules r ON r.rule_code = a.rule_code
  JOIN facilities f  ON f.facility_id = a.facility_id
 WHERE a.status <> 'CLOSED';


-- Shows the latest forecast for each facility using the selected
-- forecasting method, together with its predicted occupancy.
CREATE OR REPLACE VIEW v_forecast_latest AS
SELECT r.run_id, f.facility_id, f.roster_id, f.facility_name, f.state_code,
       r.last_data_date, r.best_method, r.ma_mae, r.lr_mae, r.ma_mape, r.lr_mape,
       f.latest_population,
       NVL(f.rated_capacity, f.baseline_capacity) AS capacity,
       fc.target_date AS horizon_date,
       fc.predicted_population AS predicted_population,
       ROUND(100 * fc.predicted_population / NULLIF(NVL(f.rated_capacity, f.baseline_capacity), 0), 1) AS predicted_occupancy_pct
  FROM forecast_runs r
  JOIN facilities f ON f.facility_id = r.facility_id
  JOIN forecasts fc ON fc.run_id = r.run_id AND fc.is_best = 'Y'
                   AND fc.target_date = r.last_data_date + r.horizon_days
 WHERE r.run_id = (SELECT MAX(r2.run_id) FROM forecast_runs r2 WHERE r2.facility_id = r.facility_id);


-- Compares the accuracy of the two forecasting methods across facilities.
CREATE OR REPLACE VIEW v_forecast_accuracy AS
SELECT COUNT(*)                                                   AS jails,
       ROUND(AVG(ma_mae), 2)  AS avg_ma_mae,  ROUND(AVG(lr_mae), 2)  AS avg_lr_mae,
       ROUND(MEDIAN(ma_mape), 2) AS median_ma_mape, ROUND(MEDIAN(lr_mape), 2) AS median_lr_mape,
       SUM(CASE WHEN best_method = 'MOVING_AVG'   THEN 1 ELSE 0 END) AS ma_wins,
       SUM(CASE WHEN best_method = 'LINEAR_TREND' THEN 1 ELSE 0 END) AS lr_wins
  FROM v_forecast_latest;


-- Provides a summary of each data loading batch.
-- Shows how many records were read, loaded, rejected, or flagged,
-- together with the data quality rules that affected them.
CREATE OR REPLACE VIEW v_load_summary AS
SELECT b.batch_id, b.status, b.rows_read, b.rows_loaded, b.rows_rejected, b.rows_flagged, b.rows_fixed,
       q.rule_type, q.rule_code, NVL(x.cnt, 0) AS rows_affected, q.decision
  FROM load_batches b
  CROSS JOIN dq_rules q
  LEFT JOIN (SELECT batch_id, rule_code, COUNT(*) cnt FROM rejected_rows GROUP BY batch_id, rule_code
             UNION ALL
             SELECT batch_id, rule_code, COUNT(*) FROM data_quality_flags GROUP BY batch_id, rule_code) x
         ON x.batch_id = b.batch_id AND x.rule_code = q.rule_code;


-- =====================================================================
-- AI VIEWS
-- These read-only views are the only data sources available to the AI.
-- =====================================================================

-- Provides an overall summary of the jail dataset, including the total
-- population, capacity warnings, open alerts, and national population
-- changes over time.
CREATE OR REPLACE VIEW v_ai_national_summary AS
SELECT (SELECT MAX(data_as_of) FROM facilities)                                   AS data_as_of,
       (SELECT COUNT(*) FROM facilities)                                          AS jails_in_dataset,
       (SELECT COUNT(*) FROM facilities WHERE status = 'ACTIVE' AND facility_type = 'LOCAL') AS active_local_jails,
       (SELECT SUM(latest_population) FROM facilities
         WHERE status = 'ACTIVE' AND facility_type = 'LOCAL')                     AS people_in_active_jails,
       (SELECT COUNT(*) FROM v_facility_status WHERE status = 'ACTIVE'
           AND facility_type = 'LOCAL' AND occupancy_pct >= 100)                  AS jails_at_or_over_capacity,
       (SELECT COUNT(*) FROM v_facility_status WHERE status = 'ACTIVE'
           AND facility_type = 'LOCAL' AND occupancy_pct >= 90)                   AS jails_at_90pct_or_more,
       (SELECT COUNT(*) FROM alerts WHERE status <> 'CLOSED')                     AS open_alerts,
       (SELECT COUNT(*) FROM v_panel_facilities)                                  AS panel_jails,
       (SELECT ROUND(100 * (SUM(pop_latest_month) - SUM(pop_jan_2021)) / NULLIF(SUM(pop_jan_2021), 0), 1)
          FROM v_panel_state_change)                                              AS panel_change_since_jan2021_pct
  FROM dual
WITH READ ONLY;


-- Provides population and overcrowding information for each state,
-- including population changes and data reliability.
CREATE OR REPLACE VIEW v_ai_state_summary AS
SELECT s.state_code, s.state_name, s.region, s.active_jails, s.total_population,
       s.avg_occupancy_pct, s.jails_over_100, s.jails_over_90, s.open_alerts,
       c.change_pct AS panel_change_since_jan2021_pct, c.jails AS panel_jails,
       r.interpolated_pct
  FROM v_state_summary s
  LEFT JOIN v_panel_state_change c ON c.state_code = s.state_code
  LEFT JOIN v_data_reliability   r ON r.state_code = s.state_code
WITH READ ONLY;


-- Provides the latest information about each facility, including
-- population, capacity, occupancy, alerts, and forecast results.
CREATE OR REPLACE VIEW v_ai_facility_snapshot AS
SELECT v.roster_id, v.facility_name, v.state_code, v.state_name, v.status, v.facility_type,
       v.latest_count_date, v.latest_population, v.capacity, v.capacity_source, v.occupancy_pct,
       v.avg_pop_30d, v.change_1y_pct, v.open_alerts,
       fl.best_method AS forecast_method, fl.horizon_date AS forecast_date,
       fl.predicted_population AS forecast_population, fl.predicted_occupancy_pct AS forecast_occupancy_pct
  FROM v_facility_status v
  LEFT JOIN v_forecast_latest fl ON fl.facility_id = v.facility_id
WITH READ ONLY;


-- Shows alerts that are not yet closed.
CREATE OR REPLACE VIEW v_ai_open_alerts AS
SELECT alert_id, severity, rule_code, roster_id, facility_name, state_code, alert_date, message
  FROM v_open_alerts
WITH READ ONLY;


-- Summarizes the national population trend by year using the selected
-- group of facilities.
CREATE OR REPLACE VIEW v_ai_yearly_trend AS
SELECT EXTRACT(YEAR FROM month_start) AS year,
       ROUND(AVG(total_population)) AS avg_daily_population_panel
  FROM v_panel_national_monthly
 GROUP BY EXTRACT(YEAR FROM month_start)
WITH READ ONLY;


-- Shows the average admissions and releases for each day of the week.
CREATE OR REPLACE VIEW v_ai_weekday_pattern AS
SELECT day_order, day_name, avg_admissions, avg_releases FROM v_weekday_admissions
WITH READ ONLY;


-- Shows data quality results from the most recently completed load.
CREATE OR REPLACE VIEW v_ai_data_quality AS
SELECT rule_type, rule_code, rows_affected, decision
  FROM v_load_summary
 WHERE batch_id = (SELECT MAX(batch_id) FROM load_batches WHERE status = 'DONE')
WITH READ ONLY;


-- Give the AI reader permission to view the approved AI views.
-- These permissions allow reading only, not changing the data.
GRANT SELECT ON v_ai_national_summary  TO jw_ai_reader;
GRANT SELECT ON v_ai_state_summary     TO jw_ai_reader;
GRANT SELECT ON v_ai_facility_snapshot TO jw_ai_reader;
GRANT SELECT ON v_ai_open_alerts       TO jw_ai_reader;
GRANT SELECT ON v_ai_yearly_trend      TO jw_ai_reader;
GRANT SELECT ON v_ai_weekday_pattern   TO jw_ai_reader;
GRANT SELECT ON v_ai_data_quality      TO jw_ai_reader;


PROMPT Views created.
