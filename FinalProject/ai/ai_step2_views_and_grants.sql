-- STEP 2 of 2. Run as STUDENT_SUPPORT.
-- Views of totals only (no student rows). These are the ONLY objects the AI can read.

CREATE OR REPLACE VIEW v_ai_service_demand AS
SELECT service_name, category, total_appointments, completed FROM v_service_demand;

CREATE OR REPLACE VIEW v_ai_staff_performance AS
SELECT staff_name, staff_role, total_appointments, completed, completion_pct FROM v_staff_performance;

CREATE OR REPLACE VIEW v_ai_booking_popularity AS
SELECT day_number, day_name, hour_of_day, bookings FROM v_booking_popularity;

CREATE OR REPLACE VIEW v_ai_service_attendance AS
SELECT service_name, total_appointments, cancelled, missed, cancelled_pct, missed_pct FROM v_service_attendance;

CREATE OR REPLACE VIEW v_ai_tutoring_vs_support AS
SELECT session_type, bookings, distinct_students FROM v_tutoring_vs_support;

CREATE OR REPLACE VIEW v_ai_monthly_status AS
SELECT month_label, completed, pending, cancelled, missed FROM v_monthly_status;

CREATE OR REPLACE VIEW v_ai_module_risk AS
SELECT module_code, presentation_code, enrolled, withdrawn, failed, withdrawn_pct, failed_pct, avg_score FROM v_module_risk;

CREATE OR REPLACE VIEW v_ai_prediction_eval AS
SELECT method, test_points, mae, rmse FROM v_prediction_eval;

CREATE OR REPLACE VIEW v_ai_alert_summary AS
SELECT alert_type, status, COUNT(*) AS alerts FROM support_alerts GROUP BY alert_type, status;

CREATE OR REPLACE VIEW v_ai_risk_levels AS
SELECT risk_level, COUNT(*) AS students,
       SUM(CASE WHEN final_result IN ('Withdrawn','Fail') THEN 1 ELSE 0 END) AS withdrawn_or_failed
FROM v_student_risk GROUP BY risk_level;

-- One-line descriptions: the AI reads these to know what each view answers
COMMENT ON TABLE v_ai_service_demand     IS 'Appointments and completed appointments per support service (demand per service)';
COMMENT ON TABLE v_ai_staff_performance  IS 'Appointments and completed appointments per staff member, with completion rate';
COMMENT ON TABLE v_ai_booking_popularity IS 'Number of bookings by day of week and hour of day';
COMMENT ON TABLE v_ai_service_attendance IS 'Cancelled and missed appointments per service, with percentages';
COMMENT ON TABLE v_ai_tutoring_vs_support IS 'Bookings and distinct students for tutoring versus general support';
COMMENT ON TABLE v_ai_monthly_status     IS 'Appointments per month: completed, pending, cancelled, missed';
COMMENT ON TABLE v_ai_module_risk        IS 'Per module presentation: enrolled, withdrawn, failed, rates and average score (real OULAD data)';
COMMENT ON TABLE v_ai_prediction_eval    IS 'Forecast error (MAE, RMSE) of the two forecasting methods on the same test period';
COMMENT ON TABLE v_ai_alert_summary      IS 'Number of support alerts by type (LOW_SCORE, LOW_ENGAGEMENT) and status';
COMMENT ON TABLE v_ai_risk_levels        IS 'Number of students per risk level and how many withdrew or failed';

-- The read-only user may SELECT these views and nothing else
GRANT SELECT ON v_ai_service_demand      TO ai_reader;
GRANT SELECT ON v_ai_staff_performance   TO ai_reader;
GRANT SELECT ON v_ai_booking_popularity  TO ai_reader;
GRANT SELECT ON v_ai_service_attendance  TO ai_reader;
GRANT SELECT ON v_ai_tutoring_vs_support TO ai_reader;
GRANT SELECT ON v_ai_monthly_status      TO ai_reader;
GRANT SELECT ON v_ai_module_risk         TO ai_reader;
GRANT SELECT ON v_ai_prediction_eval     TO ai_reader;
GRANT SELECT ON v_ai_alert_summary       TO ai_reader;
GRANT SELECT ON v_ai_risk_levels         TO ai_reader;

-- Check: each view must return rows
SELECT 'v_ai_service_demand' v, COUNT(*) n FROM v_ai_service_demand
UNION ALL SELECT 'v_ai_staff_performance', COUNT(*) FROM v_ai_staff_performance
UNION ALL SELECT 'v_ai_booking_popularity', COUNT(*) FROM v_ai_booking_popularity
UNION ALL SELECT 'v_ai_service_attendance', COUNT(*) FROM v_ai_service_attendance
UNION ALL SELECT 'v_ai_tutoring_vs_support', COUNT(*) FROM v_ai_tutoring_vs_support
UNION ALL SELECT 'v_ai_monthly_status', COUNT(*) FROM v_ai_monthly_status
UNION ALL SELECT 'v_ai_module_risk', COUNT(*) FROM v_ai_module_risk
UNION ALL SELECT 'v_ai_prediction_eval', COUNT(*) FROM v_ai_prediction_eval
UNION ALL SELECT 'v_ai_alert_summary', COUNT(*) FROM v_ai_alert_summary
UNION ALL SELECT 'v_ai_risk_levels', COUNT(*) FROM v_ai_risk_levels;
