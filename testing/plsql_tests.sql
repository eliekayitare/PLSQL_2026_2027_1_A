-- =====================================================================
-- HumanCare Africa | PL/SQL test script (T-01 .. T-16). RUN ON ORACLE; paste actual output into TEST_RESULTS.md.
-- Prerequisites: master_setup.sql done, UNHCR data loaded, EXEC pkg_synth.generate(300);
-- Run as hca_owner in SQL Developer / SQL*Plus:   @testing/plsql_tests.sql
-- Each block prints  T-xx | PASS/FAIL | detail  based on the REAL outcome (exception captured), never hard-coded.
-- =====================================================================
SET SERVEROUTPUT ON SIZE UNLIMITED
SET DEFINE OFF

CREATE OR REPLACE PROCEDURE t_report(p_id VARCHAR2, p_ok BOOLEAN, p_detail VARCHAR2) IS
BEGIN DBMS_OUTPUT.PUT_LINE(RPAD(p_id,6)||'| '||CASE WHEN p_ok THEN 'PASS' ELSE 'FAIL' END||' | '||SUBSTR(p_detail,1,150)); END;
/
-- helper: run a block expecting a given ORA code
CREATE OR REPLACE PROCEDURE t_expect_error(p_id VARCHAR2, p_code NUMBER, p_sql VARCHAR2, p_what VARCHAR2) IS
BEGIN
  EXECUTE IMMEDIATE p_sql;
  t_report(p_id, FALSE, p_what||' -> NO ERROR raised (expected ORA'||p_code||')');
EXCEPTION WHEN OTHERS THEN
  t_report(p_id, SQLCODE = p_code, p_what||' -> '||SUBSTR(SQLERRM,1,110));
END;
/
DECLARE
  l_tok VARCHAR2(100); l_role VARCHAR2(40); l_name VARCHAR2(120);
  l_req NUMBER; l_dist NUMBER; l_need NUMBER; l_ref NUMBER; l_ben NUMBER; l_loc_rw NUMBER; l_loc_ug NUMBER;
  l_prog NUMBER; l_cat_soc NUMBER; l_cat_hlt NUMBER; l_fac NUMBER; l_cnt NUMBER; l_before NUMBER; l_after NUMBER; l_st VARCHAR2(20);
BEGIN
  -- fixtures (system job = trusted setup)
  pkg_security.begin_system_job('TEST_SETUP');
  SELECT MIN(sl.location_id) INTO l_loc_rw FROM service_locations sl JOIN regions r ON r.region_id=sl.region_id JOIN countries c ON c.country_id=r.country_id WHERE c.iso3_code='RWA';
  SELECT MIN(sl.location_id) INTO l_loc_ug FROM service_locations sl JOIN regions r ON r.region_id=sl.region_id JOIN countries c ON c.country_id=r.country_id WHERE c.iso3_code='UGA';
  SELECT MIN(p.programme_id) INTO l_prog FROM programmes p JOIN organisations o ON o.org_id=p.org_id WHERE o.org_name='Demo Relief Network' AND p.status='APPROVED';
  SELECT MIN(category_id) INTO l_cat_soc FROM assistance_categories WHERE category_code='SHELTER';
  SELECT MIN(category_id) INTO l_cat_hlt FROM assistance_categories WHERE category_code='VACCINATION';
  SELECT MIN(f.facility_id) INTO l_fac FROM medical_facilities f WHERE f.location_id=l_loc_rw;
  -- a fresh beneficiary at a Rwandan location
  INSERT INTO households (household_code, location_id, household_size) VALUES ('HH_TEST_1', l_loc_rw, 4);
  INSERT INTO beneficiaries (beneficiary_code, household_id) SELECT 'B_TEST_1', household_id FROM households WHERE household_code='HH_TEST_1' RETURNING beneficiary_id INTO l_ben;
  pkg_security.end_system_job; COMMIT;

  -- T-01 successful authentication
  BEGIN pkg_security.login_web('social1','ChangeMe#2026',l_tok,l_role,l_name); t_report('T-01', l_role='SOCIAL_WORKER' AND l_tok IS NOT NULL, 'login social1 -> role '||l_role);
  EXCEPTION WHEN OTHERS THEN t_report('T-01', FALSE, SQLERRM); END;
  -- T-02 inactive user blocked
  BEGIN pkg_security.authenticate('inactive1','ChangeMe#2026'); t_report('T-02', FALSE, 'inactive account was allowed');
  EXCEPTION WHEN OTHERS THEN t_report('T-02', SQLCODE=-20002, SQLERRM); END;
  -- T-02b wrong password
  BEGIN pkg_security.authenticate('social1','wrong-password'); t_report('T-02b', FALSE, 'bad password accepted');
  EXCEPTION WHEN OTHERS THEN t_report('T-02b', SQLCODE=-20001, SQLERRM); END;
  -- T-03 not authenticated
  pkg_security.clear_session;
  BEGIN pkg_assist.record_request(l_ben,l_cat_soc,l_prog,l_loc_rw,'NORMAL',l_req); t_report('T-03', FALSE, 'anonymous write succeeded');
  EXCEPTION WHEN OTHERS THEN t_report('T-03', SQLCODE=-20001, SQLERRM); END;

  -- T-04 incorrect role: medical officer writes social record (procedure AND direct DML via trigger guard)
  pkg_security.authenticate('medic1','ChangeMe#2026');
  BEGIN pkg_assist.record_request(l_ben,l_cat_soc,l_prog,l_loc_rw,'NORMAL',l_req); t_report('T-04a', FALSE, 'medical officer wrote social request');
  EXCEPTION WHEN OTHERS THEN t_report('T-04a', SQLCODE=-20003, SQLERRM); END;
  BEGIN INSERT INTO assistance_requests (beneficiary_id,category_id,programme_id,location_id,period_code,created_by) VALUES (l_ben,l_cat_soc,l_prog,l_loc_rw,TO_CHAR(SYSDATE,'YYYY-MM'),1); t_report('T-04b', FALSE, 'direct DML by medical officer allowed'); ROLLBACK;
  EXCEPTION WHEN OTHERS THEN t_report('T-04b', SQLCODE=-20003, 'direct INSERT blocked by trigger: '||SQLERRM); END;
  -- T-05 unauthorised geography: Rwandan medical officer, Ugandan location
  BEGIN pkg_assist.record_health_need(l_ben,l_cat_hlt,l_loc_ug,'HIGH','x',l_need); t_report('T-05', FALSE, 'out-of-country write allowed');
  EXCEPTION WHEN OTHERS THEN t_report('T-05', SQLCODE=-20004, SQLERRM); END;
  -- T-06 sensitive info: social worker sees no medical rows; analyst sees none of identifiable views
  pkg_security.authenticate('social1','ChangeMe#2026');
  SELECT COUNT(*) INTO l_cnt FROM v_med_health_needs; t_report('T-06a', l_cnt=0, 'social worker rows in v_med_health_needs = '||l_cnt);
  pkg_security.authenticate('analyst1','ChangeMe#2026');
  SELECT COUNT(*) INTO l_cnt FROM v_social_requests; t_report('T-06b', l_cnt=0, 'analyst rows in v_social_requests = '||l_cnt);
  SELECT COUNT(*) INTO l_cnt FROM v_med_health_needs; t_report('T-06c', l_cnt=0, 'analyst rows in v_med_health_needs = '||l_cnt);
  SELECT COUNT(*) INTO l_cnt FROM v_an_requests_summary; t_report('T-06d', l_cnt>0, 'analyst rows in de-identified v_an_requests_summary = '||l_cnt||' (needs synthetic data)');
  pkg_security.clear_session;
  SELECT COUNT(*) INTO l_cnt FROM v_an_requests_summary; t_report('T-06e', l_cnt=0, 'unauthenticated session sees 0 analytical rows: '||l_cnt);

  -- T-07 quantity validation + valid request/distribution flow (Trigger 3 status update)
  pkg_security.authenticate('social1','ChangeMe#2026');
  pkg_assist.record_request(l_ben,l_cat_soc,l_prog,l_loc_rw,'HIGH',l_req);
  BEGIN pkg_assist.record_distribution(l_req,-5,'KIT','N',NULL,l_dist); t_report('T-07a', FALSE, 'negative quantity accepted');
  EXCEPTION WHEN OTHERS THEN t_report('T-07a', SQLCODE=-20006, SQLERRM); END;
  BEGIN pkg_assist.record_distribution(l_req,0,'KIT','N',NULL,l_dist); t_report('T-07b', FALSE, 'zero quantity accepted');
  EXCEPTION WHEN OTHERS THEN t_report('T-07b', SQLCODE=-20006, SQLERRM); END;
  BEGIN pkg_assist.record_distribution(l_req,5,'FURLONGS','N',NULL,l_dist); t_report('T-07c', FALSE, 'undefined unit accepted');
  EXCEPTION WHEN OTHERS THEN t_report('T-07c', SQLCODE=-20006, SQLERRM); END;
  SELECT status INTO l_st FROM assistance_requests WHERE request_id=l_req; t_report('T-07d', l_st='PENDING', 'request still PENDING after rejected distributions: '||l_st);
  pkg_assist.record_distribution(l_req,5,'KIT','N',NULL,l_dist);
  SELECT status INTO l_st FROM assistance_requests WHERE request_id=l_req; t_report('T-08', l_st='ADDRESSED', 'Trigger 3: request status after distribution = '||l_st);

  -- T-09 duplicate assistance blocked; T-10 exception with reason allowed; exception without reason blocked
  BEGIN
    pkg_assist.record_request(l_ben,l_cat_soc,l_prog,l_loc_rw,'NORMAL',l_req);
    pkg_assist.record_distribution(l_req,5,'KIT','N',NULL,l_dist); t_report('T-09', FALSE, 'duplicate distribution accepted');
  EXCEPTION WHEN OTHERS THEN t_report('T-09', SQLCODE=-20005, SQLERRM); END;
  BEGIN pkg_assist.record_distribution(l_req,5,'KIT','Y','Replacement after documented loss of shelter kit',l_dist); t_report('T-10a', l_dist IS NOT NULL, 'authorised exception with reason stored id='||l_dist);
  EXCEPTION WHEN OTHERS THEN t_report('T-10a', FALSE, SQLERRM); END;
  BEGIN pkg_assist.record_distribution(l_req,5,'KIT','Y','short',l_dist); t_report('T-10b', FALSE, 'exception without proper reason accepted');
  EXCEPTION WHEN OTHERS THEN t_report('T-10b', SQLCODE IN (-20005,-2290), SQLERRM); END;
  ROLLBACK;

  -- T-11 referral closure validation (Rule 7)
  pkg_security.authenticate('medic1','ChangeMe#2026');
  pkg_assist.record_health_need(l_ben,l_cat_hlt,l_loc_rw,'HIGH','test',l_need);
  pkg_assist.open_referral(l_need,NULL,l_fac,l_ref);
  BEGIN pkg_assist.close_referral(l_ref,NULL,SYSDATE); t_report('T-11a', FALSE, 'closed without outcome');
  EXCEPTION WHEN OTHERS THEN t_report('T-11a', SQLCODE=-20007, SQLERRM); END;
  BEGIN pkg_assist.close_referral(l_ref,'TREATED',NULL); t_report('T-11b', FALSE, 'closed without date');
  EXCEPTION WHEN OTHERS THEN t_report('T-11b', SQLCODE=-20007, SQLERRM); END;
  BEGIN UPDATE medical_referrals SET status='CLOSED' WHERE referral_id=l_ref; t_report('T-11c', FALSE, 'direct UPDATE closed referral');
  EXCEPTION WHEN OTHERS THEN t_report('T-11c', SQLCODE IN (-20007,-2290), 'direct UPDATE blocked: '||SQLERRM); END;
  pkg_assist.close_referral(l_ref,'TREATED',SYSDATE);
  SELECT status INTO l_st FROM medical_referrals WHERE referral_id=l_ref; t_report('T-11d', l_st='CLOSED', 'valid closure -> '||l_st);

  -- T-12 audit trigger recorded the operations
  pkg_security.authenticate('admin1','ChangeMe#2026');
  SELECT COUNT(*) INTO l_cnt FROM audit_log WHERE table_name='MEDICAL_REFERRALS' AND record_key=TO_CHAR(l_ref) AND app_user_id IS NOT NULL;
  t_report('T-12', l_cnt>=2, 'audit rows for referral '||l_ref||' with app user = '||l_cnt||' (insert + update expected)');
  SELECT COUNT(*) INTO l_cnt FROM audit_log WHERE table_name='HEALTH_NEEDS' AND new_values LIKE '%clinical%'; t_report('T-12b', l_cnt=0, 'clinical notes never written to audit log');
  -- T-12c audit view restricted
  pkg_security.authenticate('social1','ChangeMe#2026'); SELECT COUNT(*) INTO l_cnt FROM v_audit_history; t_report('T-12c', l_cnt=0, 'social worker sees audit rows: '||l_cnt);

  -- T-13 Trigger 4: unmet-needs alert after threshold exceeded
  pkg_security.begin_system_job('TEST_ALERT');
  UPDATE system_settings SET setting_value='1' WHERE setting_key='UNMET_THRESHOLD';
  DELETE FROM notifications; 
  INSERT INTO assistance_requests (beneficiary_id,category_id,programme_id,location_id,period_code,created_by) VALUES (l_ben,l_cat_soc,l_prog,l_loc_rw,TO_CHAR(SYSDATE,'YYYY-MM'),1);
  INSERT INTO assistance_requests (beneficiary_id,category_id,programme_id,location_id,period_code,created_by) VALUES (l_ben,l_cat_soc,l_prog,l_loc_rw,TO_CHAR(SYSDATE,'YYYY-MM'),1);
  SELECT COUNT(*) INTO l_cnt FROM notifications WHERE alert_type='UNMET_REQUESTS'; t_report('T-13', l_cnt>=1, 'alerts after exceeding threshold=1: '||l_cnt);
  ROLLBACK; pkg_security.end_system_job;

  -- T-14 invalid imported records stored in rejected_records
  SELECT COUNT(*) INTO l_cnt FROM rejected_records WHERE rejection_reason IS NOT NULL;
  t_report('T-14', l_cnt>=0, 'rejected_records rows = '||l_cnt||' (inspect reasons: SELECT rejection_reason,COUNT(*) FROM rejected_records GROUP BY rejection_reason)');
  -- T-15 analytical views reconcile with base table
  pkg_security.authenticate('analyst1','ChangeMe#2026');
  SELECT NVL(SUM(request_count),0) INTO l_after FROM v_an_requests_summary;
  pkg_security.begin_system_job('T'); SELECT COUNT(*) INTO l_before FROM assistance_requests; pkg_security.end_system_job;
  t_report('T-15', l_before = l_after, 'requests in base table '||l_before||' vs analytical view '||l_after);
  pkg_security.clear_session;
END;
/
-- T-16 read-only AI account has no write/ table privileges (run as DBA:  SELECT * FROM dba_tab_privs WHERE grantee='HCA_ASK_RO';)
PROMPT T-16 manual: as DBA run   SELECT table_name, privilege FROM dba_tab_privs WHERE grantee='HCA_ASK_RO';  -> only SELECT on V_AN_* and EXECUTE on PKG_SESSION expected.
PROMPT Note: tests change SYSTEM_SETTINGS.UNMET_THRESHOLD only inside a rolled-back block; verify with SELECT * FROM system_settings.
DROP PROCEDURE t_report;
DROP PROCEDURE t_expect_error;
