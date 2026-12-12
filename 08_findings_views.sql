-- 08_findings_views.sql
-- Author: GAJU Belyse | ID: 28915
-- EcoTrail: National Park Visitation & Seasonal Trend Analyzer

-- Q1: busiest parks overall
CREATE OR REPLACE VIEW v_top_parks AS
SELECT park_code, SUM(visits) AS total_visits,
       ROUND(AVG(visits)) AS avg_monthly_visits,
       RANK() OVER (ORDER BY SUM(visits) DESC) AS rank_no
FROM visitation_stats GROUP BY park_code;

-- Q2: peak / shoulder / low months per park
CREATE OR REPLACE VIEW v_park_seasons AS
SELECT park_code, stat_month, avg_visits, season FROM season_classification;

-- Q3: yearly totals and year-over-year growth per park
CREATE OR REPLACE VIEW v_yearly_growth AS
SELECT park_code, stat_year, total_visits, prev_visits,
       CASE WHEN prev_visits > 0
            THEN ROUND((total_visits - prev_visits) / prev_visits * 100, 2) END AS yoy_pct
FROM (SELECT park_code, stat_year, SUM(visits) AS total_visits,
             LAG(SUM(visits)) OVER (PARTITION BY park_code ORDER BY stat_year) AS prev_visits
      FROM visitation_stats GROUP BY park_code, stat_year);

CREATE OR REPLACE VIEW v_national_yearly AS
SELECT stat_year, SUM(visits) AS total_visits
FROM visitation_stats GROUP BY stat_year;

CREATE OR REPLACE VIEW v_national_monthly AS
SELECT stat_month, SUM(visits) AS total_visits
FROM visitation_stats GROUP BY stat_month;

-- Q4: how often each park exceeds its threshold
CREATE OR REPLACE VIEW v_overcrowding AS
SELECT t.park_code, t.monthly_limit,
       COUNT(CASE WHEN v.visits > t.monthly_limit THEN 1 END) AS months_over_limit,
       COUNT(v.stat_id) AS months_total
FROM capacity_thresholds t
LEFT JOIN visitation_stats v ON v.park_code = t.park_code
GROUP BY t.park_code, t.monthly_limit;

-- Q5: next-year prediction is pkg_predict.next_year(user_id, park)

-- Views for "Ask your system": the AI reads ONLY these v_ai_ views
CREATE OR REPLACE VIEW v_ai_top_parks AS
SELECT park_code, total_visits, rank_no FROM v_top_parks WHERE rank_no <= 20;

CREATE OR REPLACE VIEW v_ai_yearly AS
SELECT park_code, stat_year, total_visits, yoy_pct FROM v_yearly_growth;

CREATE OR REPLACE VIEW v_ai_seasons AS
SELECT park_code, stat_month, season FROM v_park_seasons;

CREATE OR REPLACE VIEW v_ai_overcrowding AS
SELECT park_code, monthly_limit, months_over_limit, months_total FROM v_overcrowding;

-- Give every park a realistic limit (its own 95th-percentile month) so Q4 has real data
INSERT INTO capacity_thresholds (park_code, monthly_limit, updated_by)
SELECT park_code, GREATEST(ROUND(PERCENTILE_CONT(0.95) WITHIN GROUP (ORDER BY visits)), 1), 1
FROM visitation_stats
WHERE park_code NOT IN (SELECT park_code FROM capacity_thresholds)
GROUP BY park_code;
COMMIT;