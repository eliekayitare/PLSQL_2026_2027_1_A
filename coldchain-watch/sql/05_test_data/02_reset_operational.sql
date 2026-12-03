-- =====================================================================
-- ColdChain Watch - Phase 5, Part A: clear the TEST data
-- Run as COLDCHAIN with F5. Safe to run more than once.
--
-- KEEPS : users (admin + 7 handlers), roles, districts, produce limits,
--         the 70,176 weather rows, load runs, and the 2 LOAD_WEATHER history lines.
-- CLEARS: batches, custody history, readings, alerts, compliance counts,
--         the test user farmer_test and the audit lines made while testing.
--
-- NOTE about the audit history: it is immutable (trigger trg_audit_immutable).
-- This script switches that trigger OFF for a moment, ONLY to remove development
-- test lines, and switches it ON again at once. Never do this on real data.
-- =====================================================================

-- 1. operational tables, children first
DELETE FROM alerts;
DELETE FROM temp_readings;
DELETE FROM batch_custody;
DELETE FROM batches;

-- 2. compliance back to the starting values
UPDATE handler_compliance
SET    total_readings = 0, ok_readings = 0, score_pct = 100, needs_review = 'N';

-- 3. the test user from the admin demo
DELETE FROM handler_compliance WHERE user_id IN (SELECT user_id FROM app_users WHERE username = 'farmer_test');
DELETE FROM app_users WHERE username = 'farmer_test';

-- 4. make sure the produce limits are the official ones (no history line if already correct)
UPDATE produce_types SET max_temp_c = 4  WHERE produce_name = 'MILK'     AND max_temp_c <> 4;
UPDATE produce_types SET max_temp_c = 2  WHERE produce_name = 'FISH'     AND max_temp_c <> 2;
UPDATE produce_types SET max_temp_c = 13 WHERE produce_name = 'TOMATOES' AND max_temp_c <> 13;

-- 5. remove the audit lines created while testing (keep the weather-load history)
ALTER TRIGGER trg_audit_immutable DISABLE;
DELETE FROM audit_log WHERE action <> 'LOAD_WEATHER';
ALTER TRIGGER trg_audit_immutable ENABLE;

COMMIT;

-- 6. CHECK: expected  batches 0 | readings 0 | alerts 0 | custody 0 | users 8 | audit 2 | weather 70176
SELECT (SELECT COUNT(*) FROM batches)          AS batches,
       (SELECT COUNT(*) FROM temp_readings)    AS readings,
       (SELECT COUNT(*) FROM alerts)           AS alerts,
       (SELECT COUNT(*) FROM batch_custody)    AS custody,
       (SELECT COUNT(*) FROM app_users)        AS users,
       (SELECT COUNT(*) FROM audit_log)        AS audit_lines,
       (SELECT COUNT(*) FROM district_weather) AS weather_rows
FROM   dual;

SELECT produce_name, max_temp_c FROM produce_types ORDER BY produce_id;

-- The trigger must be ENABLED again:
SELECT trigger_name, status FROM user_triggers WHERE trigger_name = 'TRG_AUDIT_IMMUTABLE';
