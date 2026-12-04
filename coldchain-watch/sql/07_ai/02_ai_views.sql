-- Phase 7 Part B, step 2.  Run as COLDCHAIN_XEPDB1, F5.
-- The ONLY objects the chatbot may read: views named v_ai_*.
-- No passwords, no audit log, no raw tables. SELECT only, so it cannot change data.

CREATE OR REPLACE VIEW v_ai_batches AS
SELECT b.batch_id, p.produce_name, p.max_temp_c AS limit_c,
       f.username AS farmer, d.district_name AS origin_district,
       b.quantity_kg, b.harvested_at, b.status,
       c.username AS current_custodian,
       b.hours_above_limit, b.is_spoiled
FROM   batches b
JOIN   produce_types p ON p.produce_id  = b.produce_id
JOIN   app_users f     ON f.user_id     = b.farmer_id
JOIN   app_users c     ON c.user_id     = b.current_custodian_id
JOIN   districts d     ON d.district_id = b.origin_district_id;

CREATE OR REPLACE VIEW v_ai_readings AS
SELECT r.reading_id, r.batch_id, p.produce_name, u.username AS recorded_by,
       d.district_name, r.stage, r.reading_time, r.temp_c, r.limit_c,
       r.excess_c, r.is_breach
FROM   temp_readings r
JOIN   batches b       ON b.batch_id    = r.batch_id
JOIN   produce_types p ON p.produce_id  = b.produce_id
JOIN   app_users u     ON u.user_id     = r.recorded_by
JOIN   districts d     ON d.district_id = r.district_id;

CREATE OR REPLACE VIEW v_ai_alerts AS
SELECT alert_id, batch_id, alert_type, message, created_at FROM alerts;

CREATE OR REPLACE VIEW v_ai_produce_limits AS
SELECT produce_name, max_temp_c FROM produce_types;

CREATE OR REPLACE VIEW v_ai_q1_breach_by_produce AS SELECT * FROM v_q1_breach_by_produce;
CREATE OR REPLACE VIEW v_ai_q2_stage_severity    AS SELECT * FROM v_q2_stage_severity;
CREATE OR REPLACE VIEW v_ai_q3_district_hour_heat AS SELECT * FROM v_q3_district_hour_heat;
CREATE OR REPLACE VIEW v_ai_q4_handler_compliance AS SELECT * FROM v_q4_handler_compliance;
CREATE OR REPLACE VIEW v_ai_q5_prediction        AS SELECT * FROM v_transport_advice;

-- SELECT only, on these views only
BEGIN
  FOR v IN (SELECT view_name FROM user_views WHERE view_name LIKE 'V\_AI\_%' ESCAPE '\') LOOP
    EXECUTE IMMEDIATE 'GRANT SELECT ON coldchain.' || v.view_name || ' TO ai_reader';
  END LOOP;
END;
/

-- Check: should list 9 views
SELECT table_name, privilege FROM user_tab_privs_made WHERE grantee = 'AI_READER' ORDER BY table_name;
