-- =====================================================================
-- ColdChain Watch - Phase 6, Part A: analytical views for Q1, Q2 and Q4
-- Run as COLDCHAIN with F5. Safe to run again (CREATE OR REPLACE).
-- Each view answers ONE question from the proposal; the notebook and the
-- chatbot read these views later.
-- =====================================================================

-- Q1: Which produce category has the highest % of temperature threshold breaches?
CREATE OR REPLACE VIEW v_q1_breach_by_produce AS
SELECT p.produce_name,
       COUNT(*)                                                         AS readings,
       SUM(CASE WHEN r.is_breach = 'Y' THEN 1 ELSE 0 END)               AS breaches,
       ROUND(100 * SUM(CASE WHEN r.is_breach = 'Y' THEN 1 ELSE 0 END) / COUNT(*), 2) AS breach_pct,
       RANK() OVER (ORDER BY SUM(CASE WHEN r.is_breach = 'Y' THEN 1 ELSE 0 END) / COUNT(*) DESC) AS rank_no
FROM   temp_readings r
JOIN   batches b       ON b.batch_id   = r.batch_id
JOIN   produce_types p ON p.produce_id = b.produce_id
GROUP  BY p.produce_name;

-- Q2: Which supply-chain stage (farm, transit, market) has the most severe violations?
-- severity = total degrees above the limit (the sum of the excess of every breach)
CREATE OR REPLACE VIEW v_q2_stage_severity AS
SELECT r.stage,
       COUNT(*)                                                         AS readings,
       SUM(CASE WHEN r.is_breach = 'Y' THEN 1 ELSE 0 END)               AS breaches,
       ROUND(100 * SUM(CASE WHEN r.is_breach = 'Y' THEN 1 ELSE 0 END) / COUNT(*), 2) AS breach_pct,
       ROUND(AVG(CASE WHEN r.is_breach = 'Y' THEN r.excess_c END), 2)   AS avg_excess_c,
       MAX(r.excess_c)                                                  AS max_excess_c,
       SUM(CASE WHEN r.excess_c >= 2 THEN 1 ELSE 0 END)                 AS severe_breaches_2c_plus,
       ROUND(SUM(r.excess_c), 1)                                        AS total_excess_c,
       RANK() OVER (ORDER BY SUM(r.excess_c) DESC)                      AS severity_rank
FROM   temp_readings r
GROUP  BY r.stage;

-- Q4: Which handlers have the highest and lowest compliance?
-- (the score is kept up to date by the trigger trg_reading_compliance)
CREATE OR REPLACE VIEW v_q4_handler_compliance AS
SELECT u.username,
       ro.role_name,
       c.total_readings,
       c.ok_readings,
       c.score_pct,
       c.needs_review,
       RANK() OVER (ORDER BY c.score_pct DESC)                          AS overall_rank,
       RANK() OVER (PARTITION BY ro.role_name ORDER BY c.score_pct DESC) AS rank_in_role
FROM   handler_compliance c
JOIN   app_users u ON u.user_id = c.user_id
JOIN   roles ro    ON ro.role_id = u.role_id
WHERE  c.total_readings > 0;

-- ---------------- CHECKS ----------------
SELECT * FROM v_q1_breach_by_produce ORDER BY rank_no;
SELECT * FROM v_q2_stage_severity    ORDER BY severity_rank;
SELECT * FROM v_q4_handler_compliance ORDER BY overall_rank;

-- ---------------- LOOK AT THE REAL WEATHER (to choose heat thresholds for Q3 and Q5) ----------------
-- Daily MAXIMUM temperature per district: average, median, 75th and 90th percentile, record
SELECT d.district_name,
       ROUND(AVG(x.day_max), 1)                                              AS avg_daily_max,
       ROUND(PERCENTILE_CONT(0.50) WITHIN GROUP (ORDER BY x.day_max), 1)     AS median,
       ROUND(PERCENTILE_CONT(0.75) WITHIN GROUP (ORDER BY x.day_max), 1)     AS p75,
       ROUND(PERCENTILE_CONT(0.90) WITHIN GROUP (ORDER BY x.day_max), 1)     AS p90,
       MAX(x.day_max)                                                        AS record_max
FROM  (SELECT district_id, TRUNC(obs_time) AS day, MAX(temp_c) AS day_max
       FROM   district_weather
       GROUP  BY district_id, TRUNC(obs_time)) x
JOIN   districts d ON d.district_id = x.district_id
GROUP  BY d.district_name
ORDER  BY d.district_name;
