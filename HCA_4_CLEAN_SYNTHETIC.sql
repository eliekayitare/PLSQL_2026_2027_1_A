-- Deletes ONLY the synthetic operational rows (not the real UNHCR data). Run with:  python data_processing/apply_plsql.py HCA_4_CLEAN_SYNTHETIC.sql
BEGIN
  EXECUTE IMMEDIATE 'ALTER TRIGGER trg_req_unmet_alert ENABLE';
  pkg_security.begin_system_job('CLEANUP_SYNTHETIC');
  DELETE FROM notifications;
  DELETE FROM humanitarian_activities;
  DELETE FROM assistance_distributions;
  DELETE FROM assistance_requests;
  DELETE FROM medical_referrals;
  DELETE FROM health_needs;
  DELETE FROM beneficiaries;
  DELETE FROM households;
  DELETE FROM audit_log WHERE table_name IN ('ASSISTANCE_REQUESTS','ASSISTANCE_DISTRIBUTIONS','HEALTH_NEEDS','MEDICAL_REFERRALS','BENEFICIARIES','HUMANITARIAN_ACTIVITIES');
  COMMIT;
  pkg_security.end_system_job;
EXCEPTION WHEN OTHERS THEN
  pkg_security.end_system_job; ROLLBACK; RAISE;
END;
/
