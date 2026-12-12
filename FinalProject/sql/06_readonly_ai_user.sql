-- ============================================================================
-- FILE: FinalProject/sql/06_readonly_ai_user.sql
-- Run once as SYSTEM on XEPDB1 (after 05_analytics_views.sql is executed).
-- Creates clinic_ai_reader (if not already present) and grants strictly
-- read-only SELECT access to the 5 analytical views in CLINIC_APPOINTMENT.
-- ============================================================================

DECLARE
    v_count NUMBER;
BEGIN
    SELECT COUNT(*) INTO v_count
    FROM dba_users
    WHERE username = 'CLINIC_AI_READER';

    IF v_count = 0 THEN
        EXECUTE IMMEDIATE 'CREATE USER clinic_ai_reader IDENTIFIED BY ReadOnlyAi2026';
    ELSE
        EXECUTE IMMEDIATE 'ALTER USER clinic_ai_reader IDENTIFIED BY ReadOnlyAi2026 ACCOUNT UNLOCK';
    END IF;
END;
/

GRANT CREATE SESSION TO clinic_ai_reader;

GRANT SELECT ON CLINIC_APPOINTMENT.vw_noshow_by_leadtime TO clinic_ai_reader;
GRANT SELECT ON CLINIC_APPOINTMENT.vw_sms_impact_by_age TO clinic_ai_reader;
GRANT SELECT ON CLINIC_APPOINTMENT.vw_neighborhood_hotspots TO clinic_ai_reader;
GRANT SELECT ON CLINIC_APPOINTMENT.vw_weekly_noshow_series TO clinic_ai_reader;
GRANT SELECT ON CLINIC_APPOINTMENT.vw_model_comparison TO clinic_ai_reader;
