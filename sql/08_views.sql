/* =====================================================================
   08_views.sql             RUN AS: remit_app
   Views that answer the 5 questions from the proposal.
   The AI feature reads ONLY these views, through the read-only user
   remit_ai (granted at the end of this script).
   ===================================================================== */
-- treat the ampersand sign as plain text, not as a variable to ask for
SET DEFINE OFF

-- ---------------------------------------------------------------------
-- Helper: every price with readable names (one row per quote)
-- ---------------------------------------------------------------------
CREATE OR REPLACE VIEW v_quotes_detail AS
SELECT q.quote_id, q.period_code, p.year_num, p.quarter_num, p.period_index,
       c.corridor_code, c.source_country, s.country_name AS source_country_name,
       c.dest_country, d.country_name AS dest_country_name, d.region AS dest_region,
       c.is_rwanda_corridor, c.is_east_africa,
       pr.provider_name, pr.firm_type, q.channel, q.payment_instrument, q.pickup_method, q.speed,
       q.lcu_code, q.amount1_lcu, q.fee1_lcu,
       ROUND(q.fee1_lcu / q.amount1_lcu * 100, 2) AS fee1_pct,
       q.fx_margin1_pct, q.total_cost1_pct, q.total_cost2_pct,
       q.cost_flag, q.transparent
  FROM price_quotes q
  JOIN periods p    ON p.period_code = q.period_code
  JOIN corridors c  ON c.corridor_id = q.corridor_id
  JOIN countries s  ON s.country_code = c.source_country
  JOIN countries d  ON d.country_code = c.dest_country
  JOIN providers pr ON pr.provider_id = q.provider_id;

-- ---------------------------------------------------------------------
-- Latest quarter of prices for every corridor (what a sender sees today)
-- ---------------------------------------------------------------------
CREATE OR REPLACE VIEW v_latest_prices AS
SELECT v.*
  FROM v_quotes_detail v
 WHERE v.period_index = (SELECT MAX(p.period_index)
                           FROM price_quotes q2 JOIN periods p ON p.period_code = q2.period_code
                           JOIN corridors c2 ON c2.corridor_id = q2.corridor_id
                          WHERE c2.corridor_code = v.corridor_code);

-- ---------------------------------------------------------------------
-- Q1: Which providers and payment methods (Mobile Money vs Bank vs
--     Cash) are cheapest on the Rwanda and East African corridors?
--     (last 4 quarters available for each corridor)
-- ---------------------------------------------------------------------
CREATE OR REPLACE VIEW v_q1_cheapest_providers AS
WITH recent AS (
  SELECT v.*,
         DENSE_RANK() OVER (PARTITION BY v.corridor_code ORDER BY v.period_index DESC) AS q_back
    FROM v_quotes_detail v
   WHERE v.is_east_africa = 'Y'
)
SELECT corridor_code, source_country_name, dest_country_name, is_rwanda_corridor,
       provider_name, channel,
       COUNT(*)                         AS quotes,
       ROUND(AVG(fee1_pct), 2)          AS avg_fee_pct,
       ROUND(AVG(fx_margin1_pct), 2)    AS avg_fx_margin_pct,
       ROUND(AVG(total_cost1_pct), 2)   AS avg_total_cost_pct,
       RANK() OVER (PARTITION BY corridor_code ORDER BY AVG(total_cost1_pct)) AS cost_rank
  FROM recent
 WHERE q_back <= 4
 GROUP BY corridor_code, source_country_name, dest_country_name, is_rwanda_corridor, provider_name, channel;

CREATE OR REPLACE VIEW v_q1_channel_costs AS
WITH recent AS (
  SELECT v.*,
         DENSE_RANK() OVER (PARTITION BY v.corridor_code ORDER BY v.period_index DESC) AS q_back
    FROM v_quotes_detail v
   WHERE v.is_east_africa = 'Y'
)
SELECT corridor_code, is_rwanda_corridor, channel,
       COUNT(*)                       AS quotes,
       ROUND(AVG(total_cost1_pct), 2) AS avg_total_cost_pct,
       ROUND(MIN(total_cost1_pct), 2) AS best_total_cost_pct
  FROM recent
 WHERE q_back <= 4
 GROUP BY corridor_code, is_rwanda_corridor, channel;

-- ---------------------------------------------------------------------
-- Q2: How have fees and FX markups changed quarter over quarter on the
--     corridors INTO Sub-Saharan Africa?
-- ---------------------------------------------------------------------
CREATE OR REPLACE VIEW v_q2_africa_quarterly AS
WITH q AS (
  SELECT period_code, period_index,
         ROUND(AVG(fee1_pct), 3)        AS avg_fee_pct,
         ROUND(AVG(fx_margin1_pct), 3)  AS avg_fx_margin_pct,
         ROUND(AVG(total_cost1_pct), 3) AS avg_total_cost_pct,
         COUNT(*)                       AS quotes
    FROM v_quotes_detail
   WHERE dest_region = 'Sub-Saharan Africa'
   GROUP BY period_code, period_index
)
SELECT period_code, period_index, quotes, avg_fee_pct, avg_fx_margin_pct, avg_total_cost_pct,
       ROUND(avg_fee_pct        - LAG(avg_fee_pct)        OVER (ORDER BY period_index), 3) AS qoq_fee_change,
       ROUND(avg_fx_margin_pct  - LAG(avg_fx_margin_pct)  OVER (ORDER BY period_index), 3) AS qoq_margin_change,
       ROUND(avg_total_cost_pct - LAG(avg_total_cost_pct) OVER (ORDER BY period_index), 3) AS qoq_total_change
  FROM q;

CREATE OR REPLACE VIEW v_q2_corridor_quarterly AS
WITH q AS (
  SELECT corridor_code, is_rwanda_corridor, is_east_africa, period_code, period_index,
         ROUND(AVG(fee1_pct), 3)        AS avg_fee_pct,
         ROUND(AVG(fx_margin1_pct), 3)  AS avg_fx_margin_pct,
         ROUND(AVG(total_cost1_pct), 3) AS avg_total_cost_pct,
         COUNT(*) AS quotes
    FROM v_quotes_detail
   WHERE dest_region = 'Sub-Saharan Africa'
   GROUP BY corridor_code, is_rwanda_corridor, is_east_africa, period_code, period_index
)
SELECT q.*,
       ROUND(avg_total_cost_pct - LAG(avg_total_cost_pct)
             OVER (PARTITION BY corridor_code ORDER BY period_index), 3) AS qoq_total_change
  FROM q;

-- ---------------------------------------------------------------------
-- Q3: Which corridors are most volatile and break the 8% FX-spread
--     threshold most often?
-- ---------------------------------------------------------------------
CREATE OR REPLACE VIEW v_q3_corridor_volatility AS
WITH quarterly AS (
  SELECT corridor_code, period_index, AVG(total_cost1_pct) AS avg_cost
    FROM v_quotes_detail
   GROUP BY corridor_code, period_index
), totals AS (
  SELECT corridor_code, source_country_name, dest_country_name, dest_region,
         is_rwanda_corridor, is_east_africa,
         COUNT(*) AS quotes,
         SUM(CASE WHEN cost_flag = 'HIGH_COST' THEN 1 ELSE 0 END) AS high_cost_quotes,
         ROUND(AVG(total_cost1_pct), 2) AS avg_total_cost_pct
    FROM v_quotes_detail
   GROUP BY corridor_code, source_country_name, dest_country_name, dest_region,
            is_rwanda_corridor, is_east_africa
)
SELECT t.corridor_code, t.source_country_name, t.dest_country_name, t.dest_region,
       t.is_rwanda_corridor, t.is_east_africa, t.quotes, t.avg_total_cost_pct,
       ROUND(STDDEV(q.avg_cost), 3)                       AS volatility_stddev,
       ROUND(MAX(q.avg_cost) - MIN(q.avg_cost), 2)        AS cost_range_points,
       COUNT(q.period_index)                              AS quarters,
       t.high_cost_quotes,
       ROUND(t.high_cost_quotes / t.quotes * 100, 1)      AS high_cost_share_pct,
       RANK() OVER (ORDER BY STDDEV(q.avg_cost) DESC NULLS LAST) AS volatility_rank
  FROM totals t JOIN quarterly q ON q.corridor_code = t.corridor_code
 GROUP BY t.corridor_code, t.source_country_name, t.dest_country_name, t.dest_region,
          t.is_rwanda_corridor, t.is_east_africa, t.quotes, t.avg_total_cost_pct, t.high_cost_quotes;

-- ---------------------------------------------------------------------
-- Q4: Forecast total cost for the next two quarters and the best
--     window to send (best method of each corridor only)
-- ---------------------------------------------------------------------
CREATE OR REPLACE VIEW v_q4_forecast_window AS
WITH f AS (
  SELECT c.corridor_code, c.is_rwanda_corridor, c.is_east_africa, f.method, f.backtest_mae,
         f.last_actual_pct, f.target_period, f.predicted_cost_pct,
         ROW_NUMBER() OVER (PARTITION BY f.corridor_id, f.method ORDER BY f.target_period) AS h
    FROM forecasts f JOIN corridors c ON c.corridor_id = f.corridor_id
   WHERE f.is_best = 'Y'
)
SELECT corridor_code, is_rwanda_corridor, is_east_africa, method AS best_method,
       backtest_mae, last_actual_pct,
       MAX(CASE WHEN h = 1 THEN target_period END)      AS next_period,
       MAX(CASE WHEN h = 1 THEN predicted_cost_pct END) AS next_cost_pct,
       MAX(CASE WHEN h = 2 THEN target_period END)      AS following_period,
       MAX(CASE WHEN h = 2 THEN predicted_cost_pct END) AS following_cost_pct,
       CASE
         WHEN MAX(CASE WHEN h = 1 THEN predicted_cost_pct END) > last_actual_pct
          AND MAX(CASE WHEN h = 2 THEN predicted_cost_pct END) > last_actual_pct
           THEN 'SEND NOW - costs expected to rise'
         WHEN MAX(CASE WHEN h = 2 THEN predicted_cost_pct END) < MAX(CASE WHEN h = 1 THEN predicted_cost_pct END)
           THEN 'WAIT - ' || MAX(CASE WHEN h = 2 THEN target_period END) || ' expected cheapest'
         ELSE 'SEND IN ' || MAX(CASE WHEN h = 1 THEN target_period END)
       END AS advice
  FROM f
 GROUP BY corridor_code, is_rwanda_corridor, is_east_africa, method, backtest_mae, last_actual_pct;

CREATE OR REPLACE VIEW v_q4_method_comparison AS
SELECT method,
       COUNT(DISTINCT corridor_id)                            AS corridors,
       ROUND(AVG(backtest_mae), 3)                            AS avg_backtest_mae,
       COUNT(DISTINCT CASE WHEN is_best = 'Y' THEN corridor_id END) AS corridors_where_best
  FROM forecasts
 GROUP BY method;

-- ---------------------------------------------------------------------
-- Q5: How many raw records failed validation, why, and which providers
--     have the highest data discrepancy rates?
-- ---------------------------------------------------------------------
CREATE OR REPLACE VIEW v_q5_rejection_reasons AS
SELECT r.reason_code, COUNT(*) AS rows_rejected,
       ROUND(COUNT(*) / l.rows_read * 100, 3) AS pct_of_file,
       MIN(r.reason_text) AS example
  FROM rejected_rows r JOIN load_runs l ON l.load_id = r.load_id
 WHERE l.load_id = (SELECT MAX(load_id) FROM load_runs WHERE status = 'DONE')
 GROUP BY r.reason_code, l.rows_read;

CREATE OR REPLACE VIEW v_q5_provider_data_quality AS
WITH rej AS (
  SELECT UPPER(firm) AS k, MIN(firm) AS firm, COUNT(*) AS rejected
    FROM rejected_rows
   WHERE load_id = (SELECT MAX(load_id) FROM load_runs WHERE status = 'DONE')
   GROUP BY UPPER(firm)
), ok AS (
  SELECT UPPER(pr.provider_name) AS k, pr.provider_name, COUNT(*) AS loaded
    FROM price_quotes q JOIN providers pr ON pr.provider_id = q.provider_id
   GROUP BY pr.provider_name
)
SELECT NVL(ok.provider_name, rej.firm)               AS provider_name,
       NVL(ok.loaded, 0)                             AS rows_loaded,
       NVL(rej.rejected, 0)                          AS rows_rejected,
       ROUND(NVL(rej.rejected, 0) / (NVL(ok.loaded, 0) + NVL(rej.rejected, 0)) * 100, 2) AS discrepancy_rate_pct
  FROM ok FULL OUTER JOIN rej ON rej.k = ok.k;

-- ---------------------------------------------------------------------
-- Load report (loaded / rejected / fixed) - used in SQL Developer
-- ---------------------------------------------------------------------
CREATE OR REPLACE VIEW v_load_report AS
SELECT l.load_id, l.rows_read, l.rows_loaded, l.rows_rejected,
       'FIXED' AS kind, c.issue_code AS code, c.rows_affected AS rows_count, c.action_taken AS detail
  FROM load_runs l JOIN cleaning_log c ON c.load_id = l.load_id
UNION ALL
SELECT l.load_id, l.rows_read, l.rows_loaded, l.rows_rejected,
       'REJECTED', r.reason_code, COUNT(*), MIN(r.reason_text)
  FROM load_runs l JOIN rejected_rows r ON r.load_id = l.load_id
 GROUP BY l.load_id, l.rows_read, l.rows_loaded, l.rows_rejected, r.reason_code;

-- ---------------------------------------------------------------------
-- The AI user can ONLY read these views (never tables, never write)
-- ---------------------------------------------------------------------
BEGIN
  FOR v IN (SELECT view_name FROM user_views
             WHERE view_name IN ('V_LATEST_PRICES','V_Q1_CHEAPEST_PROVIDERS','V_Q1_CHANNEL_COSTS',
                                 'V_Q2_AFRICA_QUARTERLY','V_Q2_CORRIDOR_QUARTERLY','V_Q3_CORRIDOR_VOLATILITY',
                                 'V_Q4_FORECAST_WINDOW','V_Q4_METHOD_COMPARISON','V_Q5_REJECTION_REASONS',
                                 'V_Q5_PROVIDER_DATA_QUALITY')) LOOP
    EXECUTE IMMEDIATE 'GRANT SELECT ON ' || v.view_name || ' TO remit_ai';
  END LOOP;
END;
/

PROMPT 08_views.sql finished.
