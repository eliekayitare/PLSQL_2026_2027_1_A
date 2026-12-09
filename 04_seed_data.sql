-- ==========================================================
-- 04_seed_data.sql
-- Lookup Seed Data, ETL Load Execution & Predictive Scoring
-- ==========================================================

-- 1. Seed Roles, Users & Fault Types
INSERT INTO user_roles (role_name) VALUES ('System Administrator');
INSERT INTO user_roles (role_name) VALUES ('Community Member');
INSERT INTO user_roles (role_name) VALUES ('Maintenance Officer');
INSERT INTO user_roles (role_name) VALUES ('Technician');

INSERT INTO app_users (role_id, username, full_name, status) VALUES (1, 'admin_alliance', 'Uwimbabazi Alliance', 'ACTIVE');
INSERT INTO app_users (role_id, username, full_name, status) VALUES (2, 'citizen_jean', 'Jean Mugabo', 'ACTIVE');
INSERT INTO app_users (role_id, username, full_name, status) VALUES (3, 'officer_grace', 'Grace Uwase', 'ACTIVE');
INSERT INTO app_users (role_id, username, full_name, status) VALUES (3, 'officer_eric', 'Eric Habimana', 'INACTIVE');
INSERT INTO app_users (role_id, username, full_name, status) VALUES (4, 'tech_paul', 'Paul Niyonzima', 'ACTIVE');

INSERT INTO technicians (user_id, availability) VALUES (5, 'AVAILABLE');

INSERT INTO fault_types (fault_name) VALUES ('Broken Pump Handle');
INSERT INTO fault_types (fault_name) VALUES ('Burst Main Pipe');
INSERT INTO fault_types (fault_name) VALUES ('Leaking Storage Tank');
INSERT INTO fault_types (fault_name) VALUES ('Dry Borehole / Low Yield');

-- 2. Seed Prediction Model Evaluation
INSERT INTO prediction_eval VALUES ('MOVING_AVG_3M', 12, 4.85);
INSERT INTO prediction_eval VALUES ('WEIGHTED_RISK_REGRESSION', 12, 2.15);
COMMIT;

-- 3. Run ETL Loader (After importing wpdx_clean.csv into STAGING_WATER_POINTS)
SET SERVEROUTPUT ON;
EXEC pkg_load.run(p_user_id => 1);

UPDATE water_facilities
SET population_served = 3500
WHERE facility_id IN (SELECT facility_id FROM water_facilities WHERE ROWNUM <= 10);
COMMIT;

-- 4. Populate Maintenance Predictions
DELETE FROM maintenance_predictions;
INSERT INTO maintenance_predictions (facility_id, risk_score, predicted_window)
SELECT wf.facility_id,
       (COUNT(fr.report_id) * 25) + ((2026 - NVL(wf.install_year, 2018)) * 3),
       CASE 
           WHEN COUNT(fr.report_id) > 0 THEN 'Within 14 Days'
           WHEN (2026 - NVL(wf.install_year, 2018)) >= 10 THEN 'Within 30 Days'
           ELSE 'Within 90 Days'
       END
FROM water_facilities wf
LEFT JOIN fault_reports fr ON wf.facility_id = fr.facility_id
GROUP BY wf.facility_id, wf.install_year;
COMMIT;
