-- =====================================================================
-- JailWatch | 13_demo_tests.sql (run as JAILWATCH after run_all)
--
-- This script tests the main JailWatch features and checks whether
-- each user role follows the correct permissions and business rules.
--
-- Lines marked "EXPECTED ERROR" should fail and display the
-- corresponding JW2xxxx error message.
--
-- Run using F5 (Run Script) in SQL Developer.
-- Take screenshots of the results for your project README.
-- =====================================================================

-- Enable output messages and turn off variable substitution.
SET SERVEROUTPUT ON SIZE UNLIMITED
SET DEFINE OFF

-- Continue running the remaining tests even if one produces an error.
WHENEVER SQLERROR CONTINUE

PROMPT
PROMPT ===================== 1. LOGIN AND ACCOUNT TESTS =====================
PROMPT EXPECTED ERROR JW20002: user does not exist
EXEC jw_app.login('nobody');
PROMPT EXPECTED ERROR JW20003: inactive users cannot log in
EXEC jw_app.login('old_analyst');
PROMPT EXPECTED ERROR JW20001: no user is currently logged in
EXEC jw_app.logout;
EXEC jw_app.dashboard;
PROMPT EXPECTED ERROR JW20018: direct database changes are not allowed without logging in
UPDATE facilities SET rated_capacity = 1 WHERE roster_id = 'TX-Travis';

PROMPT
PROMPT ===================== 2. VIEWER (READ-ONLY USER) =====================
EXEC jw_app.login('public_viewer');
EXEC jw_app.help;
EXEC jw_app.dashboard;
EXEC jw_app.top_crowded(10);
EXEC jw_app.trend_report;
EXEC jw_app.weekday_report;
PROMPT EXPECTED ERROR JW20004: viewers cannot record population counts
EXEC jw_app.record_count('TX-Travis', DATE '2026-10-13', 2500);
PROMPT EXPECTED ERROR JW20004: viewers cannot access the audit log
EXEC jw_app.show_audit;

PROMPT
PROMPT ===================== 3. JAIL MANAGER (TX-Travis) =====================
EXEC jw_app.login('mgr_travis');
EXEC jw_app.facility_report('TX-Travis');

PROMPT Record the next day's population above capacity to create an automatic OVER_CAPACITY alert.
DECLARE
  l_d DATE; l_cap NUMBER;
BEGIN
  SELECT latest_count_date + 1, NVL(rated_capacity, baseline_capacity) + 40
    INTO l_d, l_cap FROM facilities WHERE roster_id = 'TX-Travis';
  jw_app.record_count('TX-Travis', l_d, l_cap, 95, 60, 'Morning headcount');
END;
/
PROMPT EXPECTED ERROR JW20013: the same jail cannot have two counts on the same day
DECLARE l_d DATE;
BEGIN
  SELECT latest_count_date INTO l_d FROM facilities WHERE roster_id = 'TX-Travis';
  jw_app.record_count('TX-Travis', l_d, 2500);
END;
/
PROMPT EXPECTED ERROR JW20016: a population increase above 30% requires an explanation
DECLARE l_d DATE; l_p NUMBER;
BEGIN
  SELECT latest_count_date + 1, ROUND(latest_population * 1.5) INTO l_d, l_p
    FROM facilities WHERE roster_id = 'TX-Travis';
  jw_app.record_count('TX-Travis', l_d, l_p);
END;
/
PROMPT EXPECTED ERROR JW20014: future dates are not allowed
EXEC jw_app.record_count('TX-Travis', SYSDATE + 3, 2400);
PROMPT EXPECTED ERROR JW20012: negative population values are not allowed
EXEC jw_app.record_count('TX-Travis', DATE '2020-01-01', -5);
PROMPT EXPECTED ERROR JW20005: a manager cannot manage another jail
EXEC jw_app.record_count('GA-Cobb', DATE '2026-12-02', 2300);
PROMPT EXPECTED ERROR JW20021: a correction must include a reason
DECLARE l_d DATE;
BEGIN
  SELECT latest_count_date INTO l_d FROM facilities WHERE roster_id = 'TX-Travis';
  jw_app.correct_count('TX-Travis', l_d, 2550);
END;
/
PROMPT Correct the count and provide a reason. The change should be saved in the history.
DECLARE l_d DATE; l_p NUMBER;
BEGIN
  SELECT latest_count_date, latest_population - 15 INTO l_d, l_p FROM facilities WHERE roster_id = 'TX-Travis';
  jw_app.correct_count('TX-Travis', l_d, l_p, p_reason => '15 people were transferred before the count');
END;
/
PROMPT EXPECTED ERROR JW20020: capacity cannot be less than half of the current population
EXEC jw_app.set_capacity('TX-Travis', 500, 'test of the rule');
PROMPT Set the official jail capacity and check the alerts again.
EXEC jw_app.set_capacity('TX-Travis', 2800, 'Official capacity from the 2026 jail standards inspection');
PROMPT EXPECTED ERROR JW20017: population counts cannot be deleted
DELETE FROM daily_counts WHERE facility_id = (SELECT facility_id FROM facilities WHERE roster_id = 'TX-Travis') AND ROWNUM = 1;
PROMPT EXPECTED ERROR JW20004: jail managers cannot close alerts
DECLARE l_id NUMBER;
BEGIN
  SELECT MAX(alert_id) INTO l_id FROM alerts a JOIN facilities f ON f.facility_id = a.facility_id
   WHERE f.roster_id = 'TX-Travis' AND a.status = 'OPEN';
  jw_app.close_alert(l_id, 'trying to close');
END;
/
PROMPT Acknowledge an open alert belonging to the manager's jail.
DECLARE l_id NUMBER;
BEGIN
  SELECT MAX(alert_id) INTO l_id FROM alerts a JOIN facilities f ON f.facility_id = a.facility_id
   WHERE f.roster_id = 'TX-Travis' AND a.status = 'OPEN';
  jw_app.acknowledge_alert(l_id, 'Extra staff called in; transfers requested');
END;
/

PROMPT
PROMPT ===================== 4. STALE JAIL RETURNS (TX-Harris) =====================
EXEC jw_app.login('mgr_harris');
EXEC jw_app.facility_report('TX-Harris');
DECLARE l_p NUMBER;
BEGIN
  SELECT latest_population INTO l_p FROM facilities WHERE roster_id = 'TX-Harris';
  jw_app.record_count('TX-Harris', TRUNC(SYSDATE), l_p + 30, 310, 280, 'Roster feed restored');
END;
/
PROMPT The jail status should automatically change from STALE to ACTIVE.
SELECT roster_id, status, latest_count_date, latest_population FROM facilities WHERE roster_id = 'TX-Harris';

PROMPT
PROMPT ===================== 5. STATE ANALYST (TEXAS ONLY) =====================
EXEC jw_app.login('analyst_tx');
EXEC jw_app.state_report('TX');
EXEC jw_app.run_forecast('TX-Travis');
PROMPT EXPECTED ERROR JW20005: a Texas analyst cannot generate forecasts for a Georgia jail
EXEC jw_app.run_forecast('GA-Cobb');
EXEC jw_app.list_alerts('TX', 10);
PROMPT EXPECTED ERROR JW20021: a resolution note is required to close an alert
DECLARE l_id NUMBER;
BEGIN
  SELECT MAX(alert_id) INTO l_id FROM alerts a JOIN facilities f ON f.facility_id = a.facility_id
   WHERE f.roster_id = 'TX-Travis' AND a.status <> 'CLOSED';
  jw_app.close_alert(l_id);
END;
/
PROMPT Close the alert and provide an explanation of how it was resolved.
DECLARE l_id NUMBER;
BEGIN
  SELECT MAX(alert_id) INTO l_id FROM alerts a JOIN facilities f ON f.facility_id = a.facility_id
   WHERE f.roster_id = 'TX-Travis' AND a.status = 'ACKNOWLEDGED';
  jw_app.close_alert(l_id, '40 people moved to a contract facility; population back under capacity');
END;
/
PROMPT EXPECTED ERROR JW20031: a closed alert cannot be acknowledged again
DECLARE l_id NUMBER;
BEGIN
  SELECT MAX(alert_id) INTO l_id FROM alerts a JOIN facilities f ON f.facility_id = a.facility_id
   WHERE f.roster_id = 'TX-Travis' AND a.status = 'CLOSED';
  jw_app.acknowledge_alert(l_id);
END;
/
PROMPT Display the data loading report.
EXEC jw_app.load_report;
PROMPT Show rejected records caused by unusually high values.
EXEC jw_app.show_rejects('EXTREME_OUTLIER', 5);
PROMPT Show records dated after the last recorded scrape.
EXEC jw_app.show_rejects('AFTER_LAST_SCRAPE', 5);

PROMPT
PROMPT ===================== 6. ADMINISTRATOR TESTS =====================
EXEC jw_app.login('jw_admin');
EXEC jw_app.forecast_summary(10);
EXEC jw_app.set_user_active('analyst_tx', 'N');
PROMPT EXPECTED ERROR JW20003: the deactivated analyst should no longer be able to log in
EXEC jw_app.login('analyst_tx');
EXEC jw_app.login('jw_admin');
EXEC jw_app.set_user_active('analyst_tx', 'Y');
PROMPT EXPECTED ERROR JW20042: the last active administrator cannot be deactivated
EXEC jw_app.set_user_active('jw_admin', 'N');
PROMPT EXPECTED ERROR JW20040: a username that already exists cannot be created again
EXEC jw_app.create_user('mgr_travis', 'Duplicate', 'VIEWER');
PROMPT Display the latest changes recorded in the audit log.
EXEC jw_app.show_audit(25);

PROMPT
PROMPT ===================== 7. TEST THE JAILWATCH AI ASSISTANT =====================
PROMPT Make sure Ollama is running before testing these questions.
EXEC jw_app.login('public_viewer');
EXEC jw_app.ask('Which state has the most jails at or above 90% of capacity, and how many?');
EXEC jw_app.ask('How has the jail population changed since January 2021?');
EXEC jw_app.ask('On which weekday are admissions lowest?');
EXEC jw_app.ask('What is the population of the jail on the Moon?');

PROMPT All JailWatch demonstration tests have finished.