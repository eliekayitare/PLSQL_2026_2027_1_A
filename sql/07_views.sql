-- 07: views. Each answers one question from the proposal (or feeds a chart / the AI). Run as BLOOD_BANK.

-- ===== System questions (donors, stock, requests) =====
-- Q1 What is the current stock level for each blood type across all hospitals?
CREATE OR REPLACE VIEW v_stock_by_type AS
SELECT bt.code AS blood_type,
       NVL(SUM(s.units_available), 0) AS units_available,
       NVL(SUM(s.critical_level), 5)  AS critical_level,
       CASE WHEN NVL(SUM(s.units_available), 0) = 0 THEN 'OUT_OF_STOCK'
            WHEN NVL(SUM(s.units_available), 0) <= NVL(SUM(s.critical_level), 5) THEN 'CRITICAL'
            ELSE 'OK' END AS stock_status
  FROM blood_types bt
  LEFT JOIN blood_stock s ON s.blood_type_id = bt.blood_type_id
 GROUP BY bt.code;

CREATE OR REPLACE VIEW v_stock_by_facility AS
SELECT h.hospital_name, bt.code AS blood_type, s.units_available, s.critical_level, s.updated_at
  FROM blood_stock s
  JOIN hospitals h    ON h.hospital_id = s.hospital_id
  JOIN blood_types bt ON bt.blood_type_id = s.blood_type_id;

-- Q2 Which donors are eligible to donate this month?
CREATE OR REPLACE VIEW v_eligible_donors AS
SELECT d.donor_id, d.national_ref, d.full_name, bt.code AS blood_type, di.district_name,
       d.last_donation_date,
       NVL(d.last_donation_date + pkg_donor.fn_gap_days, TRUNC(SYSDATE)) AS next_eligible_date
  FROM donors d
  JOIN blood_types bt ON bt.blood_type_id = d.blood_type_id
  LEFT JOIN districts di ON di.district_id = d.district_id
 WHERE d.status = 'ACTIVE'
   AND NVL(d.last_donation_date + pkg_donor.fn_gap_days, TRUNC(SYSDATE)) <= LAST_DAY(TRUNC(SYSDATE));

-- Q3 Which blood type is most frequently requested?
CREATE OR REPLACE VIEW v_request_demand AS
SELECT bt.code AS blood_type, COUNT(*) AS requests, SUM(r.units_requested) AS units_requested
  FROM blood_requests r
  JOIN blood_types bt ON bt.blood_type_id = r.blood_type_id
 WHERE r.status <> 'CANCELLED'
 GROUP BY bt.code;

-- Q4 How many units were wasted due to expiration last quarter?
CREATE OR REPLACE VIEW v_expired_last_quarter AS
SELECT bt.code AS blood_type, COUNT(*) AS units_expired
  FROM blood_units u
  JOIN blood_types bt ON bt.blood_type_id = u.blood_type_id
 WHERE u.status = 'EXPIRED'
   AND u.expires_on >= ADD_MONTHS(TRUNC(SYSDATE, 'Q'), -3)
   AND u.expires_on <  TRUNC(SYSDATE, 'Q')
 GROUP BY bt.code;

-- Q5 What is the average time to fulfil an urgent hospital request?
CREATE OR REPLACE VIEW v_fulfillment_time AS
SELECT r.urgency, COUNT(*) AS fulfilled_requests,
       ROUND(AVG((r.fulfilled_at - r.requested_at) * 24), 2) AS avg_hours
  FROM blood_requests r
 WHERE r.status = 'FULFILLED'
 GROUP BY r.urgency;

-- ===== Real-data questions (daily_donations, Malaysia MOH) =====
-- Monthly view. avg_daily_donations leaves out HIGH_OUTLIER days; this is the series that is forecast.
CREATE OR REPLACE VIEW v_monthly_donations AS
SELECT TRUNC(donation_day, 'MM') AS month_start,
       abo_group,
       ROUND(AVG(CASE WHEN quality_flag <> 'HIGH_OUTLIER' THEN donations END), 1) AS avg_daily_donations,
       SUM(donations) AS total_donations,
       COUNT(*) AS days_counted,
       COUNT(CASE WHEN quality_flag = 'HIGH_OUTLIER' THEN 1 END) AS outlier_days
  FROM daily_donations
 GROUP BY TRUNC(donation_day, 'MM'), abo_group;

-- Q6 How have donations changed year by year?
CREATE OR REPLACE VIEW v_yearly_donations AS
SELECT EXTRACT(YEAR FROM donation_day) AS year, abo_group,
       SUM(donations) AS total_donations,
       ROUND(AVG(CASE WHEN quality_flag <> 'HIGH_OUTLIER' THEN donations END), 1) AS avg_daily_donations
  FROM daily_donations
 GROUP BY EXTRACT(YEAR FROM donation_day), abo_group;

-- Q7 Which weekday has the most donations?  (weekday_no: 1 = Monday ... 7 = Sunday)
CREATE OR REPLACE VIEW v_weekday_donations AS
SELECT TRUNC(donation_day) - TRUNC(donation_day, 'IW') + 1 AS weekday_no,
       TO_CHAR(donation_day, 'DY', 'NLS_DATE_LANGUAGE=ENGLISH') AS weekday,
       ROUND(AVG(donations), 1) AS avg_daily_donations
  FROM daily_donations
 WHERE abo_group = 'ALL' AND quality_flag <> 'HIGH_OUTLIER'
 GROUP BY TRUNC(donation_day) - TRUNC(donation_day, 'IW') + 1, TO_CHAR(donation_day, 'DY', 'NLS_DATE_LANGUAGE=ENGLISH');

-- Q8 Which ABO group is most common among donations?
CREATE OR REPLACE VIEW v_group_share AS
SELECT abo_group, SUM(donations) AS total_donations,
       ROUND(100 * SUM(donations) / SUM(SUM(donations)) OVER (), 1) AS share_pct
  FROM daily_donations
 WHERE abo_group <> 'ALL'
 GROUP BY abo_group;

-- Data check: do the 4 groups add up to the dataset's own "ALL" total?
CREATE OR REPLACE VIEW v_total_check AS
SELECT donation_day, total_all, sum_groups, total_all - sum_groups AS difference
  FROM (SELECT donation_day,
               SUM(CASE WHEN abo_group = 'ALL' THEN donations END) AS total_all,
               SUM(CASE WHEN abo_group <> 'ALL' THEN donations END) AS sum_groups
          FROM daily_donations GROUP BY donation_day)
 WHERE total_all <> sum_groups;

-- ===== Other views =====
CREATE OR REPLACE VIEW v_donors_by_district AS
SELECT NVL(di.district_name, 'Unknown') AS district, COUNT(*) AS donors
  FROM donors d LEFT JOIN districts di ON di.district_id = d.district_id
 GROUP BY NVL(di.district_name, 'Unknown');

CREATE OR REPLACE VIEW v_donor_history AS
SELECT dn.donor_id, dn.donation_id, dn.donation_date, h.hospital_name, dn.volume_ml, dn.status
  FROM donations dn JOIN hospitals h ON h.hospital_id = dn.hospital_id;

-- "blood_type" shows the type (A+) or, for forecast alerts, the ABO group (A)
CREATE OR REPLACE VIEW v_alerts_feed AS
SELECT a.alert_id, a.alert_type, NVL(bt.code, a.abo_group) AS blood_type, a.abo_group, a.message, a.created_at
  FROM alerts a LEFT JOIN blood_types bt ON bt.blood_type_id = a.blood_type_id;

CREATE OR REPLACE VIEW v_load_report AS
SELECT r.load_run_id, r.started_at, r.rows_read, r.rows_loaded, r.rows_rejected,
       (SELECT COUNT(*) FROM daily_donations d WHERE d.load_run_id = r.load_run_id AND d.quality_flag = 'ZERO_DAY') AS zero_days,
       (SELECT COUNT(*) FROM daily_donations d WHERE d.load_run_id = r.load_run_id AND d.quality_flag = 'HIGH_OUTLIER') AS high_outliers,
       (SELECT LISTAGG(x.reason || '=' || x.n, ', ') WITHIN GROUP (ORDER BY x.n DESC)
          FROM (SELECT load_run_id, reason, COUNT(*) n FROM load_rejects GROUP BY load_run_id, reason) x
         WHERE x.load_run_id = r.load_run_id) AS rejected_by_reason
  FROM load_runs r;

CREATE OR REPLACE VIEW v_forecast_latest AS
SELECT abo_group, forecast_month, predicted_avg_daily, historical_avg_daily, method
  FROM donation_forecast;

CREATE OR REPLACE VIEW v_forecast_eval AS
SELECT abo_group, method, test_months, mae FROM forecast_eval;

-- ===== Views for the AI: summaries only, no names, phones or ids of people =====
CREATE OR REPLACE VIEW v_ai_stock AS
  SELECT blood_type, units_available, critical_level, stock_status FROM v_stock_by_type;

CREATE OR REPLACE VIEW v_ai_eligible_donors AS
  SELECT blood_type, COUNT(*) AS eligible_donors FROM v_eligible_donors GROUP BY blood_type;

CREATE OR REPLACE VIEW v_ai_demand AS
  SELECT blood_type, requests, units_requested FROM v_request_demand;

CREATE OR REPLACE VIEW v_ai_expired_last_quarter AS
  SELECT blood_type, units_expired FROM v_expired_last_quarter;

CREATE OR REPLACE VIEW v_ai_fulfillment_time AS
  SELECT urgency, fulfilled_requests, avg_hours FROM v_fulfillment_time;

CREATE OR REPLACE VIEW v_ai_monthly_donations AS
  SELECT month_start, abo_group, avg_daily_donations, total_donations FROM v_monthly_donations;

CREATE OR REPLACE VIEW v_ai_yearly_donations AS
  SELECT year, abo_group, total_donations, avg_daily_donations FROM v_yearly_donations;

CREATE OR REPLACE VIEW v_ai_weekday_donations AS
  SELECT weekday_no, weekday, avg_daily_donations FROM v_weekday_donations;

CREATE OR REPLACE VIEW v_ai_group_share AS
  SELECT abo_group, total_donations, share_pct FROM v_group_share;

CREATE OR REPLACE VIEW v_ai_alerts AS
  SELECT alert_type, blood_type, message, created_at FROM v_alerts_feed;

CREATE OR REPLACE VIEW v_ai_forecast AS
  SELECT abo_group, forecast_month, predicted_avg_daily, historical_avg_daily, method FROM v_forecast_latest;
