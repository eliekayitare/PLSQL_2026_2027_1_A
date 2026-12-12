-- ============================================================================
-- FILE: 05_analytics_views.sql (save as sql/05_analytics_views.sql)
-- Read-only analytical views for Demo Step 10 (Charts), Step 11 (ML) & Step 12 (AI)
-- ============================================================================

-- View 1: No-Show Rate by Booking Lead-Time Window (Answers Proposal Q1)
CREATE OR REPLACE VIEW vw_noshow_by_leadtime AS
SELECT 
    CASE 
        WHEN a.lead_time_days = 0 THEN 'SAME_DAY'
        WHEN a.lead_time_days BETWEEN 1 AND 7 THEN '1_TO_7_DAYS'
        WHEN a.lead_time_days BETWEEN 8 AND 30 THEN '8_TO_30_DAYS'
        ELSE 'OVER_30_DAYS'
    END AS lead_time_bucket,
    COUNT(*) AS total_appointments,
    SUM(CASE WHEN a.status = 'NO_SHOW' THEN 1 ELSE 0 END) AS noshow_count,
    ROUND(SUM(CASE WHEN a.status = 'NO_SHOW' THEN 1 ELSE 0 END) * 100.0 / COUNT(*), 2) AS noshow_rate_pct
FROM appointments a
JOIN patients p ON a.patient_id = p.patient_id
WHERE p.kaggle_patient_ref IS NOT NULL
  AND a.status IN ('COMPLETED', 'NO_SHOW')
GROUP BY 
    CASE 
        WHEN a.lead_time_days = 0 THEN 'SAME_DAY'
        WHEN a.lead_time_days BETWEEN 1 AND 7 THEN '1_TO_7_DAYS'
        WHEN a.lead_time_days BETWEEN 8 AND 30 THEN '8_TO_30_DAYS'
        ELSE 'OVER_30_DAYS'
    END;

-- View 2: SMS Reminder Effectiveness by Age Group (Answers Proposal Q2)
CREATE OR REPLACE VIEW vw_sms_impact_by_age AS
SELECT 
    CASE 
        WHEN p.age < 18 THEN '0-17 (Pediatric)'
        WHEN p.age BETWEEN 18 AND 35 THEN '18-35 (Young Adult)'
        WHEN p.age BETWEEN 36 AND 59 THEN '36-59 (Adult)'
        ELSE '60+ (Senior)'
    END AS age_group,
    CASE WHEN a.sms_received = 1 THEN 'SMS Sent' ELSE 'No SMS' END AS sms_status,
    COUNT(*) AS total_visits,
    ROUND(SUM(CASE WHEN a.status = 'NO_SHOW' THEN 1 ELSE 0 END) * 100.0 / COUNT(*), 2) AS noshow_rate_pct
FROM appointments a
JOIN patients p ON a.patient_id = p.patient_id
WHERE p.kaggle_patient_ref IS NOT NULL
  AND a.status IN ('COMPLETED', 'NO_SHOW')
GROUP BY 
    CASE 
        WHEN p.age < 18 THEN '0-17 (Pediatric)'
        WHEN p.age BETWEEN 18 AND 35 THEN '18-35 (Young Adult)'
        WHEN p.age BETWEEN 36 AND 59 THEN '36-59 (Adult)'
        ELSE '60+ (Senior)'
    END,
    a.sms_received;

-- View 3: Top Neighborhood Hotspots & Lost Doctor Hours (Answers Proposal Q3 & Q4)
CREATE OR REPLACE VIEW vw_neighborhood_hotspots AS
SELECT 
    n.neighborhood_id,
    n.neighborhood_name,
    COUNT(*) AS total_visits,
    SUM(CASE WHEN a.status = 'NO_SHOW' THEN 1 ELSE 0 END) AS total_noshows,
    ROUND(SUM(CASE WHEN a.status = 'NO_SHOW' THEN 1 ELSE 0 END) * 100.0 / COUNT(*), 2) AS noshow_rate_pct,
    ROUND(SUM(CASE WHEN a.status = 'NO_SHOW' THEN 1 ELSE 0 END) * d.avg_consult_mins / 60.0, 1) AS lost_doctor_hours
FROM appointments a
JOIN patients p ON a.patient_id = p.patient_id
JOIN neighborhoods n ON p.neighborhood_id = n.neighborhood_id
JOIN departments d ON a.department_id = d.department_id
WHERE p.kaggle_patient_ref IS NOT NULL
  AND a.status IN ('COMPLETED', 'NO_SHOW')
GROUP BY n.neighborhood_id, n.neighborhood_name, d.avg_consult_mins
HAVING COUNT(*) >= 500
ORDER BY noshow_rate_pct DESC;

-- View 4: Weekly No-Show Time Series (Feeds Demo Step 11 ML Model Comparison)
CREATE OR REPLACE VIEW vw_weekly_noshow_series AS
SELECT 
    TRUNC(a.appointment_date, 'IW') AS week_start,
    COUNT(*) AS total_visits,
    SUM(CASE WHEN a.status = 'NO_SHOW' THEN 1 ELSE 0 END) AS noshow_count,
    ROUND(SUM(CASE WHEN a.status = 'NO_SHOW' THEN 1 ELSE 0 END) * 100.0 / COUNT(*), 2) AS noshow_rate_pct
FROM appointments a
JOIN patients p ON a.patient_id = p.patient_id
WHERE p.kaggle_patient_ref IS NOT NULL
  AND a.status IN ('COMPLETED', 'NO_SHOW')
GROUP BY TRUNC(a.appointment_date, 'IW')
HAVING COUNT(*) >= 100
ORDER BY week_start;

-- View 5: Model Error Comparison Summary (Uses virtual ABS_ERROR column)
CREATE OR REPLACE VIEW vw_model_comparison AS
SELECT 
    model_used,
    COUNT(*) AS test_weeks,
    ROUND(AVG(abs_error), 2) AS avg_abs_error_pct
FROM noshow_predictions
WHERE actual_noshow_rate IS NOT NULL
GROUP BY model_used
ORDER BY avg_abs_error_pct ASC;
