-- ===========================================================
-- 11_questions.sql 
-- One view per question in the proposal. Each chart in the notebook is drawn
-- from one of these views, and each finding names its view.
--   Q1  Which markets have the highest basket cost (latest 6 months)?   v_q1_top_markets
--   Q2  What share of income does the basket take, by region and year?  v_q2_share_by_region
--   Q3  Which foods rose the most in the last 12 months?                v_q3_price_change
--   Q4  Is there a seasonal pattern in the basket foods?                v_q4_seasonality
--   Q5  Which markets have the most flagged (outlier) records?          v_q5_data_quality
--   Q6  What will the basket cost be next month?                        v_ai_forecast (10_forecast.sql)
-- ===========================================================

CREATE OR REPLACE VIEW v_q1_top_markets AS
SELECT region_name, market_name,
       ROUND(AVG(basket_cost))   AS avg_basket_cost,
       ROUND(AVG(afford_pct), 1) AS avg_afford_pct,
       COUNT(*)                  AS months
FROM   v_affordability
WHERE  month_start >= ADD_MONTHS((SELECT MAX(month_start) FROM basket_cost_monthly), -5)
GROUP  BY region_name, market_name;

CREATE OR REPLACE VIEW v_q2_share_by_region AS
SELECT region_name, EXTRACT(YEAR FROM month_start) AS yr,
       ROUND(AVG(basket_cost))   AS avg_basket_cost,
       ROUND(AVG(income_rwf))    AS income_rwf,
       ROUND(AVG(afford_pct), 1) AS avg_afford_pct,
       COUNT(*)                  AS market_months
FROM   v_affordability
GROUP  BY region_name, EXTRACT(YEAR FROM month_start);

-- last 12 months of data compared with the 12 months before, valid retail prices per kg or litre
CREATE OR REPLACE VIEW v_q3_price_change AS
WITH lim AS (SELECT MAX(price_date) AS mx FROM price_record),
cur AS (
  SELECT p.commodity_id, AVG(p.norm_price_rwf) AS price, COUNT(*) AS n
  FROM   price_record p, lim
  WHERE  p.review_status = 'VALID' AND p.price_type = 'Retail'
  AND    p.price_date > ADD_MONTHS(lim.mx, -12)
  GROUP  BY p.commodity_id),
prv AS (
  SELECT p.commodity_id, AVG(p.norm_price_rwf) AS price, COUNT(*) AS n
  FROM   price_record p, lim
  WHERE  p.review_status = 'VALID' AND p.price_type = 'Retail'
  AND    p.price_date >  ADD_MONTHS(lim.mx, -24)
  AND    p.price_date <= ADD_MONTHS(lim.mx, -12)
  GROUP  BY p.commodity_id)
SELECT c.commodity_name,
       ROUND(prv.price, 2) AS avg_price_prev12,
       ROUND(cur.price, 2) AS avg_price_last12,
       ROUND((cur.price - prv.price) / prv.price * 100, 1) AS change_pct,
       cur.n AS n_last12
FROM   cur
JOIN   prv ON prv.commodity_id = cur.commodity_id
JOIN   commodity c ON c.commodity_id = cur.commodity_id
WHERE  cur.n >= 100 AND prv.n >= 100;

-- seasonal index: a month's average price as % of that year's average (100 = normal), basket foods only
CREATE OR REPLACE VIEW v_q4_seasonality AS
WITH yearly AS (
  SELECT commodity_id, EXTRACT(YEAR FROM price_date) AS yr, AVG(norm_price_rwf) AS avg_year
  FROM   price_record WHERE review_status = 'VALID' AND price_type = 'Retail'
  GROUP  BY commodity_id, EXTRACT(YEAR FROM price_date)),
monthly AS (
  SELECT commodity_id, EXTRACT(YEAR FROM price_date) AS yr, EXTRACT(MONTH FROM price_date) AS mth,
         AVG(norm_price_rwf) AS avg_month
  FROM   price_record WHERE review_status = 'VALID' AND price_type = 'Retail'
  GROUP  BY commodity_id, EXTRACT(YEAR FROM price_date), EXTRACT(MONTH FROM price_date))
SELECT c.commodity_name, mo.mth AS month_no,
       ROUND(AVG(mo.avg_month / ye.avg_year) * 100, 1) AS seasonal_index,
       COUNT(*) AS n_years
FROM   monthly mo
JOIN   yearly ye ON ye.commodity_id = mo.commodity_id AND ye.yr = mo.yr
JOIN   commodity c ON c.commodity_id = mo.commodity_id
WHERE  mo.commodity_id IN (SELECT commodity_id FROM basket_item)
GROUP  BY c.commodity_name, mo.mth;

CREATE OR REPLACE VIEW v_q5_data_quality AS
SELECT r.region_name, d.district_name, m.market_name,
       COUNT(*) AS total_rows,
       SUM(CASE WHEN p.review_status = 'PENDING_REVIEW' THEN 1 ELSE 0 END) AS flagged_rows,
       ROUND(100 * SUM(CASE WHEN p.review_status = 'PENDING_REVIEW' THEN 1 ELSE 0 END) / COUNT(*), 2) AS flagged_pct
FROM   price_record p
JOIN   market m ON m.market_id = p.market_id
JOIN   district d ON d.district_id = m.district_id
JOIN   region r ON r.region_id = d.region_id
GROUP  BY r.region_name, d.district_name, m.market_name;

-- load report as a view, for the report and the demo
CREATE OR REPLACE VIEW v_load_summary AS
SELECT l.load_id, l.rows_read, l.rows_loaded, l.rows_rejected, l.rows_flagged,
       r.reason_code, COUNT(r.reject_id) AS rows_with_reason
FROM   load_run l LEFT JOIN rejected_row r ON r.load_id = l.load_id
GROUP  BY l.load_id, l.rows_read, l.rows_loaded, l.rows_rejected, l.rows_flagged, r.reason_code;

SHOW ERRORS

-- ===========================================================
-- RUN THESE and send me the results (they become your 3 findings):
SELECT * FROM v_q1_top_markets ORDER BY avg_basket_cost DESC FETCH FIRST 5 ROWS ONLY;
SELECT * FROM v_q1_top_markets ORDER BY avg_basket_cost     FETCH FIRST 5 ROWS ONLY;
SELECT * FROM v_q2_share_by_region ORDER BY region_name, yr;
SELECT * FROM v_q3_price_change ORDER BY change_pct DESC FETCH FIRST 5 ROWS ONLY;
SELECT * FROM v_q3_price_change ORDER BY change_pct      FETCH FIRST 3 ROWS ONLY;
SELECT * FROM v_q4_seasonality WHERE commodity_name IN ('Beans (dry)','Maize flour') ORDER BY commodity_name, month_no;
SELECT * FROM v_q5_data_quality ORDER BY flagged_pct DESC FETCH FIRST 5 ROWS ONLY;
-- ===========================================================

SELECT setting_key, setting_value FROM system_setting;
SELECT USER FROM dual;